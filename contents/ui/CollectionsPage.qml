import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import Arcane.Wallpaper.Native 1.0 as Native
import "companionDiscovery.js" as Companions

Item {
    id:win
    required property var engine
    signal returnToLibrary()
    Native.WallpaperCatalogue {id:catalogue}
    Native.DisplayControl {id:control}
    property var displays:[]
    readonly property var bindings:catalogue.data.displayCollections||({})
    readonly property var groups:catalogue.data.rotationGroups||({})
    property string playbackTarget:""
    readonly property var playbackChoices:displays.filter(function(d){return !d.group&&(!d.available||(d.local&&!d.linked))}).map(function(d){return {key:"display:"+d.id,id:d.id,kind:"display",label:d.label}}).concat(Object.keys(groups).map(function(id){return {key:"group:"+id,id:id,kind:"group",label:groups[id].name+qsTr(" (synchronised)")}}))
    readonly property var target:playbackChoices.find(function(r){return r.key===playbackTarget})||({})
    function playCollection(){
        if(!editId||dirty||!target.id)return
        if(target.kind==="display"){setDisplay(target.id,editId);return}
        var originalGroup=groups[target.id]
        var matching=setIds.filter(function(id){return sets[id]&&JSON.stringify(Object.keys(sets[id].members||{}).sort())===JSON.stringify(Array.prototype.slice.call(originalGroup.members).sort())})
        if(!matching.length){announce(qsTr("This collection contains no sets matching the selected group."),true);return}
        if(!catalogue.saveRotationGroupDuration(target.id,originalGroup,originalGroup.name,originalGroup.members,originalGroup.seconds||(originalGroup.minutes||5)*60,editId)){announce(catalogue.error,true);return}
        catalogue.reload()
        if(!originalGroup.enabled){
            var error=control.enableRotationGroup(target.id,groups[target.id],true)
            if(error){reload();announce(qsTr("Collection selected for the group, but playback could not be enabled: %1").arg(error),true);return}
        }
        reload();engine.reloadAssignments();announce(qsTr("Group collection selected."),false)
    }
    readonly property var collections:catalogue.data.collections||({})
    readonly property var sets:catalogue.data.sets||({})
    readonly property var collectionList:Object.keys(collections).map(function(id){return {id:id,label:collections[id].name}}).sort(function(a,b){return a.label.localeCompare(b.label)||a.id.localeCompare(b.id)})
    readonly property var setList:Object.keys(sets).map(function(id){return {id:id,label:sets[id].name}}).sort(function(a,b){return a.label.localeCompare(b.label)||a.id.localeCompare(b.id)})
    property string editId:""
    property var original:({})
    property var images:[]
    property var setIds:[]
    property var pool:[]
    property bool started:false
    property string notice:""
    property bool problem:false
    readonly property bool dirty:signature(nameField.text,images,setIds)!==signature(original.name||"",original.images||[],original.sets||[])
    function signature(name,urls,refs){return JSON.stringify([name.trim(),Array.prototype.slice.call(urls),Array.prototype.slice.call(refs)])}
    function reload(){
        catalogue.reload()
        var live=control.libraryDisplays(catalogue.data.displays||({}))
        if(JSON.stringify(live)!==JSON.stringify(displays))displays=live
        var next=engine.centralFiles()
        if(JSON.stringify(next)!==JSON.stringify(pool))pool=next
    }
    function load(id){
        editId=collections[id]?id:""
        original=editId?JSON.parse(JSON.stringify(collections[id])):({})
        images=Array.prototype.slice.call(original.images||[])
        setIds=Array.prototype.slice.call(original.sets||[])
        nameField.text=original.name||""
        savedChoice.currentIndex=collectionList.findIndex(function(r){return r.id===editId})
        notice="";problem=false
    }
    function uniqueImages(urls){
        var keys={},result=[]
        urls.forEach(function(url){var key=Companions.key(url);if(!keys[key]){keys[key]=true;result.push(url)}})
        return result
    }
    function draft(urls){
        load("")
        images=uniqueImages(urls)
        var folder=urls.length?Companions.directory(urls[0]):""
        if(folder && urls.every(function(u){return Companions.directory(u)===folder}))nameField.text=folder.slice(folder.lastIndexOf("/")+1)
    }
    function requestDraft(urls){
        reload()
        if(dirty){discard.pendingId="";discard.pendingImages=urls.slice();discard.open();return}
        draft(urls)
    }
    function requestLoad(id){
        if(dirty){discard.pendingId=id;discard.pendingImages=[];discard.open();return}
        load(id)
    }
    function announce(message,error){notice=message;problem=error}
    function save(){
        var id=catalogue.saveCollection(editId,original,nameField.text,images,setIds)
        if(!id){announce(catalogue.error,true);return}
        reload();load(id);announce(qsTr("Collection saved."),false)
    }
    function remove(){
        if(!catalogue.removeCollection(editId,original)){announce(catalogue.error,true);return}
        reload();load("");announce(qsTr("Collection removed. Original images and saved sets are unchanged."),false)
    }
    function setDisplay(id,collection){
        var expected=bindings[id]||""
        if(!catalogue.reload()){announce(catalogue.error,true);return}
        var row=control.libraryDisplays(catalogue.data.displays||({})).find(function(d){return d.id===id})
        if(collection && row && row.available && (!row.local||row.linked)){
            announce(qsTr("Switch this display to local independent playback first."),true);return
        }
        if(!catalogue.setDisplayCollection(id,expected,collection)){
            announce(catalogue.error,true);return
        }
        reload();engine.reloadAssignments()
        announce(collection?qsTr("Collection selected. Resume the display slideshow if paused."):qsTr("Collection cleared; previous folder settings retained."),false)
    }
    function toggleSet(id,checked){
        if(checked && setIds.indexOf(id)<0)setIds=setIds.concat([id])
        else if(!checked)setIds=setIds.filter(function(s){return s!==id})
    }
    onVisibleChanged:if(visible){reload();if(!started){started=true;load("")}}
    Timer {interval:2000;repeat:true;running:win.visible;onTriggered:win.reload()}
    QQC.Dialog {
        id:discard;title:qsTr("Discard unsaved changes?");modal:true;anchors.centerIn:parent
        property string pendingId:""
        property var pendingImages:[]
        standardButtons:QQC.Dialog.Yes|QQC.Dialog.No
        onAccepted:{if(pendingImages.length)win.draft(pendingImages);else win.load(pendingId);pendingImages=[]}
        onRejected:savedChoice.currentIndex=win.collectionList.findIndex(function(r){return r.id===win.editId})
        QQC.Label {text:qsTr("Your unsaved collection edits will be lost.")}
    }
    QQC.Dialog {
        id:confirmDelete;title:qsTr("Remove collection?");modal:true;anchors.centerIn:parent
        standardButtons:QQC.Dialog.Yes|QQC.Dialog.No
        onAccepted:win.remove()
        QQC.Label {text:qsTr("Only the collection is removed, not wallpapers or sets. A collection used by a rotation group must be detached first.")}
    }
    SyncPlaybackDialog {
        id:syncDialog;anchors.centerIn:parent;width:Math.min(win.width-24,620);height:Math.min(win.height-24,530)
        onStarted:{win.reload();engine.reloadAssignments();win.announce(qsTr("Synchronised playback started."),false)}
    }
    QQC.Dialog {
        id:displayDialog;title:qsTr("Independent display playback");modal:true;anchors.centerIn:parent
        width:Math.min(win.width-24,620);height:Math.min(win.height-24,410)
        onOpened:win.reload()
        contentItem:ColumnLayout {
            QQC.Label {text:qsTr("Use this collection on a display, or clear its active collection to restore folder rotation. Enabled rotation groups take precedence.");Layout.fillWidth:true;wrapMode:Text.WordWrap}
            ListView {
                id:displayList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:6
                model:win.displays
                QQC.ScrollBar.vertical:QQC.ScrollBar {}
                delegate:Rectangle {
                    id:displayRow;required property var modelData
                    readonly property string currentId:win.bindings[modelData.id]||""
                    width:Math.max(1,displayList.width-16);height:76;radius:5;color:"#25202e"
                    RowLayout {
                        anchors.fill:parent;anchors.margins:8
                        ColumnLayout {
                            Layout.fillWidth:true
                            QQC.Label {text:displayRow.modelData.label;color:"#f5e8ef";font.bold:true;Layout.fillWidth:true;elide:Text.ElideRight}
                            QQC.Label {text:displayRow.modelData.group?qsTr("Synchronised group active"):displayRow.currentId && win.collections[displayRow.currentId]?win.collections[displayRow.currentId].name:qsTr("Folder rotation");color:"#c9bfd2";Layout.fillWidth:true;elide:Text.ElideRight}
                            QQC.Label {visible:!displayRow.modelData.available;text:qsTr("Offline — applies when available");color:"#f0cc83";font.pixelSize:11}
                        }
                        QQC.Button {text:displayRow.currentId===win.editId?qsTr("Selected"):qsTr("Use collection");enabled:win.images.length>0&&displayRow.currentId!==win.editId&&!displayRow.modelData.group&&(!displayRow.modelData.available||(displayRow.modelData.local&&!displayRow.modelData.linked));onClicked:win.setDisplay(displayRow.modelData.id,win.editId)}
                        QQC.Button {text:qsTr("Clear");enabled:!!displayRow.currentId&&!displayRow.modelData.group;onClicked:win.setDisplay(displayRow.modelData.id,"")}
                    }
                }
            }
            QQC.Label {visible:!!win.notice;text:win.notice;color:win.problem?"#ffaaaa":"#a4d8aa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
            QQC.Button {text:qsTr("Done");Layout.alignment:Qt.AlignRight;onClicked:displayDialog.close()}
        }
    }
    QQC.Dialog {
        id:picker;title:qsTr("Add wallpapers");modal:true;anchors.centerIn:parent
        width:Math.min(win.width-24,720);height:Math.min(win.height-24,520)
        property var chosen:[]
        readonly property var candidates:win.pool.filter(function(u){return (engine.filenameFor(u)+" "+u).toLowerCase().indexOf(pickerSearch.text.toLowerCase())>=0})
        function toggle(url){chosen=chosen.indexOf(url)>=0?chosen.filter(function(u){return u!==url}):chosen.concat([url])}
        onOpened:{chosen=[];pickerSearch.text="";win.reload()}
        contentItem:ColumnLayout {
            QQC.TextField {id:pickerSearch;Layout.fillWidth:true;placeholderText:qsTr("Search library…")}
            RowLayout {
                Layout.fillWidth:true
                QQC.Label {text:qsTr("%1 selected").arg(picker.chosen.length)}
                Item {Layout.fillWidth:true}
                QQC.Button {text:qsTr("Select all shown");onClicked:picker.chosen=win.uniqueImages(picker.chosen.concat(picker.candidates))}
                QQC.Button {text:qsTr("Clear");onClicked:picker.chosen=[]}
            }
            GridView {
                id:pickerGrid;Layout.fillWidth:true;Layout.fillHeight:true;clip:true
                cellWidth:width/Math.max(1,Math.floor(width/145));cellHeight:116
                model:picker.candidates
                QQC.ScrollBar.vertical:QQC.ScrollBar {}
                delegate:Item {
                    id:tile;required property string modelData
                    width:pickerGrid.cellWidth;height:pickerGrid.cellHeight
                    Rectangle {anchors.fill:parent;anchors.margins:3;radius:5;color:picker.chosen.indexOf(tile.modelData)>=0?"#503366":"#25202e";border.color:picker.chosen.indexOf(tile.modelData)>=0?"#b486e6":"transparent"}
                    ColumnLayout {
                        anchors.fill:parent;anchors.margins:7;spacing:3
                        Image {source:tile.modelData;Layout.fillWidth:true;Layout.fillHeight:true;fillMode:Image.PreserveAspectFit;sourceSize.width:220;sourceSize.height:130;asynchronous:true}
                        QQC.Label {text:engine.filenameFor(tile.modelData);Layout.fillWidth:true;elide:Text.ElideMiddle;font.pixelSize:11;color:"#f5e8ef"}
                    }
                    MouseArea {anchors.fill:parent;onClicked:picker.toggle(tile.modelData)}
                }
            }
            RowLayout {
                Item {Layout.fillWidth:true}
                QQC.Button {text:qsTr("Cancel");onClicked:picker.close()}
                QQC.Button {text:qsTr("Add selected");enabled:picker.chosen.length>0;onClicked:{win.images=win.uniqueImages(win.images.concat(picker.chosen));picker.close()}}
            }
        }
    }
    ColumnLayout {
        anchors.fill:parent;anchors.margins:16;spacing:10
        QQC.Label {text:qsTr("Wallpaper collections");font.pixelSize:22;font.bold:true;color:"#f5e8ef"}
        QQC.Label {text:qsTr("Collections are named pools of wallpapers and saved sets. Individual wallpapers can now rotate on independent displays.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
        RowLayout {
            Layout.fillWidth:true
            QQC.ComboBox {
                id:savedChoice;Layout.fillWidth:true;model:win.collectionList;textRole:"label";currentIndex:-1
                displayText:currentIndex>=0?currentText:qsTr("Choose a collection")
                onActivated:{var row=win.collectionList[currentIndex];if(row)win.requestLoad(row.id)}
            }
            QQC.Button {text:qsTr("New");onClicked:win.requestLoad("")}
            QQC.Button {text:qsTr("Reload");onClicked:{win.reload();win.requestLoad(win.editId)}}
            QQC.Button {text:qsTr("Remove…");enabled:!!win.editId&&!win.dirty;onClicked:confirmDelete.open()}
        }
        RowLayout {
            Layout.fillWidth:true
            QQC.Label {text:qsTr("Name");color:"#f5e8ef"}
            QQC.TextField {id:nameField;Layout.fillWidth:true;placeholderText:qsTr("e.g. World of Warcraft")}
        }
        QQC.TabBar {
            id:tabs;Layout.fillWidth:true
            QQC.TabButton {text:qsTr("Wallpapers (%1)").arg(win.images.length)}
            QQC.TabButton {text:qsTr("Sets (%1)").arg(win.setIds.length)}
        }
        StackLayout {
            Layout.fillWidth:true;Layout.fillHeight:true;currentIndex:tabs.currentIndex
            ColumnLayout {
                RowLayout {
                    Layout.fillWidth:true
                    QQC.Label {text:qsTr("%1 individual wallpapers").arg(win.images.length);color:"#c9bfd2"}
                    Item {Layout.fillWidth:true}
                    QQC.Button {text:qsTr("Add wallpapers…");onClicked:picker.open()}
                }
                ListView {
                    id:imagesList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:4
                    model:win.images
                    QQC.ScrollBar.vertical:QQC.ScrollBar {}
                    delegate:Rectangle {
                        id:entry;required property string modelData;required property int index
                        width:Math.max(1,imagesList.width-16);height:68;radius:5;color:"#25202e"
                        RowLayout {
                            anchors.fill:parent;anchors.margins:6;spacing:8
                            Image {source:entry.modelData;Layout.preferredWidth:100;Layout.fillHeight:true;fillMode:Image.PreserveAspectFit;sourceSize.width:160;sourceSize.height:90;asynchronous:true}
                            ColumnLayout {
                                Layout.fillWidth:true;spacing:2
                                QQC.Label {text:engine.filenameFor(entry.modelData);color:"#f5e8ef";Layout.fillWidth:true;elide:Text.ElideMiddle}
                                QQC.Label {text:Companions.directory(entry.modelData);color:"#c9bfd2";font.pixelSize:11;Layout.fillWidth:true;elide:Text.ElideMiddle}
                            }
                            QQC.ToolButton {text:qsTr("Remove");onClicked:win.images=win.images.filter(function(u,i){return i!==entry.index})}
                        }
                    }
                }
            }
            ColumnLayout {
                QQC.Label {text:qsTr("Choose saved sets to include in this collection.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                ListView {
                    id:setsList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:4
                    model:win.setList
                    QQC.ScrollBar.vertical:QQC.ScrollBar {}
                    delegate:QQC.CheckBox {
                        required property var modelData
                        width:Math.max(1,setsList.width-16)
                        text:modelData.label
                        checked:win.setIds.indexOf(modelData.id)>=0
                        onToggled:win.toggleSet(modelData.id,checked)
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth:true
            QQC.Label {text:qsTr("Play on");color:"#c9bfd2"}
            QQC.ComboBox {
                Layout.fillWidth:true;model:win.playbackChoices;textRole:"label"
                currentIndex:win.playbackChoices.findIndex(function(r){return r.key===win.playbackTarget})
                displayText:currentIndex>=0?currentText:qsTr("Choose display or group")
                onActivated:{var row=win.playbackChoices[currentIndex];if(row)win.playbackTarget=row.key}
            }
            QQC.Button {text:qsTr("Use collection");enabled:!!win.editId&&!win.dirty&&!!win.target.id&&(win.target.kind==="group"?win.setIds.length>0:win.images.length>0);onClicked:win.playCollection()}
            QQC.Button {text:qsTr("Play synchronised…");enabled:!!win.editId&&!win.dirty&&win.setIds.length>0;onClicked:syncDialog.openFor(win.editId,[],300)}
            QQC.Button {text:qsTr("Display playback…");enabled:!!win.editId&&!win.dirty;onClicked:displayDialog.open()}
        }
        QQC.Label {visible:!!win.notice||!!catalogue.error;text:win.notice||catalogue.error;color:win.problem||catalogue.error?"#ffaaaa":"#a4d8aa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
        RowLayout {
            Layout.fillWidth:true
            QQC.Label {text:qsTr("%1 wallpapers · %2 sets").arg(win.images.length).arg(win.setIds.length);color:"#c9bfd2"}
            Item {Layout.fillWidth:true}
            QQC.Button {text:qsTr("Save collection");enabled:win.dirty&&!!nameField.text.trim();onClicked:win.save()}
            QQC.Button {text:qsTr("Close");onClicked:win.returnToLibrary()}
        }
    }
}
