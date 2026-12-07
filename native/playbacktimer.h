#pragma once
#include <QObject>
#include <QTimer>

// A repeating, precise timer with the same restart semantics as the previous
// QML Timer. The displayed countdown is read from this very timer.
class PlaybackTimer : public QObject {
    Q_OBJECT
public:
    explicit PlaybackTimer(QObject *parent=nullptr):QObject(parent) {
        timer_.setTimerType(Qt::PreciseTimer);
        timer_.setInterval(300000);
        connect(&timer_,&QTimer::timeout,this,&PlaybackTimer::timeout);
    }
    bool running()const{return timer_.isActive();}
    int interval()const{return timer_.interval();}
    int remaining()const{return timer_.remainingTime();}
    void setRunning(bool value){
        if(value==running())return;
        if(value)timer_.start();else timer_.stop();
        emit runningChanged();
    }
    void setInterval(int ms){
        if(ms<5000||ms>86400000||ms==interval())return;
        // QTimer restarts automatically if its interval is changed while active.
        timer_.setInterval(ms);
        emit intervalChanged();
    }
    void restart(){if(running())timer_.start();}
signals:
    void timeout();
    void runningChanged();
    void intervalChanged();
private:
    QTimer timer_;
};
