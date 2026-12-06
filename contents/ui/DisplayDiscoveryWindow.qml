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
    property string notice: ""
    function identify(row) {
        notice = discovery.identify(row.connector, row.label || qsTr("Display %1").arg(row.number))
            ? "" : qsTr("Could not identify this output. Refresh and try again.")
    }
    function openRegistration(row) {
        notice=""
        catalogue.reload()
        discovery.refresh()
        var live=resolved.screens.filter(function(s){return s.connector===row.connector})
        if (live.length!==1) {notice=qsTr("Display changed. Refresh and try again.");return}
        registration.target=live[0]
        registration.choices=[{id:"",label:qsTr("Create new registration")}].concat(
            resolved.registered.filter(function(r){return r.status!=="connected"}).map(function(r){
                return {id:r.displayId,label:r.label}
            }))
        registration.renameOnly=registration.target.status==="matched"
        registration.initialise()
        registration.open()
    }
    QQC.Dialog {
        id: registration
        title: renameOnly ? qsTr("Rename display") : qsTr("Remember display")
        modal: true
        anchors.centerIn: parent
        width: Math.min(win.width-32,500)
        property var target: ({})
        property var choices: []
        property bool renameOnly: false
        property string problem: ""
        function initialise() {
            choice.currentIndex=0
            nameField.text=target.label || qsTr("Display %1").arg(target.number)
            consent.checked=false
            problem=""
        }
        function save() {
            catalogue.reload()
            discovery.refresh()
            if (catalogue.error) {problem=catalogue.error;return}
            var rows=win.resolved.screens.filter(function(s){return s.connector===target.connector})
            if (rows.length!==1 || rows[0].hardwareKey!==target.hardwareKey ||
                rows[0].portKey!==target.portKey || rows[0].uniqueHardware!==target.uniqueHardware ||
                rows[0].displayId!==target.displayId || !rows[0].uniqueConnector) {
                problem=qsTr("The display configuration changed. Close this dialog and try again.");return
            }
            var live=rows[0], ok=false
            if (renameOnly) {
                ok=catalogue.renameDisplay(live.displayId,nameField.text)
            } else {
                var selected=choices[choice.currentIndex]
                if (!selected) return
                if (selected.id && win.resolved.registered.some(function(r){
                    return r.displayId===selected.id && r.status==="connected"
                })) {problem=qsTr("That registration is already connected.");return}
                var bindToPort=!live.uniqueHardware
                if (bindToPort && !consent.checked) return
                ok=catalogue.rememberDisplay(selected.id,nameField.text,live.connector,
                    live.manufacturer,live.model,live.hardwareKey,bindToPort)!==""
            }
            if (ok) {close();return}
            problem=catalogue.error || qsTr("Could not save display.")
        }
        contentItem: ColumnLayout {
            spacing: 10
            QQC.Label {
                text: [registration.target.connector,registration.target.manufacturer,registration.target.model].filter(function(v){return v}).join(" · ")
                wrapMode: Text.WordWrap; Layout.fillWidth: true
            }
            QQC.ComboBox {
                id: choice
                visible: !registration.renameOnly
                Layout.fillWidth: true
                model: registration.choices
                textRole: "label"
                onActivated: {
                    var selected=registration.choices[currentIndex]
                    if (selected) nameField.text=selected.id?selected.label:qsTr("Display %1").arg(registration.target.number)
                }
            }
            QQC.Label {text: qsTr("Permanent display name")}
            QQC.TextField {id: nameField; Layout.fillWidth: true}
            QQC.Label {
                visible: !registration.renameOnly && !registration.target.uniqueHardware
                text: qsTr("No unique serial number. This registration will follow the connector and model, not the physical panel if identical monitors swap ports.")
                wrapMode: Text.WordWrap; Layout.fillWidth: true
            }
            QQC.CheckBox {
                id: consent
                visible: !registration.renameOnly && !registration.target.uniqueHardware
                text: qsTr("Remember this connector and model")
                Layout.fillWidth: true
            }
            QQC.Label {visible: registration.problem!=="";text: registration.problem;color:"#d54b60";wrapMode: Text.WordWrap;Layout.fillWidth:true}
            RowLayout {
                QQC.Button {text:qsTr("Identify");onClicked:win.identify(registration.target)}
                Item {Layout.fillWidth:true}
                QQC.Button {text:qsTr("Cancel");onClicked:registration.close()}
                QQC.Button {
                    text:qsTr("Save")
                    enabled:nameField.text.trim()!=="" && (registration.renameOnly ||
                        (registration.target.uniqueConnector && (registration.target.uniqueHardware ||
                        (registration.target.portKey && consent.checked))))
                    onClicked:registration.save()
                }
            }
        }
    }
    ColumnLayout {
        anchors.fill: parent; anchors.margins: 16; spacing: 10
        QQC.Label { text: qsTr("Display discovery"); font.pixelSize: 24; color: "#f5e8ef" }
        QQC.Label {
            text: qsTr("Connected: %1 · Saved: %2").arg(discovery.screens.length).arg(win.resolved.registered.length)
            color: "#e8e0ef"
        }
        QQC.Label {
            text: qsTr("Click a display name to identify it. Remember a display by unique hardware identity or explicitly confirm its connector and model. Screen numbers and positions are temporary.")
            color: "#c9bfd2"; wrapMode: Text.WordWrap; Layout.fillWidth: true
        }
        QQC.Label {
            text: discovery.prioritySource==="kscreen" ? qsTr("Display numbering and primary priority: KDE KScreen")
                : discovery.prioritySource==="loading" ? qsTr("Reading KDE display configuration…")
                : qsTr("KDE display priority unavailable — temporary Qt numbering; primary unknown")
            color: "#c9bfd2"; wrapMode: Text.WordWrap; Layout.fillWidth: true
        }
        QQC.Label { visible: catalogue.error !== ""; text: catalogue.error; color: "#ffaaaa"; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        QQC.Label { visible: win.notice !== ""; text: win.notice; color: "#ffaaaa"; wrapMode: Text.WordWrap; Layout.fillWidth: true }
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
                            QQC.Button {
                                text: (modelData.label || qsTr("Display %1").arg(modelData.number)) + " · " +
                                    (modelData.connector || qsTr("Unknown connector")) + (modelData.primary ? qsTr(" · Primary") : "")
                                font.bold: true; Layout.fillWidth: true
                                enabled: modelData.uniqueConnector
                                onClicked: win.identify(modelData)
                            }
                            QQC.Label {
                                text: (modelData.priorityKnown ? qsTr("KDE priority: %1").arg(modelData.priority) : qsTr("KDE priority: unknown")) +
                                    (modelData.outputUuid ? " · " + modelData.outputUuid : "")
                                color: "#c9bfd2"; Layout.fillWidth: true; wrapMode: Text.WordWrap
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
                                text: modelData.status === "matched" ? (modelData.matchMethod==="port" ? qsTr("Recognised by confirmed connector and model") : qsTr("Recognised by hardware identity"))
                                    : modelData.status === "ambiguous" ? qsTr("Ambiguous identity — confirmation required")
                                    : modelData.status === "unverified" ? qsTr("No reliable serial — manual identification required")
                                    : qsTr("New display — not registered")
                                color: modelData.status === "matched" ? "#a4d8aa" : "#d8c2f0"; Layout.fillWidth: true; wrapMode: Text.WordWrap
                            }
                            QQC.Button {
                                text: modelData.status==="matched" ? qsTr("Rename display") : qsTr("Remember display…")
                                enabled: modelData.uniqueConnector && (modelData.status==="matched" || modelData.uniqueHardware || !!modelData.portKey)
                                onClicked: win.openRegistration(modelData)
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
