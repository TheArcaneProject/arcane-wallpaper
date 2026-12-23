#pragma once
#include "supersetrotation.h"
#include "supersetframe.h"
#include <QVariantMap>
#include <QJsonObject>
#include <QJsonArray>
#include <QStringList>
#include <QSet>
#include <QMap>
#include <QUrl>
#include <functional>

// Bridge the catalogue and eligible endpoint pools to the block scheduler.
// Eligibility is supplied by existing playback resolvers, never inferred from
// display names or geometry here. The live timer/endpoint adapter owns refresh
// scheduling and fallback execution.
class SuperSetModel {
public:
    using Rotation=SuperSetRotation;
    using Plan=SuperSetFrame::Plan;
    using Compare=std::function<int(const QString &,const QString &)>;
    // singlePools: display ID -> collection ID -> eligible URL list
    // multiPools: collection ID -> scene ID -> exact display/image map
    bool configure(const QVariantMap &profile,const QVariantMap &collections,
                   const QVariantMap &scenes,const QVariantMap &singlePools,
                   const QVariantMap &multiPools,const Compare &compare){
        const auto members=profile.value("members").toStringList();
        if(members.isEmpty()||QSet<QString>(members.cbegin(),members.cend()).size()!=members.size())return false;
        auto rows=profile.value("children").toList();
        const auto parentMode=order(profile.value("orderMode").toString());
        if(parentMode==Rotation::Order::Filename)
            std::stable_sort(rows.begin(),rows.end(),[&](const QVariant &a,const QVariant &b){
                const auto ai=a.toMap().value("collectionId").toString(),bi=b.toMap().value("collectionId").toString();
                const auto c=compare(collections.value(ai).toMap().value("name").toString(),
                                     collections.value(bi).toMap().value("name").toString());
                return c?c<0:ai<bi;
            });
        std::vector<Rotation::Child> children;
        QMap<QString,QVariantMap> frames;
        QMap<QString,SuperSetFrame::Kind> kinds;
        for(const auto &value:rows){
            const auto row=value.toMap();
            const auto id=row.value("collectionId").toString(),kind=row.value("kind").toString();
            const auto collection=collections.value(id).toMap();
            if(collection.isEmpty()||frames.contains(id))return false;
            const auto mode=order(collection.value("orderMode","shuffle").toString());
            QVariantMap artwork;
            QStringList preferred;
            if(kind=="single"){
                const auto display=row.value("displayId").toString();
                if(!members.contains(display))return false;
                for(const auto &url:singlePools.value(display).toMap().value(id).toStringList())
                    if(!url.isEmpty())artwork.insert(QUrl(url).toString(QUrl::FullyEncoded),QVariantMap{{display,url}});
                preferred=collection.value("imageOrder").toStringList();
                kinds.insert(id,SuperSetFrame::Kind::SingleMonitor);
            }else if(kind=="multi"){
                auto sorted=members;sorted.sort();
                const auto candidates=multiPools.value(id).toMap();
                const auto allowed=collection.value("sets").toStringList();
                for(auto it=candidates.cbegin();it!=candidates.cend();++it){
                    const auto images=it.value().toMap();
                    if(!allowed.contains(it.key())||images.keys()!=sorted)continue;
                    bool complete=true;
                    for(const auto &image:images)if(image.toString().isEmpty()){complete=false;break;}
                    if(complete)artwork.insert(it.key(),images);
                }
                preferred=collection.value("setOrder").toStringList();
                kinds.insert(id,SuperSetFrame::Kind::MultiMonitor);
            }else return false;
            auto remaining=artwork.keys();
            QStringList sequence;
            if(mode==Rotation::Order::Custom)
                for(const auto &entry:preferred)if(remaining.removeAll(entry))sequence.append(entry);
            if(mode!=Rotation::Order::Shuffle)
                std::sort(remaining.begin(),remaining.end(),[&](const QString &a,const QString &b){
                    const auto c=kind=="single"?compare(a,b):
                        compare(scenes.value(a).toMap().value("name").toString(),
                                scenes.value(b).toMap().value("name").toString());
                    return c?c<0:a<b;
                });
            sequence.append(remaining);
            children.push_back({id.toStdString(),mode,strings(sequence)});
            frames.insert(id,artwork);
        }
        SuperSetFrame::Policies policies;
        const auto fallbacks=profile.value("fallbacks").toMap();
        for(auto it=fallbacks.cbegin();it!=fallbacks.cend();++it){
            const auto row=it.value().toMap();const auto policy=row.value("policy").toString();
            if(!members.contains(it.key()))return false;
            SuperSetFrame::Action action;
            if(policy=="keep")action=SuperSetFrame::Action::KeepCurrent;
            else if(policy=="independent")action=SuperSetFrame::Action::ContinueIndependent;
            else if(policy=="compatible")action=SuperSetFrame::Action::AllCompatible;
            else if(policy=="set"&&collections.contains(row.value("collectionId").toString()))action=SuperSetFrame::Action::FallbackSet;
            else return false;
            policies.emplace(it.key().toStdString(),SuperSetFrame::Fallback{action,row.value("collectionId").toString().toStdString()});
        }
        if(!rotation_.configure(parentMode,std::move(children)))return false;
        frames_=std::move(frames);kinds_=std::move(kinds);members_=strings(members);policies_=std::move(policies);
        return true;
    }
    std::optional<Rotation::Frame> start(){return rotation_.start();}
    std::optional<Rotation::Frame> next(){return rotation_.next();}
    std::optional<Rotation::Frame> nextChild(){return rotation_.nextChild();}
    std::optional<Rotation::Frame> current()const{return rotation_.current();}
    std::optional<Plan> currentPlan()const{
        const auto frame=current();return frame?planFor(*frame):std::nullopt;
    }
    std::optional<Plan> planFor(const Rotation::Frame &frame)const{
        const auto child=QString::fromStdString(frame.child),entry=QString::fromStdString(frame.entry);
        if(!frames_.value(child).contains(entry))return std::nullopt;
        const auto images=frames_.value(child).value(entry).toMap();
        SuperSetFrame::Artwork primary;
        for(auto it=images.cbegin();it!=images.cend();++it)primary.emplace(it.key().toStdString(),it.value().toString().toStdString());
        return SuperSetFrame::plan(members_,kinds_.value(child),primary,policies_);
    }
    int childCount(const QString &child)const{return frames_.value(child).size();}
    int eligibleChildCount()const{int n=0;for(const auto &frames:frames_)if(!frames.isEmpty())++n;return n;}
    int count()const{
        int result=0;for(const auto &entries:frames_)result+=entries.size();return result;
    }
    QStringList urls(const QString &display)const{
        QStringList result;QSet<QString> seen;
        for(const auto &entries:frames_)for(const auto &entry:entries){
            const auto url=entry.toMap().value(display).toString();
            if(!url.isEmpty()&&!seen.contains(url)){seen.insert(url);result.append(url);}
        }
        return result;
    }
    // Versioned session payload. The caller stores the result atomically
    // alongside the other playback data; do not restore into another profile
    // or another display arrangement. Child membership may change between runs.
    QJsonObject saveSession(const QString &profileId)const{
        const auto state=rotation_.session();
        return {{"version",1},{"profileId",profileId},{"members",array(members_)},
                {"child",QString::fromStdString(state.current.child)},{"entry",QString::fromStdString(state.current.entry)},
                {"visitedChildren",array(state.visitedChildren)},{"remainingChildren",array(state.remainingChildren)},
                {"visitedEntries",array(state.visitedEntries)},{"remainingEntries",array(state.remainingEntries)}};
    }
    bool restoreSession(const QString &profileId,const QJsonObject &saved){
        if(profileId.isEmpty()||saved.value("version")!=QJsonValue(1)||saved.value("profileId")!=QJsonValue(profileId)||
            saved.value("members")!=QJsonValue(array(members_))||!saved.value("child").isString()||!saved.value("entry").isString())return false;
        Rotation::Session state;
        state.current={saved.value("child").toString().toStdString(),saved.value("entry").toString().toStdString()};
        if(!readArray(saved.value("visitedChildren"),state.visitedChildren)||
            !readArray(saved.value("remainingChildren"),state.remainingChildren)||
            !readArray(saved.value("visitedEntries"),state.visitedEntries)||
            !readArray(saved.value("remainingEntries"),state.remainingEntries))return false;
        return rotation_.restore(state);
    }
    static bool validSchedule(const QJsonObject &saved){
        const auto id=saved.value("profileId").toString();
        Rotation::Ids members;
        if(id.isEmpty()||!readArray(saved.value("members"),members)||members.empty()||
            std::set<std::string>(members.begin(),members.end()).size()!=members.size()||
            std::find(members.begin(),members.end(),std::string())!=members.end())return false;
        SuperSetModel model;model.members_=std::move(members);
        return model.restoreSession(id,saved);
    }
    Rotation::Session session()const{return rotation_.session();}
    bool restore(const Rotation::Session &saved){return rotation_.restore(saved);}

private:
    Rotation rotation_;
    QMap<QString,QVariantMap> frames_;
    QMap<QString,SuperSetFrame::Kind> kinds_;
    Rotation::Ids members_;
    SuperSetFrame::Policies policies_;
    template<typename Container> static QJsonArray array(const Container &ids){
        QJsonArray result;
        for(const auto &id:ids)result.append(QString::fromStdString(id));
        return result;
    }
    template<typename Container> static bool readArray(const QJsonValue &value,Container &out){
        if(!value.isArray())return false;
        for(const auto &entry:value.toArray()){
            if(!entry.isString())return false;
            out.push_back(entry.toString().toStdString());
        }
        return true;
    }
    static Rotation::Order order(const QString &mode){
        return mode=="custom"?Rotation::Order::Custom:mode=="filename"?Rotation::Order::Filename:Rotation::Order::Shuffle;
    }
    static Rotation::Ids strings(const QStringList &list){
        Rotation::Ids result;result.reserve(list.size());
        for(const auto &entry:list)result.push_back(entry.toStdString());
        return result;
    }
};
