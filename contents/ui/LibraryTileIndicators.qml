import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import QtQuick.Controls as QQC

// Independent, non-interactive indicators. Never use playback status as selection.
Item {
    id:root
    property bool selected:false
    property bool current:false
    property string displays:""
    property color accent:Native.Appearance.colors.accent
    Rectangle {
        objectName:"selectionIndicator"
        visible:root.selected
        anchors.top:parent.top;anchors.right:parent.right;anchors.margins:3
        width:22;height:22;radius:5;color:root.accent
        QQC.Label {anchors.centerIn:parent;text:"✓";font.bold:true;color:Native.Appearance.colors.background;font.pixelSize:15}
    }
    Rectangle {
        objectName:"currentIndicator"
        visible:root.current
        anchors.left:parent.left;anchors.bottom:parent.bottom;anchors.margins:3
        width:Math.max(0,Math.min(parent.width-6,caption.implicitWidth+12))
        height:caption.implicitHeight+6;radius:4;color:"#eb17131e"
        QQC.Label {
            id:caption
            anchors.fill:parent;anchors.leftMargin:6;anchors.rightMargin:6
            verticalAlignment:Text.AlignVCenter
            text:root.displays?qsTr("Showing: %1").arg(root.displays):qsTr("Showing now")
            color:Native.Appearance.colors.success;font.pixelSize:10;elide:Text.ElideRight
        }
    }
}
