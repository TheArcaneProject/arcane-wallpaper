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

// Exercise the same asynchronous client used by the Plasma settings page.
static bool request(WorkspaceLaunchClient &client,bool wizard,bool expected)
{
    bool received=false,matched=false;
    QEventLoop loop;
    auto connection=QObject::connect(&client,&WorkspaceLaunchClient::finished,&loop,
        [&](bool requestedWizard,bool ok){received=true;matched=requestedWizard==wizard&&ok==expected;loop.quit();});
    client.request(wizard);
    QTimer::singleShot(4000,&loop,&QEventLoop::quit);
    if(!received)loop.exec();
    QObject::disconnect(connection);
    return received&&matched;
}

int main(int argc,char **argv)
{
    QCoreApplication app(argc,argv);
    WorkspaceLaunchClient client;
    if(!request(client,false,false)||!request(client,true,false))return 5;
    auto first=std::make_unique<WorkspaceLauncher>();
    auto second=std::make_unique<WorkspaceLauncher>();
    int a=0,b=0;
    QObject::connect(first.get(),&WorkspaceLauncher::openRequested,[&]{++a;});
    QObject::connect(second.get(),&WorkspaceLauncher::openRequested,[&]{++b;});
    if(!invoke()||a!=1||b!=0)return 1;
    second->prefer();
    if(!invoke()||a!=1||b!=1)return 2;
    int setupA=0,setupB=0;
    QObject::connect(first.get(),&WorkspaceLauncher::setupRequested,[&]{++setupA;});
    QObject::connect(second.get(),&WorkspaceLauncher::setupRequested,[&]{++setupB;});
    if(!request(client,true,false)||setupA||setupB)return 6;
    first->setProperty("setupSupported",true);
    if(!request(client,true,true)||setupA!=1||setupB!=0)return 7;
    second->setProperty("setupSupported",true);
    if(!request(client,true,true)||setupA!=1||setupB!=1)return 8;
    if(!request(client,false,true)||a!=1||b!=2)return 9;
    first.reset(); // The registered endpoint must move to the surviving wallpaper.
    if(!invoke()||a!=1||b!=3)return 3;
    if(!request(client,true,true)||setupB!=2)return 10;
    second.reset();
    if(invoke()||!request(client,false,false)||!request(client,true,false))return 4;
    return 0;
}
