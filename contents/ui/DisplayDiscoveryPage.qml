import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Dialogs as Dialogs
import Arcane.Wallpaper.Native 1.0 as Native
import "displayStatus.js" as DisplayStatus
import "monitorMatrix.js" as Matrix

Item {
    id:win
    signal returnToLibrary()
    property bool embedded:false
    property bool expertControls:false
    readonly property bool registrationWarning:resolved.registered.some(function(r){return r.status!=="connected"})||desktopScreens.some(function(s){return !s.displayId})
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
    function aspect(w,h){if(!w||!h)return qsTr("Unknown aspect");var a=w,b=h;while(b){var r=a%b;a=b;b=r}return (w/a)+":"+(h/a)}
    function period(seconds){var h=Math.floor(seconds/3600),m=Math.floor(seconds%3600/60),s=seconds%60;return [h?qsTr("%1 h").arg(h):"",m?qsTr("%1 m").arg(m):"",s?qsTr("%1 s").arg(s):""].filter(function(v){return v}).join(" ")}
    property var selectedIds: []
    property string inspectedScreen:""
    property bool detailsExpanded:false
    readonly property bool scrollingTooltips:tooltipScrollGuard.suspended
    ScrollTooltipGuard {id:tooltipScrollGuard;viewport:displayScroll.contentItem}
    function tooltipAllowed(item,point){return tooltipScrollGuard.allows(item,point)}
    readonly property string displayCount:qsTr("%1 connected · %2 ready").arg(desktopScreens.length).arg(desktopScreens.filter(function(row){return row.status==="matched"&&!!row.displayId}).length)
    readonly property real typographyScale:Math.max(1,Math.min(1.35,1+(displayContent.width-920)/2400))
    function playbackSourceLabel(value){
        var label=String(value||"")
        var parts=label.split(" — ")
        return parts.length===2&&parts[0].trim()===parts[1].trim()?parts[0].trim():label
    }
    function displayPlaybackLabel(row){
        if(row.syncActive&&!expertControls)return row.playbackCollectionName||qsTr("All Compatible Scenes")
        return playbackSourceLabel(row.playbackLabel)
    }
    component DisplayFact: ColumnLayout {
        id:fact
        property string label:""
        property string value:""
        property color valueColor:Native.Appearance.colors.text
        Layout.fillWidth:true;Layout.preferredWidth:1;Layout.minimumWidth:0;Layout.minimumHeight:42*win.typographyScale
        spacing:3
        QQC.Label {text:fact.label;color:Native.Appearance.colors.muted;font.pixelSize:Math.round(13*win.typographyScale);Layout.fillWidth:true;elide:Text.ElideRight}
        QQC.Label {
            id:factValue
            text:fact.value;color:fact.valueColor;font.pixelSize:Math.round(17*win.typographyScale);font.weight:Font.Medium
            Layout.fillWidth:true;wrapMode:Text.Wrap;maximumLineCount:2;elide:Text.ElideMiddle
            QQC.ToolTip.visible:factHover.hovered&&truncated&&win.tooltipAllowed(factValue,factHover.point.position);QQC.ToolTip.delay:600;QQC.ToolTip.text:text
            HoverHandler {id:factHover}
        }
    }
    onEffectiveInspectedChanged:detailsExpanded=false
    readonly property var desktopScreens:Matrix.screenGeometry(resolved.screens)
    readonly property string effectiveInspected:desktopScreens.some(function(s){return s.id===inspectedScreen})?inspectedScreen:(desktopScreens[0]||{}).id||""
    function screenRow(id){
        var screen=desktopScreens.find(function(s){return s.id===id})
        return screen?resolved.screens[screen.sourceIndex]:null
    }
    function openDisplayActions(id,anchor){
        var row=screenRow(id)
        if(!row)return
        inspectedScreen=id
        displayActions.screenId=id
        displayActions.identity=JSON.stringify([row.connector,row.displayId,row.hardwareKey,row.portKey,row.status])
        if(anchor)displayActions.popup(anchor,0,anchor.height)
        else displayActions.popup()
    }
    QQC.Menu {
        id:displayActions
        objectName:"displayActionsMenu"
        property string screenId:""
        property string identity:""
        readonly property var row:win.screenRow(screenId)
        readonly property bool valid:!!row&&identity===JSON.stringify([row.connector,row.displayId,row.hardwareKey,row.portKey,row.status])
        readonly property var endpoint:valid?(win.endpoints[row.connector]||({})):({})
        QQC.MenuItem {
            objectName:"identifyDisplayAction"
            text:qsTr("Identify");icon.name:"video-display"
            enabled:displayActions.valid&&!!displayActions.row.uniqueConnector
            onTriggered:if(displayActions.valid)win.identify(displayActions.row)
        }
        QQC.MenuItem {
            objectName:"configureDisplayAction"
            text:qsTr("Configure…");icon.name:"configure"
            enabled:displayActions.valid&&!!win.selectable(displayActions.row)&&!displayActions.endpoint.linked
            onTriggered:if(displayActions.valid)win.openSettings(displayActions.row)
        }
        QQC.MenuItem {
            objectName:"renameDisplayAction"
            text:displayActions.valid&&displayActions.row.status==="matched"?qsTr("Rename"):qsTr("Remember display…")
            icon.name:displayActions.valid&&displayActions.row.status==="matched"?"edit-rename":"list-add"
            enabled:displayActions.valid&&!!displayActions.row.uniqueConnector&&(displayActions.row.status==="matched"||!!displayActions.row.uniqueHardware||!!displayActions.row.portKey)
            onTriggered:if(displayActions.valid)win.openRegistration(displayActions.row)
        }
        QQC.MenuItem {
            objectName:"monitorTagsAction"
            text:qsTr("Monitor Tags…");icon.name:"tag"
            enabled:displayActions.valid&&win.canEditTags(displayActions.row)
            onTriggered:if(displayActions.valid)win.openMonitorTags(displayActions.row)
        }
        QQC.MenuSeparator {}
        QQC.MenuItem {
            objectName:"advancedDisplayAction"
            text:qsTr("Advanced Details")
            checkable:true;checked:win.detailsExpanded&&win.effectiveInspected===displayActions.screenId
            enabled:displayActions.valid
            onTriggered:if(displayActions.valid){win.inspectedScreen=displayActions.screenId;win.detailsExpanded=checked}
        }
    }
    readonly property var desktopImages:{var result={};desktopScreens.forEach(function(s){var live=liveDisplays.find(function(r){return r.id===s.displayId});if(live&&live.current)result[s.id]=live.current});return result}
    readonly property var legacyRows:resolved.screens.filter(function(row){return selectable(row)&&!!endpoints[row.connector].linked})
    signal showGroups()
    function selectable(row) {
        return row.status==="matched" && endpoints[row.connector] && endpoints[row.connector].available &&
            endpoints[row.connector].sourceMode===0
    }
    function selectedRows() {
        return resolved.screens.filter(function(row){return selectable(row) && selectedIds.indexOf(row.displayId)>=0})
    }
    function requestLegacyExit(){
        if(!legacyRows.length)return
        legacyExit.ids=legacyRows.map(function(row){return row.displayId})
        legacyExit.open()
    }
    QQC.Dialog {
        id:legacyExit;title:qsTr("Retire legacy duo playback?");modal:true;anchors.centerIn:parent
        width:Math.min(win.width-32,480)
        property var ids:[]
        standardButtons:QQC.Dialog.Yes|QQC.Dialog.No
        contentItem:QQC.Label {
            text:qsTr("Return the connected legacy displays to independent rotation. Saved wallpapers, assignments and collections are retained. Set up coordinated rotation in Playback afterwards. If a legacy peer is offline, disable it when it returns.")
            wrapMode:Text.WordWrap
        }
        onAccepted:{win.selectedIds=ids.slice();win.disableLegacy()}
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
    readonly property string playbackColour: playbackResult==="linked" || playbackResult==="independent" ? Native.Appearance.colors.success
        : playbackResult==="unavailable" ? Native.Appearance.colors.danger
        : playbackResult==="empty" || playbackResult==="disconnected" ? Native.Appearance.colors.warning : Native.Appearance.colors.muted
    function setNotice(message,isError) {
        playbackRequest=null
        notice=message
        noticeError=isError
    }
    function disableLegacy() {
        setNotice("",false)
        catalogue.reload()
        discovery.refresh()
        if (catalogue.error) {setNotice(catalogue.error,true);return}
        var rows=selectedRows()
        if (rows.length!==selectedIds.length) {setNotice(qsTr("A selected display is unavailable. Clear the selection and try again."),true);return}
        var error=control.setLinked(rows,false)
        if (error) {setNotice(error,true);return}
        playbackRequest={enabled:false,ids:rows.map(function(r){return r.displayId})}
        selectedIds=[]
    }
    function canEditTags(row) {
        var endpoint=row&&(endpoints[row.connector]||{})
        return !!(row&&row.status==="matched"&&endpoint.available&&!endpoint.linked)
    }
    function openMonitorTags(row) {
        catalogue.reload();discovery.refresh()
        var matches=resolved.screens.filter(function(s){return s.displayId===row.displayId&&canEditTags(s)})
        if(catalogue.error||matches.length!==1){setNotice(catalogue.error||qsTr("Display is unavailable or using legacy Duo playback."),true);return}
        var live=matches[0],current=endpoints[live.connector]
        tagsDialog.displayId=live.displayId
        tagsDialog.label=live.label
        tagsDialog.original=JSON.stringify([current.monitorTag||"",current.companionTag||""])
        tagMonitorField.text=current.monitorTag||""
        tagCompanionField.text=current.companionTag||""
        tagsDialog.problem=""
        tagsDialog.open()
    }
    QQC.Dialog {
        id:tagsDialog
        objectName:"monitorTagsDialog"
        title:qsTr("Monitor Tags — %1").arg(label)
        modal:true;anchors.centerIn:parent;width:Math.min(win.width-32,460)
        property string displayId:""
        property string label:""
        property string original:""
        property string problem:""
        function save(){
            catalogue.reload();discovery.refresh()
            var rows=win.resolved.screens.filter(function(s){return s.displayId===displayId&&win.canEditTags(s)})
            if(catalogue.error||rows.length!==1){problem=catalogue.error||qsTr("Display is unavailable or using legacy Duo playback.");return}
            var current=win.endpoints[rows[0].connector]
            if(JSON.stringify([current.monitorTag||"",current.companionTag||""])!==original){
                problem=qsTr("Tags changed while this dialog was open. Reopen it before editing.");return
            }
            problem=control.edit(rows[0],{monitorTag:tagMonitorField.text.trim(),companionTag:tagCompanionField.text.trim()})
            if(!problem){win.setNotice(qsTr("Monitor tags saved for %1.").arg(label),false);close()}
        }
        contentItem:ColumnLayout {
            spacing:8
            QQC.Label {text:qsTr("Monitor Tag (Optional)")}
            ArcaneTextField {id:tagMonitorField;objectName:"monitorTagField";Layout.fillWidth:true;placeholderText:qsTr("e.g. 21x9")}
            QQC.Label {text:qsTr("Companion Tag (Optional)")}
            ArcaneTextField {id:tagCompanionField;objectName:"companionTagField";Layout.fillWidth:true;placeholderText:qsTr("Automatic for 21x9 / 16x9")}
            QQC.Label {text:qsTr("Tags identify artwork intended for this display. Leave blank for automatic aspect-ratio matching in scene discovery.");wrapMode:Text.WordWrap;Layout.fillWidth:true;color:Native.Appearance.colors.muted}
            QQC.Label {visible:tagsDialog.problem!=="";text:tagsDialog.problem;color:Native.Appearance.colors.danger;wrapMode:Text.WordWrap;Layout.fillWidth:true}
            RowLayout {
                Item {Layout.fillWidth:true}
                ArcaneButton {text:qsTr("Cancel");onClicked:tagsDialog.close()}
                ArcaneButton {objectName:"applyMonitorTags";text:qsTr("Apply");onClicked:tagsDialog.save()}
            }
        }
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
        scanField.checked=current.recursive
        durationField.load(current.seconds||(current.minutes||5)*60)
        settingsDialog.problem=""
        settingsDialog.open()
    }
    QQC.Dialog {
        id: settingsDialog
        title: qsTr("Wallpaper Settings — %1").arg(label)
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
            var current=win.endpoints[rows[0].connector]
            problem=control.edit(rows[0],{folder:folderField.text.trim(),monitorTag:current.monitorTag||"",
                companionTag:current.companionTag||"",recursive:scanField.checked,seconds:durationField.seconds})
            if (!problem) {win.setNotice(qsTr("Wallpaper settings sent to %1.").arg(label),false);close()}
        }
        contentItem: ColumnLayout {
            spacing:8
            QQC.Label {text:qsTr("Local Wallpaper Folder")}
            RowLayout {
                ArcaneTextField {id:folderField;Layout.fillWidth:true}
                ArcaneButton {text:qsTr("Browse…");onClicked:folderPicker.open()}
            }
            ArcaneCheckBox {id:scanField;text:qsTr("Include Subfolders")}
            QQC.Label {text:qsTr("Rotation Interval")}
            DurationEditor {id:durationField}
            QQC.Label {visible:settingsDialog.problem!=="";text:settingsDialog.problem;color:Native.Appearance.colors.danger;wrapMode:Text.WordWrap;Layout.fillWidth:true}
            RowLayout {
                Item {Layout.fillWidth:true}
                ArcaneButton {text:qsTr("Cancel");onClicked:settingsDialog.close()}
                ArcaneButton {text:qsTr("Apply");onClicked:settingsDialog.save()}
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
    function refresh(){catalogue.reload();discovery.refresh();refreshLiveDisplays()}
    onVisibleChanged: if (visible) refresh()
    Timer {interval:2000;repeat:true;running:win.visible;onTriggered:{catalogue.reload();win.refreshLiveDisplays()}}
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
        registration.choices=[{id:"",label:qsTr("Create New Registration")}].concat(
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
            ArcaneComboBox {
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
            QQC.Label {text: qsTr("Permanent Display Name")}
            ArcaneTextField {id: nameField; Layout.fillWidth: true}
            QQC.Label {
                visible: !registration.renameOnly && !registration.target.uniqueHardware
                text: qsTr("No unique serial number. This registration will follow the connector and model, not the physical panel if identical monitors swap ports.")
                wrapMode: Text.WordWrap; Layout.fillWidth: true
            }
            ArcaneCheckBox {
                id: consent
                visible: !registration.renameOnly && !registration.target.uniqueHardware
                text: qsTr("Remember This Connector and Model")
                Layout.fillWidth: true
            }
            QQC.Label {visible: registration.problem!=="";text: registration.problem;color:Native.Appearance.colors.danger;wrapMode: Text.WordWrap;Layout.fillWidth:true}
            RowLayout {
                ArcaneButton {text:qsTr("Identify");onClicked:win.identify(registration.target)}
                Item {Layout.fillWidth:true}
                ArcaneButton {text:qsTr("Cancel");onClicked:registration.close()}
                ArcaneButton {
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
        anchors.fill: parent; anchors.margins: 12; spacing: 10
        RowLayout {
            visible:!win.embedded;Layout.fillWidth:true;Layout.maximumWidth:920;Layout.alignment:Qt.AlignHCenter
            QQC.Label {text:qsTr("Displays");font.pixelSize:22;font.bold:true;color:Native.Appearance.colors.text}
            Item {Layout.fillWidth:true}
            ArcaneToolButton {text:qsTr("Refresh Displays");icon.name:"view-refresh";onClicked:win.refresh()}
        }
        RowLayout {
            visible:!win.embedded;Layout.fillWidth:true;Layout.maximumWidth:920;Layout.alignment:Qt.AlignHCenter
            QQC.Label {text:qsTr("Manage display identities and wallpaper settings.");color:Native.Appearance.colors.muted;wrapMode:Text.WordWrap;Layout.fillWidth:true}
            ArcaneButton {text:qsTr("Advanced Playback…");icon.name:"media-playback-start";onClicked:win.showGroups()}
        }
        QQC.Label { visible: catalogue.error !== ""; text: catalogue.error; color: Native.Appearance.colors.danger; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        QQC.Label {
            visible: win.notice !== "" || win.playbackMessage !== ""
            text: win.notice || win.playbackMessage
            color: win.notice ? (win.noticeError ? Native.Appearance.colors.danger : Native.Appearance.colors.muted) : win.playbackColour
            wrapMode: Text.WordWrap; Layout.fillWidth: true
        }
        QQC.ScrollView {
            id:displayScroll
            objectName:"displayWorkspaceScroll"
            Layout.fillWidth:true;Layout.fillHeight:true
            contentWidth:availableWidth
            contentHeight:displayContent.implicitHeight+4
            QQC.ScrollBar.horizontal.policy:QQC.ScrollBar.AlwaysOff
            QQC.ScrollBar.vertical.policy:QQC.ScrollBar.AsNeeded
            Item {
                width:displayScroll.availableWidth
                height:displayContent.implicitHeight+4
            ColumnLayout {
                id:displayContent
                objectName:"displayContent"
                width:Math.min(Math.max(920,Math.min(parent.width*0.72,displayScroll.availableHeight*2.65)),Math.max(1,parent.width-16))
                anchors.horizontalCenter:parent.horizontalCenter
                y:2;height:implicitHeight;spacing:6
                DesktopLayoutPreview {
                    id:desktopPreview
                    objectName:"displaysDesktopArrangement"
                    Layout.fillWidth:true
                    Layout.preferredHeight:Math.max(115,Math.min(displayContent.width<=920?340:displayScroll.availableHeight*0.58,displayScroll.availableHeight*(displayContent.width<=920?0.46:0.58),(displayContent.width-16)*bounds.height/bounds.width+(win.expertControls?64:18)+(unknown.length?44:0)))
                    displays:win.desktopScreens;members:win.desktopImages
                    heading:win.expertControls?qsTr("Desktop Arrangement"):"";headingDetail:win.expertControls||win.registrationWarning?win.displayCount:""
                    showCropHint:win.expertControls
                    showResolution:true;labelPixelSize:Math.round(13*win.typographyScale);previewImageWidth:1200;previewImageHeight:700
                    interactive:true;contextActions:true;flat:true;selectedId:win.effectiveInspected
                    tooltipsSuspended:win.scrollingTooltips;tooltipViewport:displayScroll.contentItem
                    onDisplaySelected:function(id){win.inspectedScreen=id}
                    onDisplayContextRequested:function(id){win.openDisplayActions(id,null)}
                }
                Repeater {
                    model: win.resolved.screens
                    delegate: Rectangle {
                        required property var modelData
                        id: displayCard
                        required property int index
                        visible:!!win.desktopScreens[index]&&win.desktopScreens[index].id===win.effectiveInspected
                        property var endpoint: win.endpoints[modelData.connector] || ({})
                        readonly property var playback:win.liveDisplays.find(function(r){return r.id===modelData.displayId})||({})
                        objectName:"displaySummary_"+(win.desktopScreens[index]||{}).id
                        readonly property int intervalSeconds:playback.intervalSeconds||endpoint.seconds||(endpoint.minutes||0)*60
                        readonly property string stateLabel:!endpoint.available?qsTr("Unavailable"):playback.paused?qsTr("Paused"):playback.timerRunning?qsTr("Rotating"):qsTr("Not advancing")
                        Layout.fillWidth:true;implicitHeight:liveColumn.implicitHeight+16
                        color:"transparent"
                        ColumnLayout {
                            id:liveColumn
                            anchors.fill:parent;anchors.margins:8;spacing:Math.round(12*win.typographyScale)
                            RowLayout {
                                Layout.fillWidth:true;spacing:5
                                QQC.Label {
                                    objectName:"selectedDisplayName_"+(win.desktopScreens[displayCard.index]||{}).id
                                    text:(modelData.label||qsTr("Display %1").arg(modelData.number))+(modelData.primary?qsTr(" · Primary"):"")
                                    font.pixelSize:Math.round(23*win.typographyScale);font.bold:true;color:Native.Appearance.colors.text
                                    Layout.maximumWidth:Math.max(80,liveColumn.width-160);elide:Text.ElideRight
                                }
                                ArcaneToolButton {
                                    id:moreButton
                                    objectName:"displayMore_"+(win.desktopScreens[displayCard.index]||{}).id
                                    text:qsTr("Display Actions")
                                    icon.name:"view-more-symbolic";display:QQC.AbstractButton.IconOnly
                                    Accessible.name:text
                                    QQC.ToolTip.visible:hovered&&win.tooltipAllowed(moreButton,Qt.point(width/2,height/2));QQC.ToolTip.delay:600;QQC.ToolTip.text:text
                                    onClicked:win.openDisplayActions(win.effectiveInspected,moreButton)
                                }
                                Item {Layout.fillWidth:true}
                                Rectangle {
                                    Layout.preferredWidth:7;Layout.preferredHeight:7;radius:4
                                    color:displayCard.endpoint.available&&displayCard.playback.timerRunning&&!displayCard.playback.paused?Native.Appearance.colors.success:Native.Appearance.colors.muted
                                }
                                QQC.Label {
                                    text:displayCard.stateLabel;font.pixelSize:Math.round(13*win.typographyScale)
                                    color:displayCard.endpoint.available&&displayCard.playback.timerRunning&&!displayCard.playback.paused?Native.Appearance.colors.success:Native.Appearance.colors.muted
                                }
                            }
                            Rectangle {Layout.fillWidth:true;Layout.preferredHeight:1;color:Native.Appearance.colors.border}
                            GridLayout {
                                objectName:"displayFacts_"+(win.desktopScreens[displayCard.index]||{}).id
                                Layout.fillWidth:true;columns:2;columnSpacing:24;rowSpacing:Math.round(9*win.typographyScale)
                                DisplayFact {
                                    label:qsTr("Resolution")
                                    value:modelData.width>0&&modelData.height>0?qsTr("%1 × %2").arg(modelData.width).arg(modelData.height):qsTr("Unknown")
                                }
                                DisplayFact {label:qsTr("Aspect Ratio");value:win.aspect(modelData.width,modelData.height)}
                                DisplayFact {
                                    label:qsTr("Playing")
                                    value:win.displayPlaybackLabel(displayCard.playback)||qsTr("No Active Playback Source")
                                    valueColor:Native.Appearance.colors.accentText
                                }
                                DisplayFact {
                                    label:qsTr("Rotation Interval")
                                    value:displayCard.endpoint.available&&displayCard.intervalSeconds>0?win.period(displayCard.intervalSeconds):qsTr("Unavailable")
                                }
                                DisplayFact {
                                    label:displayCard.playback.syncActive&&displayCard.playback.playbackSceneName&&!win.expertControls?qsTr("Current Scene"):qsTr("Current Wallpaper")
                                    value:displayCard.playback.syncActive&&displayCard.playback.playbackSceneName&&!win.expertControls?displayCard.playback.playbackSceneName:displayCard.playback.current?win.imageName(displayCard.playback.current):qsTr("No Current Wallpaper")
                                }
                                DisplayFact {
                                    label:qsTr("Playback Mode")
                                    value:!displayCard.endpoint.available?qsTr("Unavailable"):displayCard.playback.syncActive?qsTr("Multi-Monitor"):displayCard.endpoint.linked?qsTr("Legacy Duo"):qsTr("Single Monitor")
                                }
                            }
                            Rectangle {Layout.fillWidth:true;Layout.preferredHeight:1;color:Native.Appearance.colors.border}
                            ArcaneToolButton {
                                objectName:"advancedDetailsToggle_"+(win.desktopScreens[displayCard.index]||{}).id
                                text:qsTr("Advanced Details")
                                icon.name:win.detailsExpanded?"go-down":"go-next"
                                checkable:true;checked:win.detailsExpanded
                                onClicked:win.detailsExpanded=checked
                            }
                            GridLayout {
                                objectName:"advancedDetails_"+(win.desktopScreens[displayCard.index]||{}).id
                                visible:win.detailsExpanded&&displayCard.visible;Layout.fillWidth:true
                                columns:width>=560?2:1;columnSpacing:20;rowSpacing:5
                                DisplayFact {label:qsTr("Connector");value:modelData.connector||qsTr("Unknown")}
                                DisplayFact {label:qsTr("KDE Priority");value:modelData.priorityKnown?String(modelData.priority):qsTr("Unknown")}
                                DisplayFact {label:qsTr("Hardware");value:[modelData.manufacturer,modelData.model].filter(function(v){return v}).join(" ")||qsTr("Unknown Hardware")}
                                DisplayFact {label:qsTr("Serial Number");value:modelData.serial||qsTr("Unavailable")}
                                DisplayFact {label:qsTr("Position");value:"("+modelData.x+", "+modelData.y+")"}
                                DisplayFact {label:qsTr("Scale");value:String(modelData.scale)}
                                DisplayFact {Layout.columnSpan:parent.columns;label:qsTr("Display UUID");value:modelData.outputUuid||qsTr("Unavailable")}
                                QQC.Label {
                                    Layout.columnSpan:parent.columns
                                    text:modelData.status==="matched"?(modelData.matchMethod==="port"?qsTr("Recognised by confirmed connector and model"):qsTr("Recognised by hardware identity")):modelData.status==="ambiguous"?qsTr("Ambiguous identity — confirmation required"):qsTr("Registration required")
                                    color:modelData.status==="matched"?Native.Appearance.colors.success:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap
                                }
                                QQC.Label {Layout.columnSpan:parent.columns;visible:!!displayCard.endpoint.available&&displayCard.endpoint.sourceMode===0;text:qsTr("Fallback folder: %1 · tag: %2").arg(displayCard.endpoint.folder||qsTr("None")).arg(displayCard.endpoint.monitorTag||qsTr("None"));color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                            }
                        }
                    }
                }
                QQC.Label {visible:win.resolved.registered.some(function(r){return r.status!=="connected"});text:qsTr("Other Saved Displays");color:Native.Appearance.colors.text;font.bold:true}
                Repeater {
                    model: win.resolved.registered.filter(function(r){return r.status!=="connected"})
                    delegate: QQC.Label {
                        required property var modelData
                        objectName:"savedDisplay_"+modelData.displayId
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: modelData.label + " · " + (modelData.status === "connected" ? qsTr("Connected") : modelData.status === "ambiguous" ? qsTr("Needs confirmation") : qsTr("Offline — retained"))
                        color: Native.Appearance.colors.text
                    }
                }
            }
            }
        }
        Rectangle {
            visible:win.legacyRows.length>0;Layout.fillWidth:true;Layout.maximumWidth:920;Layout.alignment:Qt.AlignHCenter
            implicitHeight:legacyContent.implicitHeight+20;radius:6;color:Native.Appearance.colors.panel;border.color:Native.Appearance.colors.warning
            ColumnLayout {
                id:legacyContent;anchors.fill:parent;anchors.margins:10;spacing:6
                QQC.Label {text:qsTr("Legacy playback detected");font.bold:true;color:Native.Appearance.colors.warning}
                QQC.Label {text:qsTr("Legacy duo is retired for new configurations. Disable it on connected displays before starting modern synchronised playback.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                ArcaneButton {text:qsTr("Return Legacy Displays to Independent Playback…");objectName:"disableLegacyPlayback";onClicked:win.requestLegacyExit()}
            }
        }
        RowLayout {
            visible:!win.embedded
            Item { Layout.fillWidth: true }
            ArcaneButton { visible:!win.embedded;text: qsTr("Close"); onClicked:win.returnToLibrary() }
        }
    }
}
