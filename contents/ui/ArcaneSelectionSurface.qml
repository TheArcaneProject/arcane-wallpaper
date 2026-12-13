import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native

Rectangle {
    property bool selected:false
    property bool hovered:false
    property color accent:Native.Appearance.colors.accent
    property color selectedFill:Native.Appearance.colors.selection
    property color hoverFill:Native.Appearance.colors.hover
    radius:7
    color:selected?selectedFill:hovered?hoverFill:"transparent"
    Behavior on color {ColorAnimation {duration:100}}
}
