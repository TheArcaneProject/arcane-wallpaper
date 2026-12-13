#pragma once
#include <QObject>
#include <QWindow>
#include <QIcon>
#include <QUrl>

class WindowIdentity : public QObject
{
    Q_OBJECT
public:
    using QObject::QObject;
    Q_INVOKABLE bool apply(QObject *target, const QUrl &iconUrl)
    {
        auto *window = qobject_cast<QWindow *>(target);
        if (!window || !iconUrl.isLocalFile())
            return false;
        const QIcon icon(iconUrl.toLocalFile());
        if (icon.isNull() || icon.pixmap(32, 32).isNull())
            return false;
        // Do not change QGuiApplication's icon or desktopFileName:
        // this plugin lives inside plasmashell.
        window->setIcon(icon);
        return true;
    }
};
