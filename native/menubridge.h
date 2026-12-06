#pragma once

#include <QAction>
#include <QApplication>
#include <QMenu>
#include <QObject>
#include <QPointer>
#include <memory>

// Owns the native submenu, but never owns the existing QML actions.
class MenuBridge : public QObject
{
    Q_OBJECT
public:
    explicit MenuBridge(QObject *parent = nullptr) : QObject(parent) {}
    ~MenuBridge() override { detach(); }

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
        m_parentAction.clear();
        m_menu.reset();
    }

    QPointer<QAction> m_parentAction;
    std::unique_ptr<QMenu> m_menu;
};
