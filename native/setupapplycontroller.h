#pragma once
#include "wallpapercatalogue.h"
#include "librarysources.h"
#include <QGuiApplication>
#include <QScreen>
#include <QFutureWatcher>
#include <QtConcurrent/QtConcurrentRun>

// Native Apply preparation. Not registered with QML until the full review and
// playback handoff are integrated. No playback or setup-completion mutation.
class SetupApplyController : public QObject {
    Q_OBJECT
public:
    struct Request {
        QVariantMap expected, names, folders;
        bool changeFolders=false;
        QVariantList registrations, companions;
        QStringList reviewedFiles;
    };
    using ScreenProvider=std::function<QVariantList()>;
    explicit SetupApplyController(QObject *parent=nullptr)
        : QObject(parent), screenProvider_(freshScreens) { connectWatcher(); }
    // Explicit test path and injectable physical inventory; never exposed to QML.
    SetupApplyController(const QString &path,ScreenProvider provider,QObject *parent=nullptr)
        : QObject(parent),catalogue_(path),screenProvider_(std::move(provider)) { connectWatcher(); }
    bool busy() const {return busy_;}
    bool start(const Request &request) {
        if(busy_)return false;
        request_=request;
        cancelled_=false;
        busy_=true;
        const auto folders=request_.folders;
        watcher_.setFuture(QtConcurrent::run([folders]{return LibrarySources::scan(folders);}));
        return true;
    }
    // A pending scan cannot commit after cancellation. The worker is allowed
    // to finish without blocking the GUI; a second request must wait.
    void cancel(){if(busy_)cancelled_=true;}
signals:
    void finished(const QVariantMap &result);
private:
    WallpaperCatalogue catalogue_;
    ScreenProvider screenProvider_;
    QFutureWatcher<QVariantMap> watcher_;
    Request request_;
    bool busy_=false,cancelled_=false;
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
    QVariantMap validateAndSave(const Request &request,const QVariantMap &scan){
        const auto status=scan.value("status").toMap();
        for(auto it=request.folders.cbegin();it!=request.folders.cend();++it){
            if(it.value().toMap().value("enabled").toBool()&&status.value(it.key()).toString()!="ready")
                return failure(tr("A wallpaper source is unavailable. Review setup again."));
        }
        const auto files=canonicalFiles(scan.value("files").toStringList());
        if(files!=canonicalFiles(request.reviewedFiles))
            return failure(tr("Wallpaper sources changed since review. Review setup again."));
        for(const auto &value:request.companions){
            const auto members=value.toMap().value("members").toMap();
            for(const auto &member:members){
                const auto key=catalogue_.canonicalImage(member.toUrl());
                if(key.isEmpty()||!files.contains(key))
                    return failure(tr("An approved companion image is outside the reviewed sources."));
            }
        }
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
        return catalogue_.saveSetupTransaction(request.expected,request.names,request.changeFolders,
            request.folders,request.registrations,live,request.companions);
    }
    void connectWatcher(){
        connect(&watcher_,&QFutureWatcher<QVariantMap>::finished,this,[this]{
            const auto result=cancelled_?failure(tr("Setup apply cancelled.")):validateAndSave(request_,watcher_.result());
            request_=Request{};
            busy_=false;
            emit finished(result);
        });
    }
};
