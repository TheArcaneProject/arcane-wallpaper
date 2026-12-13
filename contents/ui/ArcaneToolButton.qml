import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import QtQuick.Controls.Basic as Basic
import QtQuick.Controls.impl as ControlImpl

Basic.ToolButton {
    id:control
    palette.buttonText:Native.Appearance.colors.text
    palette.windowText:Native.Appearance.colors.text
    palette.text:Native.Appearance.colors.text
    palette.base:Native.Appearance.colors.panel
    palette.button:Native.Appearance.colors.panel
    palette.highlight:Native.Appearance.colors.primary
    palette.highlightedText:Native.Appearance.colors.onPrimary
    hoverEnabled:true
    padding:7
    spacing:6
    icon.width:18
    icon.height:18
    icon.color:enabled?Native.Appearance.colors.text:Native.Appearance.colors.disabled
    contentItem:ControlImpl.IconLabel {
        objectName:"arcaneButtonContent"
        icon:control.icon
        text:control.text
        display:control.display
        font:control.font
        spacing:control.spacing
        mirrored:control.mirrored
        alignment:Qt.AlignCenter
        color:control.enabled?Native.Appearance.colors.text:Native.Appearance.colors.disabled
    }
    background:Rectangle {
        implicitWidth:32;implicitHeight:34
        radius:7
        color:!control.enabled?"transparent":control.down?Native.Appearance.colors.pressed:control.checked?Native.Appearance.colors.selection:control.hovered?Native.Appearance.colors.hover:"transparent"
        border.width:1
        border.color:control.activeFocus&&control.focusReason!==Qt.MouseFocusReason?Native.Appearance.colors.accent: "transparent"
        Behavior on color {ColorAnimation {duration:100}}
    }
}
