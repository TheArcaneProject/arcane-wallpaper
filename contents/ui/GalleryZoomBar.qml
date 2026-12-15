import QtQuick
import QtQuick.Controls as QQC
import Arcane.Wallpaper.Native 1.0 as Native

Row {
    id:bar
    property alias value:slider.value
    property alias from:slider.from
    property alias to:slider.to
    property alias stepSize:slider.stepSize
    property alias sliderName:slider.objectName
    signal moved(real value)
    spacing:8
    ArcaneGlyph {glyph:"gallery-small";color:Native.Appearance.colors.muted;width:16;height:16;anchors.verticalCenter:parent.verticalCenter}
    ArcaneSlider {
        id:slider
        from:80;to:400;stepSize:1;width:120;value:240
        Accessible.name:qsTr("Thumbnail Size")
        QQC.ToolTip.visible:hovered||pressed
        QQC.ToolTip.text:qsTr("Thumbnail Size: %1").arg(Math.round(value))
        onMoved:bar.moved(value)
    }
    ArcaneGlyph {glyph:"gallery-large";color:Native.Appearance.colors.muted;width:21;height:21;anchors.verticalCenter:parent.verticalCenter}
}
