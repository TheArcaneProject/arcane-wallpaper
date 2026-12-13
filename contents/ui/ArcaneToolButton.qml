import QtQuick
import QtQuick.Controls as QQC

QQC.ToolButton {
    id:control
    palette.buttonText:"#eee7f2"
    palette.windowText:"#eee7f2"
    palette.text:"#eee7f2"
    palette.base:"#211c29"
    palette.button:"#292332"
    palette.highlight:"#7853a0"
    palette.highlightedText:"#ffffff"
    hoverEnabled:true
    background:Rectangle {
        implicitWidth:32;implicitHeight:34
        radius:7
        color:!control.enabled?"transparent":control.down?"#48345d":control.checked?"#382a49":control.hovered?"#30273b":"transparent"
        border.width:1
        border.color:control.activeFocus&&control.focusReason!==Qt.MouseFocusReason?"#b486e6": "transparent"
        Behavior on color {ColorAnimation {duration:100}}
    }
}
