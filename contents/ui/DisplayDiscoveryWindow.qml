import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Dialogs as Dialogs
import Arcane.Wallpaper.Native 1.0 as Native
import "displayStatus.js" as DisplayStatus

Window {
    id: win
    title: qsTr("Arcane Display Manager")
    width: 900; height: 760; minimumWidth: 500; minimumHeight: 430
    color: Native.Appearance.colors.background
    ArcaneAmbient {anchors.fill:parent;z:-1}
    DisplayDiscoveryPage {id:page;anchors.fill:parent;onReturnToLibrary:win.close();onShowGroups:legacyGroups.show()}
    RotationGroupsWindow {id:legacyGroups;transientParent:win}
}
