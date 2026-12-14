import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Dialogs as Dialogs

Window {
    id:win
    required property var engine
    title:qsTr("Arcane Library Folders")
    width:760;height:490;minimumWidth:470;minimumHeight:330
    color:engine.nightshade?Native.Appearance.colors.background:Native.Appearance.colors.background
    ArcaneAmbient {anchors.fill:parent;z:-1}
    LibraryFoldersPage {id:page;anchors.fill:parent;engine:win.engine;onReturnToLibrary:win.close()}
}
