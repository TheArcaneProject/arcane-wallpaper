import QtQuick
import QtQuick.Controls as QQC
import Arcane.Wallpaper.Native 1.0 as Native

// Compact artwork creation action; preserve the descriptive accessible name.
ArcaneButton {
    id:button
    required property string symbol
    property string explanation: ""
    display:QQC.AbstractButton.IconOnly
    implicitWidth:44
    implicitHeight:40
    Accessible.name:text
    Accessible.description:explanation
    contentItem:Item {
        implicitWidth:24;implicitHeight:24
        ArcaneGlyph {
            objectName:"artworkActionGlyph"
            anchors.centerIn:parent;width:24;height:24
            glyph:button.symbol
            color:!button.enabled?Native.Appearance.colors.disabled:button.highlighted?Native.Appearance.colors.onPrimary:Native.Appearance.colors.accentText
            Accessible.ignored:true
        }
    }
    QQC.ToolTip.visible:hovered
    QQC.ToolTip.text:text+(explanation?" — "+explanation:"")
}
