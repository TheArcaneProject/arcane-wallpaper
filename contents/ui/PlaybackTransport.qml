import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import QtQuick.Controls as QQC
import QtQuick.Layouts

// Presentation only: callers retain authority over transport availability and state.
Item {
    id:root
    property bool paused:false
    property bool canPrevious:false
    property bool canPause:false
    property bool canNext:false
    property bool keyboardNavigation:false
    signal command(string action)
    implicitHeight:52
    implicitWidth:168
    RowLayout {
        anchors.centerIn:parent
        spacing:12
        QQC.ToolButton {
            objectName:"previousWallpaper"
            icon.name:"media-skip-backward"
            icon.width:24;icon.height:24
            display:QQC.AbstractButton.IconOnly
            text:qsTr("Previous wallpaper")
            Accessible.name:text
            enabled:root.canPrevious
            Layout.preferredWidth:40;Layout.preferredHeight:40
            onClicked:root.command("previous")
            QQC.ToolTip.visible:hovered;QQC.ToolTip.text:root.keyboardNavigation?qsTr("%1 (Left arrow)").arg(text):text
        }
        QQC.ToolButton {
            id:toggle
            objectName:"togglePlayback"
            // A wallpaper rotation control, not a media transport icon.
            // Both states use custom vector glyphs, independent of icon themes.
            contentItem:Item {
                Canvas {
                    objectName:"rotationGlyph"
                    anchors.centerIn:parent
                    width:26;height:26
                    opacity:root.canPause?1:0.45
                    property bool halted:root.paused
                    property color surface:toggle.background.color
                    onHaltedChanged:requestPaint()
                    onSurfaceChanged:requestPaint()
                    onPaint:{
                        var ctx=getContext("2d")
                        ctx.clearRect(0,0,width,height)
                        ctx.strokeStyle=Native.Appearance.colors.onPrimary
                        ctx.lineWidth=2
                        ctx.lineCap="round"
                        ctx.lineJoin="round"
                        ctx.beginPath()
                        ctx.arc(13,13,8.5,Math.PI*1.06,Math.PI*1.90,false)
                        ctx.moveTo(21,4.5)
                        ctx.lineTo(21,10.4)
                        ctx.lineTo(15.1,10.4)
                        ctx.stroke()
                        ctx.beginPath()
                        ctx.arc(13,13,8.5,Math.PI*0.06,Math.PI*0.90,false)
                        ctx.moveTo(5,21.5)
                        ctx.lineTo(5,15.6)
                        ctx.lineTo(10.9,15.6)
                        ctx.stroke()
                        if(halted){
                            ctx.beginPath()
                            ctx.moveTo(4.5,4.5)
                            ctx.lineTo(21.5,21.5)
                            ctx.strokeStyle=surface.toString()
                            ctx.lineWidth=5
                            ctx.stroke()
                            ctx.strokeStyle=Native.Appearance.colors.onPrimary
                            ctx.lineWidth=2
                            ctx.stroke()
                        }
                    }
                }
            }
            text:root.paused?qsTr("Resume rotation"):qsTr("Pause rotation")
            Accessible.name:text
            enabled:root.canPause
            Layout.preferredWidth:48;Layout.preferredHeight:48
            background:Rectangle {
                radius:width/2
                color:!parent.enabled?Native.Appearance.colors.border:root.paused?(parent.down?Native.Appearance.colors.hover:parent.hovered?Native.Appearance.colors.border:Native.Appearance.colors.border):(parent.down?Native.Appearance.colors.primary:parent.hovered?Native.Appearance.colors.accent:Native.Appearance.colors.accent)
                border.width:parent.activeFocus?2:0
                border.color:Native.Appearance.colors.text
            }
            onClicked:root.command("pause")
            QQC.ToolTip.visible:hovered;QQC.ToolTip.text:text
        }
        QQC.ToolButton {
            objectName:"nextWallpaper"
            icon.name:"media-skip-forward"
            icon.width:24;icon.height:24
            display:QQC.AbstractButton.IconOnly
            text:qsTr("Next wallpaper")
            Accessible.name:text
            enabled:root.canNext
            Layout.preferredWidth:40;Layout.preferredHeight:40
            onClicked:root.command("next")
            QQC.ToolTip.visible:hovered;QQC.ToolTip.text:root.keyboardNavigation?qsTr("%1 (Right arrow)").arg(text):text
        }
    }
}
