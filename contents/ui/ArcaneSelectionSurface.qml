import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native

Rectangle {
    id:surface
    property bool selected:false
    property bool hovered:false
    property color accent:Native.Appearance.colors.accent
    property color selectedFill:Native.Appearance.colors.selection
    property color hoverFill:Native.Appearance.colors.hover
    radius:7
    color:selected?selectedFill:hovered?hoverFill:"transparent"
    Rectangle {
        anchors.fill:parent;anchors.margins:Math.max(1,surface.border.width)
        radius:Math.max(0,surface.radius-1)
        visible:surface.selected&&surface.selectedFill===Native.Appearance.colors.selection
        gradient:Gradient {
            GradientStop {position:0;color:Native.Appearance.colors.selectionGlow}
            GradientStop {position:1;color:Native.Appearance.colors.selection}
        }
    }
    Behavior on color {ColorAnimation {duration:100}}
}
