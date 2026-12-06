#pragma once
#include "displayidentity.h"
#include "displayordering.h"
#include <QObject>
#include <QGuiApplication>
#include <QScreen>
#include <QTimer>
#include <QPointer>
#include <QLabel>
#include <QWindow>
#include <QFont>
#ifdef ARCANE_HAVE_KSCREEN
#include <KScreen/Config>
#include <KScreen/Output>
#include <KScreen/ConfigMonitor>
#include <KScreen/GetConfigOperation>
#endif

class DisplayDiscovery : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList screens READ screens NOTIFY changed)
    Q_PROPERTY(QString prioritySource READ prioritySource NOTIFY changed)
public:
    explicit DisplayDiscovery(QObject *parent=nullptr):QObject(parent) {
        auto *app=qobject_cast<QGuiApplication *>(QCoreApplication::instance());
        if (!app) return;
        connect(app,&QGuiApplication::screenAdded,this,[this](QScreen *s){watch(s);schedule();});
        connect(app,&QGuiApplication::screenRemoved,this,[this](QScreen *s){
            if (identifiedScreen_==s) clearIdentification();
            schedule();
        });
        connect(app,&QGuiApplication::primaryScreenChanged,this,[this](QScreen *){schedule();});
        for (auto *s:app->screens()) watch(s);
#ifdef ARCANE_HAVE_KSCREEN
        connect(KScreen::ConfigMonitor::instance(), &KScreen::ConfigMonitor::configurationChanged,
            this,[this]{ rebuild(); });
#endif
        refresh();
    }
    ~DisplayDiscovery() override {
        clearIdentification();
#ifdef ARCANE_HAVE_KSCREEN
        if (config_) KScreen::ConfigMonitor::instance()->removeConfig(config_);
#endif
    }
    QString prioritySource() const {
#ifdef ARCANE_HAVE_KSCREEN
        if (config_) return "kscreen";
        if (pending_) return "loading";
#endif
        return "unavailable";
    }
    QVariantList screens() const {return screens_;}

    // Fullscreen requests let Wayland select the requested output; absolute
    // window coordinates alone cannot reliably position a Wayland toplevel.
    Q_INVOKABLE bool identify(const QString &connector,const QString &label) {
        QScreen *target=nullptr;
        if (connector.isEmpty()) return false;
        for (auto *s:QGuiApplication::screens()) {
            if (s->name()!=connector) continue;
            if (target) return false;
            target=s;
        }
        if (!target) return false;
        clearIdentification();
        auto *overlay=new QLabel;
        overlay->setTextFormat(Qt::PlainText);
        overlay->setText(label+"\n"+connector);
        overlay->setAlignment(Qt::AlignCenter);
        overlay->setWindowFlags(Qt::Tool | Qt::FramelessWindowHint |
            Qt::WindowStaysOnTopHint | Qt::WindowDoesNotAcceptFocus | Qt::WindowTransparentForInput);
        overlay->setAttribute(Qt::WA_ShowWithoutActivating);
        overlay->setStyleSheet("QLabel { background: #19151f; color: #d8c2f0; border: 6px solid #9665c9; }");
        QFont font=overlay->font();
        font.setBold(true);font.setPixelSize(qBound(32,target->geometry().height()/12,120));
        overlay->setFont(font);
        overlay->winId();
        if (!overlay->windowHandle()) {delete overlay;return false;}
        overlay->windowHandle()->setScreen(target);
        overlay->setGeometry(target->geometry());
        overlay_=overlay;identifiedScreen_=target;
        overlay->showFullScreen();
        const QPointer<QLabel> guard=overlay;
        QTimer::singleShot(2200,this,[this,guard] {
            if (guard && overlay_==guard) clearIdentification();
        });
        return true;
    }
    Q_INVOKABLE void refresh() {
        rebuild();
#ifdef ARCANE_HAVE_KSCREEN
        if (pending_) return;
        pending_=true;
        emit changed();
        auto *op=new KScreen::GetConfigOperation();
        connect(op,&KScreen::GetConfigOperation::finished,this,[this,op](KScreen::ConfigOperation *) {
            pending_=false;
            if (config_) KScreen::ConfigMonitor::instance()->removeConfig(config_);
            config_.clear();
            if (!op->hasError() && op->config()) {
                config_=op->config();
                KScreen::ConfigMonitor::instance()->addConfig(config_);
            }
            rebuild();
            emit changed();
        });
#endif
    }
    Q_INVOKABLE QVariantMap resolve(const QVariantMap &registered) const {
        return DisplayIdentity::match(screens_,registered);
    }
signals:
    void changed();
private:
#ifdef ARCANE_HAVE_KSCREEN
    KScreen::ConfigPtr config_;
    bool pending_=false;
    // Older Plasma 6 versions may not provide Output::uuid().
    template<class T> static auto uuidOf(const T &output,int) -> decltype(output->uuid()) {return output->uuid();}
    template<class T> static QString uuidOf(const T &,long) {return {};}
#endif
    void rebuild() {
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
                {"primary",false}
            });
        }
        QVariantList outputs;
#ifdef ARCANE_HAVE_KSCREEN
        if (config_) {
            for (const auto &output:config_->outputs()) {
                if (!output || !output->isEnabled() || !output->isConnected()) continue;
                outputs.append(QVariantMap{{"connector",output->name()},{"number",output->id()},
                    {"priority",int(output->priority())},{"outputUuid",uuidOf(output,0)}});
            }
        }
#endif
        rows=DisplayOrdering::apply(rows,outputs);
        if (rows!=screens_) {screens_=rows;emit changed();}
    }
    QVariantList screens_;
    QPointer<QLabel> overlay_;
    QPointer<QScreen> identifiedScreen_;
    void clearIdentification() {
        auto *overlay=overlay_.data();
        overlay_.clear();identifiedScreen_.clear();
        if (overlay) {overlay->hide();overlay->deleteLater();}
    }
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
