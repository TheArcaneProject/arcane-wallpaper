import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import QtQuick.Controls.Basic as Basic

Basic.TextField {
    id:control
    palette.buttonText:Native.Appearance.colors.text
    palette.windowText:Native.Appearance.colors.text
    palette.text:Native.Appearance.colors.text
    palette.base:Native.Appearance.colors.panel
    palette.button:Native.Appearance.colors.panel
    palette.highlight:Native.Appearance.colors.primary
    palette.highlightedText:Native.Appearance.colors.onPrimary
    color:Native.Appearance.colors.text
    placeholderTextColor:Native.Appearance.colors.muted
    background:Rectangle {
        implicitWidth:140;implicitHeight:34
        radius:7;color:Native.Appearance.colors.input
        border.color:control.activeFocus?Native.Appearance.colors.accent:Native.Appearance.colors.border
    }
}
