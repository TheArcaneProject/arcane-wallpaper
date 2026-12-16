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
        timer_.setSingleShot(true);
        connect(&timer_,&QTimer::timeout,this,[this]{
            timer_.start(interval_);
            emit timeout();
        });
    }
    bool running()const{return timer_.isActive();}
    int interval()const{return interval_;}
    int remaining()const{return running()?timer_.remainingTime():pausedSeek_;}
    bool seekRemaining(int ms,bool paused){
        if(ms<0||ms>interval_||(!running()&&!paused))return false;
        if(running())timer_.start(qMax(1,ms));
        else pausedSeek_=ms;
        return true;
    }
    void clearPausedSeek(){pausedSeek_=-1;}
    void setRunning(bool value){
        if(value==running())return;
        if(value){timer_.start(pausedSeek_>=0?qMax(1,pausedSeek_):interval_);pausedSeek_=-1;}
        else {timer_.stop();pausedSeek_=-1;}
        emit runningChanged();
    }
    void setInterval(int ms){
        if(ms<5000||ms>86400000||ms==interval())return;
        interval_=ms;pausedSeek_=-1;
        if(running())timer_.start(interval_);
        emit intervalChanged();
    }
    void restart(){pausedSeek_=-1;if(running())timer_.start(interval_);}
signals:
    void timeout();
    void runningChanged();
    void intervalChanged();
private:
    QTimer timer_;
    int interval_=300000;
    int pausedSeek_=-1;
};
