#pragma once
#include "setrotation.h"
#include "wallpapercatalogue.h"
#include <QHash>
#include <QPointer>

// Process-wide runtime, owned by the application rather than any wallpaper.
// A disconnected endpoint cannot destroy or restart a group's timer.
class RotationRuntime : public QObject {
    Q_OBJECT
public:
    explicit RotationRuntime(QObject *parent=nullptr):QObject(parent),catalogue_(this){start();}
    explicit RotationRuntime(const QString &path,QObject *parent=nullptr):QObject(parent),catalogue_(path,this){start();}
    QVariantMap registered()const{return catalogue_.data().value("displays").toMap();}
    QVariantMap records()const{return catalogue_.data().value("rotationGroups").toMap();}
    QString error()const{return catalogue_.error();}
    static QVariantMap eligible(const QVariantMap &record,const QVariantMap &sets,const QVariantMap &collections={}) {
        const auto collectionId=record.value("collectionId").toString();
        const auto allowed=collections.value(collectionId).toMap().value("sets").toStringList();
        auto ids=record.value("members").toStringList();ids.sort();
        QVariantMap result;
        for(auto it=sets.cbegin();it!=sets.cend();++it){
            if(!collectionId.isEmpty()&&!allowed.contains(it.key()))continue;
            auto row=it.value().toMap().value("members").toMap();
            if(row.keys()!=ids)continue;
            bool readable=true;
            for(auto m=row.begin();m!=row.end();++m){
                const QUrl url(m.value().toString());
                const QFileInfo info(url.toLocalFile());
                if(!url.isLocalFile()||!url.host().isEmpty()||url.hasQuery()||url.hasFragment()||
                    !QDir::isAbsolutePath(url.toLocalFile())||!info.isFile()||!info.isReadable()){readable=false;break;}
                m.value()=url.toString();
            }
            if(readable)result.insert(it.key(),row);
        }
        return result;
    }
    QVariantMap playbackOverview(const QString &id)const{
        auto result=state(id);
        const auto sets=catalogue_.data().value("sets").toMap();
        QVariantList queue,history;
        auto rows=[&](const QStringList &ids,QVariantList &out){
            for(const auto &key:ids){
                const auto record=sets.value(key).toMap();
                if(record.isEmpty())continue;
                out.append(QVariantMap{{"id",key},{"name",record.value("name")},{"images",record.value("members")}});
            }
        };
        rows(result.value("upcoming").toStringList(),queue);
        auto previous=result.value("history").toStringList();std::reverse(previous.begin(),previous.end());rows(previous,history);
        result.insert("upcomingRows",queue);result.insert("historyRows",history);
        return result;
    }
    static int durationSeconds(const QVariantMap &record){
        return record.value("seconds",record.value("minutes",5).toInt()*60).toInt();
    }
    QString startSynchronised(const QStringList &members,const QString &collectionId,int seconds){
        if(catalogue_.startSynchronisedPlayback(members,collectionId,seconds).isEmpty())return catalogue_.error();
        refresh();return {};
    }
    QString setInterval(const QString &id,int seconds){
        refresh();
        if(!error().isEmpty())return error();
        const auto record=records().value(id).toMap();
        if(record.isEmpty()||!record.value("enabled").toBool())return tr("Rotation group is not enabled.");
        if(catalogue_.saveRotationGroupDuration(id,record,record.value("name").toString(),
            record.value("members").toStringList(),seconds,record.value("collectionId").toString()).isEmpty())return catalogue_.error();
        refresh();return {};
    }
    QString groupFor(const QString &display)const{
        if(display.isEmpty())return {};
        const auto rows=records();
        for(auto it=rows.cbegin();it!=rows.cend();++it)
            if(it.value().toMap().value("enabled").toBool()&&it.value().toMap().value("members").toStringList().contains(display))return it.key();
        return {};
    }
    QVariantMap state(const QString &id,const QString &display={})const{
        const auto record=records().value(id).toMap();
        if(record.isEmpty())return {};
        auto *engine=engines_.value(id,nullptr);
        auto result=engine?engine->state():QVariantMap{};
        result.insert("id",id);result.insert("name",record.value("name"));result.insert("enabled",record.value("enabled"));
        result.insert("interval",durationSeconds(record)*1000);
        result.insert("members",record.value("members"));result.insert("error",error());
        const auto collectionId=record.value("collectionId").toString();
        result.insert("collectionId",collectionId);
        result.insert("collectionName",catalogue_.data().value("collections").toMap().value(collectionId).toMap().value("name"));
        if(engine){
            const auto set= catalogue_.data().value("sets").toMap().value(result.value("current").toString()).toMap();
            result.insert("setName",set.value("name"));
            if(!display.isEmpty()){
                result.insert("url",result.value("images").toMap().value(display));
                QStringList urls,remaining;
                const auto available=accepted_.value(id);
                const auto queue=result.value("queue").toStringList();
                for(auto it=available.cbegin();it!=available.cend();++it){
                    const auto url=it.value().toMap().value(display).toString();
                    if(!url.isEmpty()&&!urls.contains(url))urls.append(url);
                    if(queue.contains(it.key())&&!remaining.contains(url))remaining.append(url);
                }
                result.insert("urls",urls);result.insert("remaining",remaining);
            }
        }
        return result;
    }
    void refresh(){
        if(!catalogue_.reload()){emit changed();return;}
        const auto rows=records(),sets=catalogue_.data().value("sets").toMap(),collections=catalogue_.data().value("collections").toMap();
        bool structural=false;
        for(auto it=engines_.begin();it!=engines_.end();){
            if(!rows.value(it.key()).toMap().value("enabled").toBool()){
                delete it.value();accepted_.remove(it.key());it=engines_.erase(it);structural=true;
            }else ++it;
        }
        for(auto it=rows.cbegin();it!=rows.cend();++it){
            const auto record=it.value().toMap();
            if(!record.value("enabled").toBool())continue;
            auto *engine=engines_.value(it.key(),nullptr);
            if(!engine){
                engine=new SetRotation(this);engines_.insert(it.key(),engine);
                connect(engine,&SetRotation::changed,this,&RotationRuntime::changed);structural=true;
            }
            auto next=eligible(record,sets,collections);accepted_.insert(it.key(),next);
            engine->configure(record.value("members").toStringList(),next,durationSeconds(record)*1000);
        }
        const auto snapshot=QVariantList{rows,sets,collections,registered()};
        if(structural||snapshot!=snapshot_){snapshot_=snapshot;emit changed();}
    }
    QString setEnabled(const QString &id,const QVariantMap &expected,bool enabled){
        refresh();
        if(!error().isEmpty())return error();
        if(enabled&&eligible(expected,catalogue_.data().value("sets").toMap(),catalogue_.data().value("collections").toMap()).isEmpty())
            return tr("The selected playback source needs at least one complete readable set matching this group.");
        if(!catalogue_.setRotationGroupEnabled(id,expected,enabled))return catalogue_.error();
        refresh();return {};
    }
    QString command(const QString &id,const QString &action,const QString &argument={}){
        refresh();
        if(!error().isEmpty())return error();
        auto *engine=engines_.value(id,nullptr);
        if(!engine)return tr("Rotation group is not enabled.");
        if(action=="next")engine->next();
        else if(action=="previous")engine->previous();
        else if(action=="pause")engine->setPaused(!engine->state().value("paused").toBool());
        else if(action=="reshuffle")engine->reshuffle();
        else if(action=="select"){if(!engine->select(argument))return tr("Set is not eligible for this group.");}
        else return tr("Unknown group playback command.");
        return {};
    }
signals:
    void changed();
private:
    WallpaperCatalogue catalogue_;
    QTimer poll_;
    QHash<QString,SetRotation*> engines_;
    QHash<QString,QVariantMap> accepted_;
    QVariantList snapshot_;
    void start(){poll_.setInterval(2000);connect(&poll_,&QTimer::timeout,this,&RotationRuntime::refresh);refresh();poll_.start();}
};
