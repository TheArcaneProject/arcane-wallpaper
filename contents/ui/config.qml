import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Dialogs
import org.kde.kirigami as Kirigami
import Arcane.Wallpaper.Native 1.0 as Native
ColumnLayout {
    id: settings
    property alias cfg_Folder: folder.text
    property alias cfg_MonitorTag: monitorTag.text
    property alias cfg_CompanionTag: companionTag.text
    property alias cfg_LinkedPlayback: linkedPlayback.checked
    property alias cfg_IncludeSubfolders: includeSubfolders.checked
    property int cfg_Minutes:5
    property int cfg_RotationSeconds:0
    property bool updatingInterval:false
    function loadInterval(){if(interval&&!updatingInterval)interval.load(cfg_RotationSeconds>0?cfg_RotationSeconds:Math.max(1,cfg_Minutes)*60)}
    onCfg_MinutesChanged:loadInterval()
    onCfg_RotationSecondsChanged:loadInterval()
    Component.onCompleted:loadInterval()
    property alias cfg_TransitionMs: transition.value
    property alias cfg_Paused: pause.checked
    property alias cfg_SourceMode: sourceMode.currentIndex
    property alias cfg_WallhavenQuery: query.text
    property alias cfg_WallhavenResolution: resolution.text
    property alias cfg_InterfaceTheme: themeChoice.currentIndex
    property alias cfg_WallhavenCategory: categoryChoice.currentIndex
    property alias cfg_WallhavenPurity: purityChoice.currentIndex
    Native.WorkspaceLaunchClient {
        id: launcher
        onFinished: function(wizard, success) {
            gateway.completeLaunch(wizard, success)
        }
    }
    WallpaperSettingsGateway {
        id: gateway
        Layout.fillWidth: true
        onLaunchRequested: function(wizard) { launcher.request(wizard) }
    }
    Kirigami.FormLayout {
        Layout.fillWidth: true
        visible: gateway.advancedExpanded
        QQC.ComboBox { id: themeChoice; Kirigami.FormData.label: "Interface theme:"; model: ["Moonlight", "Nightshade"] }
        QQC.ComboBox { id: categoryChoice; Kirigami.FormData.label: "Wallhaven categories:"; visible: sourceMode.currentIndex===1; model: ["General + anime", "General", "Anime", "People", "All categories"] }
        QQC.ComboBox { id: purityChoice; Kirigami.FormData.label: "Wallhaven purity:"; visible: sourceMode.currentIndex===1; model: ["SFW", "SFW + sketchy", "Sketchy"] }
        QQC.ComboBox { id: sourceMode; Kirigami.FormData.label: "Image source:"; model: ["Local folder", "Wallhaven"] }
        QQC.TextField { id: query; Kirigami.FormData.label: "Wallhaven search:"; visible: sourceMode.currentIndex===1; placeholderText: "space" }
        QQC.TextField { id: resolution; Kirigami.FormData.label: "Minimum resolution:"; visible: sourceMode.currentIndex===1; placeholderText: "3440x1440"; validator: RegularExpressionValidator { regularExpression: /[0-9]+x[0-9]+/ } }
        QQC.Label { visible: sourceMode.currentIndex===1; text: "Online images require internet access. Authenticated searches are not supported."; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        RowLayout {
            visible: sourceMode.currentIndex===0
            Kirigami.FormData.label: "Wallpaper folder:"
            QQC.TextField { id: folder; Layout.fillWidth: true; placeholderText: qsTr("Choose a wallpaper folder…") }
            QQC.Button { text: "Browse…"; onClicked: picker.open() }
        }
        Kirigami.InlineMessage {
            visible: sourceMode.currentIndex === 0 && folder.text.trim() === ""
            type: Kirigami.MessageType.Warning
            text: qsTr("No wallpaper folder selected. Browse to a folder containing your wallpapers.")
            Layout.fillWidth: true
        }
        QQC.CheckBox {
            id: includeSubfolders
            Kirigami.FormData.label: qsTr("Folder scanning:")
            visible: sourceMode.currentIndex === 0
            text: qsTr("Include subfolders")
        }
        QQC.TextField {
            id: monitorTag
            Kirigami.FormData.label: qsTr("Monitor tag:")
            visible: sourceMode.currentIndex === 0
            placeholderText: qsTr("e.g. 21x9 (optional)")
        }
        QQC.Label {
            visible: sourceMode.currentIndex === 0
            text: qsTr("Only filenames containing this tag are eligible on this desktop. Leave blank for all wallpapers. Example: Blossom-21x9.png")
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
        QQC.TextField {
            id: companionTag
            Kirigami.FormData.label: qsTr("Companion tag:")
            visible: sourceMode.currentIndex === 0 && monitorTag.text.trim() !== ""
            placeholderText: qsTr("Automatic for 21x9 / 16x9")
        }
        QQC.Label {
            visible: sourceMode.currentIndex === 0 && monitorTag.text.trim() !== ""
            text: qsTr("Detect companion images for the other monitor.")
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
        QQC.CheckBox {
            id: linkedPlayback
            Kirigami.FormData.label: qsTr("Legacy duo:")
            // Keep the existing config binding, but never offer legacy duo to new users.
            visible: sourceMode.currentIndex === 0 && checked
            text: qsTr("Keep existing legacy duo playback")
        }
        QQC.Label {
            visible: sourceMode.currentIndex === 0 && linkedPlayback.checked
            text: qsTr("Legacy duo is retained for compatibility. Uncheck to return this display to independent rotation, or use Displays to disable connected legacy peers together. Configure new synchronised arrangements in Playback.")
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
        DurationEditor {
            id:interval;Kirigami.FormData.label:qsTr("Rotation interval:")
            onEdited:function(value){
                updatingInterval=true
                cfg_RotationSeconds=value;cfg_Minutes=Math.ceil(value/60)
                updatingInterval=false
            }
        }
        QQC.CheckBox { id: pause; Kirigami.FormData.label: "Rotation:"; text: "Paused" }
        QQC.SpinBox { id: transition; Kirigami.FormData.label: "Crossfade (milliseconds):"; from: 0; to: 5000; stepSize: 100; value: 800; editable: true }
        FolderDialog { id: picker; onAccepted: folder.text = selectedFolder.toString() }
    }
}
