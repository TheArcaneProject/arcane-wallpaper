#pragma once
#include <QObject>
#include <QList>
#include <QPointer>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>

// The desktop entry's launch action routes back to exactly one live wallpaper.
// It does not start a second rendering engine or change plasmashell's identity.
class WorkspaceLauncher : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool setupSupported MEMBER setupSupported_ NOTIFY setupSupportedChanged)
    Q_CLASSINFO("D-Bus Interface","org.arcane.wallpaper")
    bool setupSupported_=false;
    inline static QList<WorkspaceLauncher*> instances_;
    inline static QPointer<WorkspaceLauncher> preferred_;
    inline static WorkspaceLauncher *owner_=nullptr;
    static constexpr const char *service_="org.arcane.wallpaper";
    static constexpr const char *path_="/org/arcane/wallpaper";
public:
    explicit WorkspaceLauncher(QObject *parent=nullptr):QObject(parent){
        instances_.append(this);
        registerEndpoint();
    }
    ~WorkspaceLauncher() override{
        instances_.removeAll(this);
        if(preferred_==this)preferred_.clear();
        if(owner_==this){
            auto bus=QDBusConnection::sessionBus();
            bus.unregisterObject(QString::fromLatin1(path_));
            bus.unregisterService(QString::fromLatin1(service_));
            owner_=nullptr;
            registerEndpoint();
        }
    }
    Q_INVOKABLE void prefer(){preferred_=this;}
public slots:
    Q_SCRIPTABLE void Open(){
        auto *target=preferred_.data();
        if(!target&&!instances_.isEmpty())target=instances_.first();
        if(target)emit target->openRequested();
    }
    Q_SCRIPTABLE bool OpenSetup(){
        auto *target=preferred_.data();
        if(!target||!target->setupSupported_){
            target=nullptr;
            for(auto *instance:instances_){
                if(instance->setupSupported_){target=instance;break;}
            }
        }
        if(!target)return false;
        emit target->setupRequested();
        return true;
    }
signals:
    void openRequested();
    void setupRequested();
    void setupSupportedChanged();
private:
    static void registerEndpoint(){
        if(owner_||instances_.isEmpty())return;
        auto bus=QDBusConnection::sessionBus();
        if(!bus.registerService(QString::fromLatin1(service_)))return;
        auto *candidate=instances_.first();
        if(bus.registerObject(QString::fromLatin1(path_),candidate,QDBusConnection::ExportScriptableSlots))
            owner_=candidate;
        else bus.unregisterService(QString::fromLatin1(service_));
    }
};


// A settings dialog is not a wallpaper endpoint. In particular it must never
// register the service before the user applies Arcane as their wallpaper.
class WorkspaceLaunchClient : public QObject
{
    Q_OBJECT
public:
    explicit WorkspaceLaunchClient(QObject *parent=nullptr):QObject(parent){}
    Q_INVOKABLE void request(bool wizard){
        auto bus=QDBusConnection::sessionBus();
        auto message=QDBusMessage::createMethodCall("org.arcane.wallpaper","/org/arcane/wallpaper",
            "org.arcane.wallpaper",wizard?"OpenSetup":"Open");
        auto *watcher=new QDBusPendingCallWatcher(bus.asyncCall(message,3000),this);
        connect(watcher,&QDBusPendingCallWatcher::finished,this,[this,wizard](QDBusPendingCallWatcher *call){
            bool ok=false;
            if(wizard){
                const QDBusPendingReply<bool> reply=*call;
                ok=!reply.isError()&&reply.value();
            }else{
                const QDBusPendingReply<> reply=*call;
                ok=!reply.isError();
            }
            call->deleteLater();
            emit finished(wizard,ok);
        });
    }
signals:
    void finished(bool wizard,bool success);
};
