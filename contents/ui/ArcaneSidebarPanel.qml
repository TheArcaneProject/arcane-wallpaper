import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Arcane.Wallpaper.Native 1.0 as Native

// The heading toggle travels with the sidebar edge and remains accessible in
// a narrow rail when collapsed. Only the reveal fraction animates.
Item {
    id:panel
    property bool expanded:true
    property bool available:true
    property real expandedWidth:260
    property bool animate:true
    property string heading:""
    property string sidebarName:qsTr("sidebar")
    property string toggleObjectName:"sidebarToggle"
    property real reveal:expanded?1:0
    readonly property real railWidth:40
    readonly property real visibleWidth:Math.max(railWidth,railWidth+(expandedWidth-railWidth)*reveal)
    signal toggleRequested()
    default property alias content:body.data
    Layout.preferredWidth:visibleWidth
    Layout.minimumWidth:visibleWidth
    Layout.maximumWidth:visibleWidth
    Layout.fillHeight:true
    visible:available
    clip:true
    Behavior on reveal {
        enabled:panel.animate
        NumberAnimation {duration:180;easing.type:Easing.InOutCubic}
    }
    Item {
        id:header
        objectName:"sidebarHeading"
        anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top
        height:36
        QQC.Label {
            anchors.left:parent.left;anchors.leftMargin:8
            anchors.right:toggle.left;anchors.rightMargin:4
            anchors.verticalCenter:parent.verticalCenter
            text:panel.heading;elide:Text.ElideRight;font.bold:true;font.pixelSize:13
            color:Native.Appearance.colors.muted
            visible:panel.reveal>0.05&&width>0
            opacity:panel.reveal
        }
        ArcaneSidebarToggle {
            id:toggle
            objectName:panel.toggleObjectName
            anchors.right:parent.right;anchors.rightMargin:2;anchors.verticalCenter:parent.verticalCenter
            width:36;height:36
            expanded:panel.expanded
            sidebarName:panel.sidebarName
            onClicked:panel.toggleRequested()
        }
    }
    Item {
        id:body
        width:panel.expandedWidth;height:Math.max(0,panel.height-header.height)
        y:header.height
        enabled:panel.expanded
        visible:panel.reveal>0.001
        opacity:panel.reveal
        x:panel.visibleWidth-width
    }
}
