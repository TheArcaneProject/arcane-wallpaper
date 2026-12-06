#include <QQmlExtensionPlugin>
#include <qqml.h>
#include "menubridge.h"

class ArcaneContextMenuPlugin : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)
public:
    void registerTypes(const char *uri) override
    {
        qmlRegisterType<MenuBridge>(uri, 1, 0, "MenuBridge");
    }
};

#include "plugin.moc"
