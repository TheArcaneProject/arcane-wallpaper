#pragma once
#include "supersetmodel.h"
#include <QTimer>
#include <QFileInfo>
#include <memory>

// One active profile in the process. The normal group/independent engines
// remain separate; this engine publishes explicit ownership per display.
class SuperSetLive : public QObject {
public:
    using Frame=SuperSetRotation::Frame;
    using Action=SuperSetFrame::Action;
    using Compare=SuperSetModel::Compare;
    explicit SuperSetLive(QObject *parent=nullptr):QObject(parent){
        timer_.setSingleShot(true);timer_.setTimerType(Qt::PreciseTimer);
        connect(&timer_,&QTimer::timeout,this,[this]{next();});
    }
    std::function<void()> changed;
    QString id()const{return id_;}
    bool waiting()const{return waiting_;}
    QStringList members()const{return profile_.value("members").toStringList();}
    bool owns(const QString &display)const{
        if(id_.isEmpty()||!members().contains(display))return false;
        return actions_.value(display)!="independent";
    }
    int remaining()const{return timer_.isActive()?timer_.remainingTime():pausedRemaining_;}
    bool seek(int ms,const QString &expected){
        if(waiting_||!model_||expected!=token(visible_)||!visible_||ms<0||ms>interval_||model_->count()<2)return false;
        if(paused_)pausedRemaining_=ms;
        else timer_.start(qMax(1,ms));
        notify();return true;
    }
    void clear(){
        if(id_.isEmpty())return;
        timer_.stop();id_.clear();profile_.clear();model_.reset();visible_.reset();back_.clear();forward_.clear();
        fallback_.clear();images_.clear();actions_.clear();paused_=false;waiting_=false;pausedRemaining_=-1;notify();
    }
    // Do not build a partial cycle while asynchronous folder discovery is
    // still pending. Keep existing ownership and the saved schedule intact.
    void waitForPools(const QString &id,const QVariantMap &profile,int seconds){
        if(waiting_&&id_==id)return;
        if(id_!=id){clear();id_=id;profile_=profile;interval_=seconds*1000;}
        if(timer_.isActive())pausedRemaining_=timer_.remainingTime();
        timer_.stop();waiting_=true;notify();
    }
    // Endpoint/collection pools are resolved externally. Reconfiguration
    // preserves the main cycle and countdown when the visible frame survives.
    bool configure(const QString &id,int seconds,const QVariantMap &profile,
                   const QVariantMap &collections,const QVariantMap &scenes,
                   const QVariantMap &singlePools,const QVariantMap &multiPools,
                   const QVariantMap &compatible,const Compare &compare,
                   const QJsonObject &saved={}){
        if(id.isEmpty()||seconds<5||seconds>86400)return false;
        const auto oldState=state();
        const bool fresh=id!=id_||!model_;
        if(fresh){clear();model_=std::make_unique<SuperSetModel>();}
        if(!model_||!model_->configure(profile,collections,scenes,singlePools,multiPools,compare))return false;
        const bool intervalChanged=interval_!=seconds*1000;
        waiting_=false;interval_=seconds*1000;id_=id;profile_=profile;collections_=collections;scenes_=scenes;
        singles_=singlePools;compatible_=compatible;compare_=compare;
        if(fresh&&!saved.isEmpty()&&saved.value("paused").isBool()&&
            model_->restoreSession(id,saved.value("schedule").toObject())){
            paused_=saved.value("paused").toBool();
            const auto frame=readFrame(saved.value("visible"));
            if(frame&&model_->planFor(*frame))visible_=frame;
            readHistory(saved.value("back"),back_);readHistory(saved.value("forward"),forward_);
        }
        if(!visible_||!model_->planFor(*visible_))visible_=model_->start();
        const bool frameChanged=oldState.value("current").toString()!=token(visible_);
        resolve(frameChanged);
        if(frameChanged||fresh||intervalChanged){pausedRemaining_=-1;restart();}
        else if(!visible_)timer_.stop();
        else if(!paused_&&!timer_.isActive())restart();
        if(oldState!=state()||fresh)notify();
        return true;
    }
    void next(bool child=false){
        if(waiting_||!model_)return;
        const auto previous=visible_;
        if(child){forward_.clear();visible_=model_->nextChild();}
        else{
            while(!forward_.empty()&&!model_->planFor(forward_.back()))forward_.pop_back();
            if(!forward_.empty()){visible_=forward_.back();forward_.pop_back();}
            else visible_=model_->next();
        }
        if(previous&&visible_&&!(*previous==*visible_))push(back_,*previous);
        resolve(true);pausedRemaining_=-1;restart();notify();
    }
    bool previous(){
        if(waiting_||!model_)return false;
        while(!back_.empty()&&!model_->planFor(back_.back()))back_.pop_back();
        if(back_.empty())return false;
        if(visible_)push(forward_,*visible_);
        visible_=back_.back();back_.pop_back();
        resolve(true);pausedRemaining_=-1;restart();notify();return true;
    }
    void togglePause(){
        if(id_.isEmpty()||waiting_)return;
        if(!paused_){pausedRemaining_=timer_.isActive()?timer_.remainingTime():-1;paused_=true;timer_.stop();}
        else{paused_=false;restart();}
        notify();
    }
    QVariantMap state(const QString &display={})const{
        if(id_.isEmpty())return {};
        if(!model_)return {{"id",id_},{"name",profile_.value("name")},{"collectionName",profile_.value("name")},
            {"collectionId",id_},{"superSet",true},{"members",members()},{"enabled",true},
            {"waiting",true},{"count",0},{"interval",interval_},{"timerRunning",false}};
        const auto child=visible_?QString::fromStdString(visible_->child):QString();
        const auto childName=collections_.value(child).toMap().value("name").toString();
        const auto count=model_->count();
        QVariantList upcomingRows,historyRows;QStringList upcoming,history;
        const auto session=model_->session();
        const auto childIt=std::find(session.visitedChildren.begin(),session.visitedChildren.end(),child.toStdString());
        const bool currentVisible=visible_&&session.current==*visible_;
        const int childPosition=childIt==session.visitedChildren.end()?0:int(childIt-session.visitedChildren.begin())+1;
        const auto childRecord=collections_.value(child).toMap();
        const int entryPosition=currentVisible?int(std::count_if(session.visitedEntries.begin(),session.visitedEntries.end(),
            [&](const auto &entry){return model_->planFor({session.current.child,entry}).has_value();})):0;
        QString childKind;
        for(const auto &value:profile_.value("children").toList())
            if(value.toMap().value("collectionId")==child){childKind=value.toMap().value("kind").toString();break;}

        auto add=[&](const Frame &frame,QVariantList &rows,QStringList &ids){
            const auto plan=model_->planFor(frame);if(!plan)return;
            QVariantMap images;
            for(const auto &[key,action]:*plan)if(action.action==Action::Primary)
                images.insert(QString::fromStdString(key),QString::fromStdString(action.reference));
            const auto key=token(frame);ids.append(key);
            rows.append(QVariantMap{{"id",key},{"name",frameName(frame)},{"images",images}});
        };
        if(display.isEmpty()){
            for(auto it=forward_.rbegin();it!=forward_.rend();++it)add(*it,upcomingRows,upcoming);
            for(const auto &entry:session.remainingEntries)add({session.current.child,entry},upcomingRows,upcoming);
            for(auto it=back_.rbegin();it!=back_.rend();++it)add(*it,historyRows,history);
        }
        const bool canPrevious=std::any_of(back_.begin(),back_.end(),[&](const Frame &f){return model_->planFor(f).has_value();});
        return {{"id",id_},{"name",profile_.value("name")},{"collectionName",profile_.value("name")},
            {"collectionId",id_},{"superSet",true},{"childId",child},{"childName",childName},
            {"childPosition",childPosition},{"childCount",model_->eligibleChildCount()},
            {"entryPosition",entryPosition},{"entryCount",model_->childCount(child)},{"childKind",childKind},{"childOrder",childRecord.value("orderMode","shuffle")},
            {"setName",visible_?frameName(*visible_):QString()},{"members",members()},{"enabled",true},
            {"current",token(visible_)},{"images",images_},{"url",images_.value(display)},
            {"urls",model_->urls(display)},{"count",count},{"paused",paused_},{"interval",interval_},
            {"waiting",waiting_},{"timerRunning",timer_.isActive()},{"canNext",!waiting_&&count>0},{"canPrevious",!waiting_&&canPrevious},
            {"canShuffle",false},{"canUndoQueue",false},{"canNextSet",!waiting_&&count>0},{"superAction",actions_.value(display)},
            {"orderMode",profile_.value("orderMode")},{"suspended",count==0},{"queue",upcoming},
            {"upcoming",upcoming},{"history",history},{"upcomingRows",upcomingRows},{"historyRows",historyRows}};
    }
    QJsonObject session()const{
        if(id_.isEmpty()||!model_)return {};
        return {{"schedule",model_->saveSession(id_)},{"paused",paused_},{"visible",frameObject(visible_)},
                {"back",historyArray(back_)},{"forward",historyArray(forward_)}};
    }
    static bool validSession(const QJsonObject &saved){
        const auto schedule=saved.value("schedule").toObject();
        if(!saved.value("schedule").isObject()||!saved.value("paused").isBool()||
            !SuperSetModel::validSchedule(schedule)||!saved.value("visible").isObject())return false;
        const auto visible=saved.value("visible").toObject();
        if(!visible.isEmpty()&&!readFrame(visible))return false;
        for(const auto &key:{"back","forward"}){
            const auto values=saved.value(key);
            if(!values.isArray()||values.toArray().size()>200)return false;
            for(const auto &value:values.toArray())if(!value.isObject()||!readFrame(value))return false;
        }
        return true;
    }
private:
    struct FallbackState{
        QString key;
        SuperSetRotation rotation;
    };
    QString id_;
    QVariantMap profile_,collections_,scenes_,singles_,compatible_,images_,actions_;
    Compare compare_;
    std::unique_ptr<SuperSetModel> model_;
    std::optional<Frame> visible_;
    std::vector<Frame> back_,forward_;
    std::map<QString,FallbackState> fallback_;
    QTimer timer_;
    int interval_=300000,pausedRemaining_=-1;
    bool paused_=false,waiting_=false;
    void notify(){if(changed)changed();}
    void restart(){
        timer_.stop();
        if(!paused_&&visible_){timer_.start(pausedRemaining_>=0?qMax(1,pausedRemaining_):interval_);pausedRemaining_=-1;}
    }
    static QString token(const std::optional<Frame> &frame){
        return frame?QString::fromStdString(frame->child)+":"+QString::fromStdString(frame->entry):QString();
    }
    QString frameName(const Frame &frame)const{
        const auto entry=QString::fromStdString(frame.entry);
        const auto scene=scenes_.value(entry).toMap().value("name").toString();
        return scene.isEmpty()?QFileInfo(QUrl(entry).toLocalFile()).fileName():scene;
    }
    static QJsonObject frameObject(const std::optional<Frame> &frame){
        return frame?QJsonObject{{"child",QString::fromStdString(frame->child)},{"entry",QString::fromStdString(frame->entry)}}:QJsonObject{};
    }
    static std::optional<Frame> readFrame(const QJsonValue &value){
        const auto row=value.toObject();
        const auto child=row.value("child").toString(),entry=row.value("entry").toString();
        if(child.isEmpty()||entry.isEmpty())return std::nullopt;
        return Frame{child.toStdString(),entry.toStdString()};
    }
    static void push(std::vector<Frame> &history,const Frame &frame){
        history.push_back(frame);if(history.size()>200)history.erase(history.begin());
    }
    static QJsonArray historyArray(const std::vector<Frame> &history){
        QJsonArray result;for(const auto &frame:history)result.append(frameObject(frame));return result;
    }
    static void readHistory(const QJsonValue &value,std::vector<Frame> &history){
        for(const auto &entry:value.toArray())if(const auto frame=readFrame(entry))push(history,*frame);
    }
    void resolve(bool advance){
        images_.clear();actions_.clear();
        if(!visible_||!model_)return;
        const auto plan=model_->planFor(*visible_);if(!plan)return;
        for(const auto &[key,value]:*plan){
            const auto display=QString::fromStdString(key);
            const auto ref=QString::fromStdString(value.reference);
            switch(value.action){
            case Action::Primary:images_.insert(display,ref);actions_.insert(display,"primary");break;
            case Action::ContinueIndependent:actions_.insert(display,"independent");break;
            case Action::KeepCurrent:actions_.insert(display,"keep");break;
            case Action::AllCompatible:
            case Action::FallbackSet:{
                const auto isSet=value.action==Action::FallbackSet;
                const auto actionKey=isSet?"set:"+ref:QString("compatible");
                actions_.insert(display,isSet?"set":"compatible");
                auto urls=isSet?singles_.value(display).toMap().value(ref).toStringList():compatible_.value(display).toStringList();
                urls.removeDuplicates();
                const auto collection=collections_.value(ref).toMap();
                const auto order=collection.value("orderMode").toString();
                const auto mode=order=="custom"?SuperSetRotation::Order::Custom:
                    order=="filename"?SuperSetRotation::Order::Filename:SuperSetRotation::Order::Shuffle;
                if(mode!=SuperSetRotation::Order::Shuffle){
                    QStringList sorted;
                    if(mode==SuperSetRotation::Order::Custom)
                        for(const auto &saved:collection.value("imageOrder").toStringList())
                            for(auto it=urls.begin();it!=urls.end();++it)
                                if(QUrl(*it).toString(QUrl::FullyEncoded)==saved){sorted.append(*it);urls.erase(it);break;}
                    std::sort(urls.begin(),urls.end(),[&](const QString &a,const QString &b){return compare_(a,b)<0;});
                    sorted.append(urls);urls=sorted;
                }
                SuperSetRotation::Ids entries;
                for(const auto &url:urls)if(!url.isEmpty())entries.push_back(url.toStdString());
                auto &state=fallback_[display];
                const bool fresh=state.key!=actionKey;
                if(fresh){state=FallbackState{};state.key=actionKey;}
                state.rotation.configure(SuperSetRotation::Order::Custom,{{actionKey.toStdString(),mode,entries}});
                const auto frame=advance&&!fresh&&state.rotation.current()?state.rotation.next():state.rotation.start();
                if(frame)images_.insert(display,QString::fromStdString(frame->entry));
                break;
            }}
        }
    }
};
