import QtQuick
import QtQuick.Controls.Basic as Basic
import Arcane.Wallpaper.Native 1.0 as Native

Basic.CheckBox {
    id:control
    palette.windowText:Native.Appearance.colors.text
    palette.text:Native.Appearance.colors.text
    palette.buttonText:Native.Appearance.colors.text
    palette.highlight:Native.Appearance.colors.accent
    palette.highlightedText:Native.Appearance.colors.onPrimary
    spacing:6
    indicator:Rectangle {
        objectName:"arcaneCheckIndicator"
        implicitWidth:16;implicitHeight:16;radius:3
        x:control.mirrored?control.width-control.rightPadding-width:control.leftPadding
        y:control.topPadding+(control.availableHeight-height)/2
        color:control.checkState!==Qt.Unchecked?Native.Appearance.colors.primary:Native.Appearance.colors.input
        border.color:control.visualFocus||control.hovered||control.checked?Native.Appearance.colors.accent:Native.Appearance.colors.border
        opacity:control.enabled?1:0.5
        ArcaneGlyph {
            anchors.centerIn:parent;width:14;height:14
            visible:control.checkState===Qt.Checked;glyph:"apply";color:Native.Appearance.colors.onPrimary
        }
        Rectangle {anchors.centerIn:parent;width:8;height:2;visible:control.checkState===Qt.PartiallyChecked;color:Native.Appearance.colors.onPrimary}
    }
}
