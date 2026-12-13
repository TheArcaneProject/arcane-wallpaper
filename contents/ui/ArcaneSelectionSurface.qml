import QtQuick

Rectangle {
    property bool selected:false
    property bool hovered:false
    property color accent:"#b486e6"
    property color selectedFill:"#30253b"
    property color hoverFill:"#272130"
    radius:7
    color:selected?selectedFill:hovered?hoverFill:"transparent"
    Behavior on color {ColorAnimation {duration:100}}
}
