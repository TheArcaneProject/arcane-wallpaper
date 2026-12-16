#include "playbacktimer.h"
#include <QCoreApplication>
#include <QEventLoop>
#include <QTimer>
#include <QDebug>

static void wait(int ms){
    QEventLoop loop;
    QTimer::singleShot(ms,Qt::PreciseTimer,&loop,&QEventLoop::quit);
    loop.exec();
}
int main(int argc,char **argv){
    QCoreApplication app(argc,argv);
    PlaybackTimer timer;
    if(timer.running()||timer.remaining()!=-1)return 1;
    timer.setInterval(5000);
    timer.setRunning(true);
    if(!timer.running()||timer.remaining()<=0||timer.remaining()>5000)return 2;
    const auto first=timer.remaining();
    wait(120);
    if(timer.remaining()>=first)return 3;
    timer.restart();
    if(timer.remaining()<4900||timer.remaining()>5000)return 4;
    timer.setInterval(7000);
    if(timer.remaining()<6900||timer.remaining()>7000)return 5;
    timer.setInterval(4999);
    if(timer.interval()!=7000)return 6;
    timer.setRunning(false);
    if(timer.running()||timer.remaining()!=-1)return 7;
    timer.restart();
    if(timer.running())return 8;
    timer.setRunning(true);
    if(timer.remaining()<6900||timer.remaining()>7000)return 9;
    int count=0;
    QEventLoop rotation;
    QTimer watchdog;
    watchdog.setSingleShot(true);
    watchdog.setTimerType(Qt::PreciseTimer);
    QObject::connect(&watchdog,&QTimer::timeout,&rotation,&QEventLoop::quit);
    QObject::connect(&timer,&PlaybackTimer::timeout,&rotation,[&]{++count;rotation.quit();});
    timer.setInterval(5000);
    if(!timer.seekRemaining(100,false)||timer.interval()!=5000||timer.remaining()>100)return 11;
    if(timer.seekRemaining(-1,false)||timer.seekRemaining(5001,false))return 12;
    timer.setRunning(false);
    if(!timer.seekRemaining(200,true)||timer.running()||timer.remaining()!=200)return 13;
    timer.setRunning(true);
    if(!timer.running()||timer.remaining()>200||timer.interval()!=5000)return 14;
    // Observe the actual timeout instead of guessing its delivery time with a
    // coarse fixed sleep. Bound the wait so broken timers still fail CI.
    watchdog.start(8000);
    rotation.exec();
    watchdog.stop();
    if(count!=1||!timer.running()||timer.remaining()<=0||timer.remaining()>5000){
        qCritical()<<"Rotation timeout check failed"<<count<<timer.running()<<timer.remaining();
        return 10;
    }
    timer.setRunning(false);
    qInfo()<<"Playback timer checks passed";return 0;
}
