#pragma once
#include "displayidentity.h"
#include <QObject>
#include <QGuiApplication>
#include <QScreen>
#include <QTimer>
#include <QPointer>

class DisplayDiscovery : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList screens READ screens NOTIFY changed)
public:
    explicit DisplayDiscovery(QObject *parent=nullptr):QObject(parent) {
        auto *app=qobject_cast<QGuiApplication *>(QCoreApplication::instance());
        if (!app) return;
        connect(app,&QGuiApplication::screenAdded,this,[this](QScreen *s){watch(s);schedule();});
        connect(app,&QGuiApplication::screenRemoved,this,[this](QScreen *){schedule();});
        connect(app,&QGuiApplication::primaryScreenChanged,this,[this](QScreen *){schedule();});
        for (auto *s:app->screens()) watch(s);
        refresh();
    }
    QVariantList screens() const {return screens_;}
    Q_INVOKABLE void refresh() {
        QVariantList rows;
        const auto all=QGuiApplication::screens();
        for (qsizetype i=0;i<all.size();++i) {
            auto *s=all[i];
            const QRect g=s->geometry();
            const qreal scale=s->devicePixelRatio();
            rows.append(QVariantMap{
                {"number",int(i+1)}, {"connector",s->name()}, {"manufacturer",s->manufacturer()},
                {"model",s->model()}, {"serial",s->serialNumber()},
                {"hardwareKey",DisplayIdentity::hardwareKey(s->manufacturer(),s->model(),s->serialNumber())},
                {"x",g.x()},{"y",g.y()},{"width",g.width()},{"height",g.height()},
                {"scale",scale},{"estimatedPixelWidth",qRound(g.width()*scale)},
                {"estimatedPixelHeight",qRound(g.height()*scale)},
                {"primary",s==QGuiApplication::primaryScreen()}
            });
        }
        if (rows!=screens_) {screens_=rows;emit changed();}
    }
    Q_INVOKABLE QVariantMap resolve(const QVariantMap &registered) const {
        return DisplayIdentity::match(screens_,registered);
    }
signals:
    void changed();
private:
    QVariantList screens_;
    bool queued_=false;
    void schedule() {
        if (queued_) return;
        queued_=true;
        QTimer::singleShot(0,this,[this]{queued_=false;refresh();});
    }
    void watch(QScreen *s) {
        connect(s,&QScreen::geometryChanged,this,[this](const QRect &){schedule();});
        connect(s,&QScreen::logicalDotsPerInchChanged,this,[this](qreal){schedule();});
        connect(s,&QScreen::physicalDotsPerInchChanged,this,[this](qreal){schedule();});
    }
};
