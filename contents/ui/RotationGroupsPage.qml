import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import Arcane.Wallpaper.Native 1.0 as Native

Item {
    id:win
    signal returnToLibrary()
    Native.WallpaperCatalogue {id:catalogue}
    Native.DisplayControl {id:control}
    readonly property var groups:catalogue.data.rotationGroups||({})
    readonly property var registered:catalogue.data.displays||({})
    readonly property var sets:catalogue.data.sets||({})
    readonly property var collections:catalogue.data.collections||({})
    property string collectionId:""
    readonly property var collectionChoices:[{id:"",label:qsTr("All compatible sets")}].concat(Object.keys(collections).sort(function(a,b){return collections[a].name.localeCompare(collections[b].name)||a.localeCompare(b)}).map(function(id){return {id:id,label:collections[id].name}}))
    readonly property var groupList:Object.keys(groups).map(function(id){return {id:id,label:groups[id].name}}).sort(function(a,b){return a.label.localeCompare(b.label)||a.id.localeCompare(b.id)})
    property var live:[]
    property var runtimeState:({})
    property var chosen:[]
    property string editId:""
    property var original:({})
    property string notice:""
    property bool problem:false
    readonly property bool dirty:signature(nameField.text,chosen,duration.seconds,collectionId)!==signature(original.name||"",original.members||[],original.seconds||(original.minutes||5)*60,original.collectionId||"")
    readonly property int matchingSets:Object.keys(sets).filter(function(id){
        return (!collectionId || (collections[collectionId] && Array.prototype.indexOf.call(collections[collectionId].sets||[],id)>=0)) && JSON.stringify(Object.keys(sets[id].members||{}).sort())===JSON.stringify(chosen.slice().sort())
    }).length
    function signature(name,ids,period,collection){return JSON.stringify([name.trim(),Array.prototype.slice.call(ids).sort(),period,collection])}
    function refresh() {
        catalogue.reload()
        var next=control.libraryDisplays(registered)
        if(JSON.stringify(next)!==JSON.stringify(live))live=next
        var state=editId?control.rotationGroupState(editId):({})
        if(JSON.stringify(state)!==JSON.stringify(runtimeState))runtimeState=state
    }
    function load(id) {
        editId=groups[id]?id:""
        original=editId?JSON.parse(JSON.stringify(groups[id])):({})
        chosen=Array.prototype.slice.call(original.members||[])
        nameField.text=original.name||""
        duration.load(original.seconds||(original.minutes||5)*60)
        collectionId=original.collectionId||""
        groupChoice.currentIndex=groupList.findIndex(function(r){return r.id===editId})
        notice="";problem=false
        runtimeState=editId?control.rotationGroupState(editId):({})
    }
    function requestLoad(id) {
        if(dirty){discard.pendingId=id;discard.open();return}
        load(id)
    }
    function owner(id) {
        return Object.keys(groups).find(function(g){return g!==editId && Array.prototype.indexOf.call(groups[g].members,id)>=0})||""
    }
    function displayStatus(id) {
        var row=live.find(function(d){return d.id===id})
        return row && row.available?(!row.local||row.linked?qsTr("Incompatible playback mode"):qsTr("Available")):qsTr("Offline / unavailable")
    }
    function toggle(id,value) {
        if(value && chosen.indexOf(id)<0)chosen=chosen.concat([id])
        else if(!value)chosen=chosen.filter(function(d){return d!==id})
    }
    function save() {
        var id=catalogue.saveRotationGroupDuration(editId,original,nameField.text,chosen,duration.seconds,collectionId)
        if(!id){notice=catalogue.error;problem=true;return}
        refresh();load(id);notice=qsTr("Group configuration saved.")
    }
    function setEnabled(value) {
        var error=control.enableRotationGroup(editId,original,value)
        if(error){notice=error;problem=true;return}
        refresh();load(editId)
        notice=value?qsTr("Group enabled."):qsTr("Independent playback restored.")
    }
    function command(action) {
        var error=control.rotationCommand(editId,action,"")
        if(error){notice=error;problem=true}
        else {notice="";problem=false}
        refresh()
    }
    function remove() {
        if(!catalogue.removeRotationGroup(editId,original)){notice=catalogue.error;problem=true;return}
        refresh();load("");notice=qsTr("Group removed. Wallpaper sets and display registrations are unchanged.")
    }
    onVisibleChanged:if(visible)refresh()
    Timer {interval:2000;repeat:true;running:win.visible;onTriggered:win.refresh()}
    QQC.Dialog {
        id:discard;title:qsTr("Discard unsaved changes?");modal:true;anchors.centerIn:parent
        property string pendingId:""
        standardButtons:QQC.Dialog.Yes|QQC.Dialog.No
        onAccepted:win.load(pendingId)
        onRejected:groupChoice.currentIndex=win.groupList.findIndex(function(r){return r.id===win.editId})
        QQC.Label {text:qsTr("Unsaved group edits will be lost.")}
    }
    QQC.Dialog {
        id:confirmDelete;title:qsTr("Remove rotation group?");modal:true;anchors.centerIn:parent
        standardButtons:QQC.Dialog.Yes|QQC.Dialog.No
        onAccepted:win.remove()
        QQC.Label {text:qsTr("Only the group configuration will be removed.")}
    }
    ColumnLayout {
        anchors.fill:parent;anchors.margins:16;spacing:10
        QQC.Label {text:qsTr("Rotation groups");font.pixelSize:22;font.bold:true;color:"#f5e8ef"}
        QQC.Label {text:qsTr("Configure and control saved wallpaper sets that rotate together.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
        RowLayout {
            Layout.fillWidth:true
            QQC.ComboBox {
                id:groupChoice;Layout.fillWidth:true;model:win.groupList;textRole:"label"
                currentIndex:-1;displayText:currentIndex>=0?currentText:qsTr("Choose a saved group")
                onActivated:{var row=win.groupList[currentIndex];if(row)win.requestLoad(row.id)}
            }
            QQC.Button {text:qsTr("New");onClicked:win.requestLoad("")}
            QQC.Button {text:qsTr("Reload");onClicked:{win.refresh();win.requestLoad(win.editId)}}
            QQC.Button {text:qsTr("Remove…");enabled:win.editId!==""&&!win.dirty;onClicked:confirmDelete.open()}
        }
        RowLayout {
            QQC.Label {text:qsTr("Name");color:"#f5e8ef"}
            QQC.TextField {id:nameField;Layout.fillWidth:true;placeholderText:qsTr("e.g. Main desktop")}
        }
        RowLayout {
            Layout.fillWidth:true
            QQC.Label {text:qsTr("Rotation interval");color:"#f5e8ef"}
            DurationEditor {id:duration}
        }
        RowLayout {
            Layout.fillWidth:true
            QQC.Label {text:qsTr("Playback collection");color:"#f5e8ef"}
            QQC.ComboBox {
                id:collectionChoice;Layout.fillWidth:true;model:win.collectionChoices;textRole:"label"
                currentIndex:win.collectionChoices.findIndex(function(r){return r.id===win.collectionId})
                onActivated:{var choice=win.collectionChoices[currentIndex];if(choice)win.collectionId=choice.id}
            }
        }
        QQC.Label {text:qsTr("Group members");font.bold:true;color:"#f5e8ef"}
        ListView {
            id:displayList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:4
            model:Object.keys(win.registered).sort(function(a,b){return win.registered[a].label.localeCompare(win.registered[b].label)})
            QQC.ScrollBar.vertical:QQC.ScrollBar {}
            delegate:Rectangle {
                id:member;required property string modelData
                readonly property string reservedBy:win.owner(modelData)
                width:Math.max(1,displayList.width-12);height:52;radius:5;color:"#25202e"
                RowLayout {
                    anchors.fill:parent;anchors.margins:8
                    ArcaneCheckBox {
                        checked:win.chosen.indexOf(member.modelData)>=0
                        enabled:!member.reservedBy && !win.original.enabled
                        onToggled:win.toggle(member.modelData,checked)
                    }
                    ColumnLayout {
                        Layout.fillWidth:true;spacing:0
                        QQC.Label {text:win.registered[member.modelData]?win.registered[member.modelData].label:"";color:"#f5e8ef";Layout.fillWidth:true;elide:Text.ElideRight}
                        QQC.Label {text:member.reservedBy&&win.groups[member.reservedBy]?qsTr("In group: %1").arg(win.groups[member.reservedBy].name):win.displayStatus(member.modelData);color:"#c9bfd2";Layout.fillWidth:true;elide:Text.ElideRight;font.pixelSize:11}
                    }
                }
            }
        }
        QQC.Label {text:qsTr("%1 displays · %2 matching saved sets").arg(win.chosen.length).arg(win.matchingSets);color:win.matchingSets?"#a4d8aa":"#f0cc83"}
        QQC.Label {text:qsTr("Only sets in the chosen collection with exactly these display members qualify. Individual wallpapers are ignored. Offline displays retain membership.");color:"#c9bfd2";wrapMode:Text.WordWrap;Layout.fillWidth:true}
        Rectangle {
            visible:win.editId!==""
            Layout.fillWidth:true;Layout.preferredHeight:playbackInfo.implicitHeight+20
            radius:6;color:"#25202e"
            ColumnLayout {
                id:playbackInfo
                anchors.fill:parent;anchors.margins:10;spacing:5
                QQC.Label {
                    text:!win.runtimeState.enabled?qsTr("Disabled — independent playback"):!win.runtimeState.count?qsTr("Enabled — no readable complete sets"):win.runtimeState.paused?qsTr("Paused"):qsTr("Rotating saved sets")
                    color:!win.runtimeState.enabled?"#c9bfd2":!win.runtimeState.count?"#f0cc83":"#a4d8aa";font.bold:true;Layout.fillWidth:true;wrapMode:Text.WordWrap
                }
                QQC.Label {visible:!!win.runtimeState.enabled;text:qsTr("Source: %1").arg(win.runtimeState.collectionName||qsTr("All compatible sets"));color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                QQC.Label {visible:!!win.runtimeState.enabled;text:qsTr("Current: %1 · %2 eligible sets").arg(win.runtimeState.setName||qsTr("None")).arg(win.runtimeState.count||0);color:"#f5e8ef";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                QQC.Label {visible:!!win.runtimeState.enabled;text:qsTr("%1 available · %2 offline · %3 incompatible").arg((win.runtimeState.online||[]).length).arg((win.runtimeState.offline||[]).length).arg((win.runtimeState.blocked||[]).length);color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                Flow {
                    Layout.fillWidth:true;Layout.preferredHeight:childrenRect.height;spacing:5
                    QQC.Button {text:win.runtimeState.enabled?qsTr("Disable playback"):qsTr("Enable playback");enabled:!win.dirty&&(!!win.runtimeState.enabled||win.matchingSets>0);onClicked:win.setEnabled(!win.runtimeState.enabled)}
                    QQC.Button {text:qsTr("Previous");visible:!!win.runtimeState.enabled;enabled:!!win.runtimeState.canPrevious;onClicked:win.command("previous")}
                    QQC.Button {text:win.runtimeState.paused?qsTr("Resume"):qsTr("Pause");visible:!!win.runtimeState.enabled;enabled:win.runtimeState.count>0;onClicked:win.command("pause")}
                    QQC.Button {text:qsTr("Next");visible:!!win.runtimeState.enabled;enabled:!!win.runtimeState.canNext;onClicked:win.command("next")}
                    QQC.Button {text:qsTr("Reshuffle");visible:!!win.runtimeState.enabled;enabled:(win.runtimeState.queue||[]).length>1;onClicked:win.command("reshuffle")}
                }
            }
        }
        QQC.Label {visible:catalogue.error!==""||win.notice!=="";text:win.notice||catalogue.error;color:win.problem||catalogue.error?"#ffaaaa":"#a4d8aa";wrapMode:Text.WordWrap;Layout.fillWidth:true}
        RowLayout {
            Item {Layout.fillWidth:true}
            QQC.Button {text:qsTr("Save group");enabled:win.dirty&&win.chosen.length>=2&&nameField.text.trim()!=="";onClicked:win.save()}
            QQC.Button {text:qsTr("Close");onClicked:win.returnToLibrary()}
        }
    }
}
