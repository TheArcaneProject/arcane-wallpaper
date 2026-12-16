import QtQuick
import QtQuick.Controls as QQC
import Arcane.Wallpaper.Native 1.0 as Native

ArcaneToolButton {
    id:control
    property bool expanded:true
    property bool rightSide:false
    property string sidebarName:qsTr("sidebar")
    checkable:false
    implicitWidth:36;implicitHeight:36
    Accessible.name:expanded?qsTr("Hide %1").arg(sidebarName):qsTr("Show %1").arg(sidebarName)
    QQC.ToolTip.visible:hovered
    QQC.ToolTip.text:Accessible.name
    contentItem:Item {
        implicitWidth:20;implicitHeight:20
        ArcaneGlyph {
            anchors.centerIn:parent;width:20;height:20
            glyph:control.expanded?"sidebar-close":"sidebar-open"
            transform:Scale {origin.x:10;xScale:control.rightSide?-1:1}
            color:control.enabled?Native.Appearance.colors.accent:Native.Appearance.colors.disabled
        }
    }
}
