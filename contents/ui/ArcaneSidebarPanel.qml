import QtQuick
import QtQuick.Layouts

// Animate only the reveal fraction. Resizing an open sidebar remains immediate.
Item {
    id:panel
    property bool expanded:true
    property real expandedWidth:260
    property bool animate:true
    property real reveal:expanded?1:0
    readonly property real visibleWidth:Math.max(0,expandedWidth*reveal)
    default property alias content:body.data
    Layout.preferredWidth:visibleWidth
    Layout.minimumWidth:visibleWidth
    Layout.maximumWidth:visibleWidth
    Layout.fillHeight:true
    visible:expanded||reveal>0.001
    clip:true
    Behavior on reveal {
        enabled:panel.animate
        NumberAnimation {duration:180;easing.type:Easing.InOutCubic}
    }
    Item {
        id:body
        width:panel.expandedWidth;height:panel.height
        enabled:panel.expanded
        x:panel.visibleWidth-width
    }
}
