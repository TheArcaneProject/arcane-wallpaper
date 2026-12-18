import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts

ColumnLayout {
    id: gateway
    spacing: 12
    property bool advancedExpanded: false
    property bool launchPending: false
    property string notice: ""
    signal launchRequested(bool wizard)

    function launch(wizard) {
        if (launchPending) return
        notice = ""
        launchPending = true
        launchRequested(wizard)
    }

    function completeLaunch(wizard, success) {
        launchPending = false
        notice = success ? "" : wizard
                 ? qsTr("Apply Arcane Wallpaper Engine with a local folder source before opening the Setup Wizard.")
                 : qsTr("Apply Arcane Wallpaper Engine as your wallpaper before opening the Library.")
    }

    Image {
        source: "icons/arcane-wallpaper-128.png"
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: 88
        Layout.preferredHeight: 88
        fillMode: Image.PreserveAspectFit
    }
    QQC.Label {
        text: qsTr("Arcane Wallpaper Engine")
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        font.pointSize: 18
        font.bold: true
        wrapMode: Text.WordWrap
    }
    QQC.Label {
        text: qsTr("Manage your wallpapers, sets and displays in the Library. Apply Arcane as your wallpaper before opening either window. Apply any changes to advanced settings first.")
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
    }
    QQC.Button {
        objectName: "openWallpaperLibrary"
        Layout.alignment: Qt.AlignHCenter
        text: qsTr("Open Library")
        icon.name: "view-grid"
        enabled: !gateway.launchPending
        onClicked: gateway.launch(false)
    }
    QQC.Button {
        objectName: "openWallpaperSetup"
        Layout.alignment: Qt.AlignHCenter
        text: qsTr("Open Setup Wizard")
        icon.name: "tools-wizard"
        enabled: !gateway.launchPending
        onClicked: gateway.launch(true)
    }
    QQC.Label {
        objectName: "wallpaperLaunchNotice"
        visible: gateway.notice !== ""
        text: gateway.notice
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
    }
    QQC.Button {
        objectName: "advancedWallpaperSettings"
        Layout.alignment: Qt.AlignHCenter
        text: gateway.advancedExpanded ? qsTr("Hide advanced wallpaper settings") : qsTr("Advanced wallpaper settings")
        checkable: true
        checked: gateway.advancedExpanded
        onToggled: gateway.advancedExpanded = checked
        icon.name: gateway.advancedExpanded ? "arrow-up" : "arrow-down"
    }
}
