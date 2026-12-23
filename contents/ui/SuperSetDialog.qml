import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Arcane.Wallpaper.Native 1.0 as Native

QQC.Dialog {
    id:dialog
    objectName:"superSetEditor"
    required property var catalogueStore
    required property var playbackControl
    signal committed()
    title:qsTr("Super Sets")
    modal:true
    closePolicy:QQC.Popup.NoAutoClose
    property string profileId:""
    property var original:({})
    property var draft:({name:"",orderMode:"custom",members:[],children:[],fallbacks:{}})
    property string notice:""
    readonly property var profiles:catalogueStore.data.superSets||({})
    readonly property var displays:catalogueStore.data.displays||({})
    readonly property var collections:catalogueStore.data.collections||({})
    readonly property string activeId:(catalogueStore.data.activeSuperSet||({})).id||""
    readonly property bool active:!!profileId&&activeId===profileId
    readonly property bool dirty:JSON.stringify(draft)!==JSON.stringify(original)
    readonly property var profileRows:Object.keys(profiles).map(function(id){return {id:id,label:profiles[id].name}})
    readonly property var displayRows:Object.keys(displays).map(function(id){return {id:id,label:displays[id].label}})
    readonly property var setRows:{
        var rows=[]
        Object.keys(collections).forEach(function(id){
            var c=collections[id]
            if((c.images||[]).length||Object.keys(c.folders||{}).length)rows.push({id:id,kind:"single",label:c.name+" — "+qsTr("Single Monitor")})
            if((c.sets||[]).length||c.monitorFolder)rows.push({id:id,kind:"multi",label:c.name+" — "+qsTr("Multi-Monitor")})
        })
        return rows.sort(function(a,b){return a.label.localeCompare(b.label)})
    }
    readonly property var selectedDisplays:displayRows.filter(function(row){return draft.members.indexOf(row.id)>=0})
    readonly property var singleRows:setRows.filter(function(row){return row.kind==="single"})
    readonly property bool valid:!!draft.name.trim()&&draft.members.length>0&&draft.children.length>0&&
        draft.children.every(function(row){return !!collections[row.collectionId]&&
            (row.kind==="multi"?draft.members.length>=2:draft.members.indexOf(row.displayId)>=0)})&&
        draft.children.every(function(row,i){return draft.children.findIndex(function(other){return other.collectionId===row.collectionId})===i})&&
        draft.members.every(function(id){var f=draft.fallbacks[id]||{};return f.policy!=="set"||!!collections[f.collectionId]})
    function clone(value){return JSON.parse(JSON.stringify(value))}
    function indexOf(rows,id,kind){
        return rows.findIndex(function(row){return row.id===id&&(kind===undefined||row.kind===kind)})
    }
    function field(key,value){var next=clone(draft);next[key]=value;draft=next}
    function load(id){
        profileId=id||""
        var row=profiles[profileId]
        var next=row?clone(row):{name:"",orderMode:"custom",members:displayRows.map(function(d){return d.id}),children:[],fallbacks:{}}
        original=clone(next);draft=next;notice=""
    }
    function show(){
        if(!catalogueStore.reload()){notice=catalogueStore.error;return}
        load(activeId||Object.keys(profiles)[0]||"")
        open()
    }
    function toggleDisplay(id,checked){
        var next=clone(draft)
        if(checked&&next.members.indexOf(id)<0)next.members.push(id)
        if(!checked){next.members=next.members.filter(function(x){return x!==id});delete next.fallbacks[id]}
        draft=next
    }
    function replaceChild(index,row){
        var next=clone(draft.children);next[index]=row;field("children",next)
    }
    function addChild(){
        var row=setRows.find(function(r){return !draft.children.some(function(c){return c.collectionId===r.id})})
        if(!row)return
        var child={collectionId:row.id,kind:row.kind}
        if(row.kind==="single")child.displayId=""
        field("children",draft.children.concat([child]))
    }
    function moveChild(index,offset){
        var rows=clone(draft.children),target=index+offset
        if(target<0||target>=rows.length)return
        var row=rows.splice(index,1)[0];rows.splice(target,0,row);field("children",rows)
    }
    function setFallback(id,policy,collection){
        var next=clone(draft.fallbacks),row={policy:policy}
        if(policy==="set")row.collectionId=collection||""
        next[id]=row;field("fallbacks",next)
    }
    function save(){
        var key=catalogueStore.saveSuperSet(profileId,profileId?original:({}),draft)
        if(!key){notice=catalogueStore.error;return false}
        catalogueStore.reload();load(key);committed();return true
    }
    function play(){
        if(dirty||!profileId)return
        notice=playbackControl.startSuperSetPlayback(profileId,original,interval.value)
        catalogueStore.reload();committed()
        if(!notice)close()
    }
    function stop(){
        notice=playbackControl.stopSuperSetPlayback(profileId)
        catalogueStore.reload();committed()
    }
    function remove(){
        if(!catalogueStore.removeSuperSet(profileId,original)){notice=catalogueStore.error;return}
        catalogueStore.reload();load("");committed()
    }
    contentItem:ColumnLayout {
        spacing:8
        RowLayout {
            Layout.fillWidth:true
            ArcaneComboBox {
                objectName:"superSetPicker"
                Layout.fillWidth:true;model:dialog.profileRows;textRole:"label"
                currentIndex:dialog.indexOf(dialog.profileRows,dialog.profileId)
                enabled:!dialog.dirty
                onActivated:dialog.load(dialog.profileRows[currentIndex].id)
            }
            ArcaneButton {text:qsTr("New");enabled:!dialog.dirty;onClicked:dialog.load("")}
            ArcaneButton {text:qsTr("Delete");enabled:!!dialog.profileId&&!dialog.active&&!dialog.dirty;onClicked:confirmDelete.open()}
        }
        QQC.ScrollView {
            id:editorScroll
            Layout.fillWidth:true;Layout.fillHeight:true
            clip:true;contentWidth:availableWidth
            QQC.ScrollBar.horizontal.policy:QQC.ScrollBar.AlwaysOff
            ColumnLayout {
                width:editorScroll.availableWidth;spacing:9
                ArcaneTextField {
                    objectName:"superSetName";Layout.fillWidth:true;placeholderText:qsTr("Name Your Super Set")
                    text:dialog.draft.name;enabled:!dialog.active
                    onTextEdited:dialog.field("name",text)
                }
                QQC.Label {text:qsTr("Displays");font.bold:true}
                Flow {
                    Layout.fillWidth:true;spacing:8;implicitHeight:childrenRect.height
                    Repeater {
                        model:dialog.displayRows
                        QQC.CheckBox {
                            required property var modelData
                            text:modelData.label;checked:dialog.draft.members.indexOf(modelData.id)>=0
                            enabled:!dialog.active
                            onToggled:dialog.toggleDisplay(modelData.id,checked)
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth:true
                    QQC.Label {text:qsTr("Set order");font.bold:true}
                    ArcaneComboBox {
                        Layout.fillWidth:true;model:[qsTr("Custom Order"),qsTr("Shuffle"),qsTr("Name Order")]
                        currentIndex:["custom","shuffle","filename"].indexOf(dialog.draft.orderMode)
                        enabled:!dialog.active
                        onActivated:dialog.field("orderMode",["custom","shuffle","filename"][currentIndex])
                    }
                }
                QQC.Label {Layout.fillWidth:true;text:qsTr("Each set plays one full cycle in its own saved order.");wrapMode:Text.WordWrap;color:Native.Appearance.colors.muted}
                Repeater {
                    model:dialog.draft.children
                    RowLayout {
                        id:childRow
                        required property var modelData
                        required property int index
                        Layout.fillWidth:true
                        ArcaneComboBox {
                            Layout.fillWidth:true;model:dialog.setRows;textRole:"label"
                            currentIndex:dialog.indexOf(dialog.setRows,childRow.modelData.collectionId,childRow.modelData.kind)
                            enabled:!dialog.active
                            onActivated:{
                                var row=dialog.setRows[currentIndex],next={collectionId:row.id,kind:row.kind}
                                if(row.kind==="single")next.displayId=childRow.modelData.displayId||""
                                dialog.replaceChild(childRow.index,next)
                            }
                        }
                        ArcaneComboBox {
                            visible:childRow.modelData.kind==="single"
                            Layout.preferredWidth:145;model:dialog.selectedDisplays;textRole:"label"
                            currentIndex:dialog.indexOf(dialog.selectedDisplays,childRow.modelData.displayId)
                            displayText:currentIndex<0?qsTr("Choose display"):currentText
                            enabled:!dialog.active
                            onActivated:{var row=dialog.clone(childRow.modelData);row.displayId=dialog.selectedDisplays[currentIndex].id;dialog.replaceChild(childRow.index,row)}
                            QQC.ToolTip.text:qsTr("Choose the destination display");QQC.ToolTip.visible:hovered
                        }
                        ArcaneButton {text:"↑";enabled:!dialog.active&&childRow.index>0;Accessible.name:qsTr("Move set up");onClicked:dialog.moveChild(childRow.index,-1)}
                        ArcaneButton {text:"↓";enabled:!dialog.active&&childRow.index<dialog.draft.children.length-1;Accessible.name:qsTr("Move set down");onClicked:dialog.moveChild(childRow.index,1)}
                        ArcaneButton {text:"×";enabled:!dialog.active;Accessible.name:qsTr("Remove set");onClicked:{var rows=dialog.clone(dialog.draft.children);rows.splice(childRow.index,1);dialog.field("children",rows)}}
                    }
                }
                ArcaneButton {
                    objectName:"addSuperSetChild";text:qsTr("Add Set");enabled:!dialog.active&&dialog.setRows.some(function(r){return !dialog.draft.children.some(function(c){return c.collectionId===r.id})})
                    onClicked:dialog.addChild()
                }
                QQC.Label {text:qsTr("Uncovered displays");font.bold:true;Layout.topMargin:5}
                Repeater {
                    model:dialog.selectedDisplays
                    RowLayout {
                        id:fallbackRow
                        required property var modelData
                        readonly property var fallback:dialog.draft.fallbacks[modelData.id]||({policy:"keep"})
                        Layout.fillWidth:true
                        QQC.Label {text:fallbackRow.modelData.label;Layout.preferredWidth:105;elide:Text.ElideRight}
                        ArcaneComboBox {
                            Layout.fillWidth:true;model:[qsTr("Keep Current Wallpaper"),qsTr("Continue Independent"),qsTr("All Compatible Wallpapers"),qsTr("Use a Set")]
                            currentIndex:["keep","independent","compatible","set"].indexOf(fallbackRow.fallback.policy)
                            enabled:!dialog.active
                            onActivated:dialog.setFallback(fallbackRow.modelData.id,["keep","independent","compatible","set"][currentIndex],fallbackRow.fallback.collectionId)
                        }
                        ArcaneComboBox {
                            visible:fallbackRow.fallback.policy==="set"
                            Layout.preferredWidth:160;model:dialog.singleRows;textRole:"label"
                            currentIndex:dialog.indexOf(dialog.singleRows,fallbackRow.fallback.collectionId)
                            displayText:currentIndex<0?qsTr("Choose set"):currentText
                            enabled:!dialog.active
                            onActivated:dialog.setFallback(fallbackRow.modelData.id,"set",dialog.singleRows[currentIndex].id)
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth:true
                    QQC.Label {text:qsTr("Playback interval (seconds)")}
                    QQC.SpinBox {id:interval;from:5;to:86400;value:300;editable:true;enabled:!dialog.active}
                }
            }
        }
        QQC.Label {Layout.fillWidth:true;visible:!!dialog.notice;text:dialog.notice;wrapMode:Text.WordWrap;color:Native.Appearance.colors.muted}
        RowLayout {
            Layout.fillWidth:true
            Item {Layout.fillWidth:true}
            ArcaneButton {text:dialog.dirty?qsTr("Discard Edits"):qsTr("Close");onClicked:dialog.close()}
            ArcaneButton {objectName:"saveSuperSet";text:qsTr("Save");highlighted:true;enabled:dialog.valid&&dialog.dirty&&!dialog.active;onClicked:dialog.save()}
            ArcaneButton {objectName:"playSuperSet";text:dialog.active?qsTr("Stop"):qsTr("Play");enabled:dialog.active||!!dialog.profileId&&!dialog.dirty&&!dialog.activeId;onClicked:dialog.active?dialog.stop():dialog.play()}
        }
    }
    QQC.Dialog {
        id:confirmDelete;title:qsTr("Delete Super Set?");modal:true
        anchors.centerIn:parent;standardButtons:QQC.Dialog.Yes|QQC.Dialog.No
        QQC.Label {text:qsTr("Its original sets and wallpapers will remain.")}
        onAccepted:dialog.remove()
    }
}
