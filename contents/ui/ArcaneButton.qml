import QtQuick
import QtQuick.Controls.Basic as Basic
import QtQuick.Controls.impl as ControlImpl

Basic.Button {
    id:control
    palette.buttonText:"#eee7f2"
    palette.windowText:"#eee7f2"
    palette.text:"#eee7f2"
    palette.base:"#211c29"
    palette.button:"#292332"
    palette.highlight:"#7853a0"
    palette.highlightedText:"#ffffff"
    hoverEnabled:true
    padding:7
    spacing:6
    icon.width:18
    icon.height:18
    icon.color:enabled?"#eee7f2":"#93889f"
    contentItem:ControlImpl.IconLabel {
        objectName:"arcaneButtonContent"
        icon:control.icon
        text:control.text
        display:control.display
        font:control.font
        spacing:control.spacing
        mirrored:control.mirrored
        alignment:Qt.AlignCenter
        color:control.enabled?"#eee7f2":"#93889f"
    }
    background:Rectangle {
        implicitWidth:78;implicitHeight:34
        radius:7
        color:!control.enabled?"transparent":control.down?"#48345d":control.highlighted?"#50366b":control.checked?"#382a49":control.hovered?"#30273b":"#25202e"
        border.width:1
        border.color:control.activeFocus&&control.focusReason!==Qt.MouseFocusReason?"#b486e6":control.enabled&&control.highlighted?"#8862ac":control.enabled?"#41364c":"transparent"
        Behavior on color {ColorAnimation {duration:100}}
    }
}
