import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Dialogs as Dialogs
import Arcane.Wallpaper.Native 1.0 as Native
import "displayStatus.js" as DisplayStatus

Item {
    id:win
    signal returnToLibrary()
    Native.DisplayDiscovery { id: discovery }
    Native.WallpaperCatalogue { id: catalogue }
    Native.DisplayControl { id: control }
    property var endpoints: control.endpoints
    property var liveDisplays:[]
    function refreshLiveDisplays(){
        var rows=control.libraryDisplays(catalogue.data.displays||{})
        if(JSON.stringify(rows)!==JSON.stringify(liveDisplays))liveDisplays=rows
    }
    Connections {target:control;function onRegistryChanged(){win.refreshLiveDisplays()}}
    Connections {target:catalogue;function onChanged(){win.refreshLiveDisplays()}}
    function imageName(url){var name=String(url||"").split("/").pop();try{return decodeURIComponent(name)}catch(e){return name}}
    function period(seconds){var h=Math.floor(seconds/3600),m=Math.floor(seconds%3600/60),s=seconds%60;return [h?qsTr("%1 h").arg(h):"",m?qsTr("%1 m").arg(m):"",s?qsTr("%1 s").arg(s):""].filter(function(v){return v}).join(" ")}
    property var selectedIds: []
    signal showGroups()
    function selectable(row) {
        return row.status==="matched" && endpoints[row.connector] && endpoints[row.connector].available &&
            endpoints[row.connector].sourceMode===0
    }
    function selectedRows() {
        return resolved.screens.filter(function(row){return selectable(row) && selectedIds.indexOf(row.displayId)>=0})
    }
    function toggleSelection(id,checked) {
        selectedIds=checked?selectedIds.concat([id]):selectedIds.filter(function(v){return v!==id})
    }
    property var playbackRequest: null
    readonly property string playbackResult: {
        if (!playbackRequest) return ""
        var request=playbackRequest
        var rows=resolved.screens
        var liveEndpoints=endpoints
        return DisplayStatus.playbackStatus(request.enabled, request.ids.map(function(id) {
            var row=rows.find(function(r){return r.displayId===id && r.status==="matched"})
            return row ? liveEndpoints[row.connector] : null
        }))
    }
    readonly property string playbackMessage: {
        switch (playbackResult) {
        case "linked": return qsTr("Duo playback active on both displays.")
        case "independent": return qsTr("Independent playback enabled on selected displays.")
        case "empty": return qsTr("Duo enabled — no complete eligible wallpaper pairs.")
        case "waiting": return qsTr("Duo enabled — waiting for the companion display or wallpaper scan.")
        case "disconnected": return qsTr("A display is unavailable — playback status cannot be confirmed.")
        case "unavailable": return qsTr("Duo playback unavailable — check the native module.")
        case "applying": return qsTr("Applying playback settings…")
        default: return ""
        }
    }
    readonly property string playbackColour: playbackResult==="linked" || playbackResult==="independent" ? "#a4d8aa"
        : playbackResult==="unavailable" ? "#ffaaaa"
        : playbackResult==="empty" || playbackResult==="disconnected" ? "#f0cc83" : "#c9bfd2"
    function setNotice(message,isError) {
        playbackRequest=null
        notice=message
        noticeError=isError
    }
    function setLinked(enabled) {
        setNotice("",false)
        catalogue.reload()
        discovery.refresh()
        if (catalogue.error) {setNotice(catalogue.error,true);return}
        var rows=selectedRows()
        if (rows.length!==selectedIds.length) {setNotice(qsTr("A selected display is unavailable. Clear the selection and try again."),true);return}
        var error=control.setLinked(rows,enabled)
        if (error) {setNotice(error,true);return}
        playbackRequest={enabled:enabled,ids:rows.map(function(r){return r.displayId})}
    }
    function openSettings(row) {
        catalogue.reload();discovery.refresh()
        var matches=resolved.screens.filter(function(s){return s.displayId===row.displayId && selectable(s)})
        if (catalogue.error || matches.length!==1) {setNotice(catalogue.error || qsTr("Display is unavailable."),true);return}
        var live=matches[0], current=endpoints[live.connector]
        if (current.linked) {setNotice(qsTr("Disable linked playback before editing this display."),true);return}
        settingsDialog.displayId=live.displayId
        settingsDialog.label=live.label
        settingsDialog.original=JSON.stringify(current)
        folderField.text=current.folder || ""
        monitorField.text=current.monitorTag || ""
        companionField.text=current.companionTag || ""
        scanField.checked=current.recursive
        durationField.load(current.seconds||(current.minutes||5)*60)
        settingsDialog.problem=""
        settingsDialog.open()
    }
    QQC.Dialog {
        id: settingsDialog
        title: qsTr("Wallpaper settings — %1").arg(label)
        modal:true; anchors.centerIn:parent; width:Math.min(win.width-32,580)
        property string displayId:""
        property string label:""
        property string original:""
        property string problem:""
        function save() {
            catalogue.reload();discovery.refresh()
            var rows=win.resolved.screens.filter(function(s){return s.displayId===displayId && win.selectable(s)})
            if (catalogue.error || rows.length!==1) {problem=catalogue.error || qsTr("Display is unavailable.");return}
            if (JSON.stringify(win.endpoints[rows[0].connector])!==original) {
                problem=qsTr("Settings changed while this dialog was open. Reopen it before editing.");return
            }
            problem=control.edit(rows[0],{folder:folderField.text.trim(),monitorTag:monitorField.text.trim(),
                companionTag:companionField.text.trim(),recursive:scanField.checked,seconds:durationField.seconds})
            if (!problem) {win.setNotice(qsTr("Wallpaper settings sent to %1.").arg(label),false);close()}
        }
        contentItem: ColumnLayout {
            spacing:8
            QQC.Label {text:qsTr("Local wallpaper folder")}
            RowLayout {
                QQC.TextField {id:folderField;Layout.fillWidth:true}
                QQC.Button {text:qsTr("Browse…");onClicked:folderPicker.open()}
            }
            QQC.CheckBox {id:scanField;text:qsTr("Include subfolders")}
            QQC.Label {text:qsTr("Monitor tag (optional)")}
            QQC.TextField {id:monitorField;Layout.fillWidth:true;placeholderText:qsTr("e.g. 21x9")}
            QQC.Label {text:qsTr("Companion tag (optional)")}
            QQC.TextField {id:companionField;Layout.fillWidth:true;placeholderText:qsTr("Automatic for 21x9 / 16x9")}
            QQC.Label {text:qsTr("Rotation interval")}
            DurationEditor {id:durationField}
            QQC.Label {visible:settingsDialog.problem!=="";text:settingsDialog.problem;color:"#d54b60";wrapMode:Text.WordWrap;Layout.fillWidth:true}
            RowLayout {
                Item {Layout.fillWidth:true}
                QQC.Button {text:qsTr("Cancel");onClicked:settingsDialog.close()}
                QQC.Button {text:qsTr("Apply");onClicked:settingsDialog.save()}
            }
        }
    }
    Dialogs.FolderDialog {id:folderPicker;onAccepted:folderField.text=selectedFolder.toString()}
    property var resolved: {
        // Explicit dependencies: resolve() is a C++ invokable, not a binding.
        var screens = discovery.screens
        var data = catalogue.data
        return discovery.resolve(data.displays || {})
    }
    onVisibleChanged: if (visible) { catalogue.reload(); discovery.refresh(); refreshLiveDisplays() }
    Component.onCompleted:refreshLiveDisplays()
    property string notice: ""
    property bool noticeError: false
    function identify(row) {
        if (!discovery.identify(row.connector, row.label || qsTr("Display %1").arg(row.number)))
            setNotice(qsTr("Could not identify this output. Refresh and try again."),true)
    }
    function openRegistration(row) {
        setNotice("",false)
        catalogue.reload()
        discovery.refresh()
        var live=resolved.screens.filter(function(s){return s.connector===row.connector})
        if (live.length!==1) {setNotice(qsTr("Display changed. Refresh and try again."),true);return}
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
        QQC.Label { text: qsTr("Display Manager"); font.pixelSize: 24; color: "#f5e8ef" }
        QQC.Label {
            text: qsTr("Connected: %1 · Saved: %2").arg(discovery.screens.length).arg(win.resolved.registered.length)
            color: "#e8e0ef"
        }
        QQC.Label {
            text: qsTr("Click a display name to identify it. Register displays to manage their wallpaper settings. Select two compatible local displays to enable duo playback from here.")
            color: "#c9bfd2"; wrapMode: Text.WordWrap; Layout.fillWidth: true
        }
        QQC.Label {
            text: discovery.prioritySource==="kscreen" ? qsTr("Display numbering and primary priority: KDE KScreen")
                : discovery.prioritySource==="loading" ? qsTr("Reading KDE display configuration…")
                : qsTr("KDE display priority unavailable — temporary Qt numbering; primary unknown")
            color: "#c9bfd2"; wrapMode: Text.WordWrap; Layout.fillWidth: true
        }
        QQC.Label { visible: catalogue.error !== ""; text: catalogue.error; color: "#ffaaaa"; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        QQC.Label {
            visible: win.notice !== "" || win.playbackMessage !== ""
            text: win.notice || win.playbackMessage
            color: win.notice ? (win.noticeError ? "#ffaaaa" : "#c9bfd2") : win.playbackColour
            wrapMode: Text.WordWrap; Layout.fillWidth: true
        }
        QQC.ScrollView {
            Layout.fillWidth: true; Layout.fillHeight: true
            contentWidth: availableWidth
            ColumnLayout {
                width: parent.width; spacing: 8
                Repeater {
                    model: win.resolved.screens
                    delegate: Rectangle {
                        required property var modelData
                        id: displayCard
                        property var endpoint: win.endpoints[modelData.connector] || ({})
                        readonly property var playback:win.liveDisplays.find(function(r){return r.id===modelData.displayId})||({})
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
                            RowLayout {
                                Layout.fillWidth:true
                                Image {
                                    source:displayCard.playback.current||""
                                    Layout.preferredWidth:180;Layout.preferredHeight:100
                                    fillMode:Image.PreserveAspectFit;sourceSize.width:360;sourceSize.height:200;asynchronous:true
                                    visible:!!displayCard.playback.current
                                }
                                ColumnLayout {
                                    Layout.fillWidth:true
                                    QQC.Label {text:qsTr("Now displaying");font.bold:true;color:"#f5e8ef"}
                                    QQC.Label {text:displayCard.playback.current?win.imageName(displayCard.playback.current):qsTr("No current wallpaper available");color:"#c9bfd2";Layout.fillWidth:true;elide:Text.ElideMiddle}
                                    QQC.Label {text:qsTr("%1 × %2").arg(modelData.width).arg(modelData.height);color:"#c9bfd2"}
                                    QQC.Label {text:displayCard.playback.playbackLabel||"";visible:!!text;color:"#b486e6";Layout.fillWidth:true;elide:Text.ElideRight}
                                }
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
                            QQC.Label {
                                text: !displayCard.endpoint.available ? qsTr("No unique active Arcane wallpaper instance")
                                    : displayCard.endpoint.sourceMode!==0 ? qsTr("Wallhaven — local settings unavailable")
                                    : displayCard.playback.group ? qsTr("Synchronised · %1").arg(win.period(displayCard.playback.intervalSeconds||300))
                                    : qsTr("%1 · %2 · tag: %3").arg(displayCard.endpoint.linked ? qsTr("Duo (%1)").arg(displayCard.endpoint.linkedStatus || qsTr("waiting")) : qsTr("Independent")).arg(win.period(displayCard.endpoint.seconds||(displayCard.endpoint.minutes||5)*60)).arg(displayCard.endpoint.monitorTag || qsTr("none"))
                                color: displayCard.endpoint.linked && displayCard.endpoint.linkedStatus==="linked" ? "#a4d8aa" : "#d8c2f0"; Layout.fillWidth:true;wrapMode:Text.WordWrap
                            }
                            QQC.Label {
                                visible:displayCard.endpoint.available && displayCard.endpoint.sourceMode===0
                                text:displayCard.endpoint.folder || qsTr("No folder selected")
                                color:"#c9bfd2";Layout.fillWidth:true;elide:Text.ElideMiddle
                            }
                            RowLayout {
                                QQC.CheckBox {
                                    text:qsTr("Select for legacy duo playback")
                                    enabled:win.selectable(modelData)
                                    checked:win.selectedIds.indexOf(modelData.displayId)>=0
                                    onToggled:win.toggleSelection(modelData.displayId,checked)
                                }
                                Item {Layout.fillWidth:true}
                                QQC.Button {
                                    text:qsTr("Wallpaper settings…")
                                    enabled:win.selectable(modelData) && !displayCard.endpoint.linked
                                    onClicked:win.openSettings(modelData)
                                }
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
        QQC.Label {
            text:qsTr("%1 selected · Duo mode currently supports exactly two displays. Disable linking before editing individual settings.").arg(win.selectedIds.length)
            color:"#c9bfd2";wrapMode:Text.WordWrap;Layout.fillWidth:true
        }
        Flow {
            Layout.fillWidth:true;spacing:6
            QQC.Button {text:qsTr("Enable duo");enabled:win.selectedIds.length===2 && win.selectedRows().length===2;onClicked:win.setLinked(true)}
            QQC.Button {text:qsTr("Disable duo");enabled:win.selectedIds.length>0 && win.selectedRows().length===win.selectedIds.length;onClicked:win.setLinked(false)}
            QQC.Button {text:qsTr("Clear selection");enabled:win.selectedIds.length>0;onClicked:win.selectedIds=[]}
        }
        RowLayout {
            QQC.Button {text:qsTr("Rotation groups…");onClicked:win.showGroups()}
            QQC.Button { text: qsTr("Refresh"); onClicked: {catalogue.reload(); discovery.refresh()} }
            Item { Layout.fillWidth: true }
            QQC.Button { text: qsTr("Close"); onClicked:win.returnToLibrary() }
        }
    }
}
