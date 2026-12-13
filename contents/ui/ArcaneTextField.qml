import QtQuick
import QtQuick.Controls.Basic as Basic

Basic.TextField {
    id:control
    palette.buttonText:"#eee7f2"
    palette.windowText:"#eee7f2"
    palette.text:"#eee7f2"
    palette.base:"#211c29"
    palette.button:"#292332"
    palette.highlight:"#7853a0"
    palette.highlightedText:"#ffffff"
    color:"#eee7f2"
    placeholderTextColor:"#a69ab5"
    background:Rectangle {
        implicitWidth:140;implicitHeight:34
        radius:7;color:"#1d1925"
        border.color:control.activeFocus?"#b486e6":"#44394f"
    }
}
