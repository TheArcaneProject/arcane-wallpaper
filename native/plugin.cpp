#include <QQmlExtensionPlugin>
#include <qqml.h>
#include "menubridge.h"
#include "recursivescanner.h"
#include "linkedplayback.h"
#include "wallpapercatalogue.h"
#include "configurationbackup.h"
#include "displaydiscovery.h"
#include "displaycontrol.h"
#include "librarysources.h"
#include "libraryimageinfo.h"
#include "previewcache.h"
#include "setupapplycontroller.h"
#include "windowidentity.h"
#include "workspacelauncher.h"
#include "appearance.h"
#include <QQmlEngine>
#include <QJSEngine>

class ArcaneContextMenuPlugin : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)
public:
    void initializeEngine(QQmlEngine *engine,const char *uri) override
    {
        Q_UNUSED(uri);
        engine->addImageProvider("arcane-preview",new ArcanePreviewProvider);
    }
    void registerTypes(const char *uri) override
    {
        qmlRegisterType<MenuBridge>(uri, 1, 0, "MenuBridge");
        qmlRegisterType<RecursiveScanner>(uri, 1, 0, "RecursiveScanner");
        qmlRegisterType<LinkedPlayback>(uri, 1, 0, "LinkedPlayback");
        qmlRegisterType<WallpaperCatalogue>(uri, 1, 0, "WallpaperCatalogue");
        qmlRegisterType<ConfigurationBackup>(uri, 1, 0, "ConfigurationBackup");
        qmlRegisterType<DisplayDiscovery>(uri, 1, 0, "DisplayDiscovery");
        qmlRegisterType<DisplayControl>(uri, 1, 0, "DisplayControl");
        qmlRegisterType<LibrarySourceScanner>(uri, 1, 0, "LibrarySourceScanner");
        qmlRegisterType<LibraryImageIndex>(uri, 1, 0, "LibraryImageIndex");
        qmlRegisterSingletonType<PreviewCache>(uri,1,0,"PreviewCache",[](QQmlEngine*,QJSEngine*)->QObject*{return new PreviewCache;});
        qmlRegisterType<SetupApplyController>(uri, 1, 0, "SetupApplyController");
        qmlRegisterType<WindowIdentity>(uri, 1, 0, "WindowIdentity");
        qmlRegisterType<WorkspaceLaunchClient>(uri, 1, 0, "WorkspaceLaunchClient");
        qmlRegisterType<WorkspaceLauncher>(uri, 1, 0, "WorkspaceLauncher");
        qmlRegisterSingletonType<Appearance>(uri,1,0,"Appearance",[](QQmlEngine*,QJSEngine*)->QObject*{return new Appearance;});
    }
};

#include "plugin.moc"
