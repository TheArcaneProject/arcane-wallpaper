#pragma once
#include "displaysettings.h"
#include "displayidentity.h"
#include "librarysources.h"
#include "rotationruntime.h"
#include "playbacktimer.h"
#include <QObject>
#include <QQuickItem>
#include <QQuickWindow>
#include <QScreen>
#include <QPointer>
#include <QSet>
#include <QGuiApplication>
#include <QTimer>

class DisplayControl : public QObject {
    Q_OBJECT
    Q_PROPERTY(QQuickItem* target READ target WRITE setTarget NOTIFY targetChanged)
    Q_PROPERTY(QVariantMap settings READ settings WRITE setSettings NOTIFY settingsChanged)
    Q_PROPERTY(QVariantMap endpoints READ endpoints NOTIFY registryChanged)
    Q_PROPERTY(QVariantMap libraryState READ libraryState WRITE setLibraryState NOTIFY libraryStateChanged)
    Q_PROPERTY(bool independentRunning READ independentRunning WRITE setIndependentRunning NOTIFY independentRunningChanged)
    Q_PROPERTY(int independentInterval READ independentInterval WRITE setIndependentInterval NOTIFY independentIntervalChanged)
public:
    explicit DisplayControl(QObject *parent=nullptr):QObject(parent) {
        clients().insert(this);runtime();
        connect(&independentTimer_,&PlaybackTimer::runningChanged,this,&DisplayControl::independentRunningChanged);
        connect(&independentTimer_,&PlaybackTimer::intervalChanged,this,&DisplayControl::independentIntervalChanged);
        connect(&independentTimer_,&PlaybackTimer::timeout,this,&DisplayControl::independentTimeout);
    }
    bool independentRunning()const{return independentTimer_.running();}
    int independentInterval()const{return independentTimer_.interval();}
    void setIndependentRunning(bool running){independentTimer_.setRunning(running);}
    void setIndependentInterval(int ms){independentTimer_.setInterval(ms);}
    Q_INVOKABLE void restartIndependentTimer(){independentTimer_.restart();}
    ~DisplayControl() override {
        clients().remove(this);
        notifyRegistry();
    }
    QQuickItem *target() const {return target_.data();}
    QVariantMap settings() const {return settings_;}
    void setTarget(QQuickItem *target) {
        if (target_==target) return;
        if (target_) disconnect(target_,nullptr,this,nullptr);
        target_=target;
        if (target_) {
            connect(target_,&QQuickItem::windowChanged,this,[this](QQuickWindow *w){watchWindow(w);});
            connect(target_,&QObject::destroyed,this,[this]{target_.clear();watchWindow(nullptr);emit targetChanged();});
        }
        watchWindow(target_?target_->window():nullptr);
        emit targetChanged();
    }
    void setSettings(const QVariantMap &settings) {
        if (settings_==settings) return;
        settings_=settings;emit settingsChanged();notifyRegistry();
    }
    QVariantMap libraryState() const {return libraryState_;}
    void setLibraryState(const QVariantMap &state) {
        if (libraryState_==state) return;
        if(libraryState_.value("current")!=state.value("current"))independentTimer_.clearPausedSeek();
        libraryState_=state;
        if(!runtime()->activeSuperSet().isEmpty())updateSuperInputs(runtime()->superMembers());
        emit libraryStateChanged();notifyRegistry();
    }
    Q_INVOKABLE bool uniqueRegisteredEndpoint(const QString &id,const QVariantMap &registered) const {
        return !id.isEmpty()&&libraryClient(id,registered)==this;
    }
    Q_INVOKABLE QVariantMap rotationState() const {
        const auto registered=runtime()->registered();
        const auto id=registeredDisplayId(registered);
        if(id.isEmpty()||libraryClient(id,registered)!=this||!groupCompatible(this))return {};
        const auto group=runtime()->groupFor(id);
        return group.isEmpty()?QVariantMap{}:runtime()->state(group,id);
    }
    Q_INVOKABLE QVariantMap rotationGroupState(const QString &id) const {
        auto state=runtime()->state(id);
        if(state.isEmpty())return state;
        QStringList online,offline,blocked;
        const auto registered=runtime()->registered();
        for(const auto &member:state.value("members").toStringList()){
            auto *client=libraryClient(member,registered);
            if(!client)offline.append(member);
            else if(!groupCompatible(client))blocked.append(member);
            else online.append(member);
        }
        state.insert("online",online);state.insert("offline",offline);state.insert("blocked",blocked);
        return state;
    }
    Q_INVOKABLE QString startSuperSetPlayback(const QString &id,const QVariantMap &expected,int seconds){
        runtime()->refresh();
        if(!runtime()->error().isEmpty())return runtime()->error();
        const auto registered=runtime()->registered();
        const auto members=expected.value("members").toStringList();
        for(const auto &member:members){
            auto *client=libraryClient(member,registered);
            if(client&&!groupCompatible(client))return tr("Switch the selected displays to local playback first.");
        }
        updateSuperInputs(members);
        return runtime()->startSuperSet(id,expected,seconds);
    }
    Q_INVOKABLE QString startReviewedCataloguePlayback(const QString &id,const QVariantMap &expected,int seconds,const QVariantMap &reviewed){
        runtime()->refresh();
        if(!runtime()->error().isEmpty())return runtime()->error();
        const auto registered=runtime()->registered();
        const auto members=expected.value("members").toStringList();
        for(const auto &member:members){
            auto *client=libraryClient(member,registered);
            if(client&&!groupCompatible(client))return tr("Switch the selected displays to local playback first.");
        }
        updateSuperInputs(members);
        return runtime()->startSuperSet(id,expected,seconds,&reviewed);
    }
    Q_INVOKABLE QString stopSuperSetPlayback(const QString &id){return runtime()->stopSuperSet(id);}
    Q_INVOKABLE QString enableRotationGroup(const QString &id,const QVariantMap &expected,bool enabled) {
        runtime()->refresh();
        if(enabled){
            const auto registered=runtime()->registered();
            for(const auto &member:expected.value("members").toStringList()){
                auto *client=libraryClient(member,registered);
                if(client&&!groupCompatible(client))
                    return tr("Switch group members to local independent playback before enabling the group.");
            }
        }
        return runtime()->setEnabled(id,expected,enabled);
    }
    Q_INVOKABLE QString rotationCommand(const QString &id,const QString &action,const QString &argument) {
        return runtime()->command(id,action,argument);
    }
    Q_INVOKABLE QString activateNamedSet(const QString &id,const QVariantMap &members,const QVariantMap &registered) {
        runtime()->refresh();
        if(!runtime()->error().isEmpty())return runtime()->error();
        QString group;
        for(const auto &member:members.keys()){
            const auto owner=runtime()->groupFor(member);
            if(owner.isEmpty())continue;
            if(!group.isEmpty()&&owner!=group)return tr("This set crosses enabled rotation groups.");
            group=owner;
        }
        if(!group.isEmpty())return runtime()->command(group,"select",id);
        return activateSet(members,registered);
    }
    Q_INVOKABLE QVariantMap legacyFolders() const {
        QVariantMap result;
        for(auto *client:clients()) {
            if(client->connector().isEmpty() || client->settings_.isEmpty() ||
                client->settings_.value("sourceMode").toInt()!=0)continue;
            const auto path=LibrarySources::path(client->settings_.value("folder").toString());
            if(path.isEmpty())continue;
            const bool recursive=client->settings_.value("recursive").toBool() ||
                result.value(path).toMap().value("recursive").toBool();
            result.insert(path,QVariantMap{{"enabled",true},{"recursive",recursive}});
        }
        return result;
    }
    Q_INVOKABLE QStringList libraryFiles() const {
        if(libraryState_.value("managed").toBool())return libraryState_.value("managedFiles").toStringList();
        QSet<QString> files;
        for (auto *client:clients()) {
            if (client->connector().isEmpty() || client->settings_.isEmpty() ||
                client->settings_.value("sourceMode").toInt()!=0) continue;
            for (const auto &url:client->libraryState_.value("files").toStringList()) files.insert(url);
        }
        auto result=files.values();result.sort(Qt::CaseInsensitive);return result;
    }
    Q_INVOKABLE QVariantMap libraryUsage() const {
        QVariantMap result;
        QHash<QString,int> counts;
        for (auto *client:clients())
            if (!client->connector().isEmpty() && !client->settings_.isEmpty()) ++counts[client->connector()];
        for (auto *client:clients()) {
            if (counts.value(client->connector())!=1 || client->settings_.value("sourceMode").toInt()!=0 ||
                client->settings_.isEmpty()) continue;
            const auto usage=client->libraryState_.value("usage").toMap();
            for (auto it=usage.cbegin();it!=usage.cend();++it) {
                auto row=result.value(it.key()).toMap();
                const auto value=it.value().toMap();
                row.insert("views",row.value("views").toDouble()+value.value("views").toDouble());
                row.insert("seconds",row.value("seconds").toDouble()+value.value("seconds").toDouble());
                row.insert("favourite",row.value("favourite").toBool()||value.value("favourite").toBool());
                result.insert(it.key(),row);
            }
        }
        return result;
    }
    Q_INVOKABLE bool playbackDiagnostics() const {return runtime()->playbackDiagnostics();}
    Q_INVOKABLE void setPlaybackDiagnostics(bool enabled){runtime()->setPlaybackDiagnostics(enabled);}
    Q_INVOKABLE QVariantList playbackTargets(const QVariantMap &registered) const {
        QVariantList result;
        const auto profile=runtime()->activeSuperSet();
        if(!profile.isEmpty()){
            auto row=runtime()->playbackOverview(profile);
            if(!row.isEmpty()){
                row.insert("kind","group");row.insert("label",row.value("name"));row.insert("available",true);
                result.append(row);
            }
        }
        const auto groups=runtime()->records();
        for(auto it=groups.cbegin();it!=groups.cend();++it){
            if(!it.value().toMap().value("enabled").toBool())continue;
            auto row=runtime()->playbackOverview(it.key());
            row.insert("kind","group");row.insert("label",row.value("name"));row.insert("available",true);
            result.append(row);
        }
        for(auto it=registered.cbegin();it!=registered.cend();++it){
            auto *client=libraryClient(it.key(),registered);
            if(!runtime()->groupFor(it.key()).isEmpty()&&(!client||groupCompatible(client)))continue;
            auto row=client?client->libraryState_.value("playback").toMap():QVariantMap{};
            row.insert("id",it.key());row.insert("kind","display");
            row.insert("label",it.value().toMap().value("label"));row.insert("available",client!=nullptr);
            result.append(row);
        }
        return result;
    }
    // Poll only the selected timer, not every display's queue or registry.
    Q_INVOKABLE int playbackRemaining(const QString &kind,const QString &id,const QVariantMap &registered)const{
        if(kind=="group")return runtime()->remaining(id);
        if(kind!="display")return -1;
        auto *client=libraryClient(id,registered);
        if(!client||!groupCompatible(client)||!runtime()->groupFor(id).isEmpty())return -1;
        return client->independentTimer_.remaining();
    }
    Q_INVOKABLE QString seekPlaybackRemaining(const QString &kind,const QString &id,const QVariantMap &registered,int ms,const QString &expected){
        if(kind=="group")return runtime()->seekRemaining(id,ms,expected);
        runtime()->refresh();
        if(!runtime()->error().isEmpty())return runtime()->error();
        auto *client=libraryClient(id,registered);
        if(kind!="display"||!client||!groupCompatible(client)||!runtime()->groupFor(id).isEmpty())
            return tr("Independent local display is unavailable.");
        const auto row=client->libraryState_.value("playback").toMap();
        if(row.value("current").toString()!=expected||expected.isEmpty()||
            !row.value("canNext").toBool()||row.value("waiting").toBool()||
            !client->independentTimer_.seekRemaining(ms,row.value("paused").toBool()))
            return tr("The selected rotation is no longer seekable.");
        return {};
    }
    // Dedicated setup adapter. Do not route the wizard through the normal
    // start/reuse group action or a fire-and-forget interval signal.
    Q_INVOKABLE QVariantMap setupPlaybackContext(){
        runtime()->refresh();
        const auto snapshot=runtime()->setupSnapshot();
        return {{"error",runtime()->error()},{"snapshot",snapshot},
            {"endpoints",libraryDisplays(runtime()->registered())},
            {"groups",snapshot.value("rotationGroups").toMap()},{"sets",snapshot.value("sets").toMap()}};
    }
    Q_INVOKABLE QVariantMap applySetupPlayback(const QVariantMap &operation,const QVariantMap &expected){
        auto failure=[](const QString &message){return QVariantMap{{"ok",false},{"error",message}};};
        const auto kind=operation.value("kind").toString();
        auto ids=operation.value("ids").toStringList();
        const auto seconds=operation.value("seconds").toInt();
        const auto baseline=operation.value("baseline").toMap();
        const auto collection=operation.value("collectionId").toString();
        // Synchronised playback validates a complete readable scene under the
        // catalogue lock, so it can bootstrap a new local endpoint too.
        const bool suppliesSource=kind=="sync"||(kind=="independent"&&!collection.isEmpty());
        if(seconds<5||seconds>86400||
            (kind!="independent"&&kind!="sync")||(kind=="independent"&&ids.size()!=1)||
            (kind=="sync"&&ids.size()<2))return failure(tr("Invalid reviewed playback operation."));
        const auto count=ids.size();ids.removeDuplicates();
        if(ids.size()!=count)return failure(tr("Duplicate playback display."));
        const auto context=setupPlaybackContext();
        if(!context.value("error").toString().isEmpty())return failure(context.value("error").toString());
        if(!WallpaperCatalogue::setupPlaybackSnapshotMatches(expected,context.value("snapshot").toMap()))
            return failure(tr("Playback configuration changed since setup review."));
        const auto registered=runtime()->registered();
        for(const auto &id:ids){
            auto *client=libraryClient(id,registered);
            if(!client||!client->target_||!groupCompatible(client)||!runtime()->groupFor(id).isEmpty()||
                (!suppliesSource&&!client->libraryState_.value("ready").toBool()))
                return failure(tr("A reviewed local playback endpoint is unavailable."));
            const auto playback=client->libraryState_.value("playback").toMap();
            const QVariantMap actual{{"intervalSeconds",playback.value("interval").toInt()/1000},
                {"paused",playback.value("paused").toBool()},{"playbackLabel",playback.value("source").toString()},
                {"monitorTag",client->settings_.value("monitorTag").toString()}};
            if(!baseline.contains(id)||QJsonObject::fromVariantMap(baseline.value(id).toMap())!=QJsonObject::fromVariantMap(actual))
                return failure(tr("A reviewed playback endpoint changed."));
        }
        if(kind=="sync")return runtime()->startSetupSynchronised(ids,seconds,expected,operation.value("collectionId").toString());
        auto *client=libraryClient(ids.first(),registered);
        const auto applyInterval=[&](int value){
            QVariant result;
            return client&&client->target_&&QMetaObject::invokeMethod(client->target_.data(),"applySetupInterval",Qt::DirectConnection,
                Q_RETURN_ARG(QVariant,result),Q_ARG(QVariant,QVariant(value)),Q_ARG(QVariant,QVariant(suppliesSource)))&&result.toBool();
        };
        if(!applyInterval(seconds))return failure(tr("Independent rotation did not accept the reviewed interval."));
        if(collection.isEmpty())return {{"ok",true}};
        const auto bound=runtime()->bindSetupIndependent(ids.first(),collection,expected);
        if(bound.value("ok").toBool())return bound;
        // If the guarded catalogue write fails, undo only our interval edit.
        // Report any failed rollback explicitly rather than treating it as a
        // fully successful operation or retrying without fresh consent.
        const auto previous=baseline.value(ids.first()).toMap().value("intervalSeconds").toInt();
        if(!applyInterval(previous))return failure(bound.value("error").toString()+tr(" The interval changed and could not be restored; review the display before retrying."));
        return bound;
    }
    Q_INVOKABLE QString setPlaybackInterval(const QString &kind,const QString &id,const QVariantMap &registered,int seconds){
        if(seconds<5||seconds>86400)return tr("Interval must be between 5 seconds and 24 hours.");
        if(kind=="group")return runtime()->setInterval(id,seconds);
        runtime()->refresh();
        if(!runtime()->error().isEmpty())return runtime()->error();
        auto *client=libraryClient(id,registered);
        if(kind!="display"||!client||!groupCompatible(client)||!runtime()->groupFor(id).isEmpty())
            return tr("Independent local display is unavailable.");
        emit client->settingsRequested(QVariantMap{{"seconds",seconds}});
        return {};
    }
    Q_INVOKABLE QString editPlaybackQueue(const QString &kind,const QString &id,const QVariantMap &registered,
                                          const QString &action,const QString &item,const QString &relative,
                                          const QStringList &expected,const QString &current){
        if(kind=="group")return runtime()->editQueue(id,action,item,relative,expected,current);
        runtime()->refresh();
        if(!runtime()->error().isEmpty())return runtime()->error();
        auto *client=libraryClient(id,registered);
        if(kind!="display"||!client||!client->target_||!groupCompatible(client)||!runtime()->groupFor(id).isEmpty())
            return tr("Independent local display is unavailable.");
        QVariant result;
        // QML's untyped function parameters and return value are QVariant.
        const bool invoked=QMetaObject::invokeMethod(client->target_.data(),"editIndependentQueue",Qt::DirectConnection,
            Q_RETURN_ARG(QVariant,result),Q_ARG(QVariant,QVariant(action)),Q_ARG(QVariant,QVariant(item)),
            Q_ARG(QVariant,QVariant(relative)),Q_ARG(QVariant,QVariant(expected)),Q_ARG(QVariant,QVariant(current)));
        if(!invoked||!result.isValid())return tr("Independent queue editor unavailable.");
        return result.toString();
    }
    Q_INVOKABLE QString displayPlaybackCommand(const QString &id,const QVariantMap &registered,const QString &action){
        QElapsedTimer trace;
        if(playbackDiagnostics())trace.start();
        runtime()->refresh();
        if(trace.isValid())qInfo()<<"ARCANE_TRANSITION native independent catalogue-refresh ms"<<trace.elapsed();
        if(!runtime()->error().isEmpty())return runtime()->error();
        auto *client=libraryClient(id,registered);
        if(!client||!groupCompatible(client)||!runtime()->groupFor(id).isEmpty())
            return tr("Independent local display is unavailable.");
        if(action!="next"&&action!="previous"&&action!="pause"&&action!="reshuffle")
            return tr("Unknown playback command.");
        if(trace.isValid())trace.restart();
        emit client->playbackRequested(action);
        if(trace.isValid())qInfo()<<"ARCANE_TRANSITION native independent dispatch ms"<<trace.elapsed();
        return {};
    }
    Q_INVOKABLE QVariantList libraryDisplays(const QVariantMap &registered) const {
        QVariantList result;
        for (auto it=registered.cbegin();it!=registered.cend();++it) {
            auto *client=libraryClient(it.key(),registered);
            QVariantMap row{{"id",it.key()},{"label",it.value().toMap().value("label")},{"available",false}};
            row.insert("group",runtime()->groupFor(it.key()));
            if (client) {
                row.insert("available",true);
                row.insert("local",client->settings_.value("sourceMode").toInt()==0);
                row.insert("ready",client->libraryState_.value("ready"));
                row.insert("linked",client->settings_.value("linked"));
                row.insert("eligible",client->libraryState_.value("eligible"));
                row.insert("current",client->libraryState_.value("current"));
                const auto playback=client->libraryState_.value("playback").toMap();
                const auto groupId=row.value("group").toString();
                const bool syncActive=!groupId.isEmpty()&&groupCompatible(client);
                row.insert("syncActive",syncActive);
                if(syncActive){
                    const auto group=runtime()->state(groupId);
                    const auto name=group.value("name").toString(),collection=group.value("collectionName").toString();
                    row.insert("playbackLabel",collection.isEmpty()?name:name+" — "+collection);
                    row.insert("playbackCollectionName",collection);
                    row.insert("playbackSceneName",group.value("setName"));
                    row.insert("intervalSeconds",group.value("interval").toInt()/1000);
                    row.insert("paused",group.value("paused"));row.insert("timerRunning",group.value("timerRunning"));
                }else{
                    row.insert("playbackLabel",playback.value("source"));
                    row.insert("intervalSeconds",playback.value("interval").toInt()/1000);
                    row.insert("paused",playback.value("paused"));row.insert("timerRunning",playback.value("timerRunning"));
                }
                row.insert("monitorTag",client->settings_.value("monitorTag"));
                if(client->window_ && client->window_->screen()) {
                    const auto size=client->window_->screen()->size();
                    row.insert("width",size.width());row.insert("height",size.height());
                }
            }
            result.append(row);
        }
        return result;
    }
    Q_INVOKABLE QString activateSet(const QVariantMap &members,const QVariantMap &registered) {
        if (members.size()<2) return tr("A set needs at least two displays.");
        QList<QPair<QPointer<DisplayControl>,QString>> requests;
        QSet<DisplayControl *> seen;
        // Validate every member before dispatching any request. A saved image
        // may be outside the currently scanned folders, but must still exist.
        for (auto it=members.cbegin();it!=members.cend();++it) {
            auto *client=libraryClient(it.key(),registered);
            const auto label=registered.value(it.key()).toMap().value("label",it.key()).toString();
            if (!client || seen.contains(client)) return label+": "+tr("Display is offline or not uniquely available.");
            const QUrl url(it.value().toString());
            const auto error=DisplaySettings::validateSetMember(client->settings_,
                client->libraryState_.value("ready").toBool(),url);
            if (!error.isEmpty()) return label+": "+error;
            seen.insert(client);
            // Prefer the actual scanned URL spelling to preserve normal queue
            // eligibility when the catalogue key uses fully encoded characters.
            QString target=url.toString();
            for (const auto &candidate:client->libraryState_.value("files").toStringList()) {
                if (QUrl(candidate)==url) {target=candidate;break;}
            }
            requests.append(qMakePair(QPointer<DisplayControl>(client),target));
        }
        for (const auto &request:requests) {
            if (!request.first) return tr("A display disappeared during activation.");
            emit request.first->wallpaperRequested(request.second);
        }
        return {};
    }
    Q_INVOKABLE QString requestWallpaper(const QString &id,const QVariantMap &registered,const QString &url) {
        if(!runtime()->groupFor(id).isEmpty())return tr("Select a complete wallpaper set or disable group playback first.");
        auto *client=libraryClient(id,registered);
        if (!client || client->settings_.value("sourceMode").toInt()!=0 ||
            !client->libraryState_.value("ready").toBool())
            return tr("The selected display is offline, unavailable or not using a ready local source.");
        if (!libraryFiles().contains(url)) return tr("This image is no longer in the scanned library.");
        const QUrl local(url);
        const QFileInfo file(local.toLocalFile());
        if (!local.isLocalFile() || !local.host().isEmpty() || !file.isFile() || !file.isReadable())
            return tr("The local image is no longer readable.");
        if (client->settings_.value("linked").toBool() &&
            !client->libraryState_.value("eligible").toStringList().contains(url))
            return tr("This wallpaper is not part of an eligible duo on the selected display.");
        emit client->wallpaperRequested(url);
        return {};
    }
    QVariantMap endpoints() const {
        QVariantMap result;
        QHash<QString,int> counts;
        for (auto *client:clients()) {
            const auto name=client->connector();
            if (!name.isEmpty() && !client->settings_.isEmpty()) ++counts[name];
        }
        for (auto *client:clients()) {
            const auto name=client->connector();
            if (name.isEmpty() || client->settings_.isEmpty()) continue;
            if (counts.value(name)!=1) result.insert(name,QVariantMap{{"available",false},{"count",counts.value(name)}});
            else {
                auto row=client->settings_; row.insert("available",true);row.insert("count",1);
                result.insert(name,row);
            }
        }
        return result;
    }
    // Resolve the physical output of this wallpaper item, not the manager window.
    Q_INVOKABLE QString registeredDisplayId(const QVariantMap &registered) const {
        return displayIdForConnector(connector(),registered);
    }
    Q_INVOKABLE QString playbackTargetForWindow(QObject *object,const QVariantMap &registered) const {
        const auto *window=qobject_cast<QWindow *>(object);
        if(!window||!window->screen())return {};
        const auto id=displayIdForConnector(window->screen()->name(),registered);
        if(id.isEmpty())return {};
        const auto group=runtime()->groupFor(id);
        auto *client=libraryClient(id,registered);
        if(!group.isEmpty()&&(!client||groupCompatible(client)))return "group:"+group;
        return "display:"+id;
    }
    Q_INVOKABLE QString startSynchronisedPlayback(const QStringList &members,const QString &collectionId,int seconds){
        runtime()->refresh();
        if(!runtime()->error().isEmpty())return runtime()->error();
        const auto registered=runtime()->registered();
        for(const auto &member:members){
            auto *client=libraryClient(member,registered);
            if(client&&!groupCompatible(client))return tr("Switch the selected displays to local independent playback first.");
        }
        return runtime()->startSynchronised(members,collectionId,seconds);
    }
    Q_INVOKABLE QString switchSynchronisedCollection(const QString &id,const QVariantMap &expected,
                                                      const QString &collectionId,int seconds){
        runtime()->refresh();
        if(!runtime()->error().isEmpty())return runtime()->error();
        const auto registered=runtime()->registered();
        for(const auto &member:expected.value("members").toStringList()){
            auto *client=libraryClient(member,registered);
            if(client&&!groupCompatible(client))return tr("A group member is not in compatible local playback mode.");
        }
        return runtime()->switchSynchronised(id,expected,collectionId,seconds);
    }
    Q_INVOKABLE QString switchToIndependent(const QString &display,const QString &previous,const QString &collection,
                                            const QString &groupId,const QVariantMap &expected){
        runtime()->refresh();
        if(!runtime()->error().isEmpty())return runtime()->error();
        auto *client=libraryClient(display,runtime()->registered());
        if(client&&!groupCompatible(client))return tr("Switch this display to local independent playback first.");
        return runtime()->switchToIndependent(display,previous,collection,groupId,expected);
    }
    Q_INVOKABLE QString stopSynchronisedPlayback(const QString &id){
        runtime()->refresh();
        if(!runtime()->error().isEmpty())return runtime()->error();
        if(!id.isEmpty()&&id==runtime()->activeSuperSet())return runtime()->stopSuperSet(id);
        const auto record=runtime()->records().value(id).toMap();
        if(record.isEmpty()||!record.value("enabled").toBool())return tr("Synchronised playback is no longer active.");
        return runtime()->setEnabled(id,record,false);
    }
    static QString displayIdForConnector(const QString &name,const QVariantMap &registered) {
        if (name.isEmpty()) return {};
        QVariantList live;
        int count=0;
        for (auto *screen:QGuiApplication::screens()) {
            if (screen->name()==name) ++count;
            live.append(QVariantMap{{"connector",screen->name()},{"manufacturer",screen->manufacturer()},
                {"model",screen->model()},{"hardwareKey",DisplayIdentity::hardwareKey(
                    screen->manufacturer(),screen->model(),screen->serialNumber())}});
        }
        if (count!=1) return {};
        const auto result=DisplayIdentity::match(live,registered).value("screens").toList();
        for (const auto &v:result) {
            const auto row=v.toMap();
            if (row.value("connector").toString()==name && row.value("status").toString()=="matched")
                return row.value("displayId").toString();
        }
        return {};
    }
    Q_INVOKABLE QString edit(const QVariantMap &display,const QVariantMap &patch) {
        auto *client=find(display);
        if (!client) return tr("Display changed or has no unique active Arcane wallpaper instance.");
        const auto error=DisplaySettings::validateEdit(client->settings_,patch);
        if (!error.isEmpty()) return error;
        emit client->settingsRequested(patch);
        return {};
    }
    Q_INVOKABLE QString setLinked(const QVariantList &displays,bool enabled) {
        if (displays.isEmpty() || (enabled && displays.size()!=2))
            return tr("Select exactly two registered active displays to enable duo playback.");
        QList<QPointer<DisplayControl>> selected;
        QSet<DisplayControl *> seen;
        for (const auto &v:displays) {
            auto *client=find(v.toMap());
            if (!client || seen.contains(client)) return tr("A selected display is no longer uniquely available.");
            seen.insert(client);selected.append(client);
        }
        if (enabled) {
            for(const auto &row:displays)if(!runtime()->groupFor(row.toMap().value("displayId").toString()).isEmpty())return tr("Disable named-set rotation before enabling legacy duo playback.");
            const auto a=selected[0]->settings_, b=selected[1]->settings_;
            const auto error=DisplaySettings::validatePair(a,b);
            if (!error.isEmpty()) return error;
            for (auto *client:clients()) {
                if (seen.contains(client) || client->connector().isEmpty() || !client->settings_.value("linked").toBool()) continue;
                if (DisplaySettings::sameGroup(a,client->settings_))
                    return tr("Another active display is already using these linked tags and folder.");
            }
        }
        for (const auto &client:selected) {
            if (client) emit client->settingsRequested(QVariantMap{{"linked",enabled}});
        }
        return {};
    }
signals:
    void independentRunningChanged();
    void independentIntervalChanged();
    void independentTimeout();
    void targetChanged();
    void settingsChanged();
    void libraryStateChanged();
    void wallpaperRequested(const QString &url);
    void playbackRequested(const QString &action);
    void registryChanged();
    void settingsRequested(const QVariantMap &patch);
private:
    QPointer<QQuickItem> target_;
    QPointer<QQuickWindow> window_;
    QVariantMap settings_,libraryState_;
    PlaybackTimer independentTimer_;
    bool notificationPending_=false;
    static bool groupCompatible(const DisplayControl *client){return !client->settings_.isEmpty()&&client->settings_.value("sourceMode").toInt()==0&&!client->settings_.value("linked").toBool();}
    static RotationRuntime *runtime(){
        static QPointer<RotationRuntime> instance;
        if(!instance){instance=new RotationRuntime(QCoreApplication::instance());QObject::connect(instance.data(),&RotationRuntime::changed,instance.data(),[]{notifyRegistry();});}
        return instance.data();
    }
    static QSet<DisplayControl *> &clients() {static QSet<DisplayControl *> set;return set;}
    static void updateSuperInputs(const QStringList &members){
        QVariantMap inputs;
        const auto registered=runtime()->registered();
        for(const auto &id:members){
            auto *client=libraryClient(id,registered);
            if(!client||!groupCompatible(client))continue;
            inputs.insert(id,QVariantMap{{"excluded",client->libraryState_.value("superExcluded")},
                                        {"compatible",client->libraryState_.value("superCompatible")}});
        }
        runtime()->setSuperInputs(inputs);
    }
    static void notifyRegistry() {
        // Coalesce changes; avoid rebuilding QML delegates during a settings signal.
        for (auto *client:clients()) {
            if (client->notificationPending_) continue;
            client->notificationPending_=true;
            QTimer::singleShot(0,client,[client]{client->notificationPending_=false;emit client->registryChanged();});
        }
    }
    QString connector() const {
        return target_ && window_ && window_->screen()?window_->screen()->name():QString();
    }
    void watchWindow(QQuickWindow *window) {
        if (window_) disconnect(window_,nullptr,this,nullptr);
        window_=window;
        if (window_) {
            connect(window_,&QWindow::screenChanged,this,[](QScreen *){notifyRegistry();});
            connect(window_,&QObject::destroyed,this,[this]{window_.clear();notifyRegistry();});
        }
        notifyRegistry();
    }
    static DisplayControl *libraryClient(const QString &id,const QVariantMap &registered) {
        if (id.isEmpty() || !registered.contains(id)) return nullptr;
        DisplayControl *found=nullptr;
        for (auto *client:clients()) {
            if (client->settings_.isEmpty() || client->registeredDisplayId(registered)!=id) continue;
            if (found) return nullptr;
            found=client;
        }
        return found;
    }
    static DisplayControl *find(const QVariantMap &display) {
        const auto name=display.value("connector").toString();
        const auto hw=display.value("hardwareKey").toString();
        const auto pk=display.value("portKey").toString();
        if (name.isEmpty() || display.value("displayId").toString().isEmpty() ||
            display.value("status").toString()!="matched" || (hw.isEmpty() && pk.isEmpty())) return nullptr;
        QScreen *screen=nullptr;
        for (auto *s:QGuiApplication::screens()) {
            if (s->name()!=name) continue;
            if (screen) return nullptr;
            screen=s;
        }
        if (!screen) return nullptr;
        const auto currentHw=DisplayIdentity::hardwareKey(screen->manufacturer(),screen->model(),screen->serialNumber());
        const auto currentPk=DisplayIdentity::portKey(name,screen->manufacturer(),screen->model());
        if (hw!=currentHw || pk!=currentPk) return nullptr;
        DisplayControl *found=nullptr;
        for (auto *client:clients()) {
            if (client->connector()!=name || client->settings_.isEmpty()) continue;
            if (found) return nullptr;
            found=client;
        }
        return found;
    }
};
