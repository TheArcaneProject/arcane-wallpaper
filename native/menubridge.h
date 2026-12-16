#pragma once

#include <QAction>
#include <QApplication>
#include <QMenu>
#include <QObject>
#include <QPointer>
#include <QIcon>
#include <QUrl>
#include <QFileInfo>
#include <QProcess>
#include <QDesktopServices>
#include <memory>

// Owns the native submenu, but never owns the existing QML actions.
class MenuBridge : public QObject
{
    Q_OBJECT
public:
    explicit MenuBridge(QObject *parent = nullptr) : QObject(parent) {}
    ~MenuBridge() override { detach(); }

    Q_INVOKABLE bool showContainingFolder(const QUrl &url)
    {
        if (!url.isLocalFile()) return false;
        const QFileInfo file(url.toLocalFile());
        if (!file.exists()) return false;
        if (QProcess::startDetached(QStringLiteral("dolphin"), {QStringLiteral("--select"), file.absoluteFilePath()}))
            return true;
        return QDesktopServices::openUrl(QUrl::fromLocalFile(file.absolutePath()));
    }

    Q_INVOKABLE bool attach(QObject *object)
    {
        auto *action = qobject_cast<QAction *>(object);
        if (!action || !qobject_cast<QApplication *>(QCoreApplication::instance()))
            return false;
        if (action->menu() && action->menu() != m_menu.get())
            return false;
        detach();
        m_menu = std::make_unique<QMenu>();
        m_parentAction = action;
        action->setMenu(m_menu.get());
        return true;
    }

    Q_INVOKABLE bool setParentIcon(const QUrl &url)
    {
        if (!m_parentAction || !url.isLocalFile()) return false;
        const QIcon icon(url.toLocalFile());
        if (icon.isNull()) return false;
        if (!m_iconChanged) m_previousIcon=m_parentAction->icon();
        m_parentAction->setIcon(icon);
        m_iconChanged=true;
        return true;
    }

    Q_INVOKABLE bool addAction(QObject *object)
    {
        auto *action = qobject_cast<QAction *>(object);
        if (!m_menu || !action || action == m_parentAction.data() || m_menu->actions().contains(action))
            return false;
        m_menu->addAction(action);
        return true;
    }

private:
    void detach()
    {
        if (m_parentAction && m_parentAction->menu() == m_menu.get())
            m_parentAction->setMenu(nullptr);
        if (m_parentAction && m_iconChanged) m_parentAction->setIcon(m_previousIcon);
        m_iconChanged=false;
        m_previousIcon=QIcon();
        m_parentAction.clear();
        m_menu.reset();
    }

    bool m_iconChanged=false;
    QIcon m_previousIcon;
    QPointer<QAction> m_parentAction;
    std::unique_ptr<QMenu> m_menu;
};
