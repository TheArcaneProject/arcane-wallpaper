import QtQuick
import QtQuick.Controls as QQC

QQC.Button {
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
        implicitWidth:78;implicitHeight:34
        radius:7
        color:!control.enabled?"transparent":control.down?"#48345d":control.highlighted?"#50366b":control.checked?"#382a49":control.hovered?"#30273b":"#25202e"
        border.width:1
        border.color:control.activeFocus&&control.focusReason!==Qt.MouseFocusReason?"#b486e6":control.enabled&&control.highlighted?"#8862ac":control.enabled?"#41364c":"transparent"
        Behavior on color {ColorAnimation {duration:100}}
    }
}
