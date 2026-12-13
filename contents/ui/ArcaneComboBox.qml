import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import QtQuick.Controls.Basic as Basic

Basic.ComboBox {
    id:control
    palette.buttonText:Native.Appearance.colors.text
    palette.windowText:Native.Appearance.colors.text
    palette.text:Native.Appearance.colors.text
    palette.base:Native.Appearance.colors.panel
    palette.button:Native.Appearance.colors.panel
    palette.highlight:Native.Appearance.colors.primary
    palette.highlightedText:Native.Appearance.colors.onPrimary
    hoverEnabled:true
    leftPadding:10
    rightPadding:30
    topPadding:6
    bottomPadding:6
    contentItem:TextInput {
        objectName:"arcaneComboText"
        text:control.editable?control.editText:control.displayText
        font:control.font
        color:control.enabled?Native.Appearance.colors.text:Native.Appearance.colors.disabled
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
        color:control.enabled?Native.Appearance.colors.muted:Native.Appearance.colors.disabled
        x:control.mirrored?control.padding:control.width-width-10
        y:(control.height-height)/2
    }
    background:Rectangle {
        implicitWidth:140;implicitHeight:34
        radius:7;color:control.hovered?Native.Appearance.colors.hover:Native.Appearance.colors.panel
        border.color:control.activeFocus?Native.Appearance.colors.accent:Native.Appearance.colors.border
        opacity:control.enabled?1:0.5
    }
}
