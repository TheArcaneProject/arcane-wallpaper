#include "workspacelauncher.h"
#include <QCoreApplication>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QEventLoop>
#include <QTimer>
#include <memory>

static bool invoke()
{
    auto bus=QDBusConnection::sessionBus();
    auto message=QDBusMessage::createMethodCall("org.arcane.wallpaper","/org/arcane/wallpaper","org.arcane.wallpaper","Open");
    QDBusPendingCallWatcher call(bus.asyncCall(message,2000));
    QEventLoop loop;
    QObject::connect(&call,&QDBusPendingCallWatcher::finished,&loop,&QEventLoop::quit);
    QTimer::singleShot(3000,&loop,&QEventLoop::quit);
    if(!call.isFinished())loop.exec();
    return call.isFinished()&&!call.isError();
}

int main(int argc,char **argv)
{
    QCoreApplication app(argc,argv);
    auto first=std::make_unique<WorkspaceLauncher>();
    auto second=std::make_unique<WorkspaceLauncher>();
    int a=0,b=0;
    QObject::connect(first.get(),&WorkspaceLauncher::openRequested,[&]{++a;});
    QObject::connect(second.get(),&WorkspaceLauncher::openRequested,[&]{++b;});
    if(!invoke()||a!=1||b!=0)return 1;
    second->prefer();
    if(!invoke()||a!=1||b!=1)return 2;
    first.reset(); // The registered endpoint must move to the surviving wallpaper.
    if(!invoke()||a!=1||b!=2)return 3;
    second.reset();
    if(invoke())return 4;
    return 0;
}
