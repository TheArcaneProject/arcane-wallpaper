import QtQuick
import QtQuick.Controls.Basic as Basic

Basic.ComboBox {
    id:control
    palette.buttonText:"#eee7f2"
    palette.windowText:"#eee7f2"
    palette.text:"#eee7f2"
    palette.base:"#211c29"
    palette.button:"#292332"
    palette.highlight:"#7853a0"
    palette.highlightedText:"#ffffff"
    hoverEnabled:true
    leftPadding:10
    rightPadding:30
    topPadding:6
    bottomPadding:6
    contentItem:TextInput {
        objectName:"arcaneComboText"
        text:control.editable?control.editText:control.displayText
        font:control.font
        color:control.enabled?"#eee7f2":"#93889f"
        selectionColor:control.palette.highlight
        selectedTextColor:control.palette.highlightedText
        verticalAlignment:TextInput.AlignVCenter
        selectByMouse:control.selectTextByMouse
        enabled:control.editable
        readOnly:!control.editable||control.down
        autoScroll:control.editable
        validator:control.validator
        inputMethodHints:control.inputMethodHints
        clip:true
    }
    indicator:Text {
        objectName:"arcaneComboIndicator"
        text:control.popup.visible?"▴":"▾"
        font.pixelSize:15
        color:control.enabled?"#c9bfd2":"#93889f"
        x:control.mirrored?control.padding:control.width-width-10
        y:(control.height-height)/2
    }
    background:Rectangle {
        implicitWidth:140;implicitHeight:34
        radius:7;color:control.hovered?"#30273b":"#211c29"
        border.color:control.activeFocus?"#b486e6":"#44394f"
        opacity:control.enabled?1:0.5
    }
}
