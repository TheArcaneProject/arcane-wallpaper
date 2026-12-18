#pragma once
#include "setrotation.h"
#include "wallpapercatalogue.h"
#include "librarysources.h"
#include <QHash>
#include <QPointer>
#include <QDebug>
#include <QElapsedTimer>
#include <QRegularExpression>

// Process-wide runtime, owned by the application rather than any wallpaper.
// A disconnected endpoint cannot destroy or restart a group's timer.
class RotationRuntime : public QObject {
    Q_OBJECT
public:
    explicit RotationRuntime(QObject *parent=nullptr):QObject(parent),catalogue_(this){start();}
    explicit RotationRuntime(const QString &path,QObject *parent=nullptr):QObject(parent),catalogue_(path,this){start();}
    QVariantMap setupSnapshot()const{return catalogue_.data();}
    QVariantMap registered()const{return catalogue_.data().value("displays").toMap();}
    QVariantMap records()const{return catalogue_.data().value("rotationGroups").toMap();}
    QString error()const{return catalogue_.error();}
    bool playbackDiagnostics()const{return playbackDiagnostics_;}
    void setPlaybackDiagnostics(bool enabled){playbackDiagnostics_=enabled;}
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
    // Match the collection editor's natural numeric ordering (including
    // arbitrary-length digit runs, not floating point conversion).
    static int naturalCompare(QString a,QString b){
        const auto originalA=a,originalB=b;
        auto tokens=[](const QString &name){
            QStringList result;
            const auto text=QUrl::fromPercentEncoding(name.section('/',-1).toUtf8()).toLower();
            static const QRegularExpression runs("[0-9]+|[^0-9]+");
            auto it=runs.globalMatch(text);
            while(it.hasNext())result.append(it.next().captured());
            return result;
        };
        const auto x=tokens(a),y=tokens(b);
        for(qsizetype i=0;i<std::min(x.size(),y.size());++i){
            auto m=x.at(i),n=y.at(i);
            const auto digit=[](const QString &v){return !v.isEmpty()&&v.at(0)>='0'&&v.at(0)<='9';};
            if(digit(m)&&digit(n)){
                while(m.size()>1&&m.startsWith('0'))m.remove(0,1);
                while(n.size()>1&&n.startsWith('0'))n.remove(0,1);
                if(m.size()!=n.size())return m.size()<n.size()?-1:1;
            }
            const int c=QString::compare(m,n);if(c)return c;
        }
        if(x.size()!=y.size())return x.size()<y.size()?-1:1;
        return QString::compare(originalA,originalB);
    }
    static QStringList orderedSets(const QVariantMap &collection,const QVariantMap &eligibleSets,const QVariantMap &sets){
        const auto mode=collection.value("orderMode","shuffle").toString();
        if(mode!="custom"&&mode!="filename")return {};
        QStringList result,remaining=eligibleSets.keys();
        if(mode=="custom")for(const auto &id:collection.value("setOrder").toStringList())
            if(remaining.removeAll(id))result.append(id);
        std::sort(remaining.begin(),remaining.end(),[&](const QString &a,const QString &b){
            const int c=naturalCompare(sets.value(a).toMap().value("name").toString(),sets.value(b).toMap().value("name").toString());
            return c?c<0:a<b;
        });
        result.append(remaining);return result;
    }
    int remaining(const QString &id)const{
        auto *engine=engines_.value(id,nullptr);
        return engine?engine->remaining():-1;
    }
    QString seekRemaining(const QString &id,int ms,const QString &expected){
        refresh();
        if(!error().isEmpty())return error();
        auto *engine=engines_.value(id,nullptr);
        if(!engine||engine->state().value("current").toString()!=expected||
            !engine->seekRemaining(ms))return tr("The selected rotation is no longer seekable.");
        return {};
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
    QString switchToIndependent(const QString &display,const QString &previous,const QString &collection,
                                const QString &groupId,const QVariantMap &expected){
        if(groupId.isEmpty())return tr("No synchronised arrangement selected.");
        if(!catalogue_.applyDisplayCollection(display,previous,collection,groupId,expected))return catalogue_.error();
        refresh();
        return {};
    }
    QString switchSynchronised(const QString &id,const QVariantMap &expected,const QString &collectionId,int seconds){
        if(catalogue_.switchSynchronisedCollection(id,expected,collectionId,seconds).isEmpty())return catalogue_.error();
        refresh();return {};
    }
    QVariantMap bindSetupIndependent(const QString &display,const QString &id,const QVariantMap &expected){
        if(!catalogue_.bindSetupIndependentCollection(display,id,expected))
            return {{"ok",false},{"error",catalogue_.error()}};
        const auto committed=catalogue_.data();
        refresh();return {{"ok",true},{"snapshot",committed}};
    }
    QVariantMap startSetupSynchronised(const QStringList &members,int seconds,const QVariantMap &expected,const QString &collectionId={}){
        const auto id=catalogue_.startSetupSynchronisedPlayback(members,seconds,expected,collectionId);
        if(id.isEmpty())return {{"ok",false},{"error",catalogue_.error()}};
        const auto committed=catalogue_.data();
        refresh();
        return {{"ok",true},{"groupId",id},{"snapshot",committed}};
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
        const auto collection=catalogue_.data().value("collections").toMap().value(collectionId).toMap();
        result.insert("collectionName",collection.value("name"));
        result.insert("linkedSource",!collection.value("monitorFolder").toMap().value("path").toString().isEmpty());
        // An empty configured set is different from a non-empty set whose
        // compatible scenes are all temporarily unreadable.
        bool suspended=false;
        if(engine&&result.value("count").toInt()==0){
            const auto allowed=collection.value("sets").toStringList();
            auto members=record.value("members").toStringList();members.sort();
            const auto sets=catalogue_.data().value("sets").toMap();
            for(auto it=sets.cbegin();it!=sets.cend();++it){
                if(!collectionId.isEmpty()&&!allowed.contains(it.key()))continue;
                if(it.value().toMap().value("members").toMap().keys()==members){suspended=true;break;}
            }
        }
        result.insert("suspended",suspended);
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
        QVariantMap sources;
        for(const auto &value:collections){const auto rule=value.toMap().value("monitorFolder").toMap();
            const auto path=rule.value("path").toString();if(!path.isEmpty())sources.insert(path,QVariantMap{{"enabled",true},{"recursive",true}});}
        monitorScanner_.setFolders(sources);
        bool structural=false,removedSession=false;
        for(auto it=engines_.begin();it!=engines_.end();){
            if(!rows.value(it.key()).toMap().value("enabled").toBool()){
                if(sessions_.contains(it.key())){sessions_.remove(it.key());removedSession=true;}
                delete it.value();accepted_.remove(it.key());it=engines_.erase(it);structural=true;
            }else ++it;
        }
        for(auto it=rows.cbegin();it!=rows.cend();++it){
            const auto record=it.value().toMap();
            if(!record.value("enabled").toBool())continue;
            auto *engine=engines_.value(it.key(),nullptr);
            const bool fresh=!engine;
            if(fresh){
                engine=new SetRotation(this);engines_.insert(it.key(),engine);structural=true;
            }
            auto next=eligible(record,sets,collections);accepted_.insert(it.key(),next);
            const auto collection=collections.value(record.value("collectionId").toString()).toMap();
            engine->configure(record.value("members").toStringList(),next,durationSeconds(record)*1000,
                collection.value("orderMode","shuffle").toString(),orderedSets(collection,next,sets));
            if(fresh){
                if(restoring_)restore(it.key(),record,engine);
                const auto id=it.key();
                connect(engine,&SetRotation::changed,this,[this,id]{saveSession(id);emit changed();});
            }
            saveSession(it.key());
        }
        // Do not resurrect a deliberately stopped or removed arrangement.
        for(const auto &id:sessions_.keys()){
            if(!rows.value(id).toMap().value("enabled").toBool()){sessions_.remove(id);removedSession=true;}
        }
        if(removedSession)writeSessions();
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
    QString editQueue(const QString &id,const QString &action,const QString &item,const QString &relative,
                      const QStringList &expected,const QString &current){
        refresh();
        if(!error().isEmpty())return error();
        auto *engine=engines_.value(id,nullptr);
        if(!engine)return tr("Rotation group is not enabled.");
        return engine->editQueue(action,item,relative,expected,current);
    }
    QString command(const QString &id,const QString &action,const QString &argument={}){
        QElapsedTimer trace;
        if(playbackDiagnostics_)trace.start();
        refresh();
        if(trace.isValid())qInfo()<<"ARCANE_TRANSITION native group catalogue-refresh ms"<<trace.elapsed();
        if(!error().isEmpty())return error();
        auto *engine=engines_.value(id,nullptr);
        if(!engine)return tr("Rotation group is not enabled.");
        if(trace.isValid())trace.restart();
        if(action=="next")engine->next();
        else if(action=="previous")engine->previous();
        else if(action=="pause")engine->setPaused(!engine->state().value("paused").toBool());
        else if(action=="reshuffle"){
            if(engine->state().value("orderMode").toString()!="shuffle")return tr("Reshuffle is unavailable in sequential playback.");
            engine->reshuffle();
        }
        else if(action=="select"){if(!engine->select(argument))return tr("Set is not eligible for this group.");}
        else return tr("Unknown group playback command.");
        if(trace.isValid())qInfo()<<"ARCANE_TRANSITION native group dispatch ms"<<trace.elapsed();
        return {};
    }
signals:
    void changed();
private:
    bool playbackDiagnostics_=false;
    WallpaperCatalogue catalogue_;
    QTimer poll_;
    LibrarySourceScanner monitorScanner_;
    void importMonitorFolders(){
        if(monitorScanner_.scanning()||!catalogue_.reload())return;
        const auto collections=catalogue_.data().value("collections").toMap();
        bool updated=false;
        for(auto it=collections.cbegin();it!=collections.cend();++it){
            const auto rule=it.value().toMap().value("monitorFolder").toMap();
            const auto path=rule.value("path").toString();
            if(path.isEmpty()||monitorScanner_.status().value(path).toString()!="ready")continue;
            const auto files=monitorScanner_.details().value(path).toMap().value("files").toStringList();
            if(catalogue_.importMonitorFolderRows(it.key(),rule,files))updated=true;
        }
        if(updated)refresh();
    }
    QHash<QString,SetRotation*> engines_;
    QHash<QString,QVariantMap> accepted_;
    QVariantList snapshot_;
    QJsonObject sessions_;
    bool sessionWritable_=true;
    bool restoring_=true;
    QString sessionPath()const{return catalogue_.filePath()+".playback.json";}
    void loadSessions(){
        QFile f(sessionPath());
        if(!f.exists())return;
        if(!f.open(QIODevice::ReadOnly)){sessionWritable_=false;qWarning()<<"Arcane: cannot read playback sessions";return;}
        QJsonParseError error;
        const auto doc=QJsonDocument::fromJson(f.readAll(),&error);
        if(error.error!=QJsonParseError::NoError||!doc.isObject()||doc.object().value("schemaVersion")!=QJsonValue(1)||!doc.object().value("groups").isObject()){
            sessionWritable_=false;qWarning()<<"Arcane: invalid playback session file; preserving original"<<sessionPath();return;
        }
        sessions_=doc.object().value("groups").toObject();
    }
    void writeSessions(){
        if(!sessionWritable_||restoring_)return;
        QElapsedTimer trace;
        if(playbackDiagnostics_)trace.start();
        if(!QDir().mkpath(QFileInfo(sessionPath()).absolutePath())){qWarning()<<"Arcane: cannot create playback session directory";return;}
        QSaveFile f(sessionPath());
        const auto bytes=QJsonDocument(QJsonObject{{"schemaVersion",1},{"groups",sessions_}}).toJson(QJsonDocument::Compact);
        if(!f.open(QIODevice::WriteOnly)||f.write(bytes)!=bytes.size()||!f.commit())qWarning()<<"Arcane: cannot save playback sessions"<<sessionPath();
        if(trace.isValid())qInfo()<<"ARCANE_TRANSITION native session-persist ms"<<trace.elapsed();
    }
    QJsonObject sessionRecord(const QVariantMap &record,SetRotation *engine)const{
        auto members=record.value("members").toStringList();members.sort();
        return {{"members",QJsonArray::fromStringList(members)},{"collectionId",record.value("collectionId").toString()},
            {"state",QJsonObject::fromVariantMap(engine->session())}};
    }
    void saveSession(const QString &id){
        auto *engine=engines_.value(id,nullptr);
        const auto record=records().value(id).toMap();
        if(!engine||!record.value("enabled").toBool())return;
        const auto next=sessionRecord(record,engine);
        if(sessions_.value(id)==next)return;
        sessions_.insert(id,next);writeSessions();
    }
    void restore(const QString &id,const QVariantMap &record,SetRotation *engine){
        const auto saved=sessions_.value(id).toObject();
        auto members=record.value("members").toStringList();members.sort();
        if(saved.value("members")!=QJsonArray::fromStringList(members)||saved.value("collectionId").toString()!=record.value("collectionId").toString())return;
        const auto state=saved.value("state").toObject();
        if(!state.value("current").isString()||!state.value("paused").isBool())return;
        for(const auto &key:{"queue","seen","back","forward"}){
            if(!state.value(key).isArray())return;
            for(const auto &entry:state.value(key).toArray())if(!entry.isString())return;
        }
        engine->restoreSession(state.toVariantMap());
    }
    void start(){
        loadSessions();
        connect(&monitorScanner_,&LibrarySourceScanner::changed,this,&RotationRuntime::importMonitorFolders,Qt::QueuedConnection);
        poll_.setInterval(2000);connect(&poll_,&QTimer::timeout,this,&RotationRuntime::refresh);
        refresh();restoring_=false;
        if(error().isEmpty())writeSessions();
        poll_.start();
    }
};
