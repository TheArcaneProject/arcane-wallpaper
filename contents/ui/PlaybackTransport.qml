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
            icon.name:root.paused?"media-playback-start":"media-playback-pause"
            icon.width:24;icon.height:24;icon.color:Native.Appearance.colors.onPrimary
            display:QQC.AbstractButton.IconOnly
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
