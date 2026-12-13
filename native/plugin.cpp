#include <QQmlExtensionPlugin>
#include <qqml.h>
#include "menubridge.h"
#include "recursivescanner.h"
#include "linkedplayback.h"
#include "wallpapercatalogue.h"
#include "displaydiscovery.h"
#include "displaycontrol.h"
#include "librarysources.h"
#include "libraryimageinfo.h"
#include "setupapplycontroller.h"
#include "windowidentity.h"
#include "appearance.h"
#include <QQmlEngine>
#include <QJSEngine>

class ArcaneContextMenuPlugin : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)
public:
    void registerTypes(const char *uri) override
    {
        qmlRegisterType<MenuBridge>(uri, 1, 0, "MenuBridge");
        qmlRegisterType<RecursiveScanner>(uri, 1, 0, "RecursiveScanner");
        qmlRegisterType<LinkedPlayback>(uri, 1, 0, "LinkedPlayback");
        qmlRegisterType<WallpaperCatalogue>(uri, 1, 0, "WallpaperCatalogue");
        qmlRegisterType<DisplayDiscovery>(uri, 1, 0, "DisplayDiscovery");
        qmlRegisterType<DisplayControl>(uri, 1, 0, "DisplayControl");
        qmlRegisterType<LibrarySourceScanner>(uri, 1, 0, "LibrarySourceScanner");
        qmlRegisterType<LibraryImageIndex>(uri, 1, 0, "LibraryImageIndex");
        qmlRegisterType<SetupApplyController>(uri, 1, 0, "SetupApplyController");
        qmlRegisterType<WindowIdentity>(uri, 1, 0, "WindowIdentity");
        qmlRegisterSingletonType<Appearance>(uri,1,0,"Appearance",[](QQmlEngine*,QJSEngine*)->QObject*{return new Appearance;});
    }
};

#include "plugin.moc"
