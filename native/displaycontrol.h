#pragma once
#include "displaysettings.h"
#include "displayidentity.h"
#include <QObject>
#include <QQuickItem>
#include <QQuickWindow>
#include <QScreen>
#include <QPointer>
#include <QSet>
#include <QGuiApplication>
#include <QTimer>

class DisplayControl : public QObject {
    Q_OBJECT
    Q_PROPERTY(QQuickItem* target READ target WRITE setTarget NOTIFY targetChanged)
    Q_PROPERTY(QVariantMap settings READ settings WRITE setSettings NOTIFY settingsChanged)
    Q_PROPERTY(QVariantMap endpoints READ endpoints NOTIFY registryChanged)
public:
    explicit DisplayControl(QObject *parent=nullptr):QObject(parent) {clients().insert(this);}
    ~DisplayControl() override {
        clients().remove(this);
        notifyRegistry();
    }
    QQuickItem *target() const {return target_.data();}
    QVariantMap settings() const {return settings_;}
    void setTarget(QQuickItem *target) {
        if (target_==target) return;
        if (target_) disconnect(target_,nullptr,this,nullptr);
        target_=target;
        if (target_) {
            connect(target_,&QQuickItem::windowChanged,this,[this](QQuickWindow *w){watchWindow(w);});
            connect(target_,&QObject::destroyed,this,[this]{target_.clear();watchWindow(nullptr);emit targetChanged();});
        }
        watchWindow(target_?target_->window():nullptr);
        emit targetChanged();
    }
    void setSettings(const QVariantMap &settings) {
        if (settings_==settings) return;
        settings_=settings;emit settingsChanged();notifyRegistry();
    }
    QVariantMap endpoints() const {
        QVariantMap result;
        QHash<QString,int> counts;
        for (auto *client:clients()) {
            const auto name=client->connector();
            if (!name.isEmpty() && !client->settings_.isEmpty()) ++counts[name];
        }
        for (auto *client:clients()) {
            const auto name=client->connector();
            if (name.isEmpty() || client->settings_.isEmpty()) continue;
            if (counts.value(name)!=1) result.insert(name,QVariantMap{{"available",false},{"count",counts.value(name)}});
            else {
                auto row=client->settings_; row.insert("available",true);row.insert("count",1);
                result.insert(name,row);
            }
        }
        return result;
    }
    // Resolve the physical output of this wallpaper item, not the manager window.
    Q_INVOKABLE QString registeredDisplayId(const QVariantMap &registered) const {
        const auto name=connector();
        if (name.isEmpty()) return {};
        QVariantList live;
        int count=0;
        for (auto *screen:QGuiApplication::screens()) {
            if (screen->name()==name) ++count;
            live.append(QVariantMap{{"connector",screen->name()},{"manufacturer",screen->manufacturer()},
                {"model",screen->model()},{"hardwareKey",DisplayIdentity::hardwareKey(
                    screen->manufacturer(),screen->model(),screen->serialNumber())}});
        }
        if (count!=1) return {};
        const auto result=DisplayIdentity::match(live,registered).value("screens").toList();
        for (const auto &v:result) {
            const auto row=v.toMap();
            if (row.value("connector").toString()==name && row.value("status").toString()=="matched")
                return row.value("displayId").toString();
        }
        return {};
    }
    Q_INVOKABLE QString edit(const QVariantMap &display,const QVariantMap &patch) {
        auto *client=find(display);
        if (!client) return tr("Display changed or has no unique active Arcane wallpaper instance.");
        const auto error=DisplaySettings::validateEdit(client->settings_,patch);
        if (!error.isEmpty()) return error;
        emit client->settingsRequested(patch);
        return {};
    }
    Q_INVOKABLE QString setLinked(const QVariantList &displays,bool enabled) {
        if (displays.isEmpty() || (enabled && displays.size()!=2))
            return tr("Select exactly two registered active displays to enable duo playback.");
        QList<QPointer<DisplayControl>> selected;
        QSet<DisplayControl *> seen;
        for (const auto &v:displays) {
            auto *client=find(v.toMap());
            if (!client || seen.contains(client)) return tr("A selected display is no longer uniquely available.");
            seen.insert(client);selected.append(client);
        }
        if (enabled) {
            const auto a=selected[0]->settings_, b=selected[1]->settings_;
            const auto error=DisplaySettings::validatePair(a,b);
            if (!error.isEmpty()) return error;
            for (auto *client:clients()) {
                if (seen.contains(client) || client->connector().isEmpty() || !client->settings_.value("linked").toBool()) continue;
                if (DisplaySettings::sameGroup(a,client->settings_))
                    return tr("Another active display is already using these linked tags and folder.");
            }
        }
        for (const auto &client:selected) {
            if (client) emit client->settingsRequested(QVariantMap{{"linked",enabled}});
        }
        return {};
    }
signals:
    void targetChanged();
    void settingsChanged();
    void registryChanged();
    void settingsRequested(const QVariantMap &patch);
private:
    QPointer<QQuickItem> target_;
    QPointer<QQuickWindow> window_;
    QVariantMap settings_;
    bool notificationPending_=false;
    static QSet<DisplayControl *> &clients() {static QSet<DisplayControl *> set;return set;}
    static void notifyRegistry() {
        // Coalesce changes; avoid rebuilding QML delegates during a settings signal.
        for (auto *client:clients()) {
            if (client->notificationPending_) continue;
            client->notificationPending_=true;
            QTimer::singleShot(0,client,[client]{client->notificationPending_=false;emit client->registryChanged();});
        }
    }
    QString connector() const {
        return target_ && window_ && window_->screen()?window_->screen()->name():QString();
    }
    void watchWindow(QQuickWindow *window) {
        if (window_) disconnect(window_,nullptr,this,nullptr);
        window_=window;
        if (window_) {
            connect(window_,&QWindow::screenChanged,this,[](QScreen *){notifyRegistry();});
            connect(window_,&QObject::destroyed,this,[this]{window_.clear();notifyRegistry();});
        }
        notifyRegistry();
    }
    static DisplayControl *find(const QVariantMap &display) {
        const auto name=display.value("connector").toString();
        const auto hw=display.value("hardwareKey").toString();
        const auto pk=display.value("portKey").toString();
        if (name.isEmpty() || display.value("displayId").toString().isEmpty() ||
            display.value("status").toString()!="matched" || (hw.isEmpty() && pk.isEmpty())) return nullptr;
        QScreen *screen=nullptr;
        for (auto *s:QGuiApplication::screens()) {
            if (s->name()!=name) continue;
            if (screen) return nullptr;
            screen=s;
        }
        if (!screen) return nullptr;
        const auto currentHw=DisplayIdentity::hardwareKey(screen->manufacturer(),screen->model(),screen->serialNumber());
        const auto currentPk=DisplayIdentity::portKey(name,screen->manufacturer(),screen->model());
        if (hw!=currentHw || pk!=currentPk) return nullptr;
        DisplayControl *found=nullptr;
        for (auto *client:clients()) {
            if (client->connector()!=name || client->settings_.isEmpty()) continue;
            if (found) return nullptr;
            found=client;
        }
        return found;
    }
};
