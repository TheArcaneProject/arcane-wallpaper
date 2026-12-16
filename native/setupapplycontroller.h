#pragma once
#include "wallpapercatalogue.h"
#include "librarysources.h"
#include <QGuiApplication>
#include <QScreen>
#include <QFutureWatcher>
#include <QtConcurrent/QtConcurrentRun>

// Native Apply bridge. The wizard has no Apply action until its final live
// guards and playback handoff are integrated. No playback/completion mutation.
class SetupApplyController : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
public:
    struct Request {
        QVariantMap expected, names, folders;
        bool changeFolders=false,guardPlayback=false;
        QVariantList registrations, companions, collections;
        QStringList reviewedFiles;
    };
    using ScreenProvider=std::function<QVariantList()>;
    explicit SetupApplyController(QObject *parent=nullptr)
        : QObject(parent), screenProvider_(freshScreens) { connectWatcher(); }
    // Explicit test path and injectable physical inventory; never exposed to QML.
    SetupApplyController(const QString &path,ScreenProvider provider,QObject *parent=nullptr)
        : QObject(parent),catalogue_(path),screenProvider_(std::move(provider)) { connectWatcher(); }
    bool busy() const {return busy_;}
    bool start(const Request &request) {return begin(request,false);}
    // The UI supplies the detached review plan. Source scanning must finish
    // before the UI repeats its live guards; consent is accepted only during
    // the prepared signal, not after a delayed or queued response.
    Q_INVOKABLE bool prepareReview(const QVariantMap &plan) {
        Request request;
        request.expected=plan.value("expected").toMap();
        request.names=plan.value("names").toMap();
        request.folders=plan.value("folders").toMap();
        request.changeFolders=plan.value("changeFolders").toBool();
        request.registrations=plan.value("registrations").toList();
        request.companions=plan.value("companions").toList();
        request.collections=plan.value("collections").toList();
        request.reviewedFiles=plan.value("reviewedFiles").toStringList();
        const auto mode=plan.value("playback").toMap().value("mode").toString();
        request.guardPlayback=mode=="independent"||mode=="sync"||mode=="mixed";
        return begin(request,true);
    }
    Q_INVOKABLE bool approvePrepared() {
        if(!busy_||!inPrepared_||cancelled_)return false;
        approved_=true;
        return true;
    }
    // A pending scan cannot commit after cancellation. The worker is allowed
    // to finish without blocking the GUI; a second request must wait.
    Q_INVOKABLE void cancel(){if(busy_)cancelled_=true;}
signals:
    void busyChanged();
    void prepared();
    void finished(const QVariantMap &result);
private:
    WallpaperCatalogue catalogue_;
    ScreenProvider screenProvider_;
    QFutureWatcher<QVariantMap> watcher_;
    Request request_;
    bool busy_=false,cancelled_=false,requireApproval_=false,inPrepared_=false,approved_=false;
    bool begin(const Request &request,bool requireApproval){
        if(busy_)return false;
        request_=request;
        cancelled_=false;approved_=false;requireApproval_=requireApproval;
        busy_=true;
        const auto folders=request_.folders;
        watcher_.setFuture(QtConcurrent::run([folders]{return LibrarySources::scan(folders);}));
        emit busyChanged();
        return true;
    }
    static QVariantList freshScreens(){
        QVariantList rows;
        if(!qobject_cast<QGuiApplication *>(QCoreApplication::instance()))return rows;
        for(auto *s:QGuiApplication::screens()){
            rows.append(QVariantMap{{"connector",s->name()},{"manufacturer",s->manufacturer()},
                {"model",s->model()},{"hardwareKey",DisplayIdentity::hardwareKey(s->manufacturer(),s->model(),s->serialNumber())}});
        }
        return rows;
    }
    static QVariantMap failure(const QString &message){
        return {{"ok",false},{"error",message}};
    }
    QSet<QString> canonicalFiles(const QStringList &files) const {
        QSet<QString> keys;
        for(const auto &url:files){
            const auto key=catalogue_.canonicalImage(QUrl(url));
            if(!key.isEmpty())keys.insert(key);
        }
        return keys;
    }
    QString validateSources(const Request &request,const QVariantMap &scan) const {
        const auto status=scan.value("status").toMap();
        for(auto it=request.folders.cbegin();it!=request.folders.cend();++it){
            if(it.value().toMap().value("enabled").toBool()&&status.value(it.key()).toString()!="ready")
                return tr("A wallpaper source is unavailable. Review setup again.");
        }
        const auto files=canonicalFiles(scan.value("files").toStringList());
        if(files!=canonicalFiles(request.reviewedFiles))
            return tr("Wallpaper sources changed since review. Review setup again.");
        for(const auto &value:request.companions){
            const auto members=value.toMap().value("members").toMap();
            for(const auto &member:members){
                const auto key=catalogue_.canonicalImage(member.toUrl());
                if(key.isEmpty()||!files.contains(key))
                    return tr("An approved companion image is outside the reviewed sources.");
            }
        }
        for(const auto &value:request.collections){
            const auto draft=value.toMap();
            for(const auto &image:draft.value("images").toList()){
                const auto key=catalogue_.canonicalImage(image.toUrl());
                if(key.isEmpty()||!files.contains(key))return tr("A selected set wallpaper is outside the reviewed sources.");
            }
            const auto singleFolders=draft.value("folders").toMap();
            for(auto it=singleFolders.cbegin();it!=singleFolders.cend();++it){
                if(it.value()!=request.folders.value(it.key())||!it.value().toMap().value("enabled").toBool()||
                   status.value(it.key()).toString()!="ready")
                    return tr("A linked wallpaper folder is not a ready reviewed source.");
            }
            const auto folder=draft.value("folder").toString();
            if(!folder.isEmpty()){
                const auto source=request.folders.value(folder).toMap();
                if(!source.value("enabled").toBool()||!source.value("recursive").toBool()||status.value(folder).toString()!="ready")
                    return tr("A linked folder is not a ready recursive source.");
                const auto folderFiles=canonicalFiles(scan.value("details").toMap().value(folder).toMap().value("files").toStringList());
                QStringList seen;
                for(const auto &entry:draft.value("seen").toList())seen.append(entry.toUrl().toString());
                if(canonicalFiles(seen)!=folderFiles)return tr("Linked folder contents changed. Review setup again.");
            }
        }
        return {};
    }
    QVariantMap validateAndSave(const Request &request){
        // Read the actual screens immediately before the synchronous locked
        // commit, never use the UI's previous discovery snapshot.
        const auto live=screenProvider_();
        const auto resolved=DisplayIdentity::match(live,request.expected.value("displays").toMap()).value("screens").toList();
        QHash<QString,int> matches;
        for(const auto &value:resolved){
            const auto row=value.toMap();
            if(row.value("status").toString()=="matched"&&row.value("uniqueConnector").toBool())
                ++matches[row.value("displayId").toString()];
        }
        for(auto it=request.names.cbegin();it!=request.names.cend();++it){
            if(matches.value(it.key())!=1)
                return failure(tr("A renamed display is no longer uniquely connected. Review setup again."));
        }
        // Playback-only and unchanged drafts still undergo the source scan
        // and synchronous final review guard, but never rewrite the catalogue.
        if(requireApproval_&&request.names.isEmpty()&&!request.changeFolders&&
            request.registrations.isEmpty()&&request.companions.isEmpty()&&request.collections.isEmpty()){
            if(!catalogue_.reload())return failure(catalogue_.error());
            const auto latest=catalogue_.data();
            if(!WallpaperCatalogue::setupPlaybackSnapshotMatches(request.expected,latest))
                return failure(tr("Catalogue changed elsewhere. Review setup again."));
            return {{"ok",true},{"catalogueSaved",false},{"displayIds",QVariantMap{}},
                {"setIds",QStringList{}},{"snapshot",latest}};
        }
        return catalogue_.saveSetupTransaction(request.expected,request.names,request.changeFolders,
            request.folders,request.registrations,live,request.companions,request.guardPlayback,request.collections);
    }
    void connectWatcher(){
        connect(&watcher_,&QFutureWatcher<QVariantMap>::finished,this,[this]{
            QVariantMap result;
            if(cancelled_)result=failure(tr("Setup apply cancelled."));
            else {
                const auto error=validateSources(request_,watcher_.result());
                if(!error.isEmpty())result=failure(error);
                else {
                    if(requireApproval_){
                        inPrepared_=true;
                        emit prepared();
                        inPrepared_=false;
                    }
                    if(cancelled_|| (requireApproval_&&!approved_))
                        result=failure(tr("Setup review was not confirmed. No changes saved."));
                    else result=validateAndSave(request_);
                }
            }
            request_=Request{};
            busy_=false;approved_=false;
            emit busyChanged();
            emit finished(result);
        });
    }
};
