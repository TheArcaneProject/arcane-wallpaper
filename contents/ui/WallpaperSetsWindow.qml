import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import "companionDiscovery.js" as Companions
import "libraryLayout.js" as LibraryLayout
import "librarySelection.js" as Selection

Window {
    id: win
    required property var engine
    title: qsTr("Arcane Wallpaper Scenes")
    width: 940; height: 680; minimumWidth: 540; minimumHeight: 400
    color: engine.nightshade ? Native.Appearance.colors.background : Native.Appearance.colors.background
    function requestDraft(urls,name,explicit){page.requestDraft(urls,name,explicit)}
    function requestLoad(id){page.requestLoad(id)}
    ArcaneAmbient {anchors.fill:parent;z:-1}
    WallpaperSetsPage {id:page;anchors.fill:parent;engine:win.engine;onReturnToLibrary:win.close()}
}
