import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import Arcane.Wallpaper.Native 1.0 as Native

Window {
    id:win
    title:qsTr("Arcane Rotation Groups")
    width:780;height:560;minimumWidth:480;minimumHeight:440
    color:"#19151f"
    RotationGroupsPage {id:page;anchors.fill:parent;onReturnToLibrary:win.close()}
}
