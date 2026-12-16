#pragma once
#include <QObject>
#include <QWindow>
#include <QIcon>
#include <QUrl>
#include <QPointer>
#include <QTimer>
#include <QEvent>
#include <QPlatformSurfaceEvent>
#include <QGuiApplication>
#ifdef ARCANE_HAVE_WAYLAND_WINDOW_ID
#include <qpa/qplatformnativeinterface.h>
#include "arcane-xdg-shell-client.h"
#endif

class WindowIdentity : public QObject
{
    Q_OBJECT
    QPointer<QWindow> window_;
    bool identityApplied_=false;
public:
    using QObject::QObject;
    Q_INVOKABLE bool apply(QObject *target, const QUrl &iconUrl)
    {
        auto *window = qobject_cast<QWindow *>(target);
        if (!window || !iconUrl.isLocalFile())
            return false;
        const QIcon fallback(iconUrl.toLocalFile());
        if (fallback.isNull() || fallback.pixmap(32, 32).isNull())
            return false;
        if(window_&&window_!=window)window_->removeEventFilter(this);
        window_=window;
        // A stale theme or user-local icon may shadow the installed artwork.
        // The window must use the approved bundled icon, not a theme lookup.
        // The Wayland app ID still supplies the taskbar/desktop identity.
        window->setIcon(fallback);
        window->installEventFilter(this);
        identityApplied_=false;
        applyNativeIdentity();
        return true;
    }
protected:
    bool eventFilter(QObject *watched,QEvent *event) override
    {
        if(watched==window_){
            if(event->type()==QEvent::Hide)identityApplied_=false;
            if(event->type()==QEvent::PlatformSurface){
                auto *surfaceEvent=static_cast<QPlatformSurfaceEvent*>(event);
                if(surfaceEvent->surfaceEventType()==QPlatformSurfaceEvent::SurfaceAboutToBeDestroyed)
                    identityApplied_=false;
                else QTimer::singleShot(0,this,[this]{applyNativeIdentity();});
            }
            if(event->type()==QEvent::Show)
                QTimer::singleShot(0,this,[this]{applyNativeIdentity();});
            if(event->type()==QEvent::Expose)applyNativeIdentity();
        }
        return QObject::eventFilter(watched,event);
    }
private:
    void applyNativeIdentity()
    {
#ifdef ARCANE_HAVE_WAYLAND_WINDOW_ID
        if(identityApplied_||!window_||!window_->isVisible()||!window_->handle()||
           !QGuiApplication::platformName().startsWith(QStringLiteral("wayland")))return;
        auto *native=QGuiApplication::platformNativeInterface();
        if(!native)return;
        // Qt owns this object; it is borrowed for this single protocol request.
        // Never retain it across a hide, show or platform surface recreation.
        auto *toplevel=static_cast<xdg_toplevel*>(native->nativeResourceForWindow("xdg_toplevel",window_.data()));
        if(!toplevel)return;
        xdg_toplevel_set_app_id(toplevel,"org.arcane.wallpaper");
        identityApplied_=true;
#endif
    }
};
