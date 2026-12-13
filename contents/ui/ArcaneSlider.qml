import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import QtQuick.Controls.Basic as Basic

Basic.Slider {
    id:control
    palette.buttonText:Native.Appearance.colors.text
    palette.windowText:Native.Appearance.colors.text
    palette.text:Native.Appearance.colors.text
    palette.base:Native.Appearance.colors.panel
    palette.button:Native.Appearance.colors.panel
    palette.highlight:Native.Appearance.colors.primary
    palette.highlightedText:Native.Appearance.colors.onPrimary
    background:Rectangle {
        x:control.leftPadding;y:control.topPadding+(control.availableHeight-height)/2
        width:control.availableWidth;height:4;radius:2;color:Native.Appearance.colors.border
        Rectangle {width:control.visualPosition*parent.width;height:parent.height;radius:2;color:Native.Appearance.colors.accent}
    }
    handle:Rectangle {
        x:control.leftPadding+control.visualPosition*(control.availableWidth-width)
        y:control.topPadding+(control.availableHeight-height)/2
        implicitWidth:16;implicitHeight:16;radius:8
        color:control.enabled?Native.Appearance.colors.accent:Native.Appearance.colors.disabled
        border.color:Native.Appearance.colors.background
    }
}
