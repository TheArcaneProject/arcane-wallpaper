import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import Arcane.Wallpaper.Native 1.0 as Native

Window {
    id: win
    title: qsTr("Arcane Display Discovery")
    width: 790; height: 620; minimumWidth: 440; minimumHeight: 350
    color: "#19151f"
    Native.DisplayDiscovery { id: discovery }
    Native.WallpaperCatalogue { id: catalogue }
    property var resolved: {
        // Explicit dependencies: resolve() is a C++ invokable, not a binding.
        var screens = discovery.screens
        var data = catalogue.data
        return discovery.resolve(data.displays || {})
    }
    onVisibleChanged: if (visible) { catalogue.reload(); discovery.refresh(); }
    ColumnLayout {
        anchors.fill: parent; anchors.margins: 16; spacing: 10
        QQC.Label { text: qsTr("Display discovery"); font.pixelSize: 24; color: "#f5e8ef" }
        QQC.Label {
            text: qsTr("Connected: %1 · Saved: %2").arg(discovery.screens.length).arg(win.resolved.registered.length)
            color: "#e8e0ef"
        }
        QQC.Label {
            text: qsTr("Screen numbers and positions are temporary. Unique hardware identities can be recognised after reconnecting. Connector-only candidates require confirmation.")
            color: "#c9bfd2"; wrapMode: Text.WordWrap; Layout.fillWidth: true
        }
        QQC.Label { visible: catalogue.error !== ""; text: catalogue.error; color: "#ffaaaa"; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        QQC.ScrollView {
            Layout.fillWidth: true; Layout.fillHeight: true
            contentWidth: availableWidth
            ColumnLayout {
                width: parent.width; spacing: 8
                Repeater {
                    model: win.resolved.screens
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true; implicitHeight: liveColumn.implicitHeight+20
                        radius: 5; color: "#25202e"
                        ColumnLayout {
                            id: liveColumn
                            anchors.fill: parent; anchors.margins: 10
                            QQC.Label {
                                text: qsTr("Display %1 · %2%3").arg(modelData.number).arg(modelData.connector || qsTr("Unknown connector")).arg(modelData.primary ? qsTr(" · Primary") : "")
                                font.bold: true; color: "#e8e0ef"; Layout.fillWidth: true; wrapMode: Text.WordWrap
                            }
                            QQC.Label {
                                text: [modelData.manufacturer,modelData.model].filter(function(v){return v}).join(" ") || qsTr("Unknown hardware")
                                color: "#e8e0ef"; Layout.fillWidth: true; wrapMode: Text.WordWrap
                            }
                            QQC.Label {
                                text: qsTr("Serial: %1 · %2 × %3 logical · position (%4, %5) · scale %6").arg(modelData.serial || qsTr("Unavailable")).arg(modelData.width).arg(modelData.height).arg(modelData.x).arg(modelData.y).arg(modelData.scale)
                                color: "#c9bfd2"; Layout.fillWidth: true; wrapMode: Text.WordWrap
                            }
                            QQC.Label {
                                text: modelData.status === "matched" ? qsTr("Recognised: %1").arg(modelData.label)
                                    : modelData.status === "ambiguous" ? qsTr("Ambiguous identity — confirmation required")
                                    : modelData.status === "unverified" ? qsTr("No reliable serial — manual identification required")
                                    : qsTr("New display — not registered")
                                color: modelData.status === "matched" ? "#a4d8aa" : "#d8c2f0"; Layout.fillWidth: true; wrapMode: Text.WordWrap
                            }
                            QQC.Button {
                                text: qsTr("Remember display")
                                enabled: !catalogue.error && modelData.status === "new" && modelData.uniqueHardware
                                visible: modelData.status === "new" && modelData.uniqueHardware
                                onClicked: {
                                    catalogue.createDisplay(qsTr("Display %1 (%2)").arg(modelData.number).arg(modelData.connector || modelData.model), modelData.connector, modelData.hardwareKey)
                                    catalogue.reload()
                                }
                            }
                        }
                    }
                }
                QQC.Label { text: qsTr("Saved display registrations"); color: "#f5e8ef"; font.bold: true }
                Repeater {
                    model: win.resolved.registered
                    delegate: QQC.Label {
                        required property var modelData
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: modelData.label + " · " + (modelData.status === "connected" ? qsTr("Connected") : modelData.status === "ambiguous" ? qsTr("Needs confirmation") : qsTr("Offline — retained"))
                        color: "#e8e0ef"
                    }
                }
            }
        }
        RowLayout {
            QQC.Button { text: qsTr("Refresh"); onClicked: {catalogue.reload(); discovery.refresh()} }
            Item { Layout.fillWidth: true }
            QQC.Button { text: qsTr("Close"); onClicked: win.close() }
        }
    }
}
