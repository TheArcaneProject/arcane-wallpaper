#pragma once
#include <QObject>
#include <QList>
#include <QPointer>
#include <QDBusConnection>

// The desktop entry's launch action routes back to exactly one live wallpaper.
// It does not start a second rendering engine or change plasmashell's identity.
class WorkspaceLauncher : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface","org.arcane.wallpaper")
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
signals:
    void openRequested();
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
