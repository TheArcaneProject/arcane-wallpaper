import QtQuick
import QtQuick.Controls as QQC

QQC.ComboBox {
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
        implicitWidth:140;implicitHeight:34
        radius:7;color:control.hovered?"#30273b":"#211c29"
        border.color:control.activeFocus?"#b486e6":"#44394f"
        opacity:control.enabled?1:0.5
    }
}
