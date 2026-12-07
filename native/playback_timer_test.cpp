#include "playbacktimer.h"
#include <QCoreApplication>
#include <QEventLoop>
#include <QTimer>
#include <QDebug>

static void wait(int ms){
    QEventLoop loop;
    QTimer::singleShot(ms,&loop,&QEventLoop::quit);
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
    QObject::connect(&timer,&PlaybackTimer::timeout,&app,[&]{++count;});
    timer.setInterval(5000);
    // Wait through a real rotation, ensuring the timer repeats.
    wait(5150);
    if(count!=1||!timer.running()||timer.remaining()<=0||timer.remaining()>5000)return 10;
    timer.setRunning(false);
    qInfo()<<"Playback timer checks passed";return 0;
}
