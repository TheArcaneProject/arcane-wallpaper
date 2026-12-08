import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Dialogs as Dialogs
import Arcane.Wallpaper.Native 1.0 as Native
import "companionDiscovery.js" as Companions
import "libraryLayout.js" as LibraryLayout
import "librarySelection.js" as Selection
import "collectionSequence.js" as Sequence

Item {
    id:win
    required property var engine
    signal returnToLibrary()
    Native.WallpaperCatalogue {id:catalogue}
    Native.DisplayControl {id:control}
    property var displays:[]
    readonly property var bindings:catalogue.data.displayCollections||({})
    readonly property var groups:catalogue.data.rotationGroups||({})
    property var selected:[]
    property string anchor:""
    property int thumbnailWidth:240
    readonly property bool setsMode:tabs.currentIndex===1
    readonly property var galleryItems:setsMode?setIds:effectiveImages
    function selectItem(key,modifiers,context){
        if(context){selected=Selection.choose(selected,key,"context");anchor=key;return}
        if(modifiers&Qt.ShiftModifier){
            selected=Selection.range(selected,galleryItems,anchor,key,!!(modifiers&Qt.ControlModifier))
        }else{
            selected=Selection.choose(selected,key,(modifiers&Qt.ControlModifier)?"toggle":"replace")
            anchor=key
        }
    }
    function selectAll(){selected=galleryItems.slice();anchor=selected[0]||""}
    function clearSelection(){selected=[];anchor=""}
    function removeSelected(){
        if(!editing)return
        if(setsMode)setIds=setIds.filter(function(id){return selected.indexOf(id)<0})
        else {
            var keys=selected.map(function(u){return catalogue.canonicalImage(u)})
            images=images.filter(function(u){return keys.indexOf(catalogue.canonicalImage(u))<0})
            // Removing a wallpaper from a folder-backed collection excludes it
            // from future scans as well as removing any explicit membership.
            if(Object.keys(folders).length)
                excludedImages=uniqueImages(excludedImages.concat(keys))
        }
        if(setsMode)setOrder=setOrder.filter(function(id){return setIds.indexOf(id)>=0})
        else imageOrder=imageOrder.filter(function(u){return selected.indexOf(u)<0&&excludedImages.indexOf(u)<0})
        clearSelection()
    }
    function displayLabel(id){var row=displays.find(function(d){return d.id===id});return row?row.label:qsTr("Registered display")}
    function activeLabels(id){
        if(!id)return []
        var labels=[]
        Object.keys(bindings).forEach(function(d){if(bindings[d]===id&&!Object.keys(groups).some(function(g){return groups[g].enabled&&Array.prototype.indexOf.call(groups[g].members||[],d)>=0}))labels.push(displayLabel(d))})
        Object.keys(groups).forEach(function(g){var row=groups[g];if(row.enabled&&row.collectionId===id)labels.push(row.name+qsTr(" (synchronised)"))})
        return labels
    }
    function openSync(){
        var existing=Object.keys(groups).find(function(id){return groups[id].enabled&&groups[id].collectionId===editId})
        var row=existing?groups[existing]:null
        syncDialog.openFor(editId,row?row.members:[],row?(row.seconds||(row.minutes||5)*60):300)
    }
    readonly property var collections:catalogue.data.collections||({})
    readonly property var sets:catalogue.data.sets||({})
    readonly property var collectionList:Object.keys(collections).map(function(id){return {id:id,label:collections[id].name}}).sort(function(a,b){return a.label.localeCompare(b.label)||a.id.localeCompare(b.id)})
    readonly property var setList:Object.keys(sets).map(function(id){return {id:id,label:sets[id].name}}).sort(function(a,b){return a.label.localeCompare(b.label)||a.id.localeCompare(b.id)})
    property string editId:""
    property bool editing:false
    readonly property bool showingCollection:!!editId||editing
    function coverFor(id,record){
        var manual=record.images||[]
        if(manual.length)return manual[0]
        var refs=record.sets||[]
        for(var i=0;i<refs.length;i++){var m=(sets[refs[i]]||{}).members||{},keys=Object.keys(m);if(keys.length)return m[keys[0]]}
        return id===editId&&effectiveImages.length?effectiveImages[0]:""
    }
    function browseFallback(){load(collectionList.length?collectionList[0].id:"")}
    function beginEdit(){if(editId){editing=true;clearSelection()}}
    function finishEdit(){if(!dirty){editing=false;clearSelection()}}
    property var original:({})
    property var images:[]
    property var setIds:[]
    property var folders:({})
    property var excludedImages:[]
    property string orderMode:"shuffle"
    property var imageOrder:[]
    property var setOrder:[]
    function sequenceLabel(id,forSets){
        return forSets?((sets[id]||{}).name||id):engine.filenameFor(id)
    }
    function sequenceItems(forSets){
        var active=forSets?setIds.slice():effectiveImages.slice()
        var preferred=forSets?setOrder:imageOrder
        // Show saved folder entries even when a source is unavailable.
        if(!forSets&&hasFolders)active=Sequence.unique(active.concat(preferred.filter(function(u){return excludedImages.indexOf(u)<0})))
        var ordered=Sequence.unique(active).sort(function(a,b){
            return Sequence.naturalCompare(sequenceLabel(a,forSets),sequenceLabel(b,forSets))||Sequence.compareText(a,b)
        })
        if(orderMode==="filename")return ordered
        var leading=preferred.filter(function(id){return active.indexOf(id)>=0})
        return Sequence.unique(leading.concat(ordered))
    }
    function setSequenceMode(mode){
        if(!editing)return
        if(mode==="custom"&&orderMode!=="custom"){
            if(!imageOrder.length)imageOrder=sequenceItems(false)
            if(!setOrder.length)setOrder=sequenceItems(true)
        }
        orderMode=mode
    }
    function moveSequence(id,where,forSets){
        if(!editing||orderMode!=="custom")return
        var current=sequenceItems(forSets),i=current.indexOf(id)
        if(i<0)return
        var target=where==="first"?0:where==="last"?current.length-1:where==="up"?Math.max(0,i-1):Math.min(current.length-1,i+1)
        if(target===i)return
        current.splice(i,1);current.splice(target,0,id)
        if(forSets)setOrder=current;else imageOrder=current
    }
    readonly property bool hasFolders:Object.keys(folders).length>0
    readonly property bool hasEnabledFolders:Object.keys(folders).some(function(path){return folders[path].enabled})
    Native.LibrarySourceScanner {
        id:folderScanner
        folders:win.visible?win.folders:({})
    }
    readonly property var membership:catalogue.collectionMembership(
        {images:images,folders:folders,excludedImages:excludedImages},[],
        folderScanner.files,folderScanner.status)
    readonly property var effectiveImages:Array.prototype.slice.call(membership.members||[])
    readonly property var discoveredImages:Array.prototype.slice.call(membership.dynamic||[])
    readonly property bool canPlayIndependent:effectiveImages.length>0||hasEnabledFolders
    readonly property string collectionKind:hasFolders?(images.length||setIds.length?qsTr("Hybrid"):qsTr("Dynamic")):qsTr("Manual")
    property var pool:[]
    property bool started:false
    property string notice:""
    property bool problem:false
    readonly property bool dirty:signature(nameField.text,images,setIds,folders,excludedImages,orderMode,imageOrder,setOrder)!==signature(original.name||"",original.images||[],original.sets||[],original.folders||{},original.excludedImages||[],original.orderMode||"shuffle",original.imageOrder||[],original.setOrder||[])
    function signature(name,urls,refs,rules,excluded,mode,orderedImages,orderedSets){
        return JSON.stringify([name.trim(),Array.prototype.slice.call(urls),Array.prototype.slice.call(refs),
            Object.keys(rules).sort().map(function(p){return [p,!!rules[p].enabled,!!rules[p].recursive]}),
            Array.prototype.slice.call(excluded).sort(),mode,Array.prototype.slice.call(orderedImages),Array.prototype.slice.call(orderedSets)])
    }
    function addFolder(url){
        var path=folderScanner.localPath(url)
        if(!path){announce(qsTr("Choose an absolute local folder."),true);return}
        if(folders[path])return
        var next=Object.assign({},folders)
        next[path]={enabled:true,recursive:false}
        folders=next
    }
    function setFolder(path,enabled,recursive){
        if(!folders[path])return
        var next=Object.assign({},folders)
        next[path]={enabled:enabled,recursive:recursive}
        folders=next
    }
    function removeFolder(path){
        var next=Object.assign({},folders)
        delete next[path]
        folders=next
    }
    function addManual(urls){
        var keys=urls.map(function(u){return catalogue.canonicalImage(u)}).filter(function(u){return !!u})
        images=uniqueImages(images.concat(keys))
        excludedImages=excludedImages.filter(function(u){return keys.indexOf(catalogue.canonicalImage(u))<0})
    }
    function restoreExcluded(url){
        excludedImages=excludedImages.filter(function(u){return u!==url})
    }
    function origin(url){
        var key=catalogue.canonicalImage(url)
        var manual=images.some(function(u){return catalogue.canonicalImage(u)===key})
        var dynamic=discoveredImages.indexOf(key)>=0
        return manual&&dynamic?qsTr("Manual + folder"):dynamic?qsTr("Folder"):qsTr("Manual")
    }
    function reload(){
        catalogue.reload()
        var live=control.libraryDisplays(catalogue.data.displays||({}))
        if(JSON.stringify(live)!==JSON.stringify(displays))displays=live
        var next=engine.centralFiles()
        if(JSON.stringify(next)!==JSON.stringify(pool))pool=next
    }
    function load(id){
        editing=false
        editId=collections[id]?id:""
        original=editId?JSON.parse(JSON.stringify(collections[id])):({})
        images=Array.prototype.slice.call(original.images||[])
        setIds=Array.prototype.slice.call(original.sets||[])
        folders=JSON.parse(JSON.stringify(original.folders||{}))
        excludedImages=Array.prototype.slice.call(original.excludedImages||[])
        orderMode=original.orderMode||"shuffle"
        imageOrder=Array.prototype.slice.call(original.imageOrder||[])
        setOrder=Array.prototype.slice.call(original.setOrder||[])
        nameField.text=original.name||""
        tabs.currentIndex=!(original.images||[]).length&&!Object.keys(original.folders||{}).length&&(original.sets||[]).length?1:0
        clearSelection()
        notice="";problem=false
    }
    function uniqueImages(urls){
        var keys={},result=[]
        urls.forEach(function(url){var key=Companions.key(url);if(!keys[key]){keys[key]=true;result.push(url)}})
        return result
    }
    function draft(urls){
        load("")
        editing=true
        images=uniqueImages(urls)
        var folder=urls.length?Companions.directory(urls[0]):""
        if(folder && urls.every(function(u){return Companions.directory(u)===folder}))nameField.text=folder.slice(folder.lastIndexOf("/")+1)
    }
    function requestDraft(urls){
        reload()
        if(!started){started=true;browseFallback()}
        if(dirty){discard.pendingId="";discard.pendingImages=urls.slice();discard.createDraft=true;discard.open();return}
        draft(urls)
    }
    function requestLoad(id,create){
        if(dirty){discard.pendingId=id;discard.pendingImages=[];discard.createDraft=!!create;discard.open();return}
        if(create)draft([]);else load(id)
    }
    function announce(message,error){notice=message;problem=error}
    function save(){
        if(!editing)return
        var id=catalogue.saveCollectionOrdered(editId,original,nameField.text,images,setIds,folders,excludedImages,orderMode,imageOrder,setOrder)
        if(!id){announce(catalogue.error,true);return}
        reload();load(id);announce(qsTr("Collection saved."),false)
    }
    function remove(){
        if(!catalogue.removeCollection(editId,original)){announce(catalogue.error,true);return}
        reload();browseFallback();announce(qsTr("Collection removed. Original images and saved sets are unchanged."),false)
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
        else if(!checked){setIds=setIds.filter(function(s){return s!==id});setOrder=setOrder.filter(function(s){return s!==id})}
    }
    onVisibleChanged:if(visible){reload();if(!started){started=true;load(collectionList.length?collectionList[0].id:"")}}
    Component.onCompleted:if(visible&&!started){reload();started=true;load(collectionList.length?collectionList[0].id:"")}
    Timer {interval:2000;repeat:true;running:win.visible;onTriggered:win.reload()}
    QQC.Dialog {
        id:sequenceDialog;objectName:"collectionSequenceDialog";title:qsTr("Collection sequence");modal:true;anchors.centerIn:parent
        width:Math.min(win.width-24,760);height:Math.min(win.height-24,650)
        standardButtons:QQC.Dialog.Close
        property string chosen:""
        property bool forSets:false
        readonly property var entries:win.sequenceItems(forSets)
        readonly property int position:entries.indexOf(chosen)
        onOpened:{forSets=win.setsMode;chosen=entries[0]||""}
        contentItem:ColumnLayout {
            spacing:8
            QQC.Label {text:qsTr("Save the permanent collection order here. Sequential playback is not enabled in this development build.");wrapMode:Text.WordWrap;Layout.fillWidth:true}
            RowLayout {
                Layout.fillWidth:true
                QQC.Label {text:qsTr("Playback order")}
                QQC.ComboBox {
                    objectName:"collectionOrderMode"
                    model:[qsTr("Shuffle"),qsTr("Custom sequence"),qsTr("Filename / set name")]
                    currentIndex:win.orderMode==="custom"?1:win.orderMode==="filename"?2:0
                    enabled:win.editing
                    onActivated:win.setSequenceMode(["shuffle","custom","filename"][currentIndex])
                }
                Item {Layout.fillWidth:true}
            }
            QQC.TabBar {
                Layout.fillWidth:true
                currentIndex:sequenceDialog.forSets?1:0
                onCurrentIndexChanged:if(sequenceDialog.forSets!==(currentIndex===1)){sequenceDialog.forSets=currentIndex===1;sequenceDialog.chosen=sequenceDialog.entries[0]||""}
                QQC.TabButton {text:qsTr("Wallpapers")}
                QQC.TabButton {text:qsTr("Sets")}
            }
            QQC.Label {
                text:win.orderMode==="shuffle"?qsTr("Shuffle remains active. Custom order is retained for later use."):qsTr("New entries follow the saved sequence in natural name order. Unavailable folder entries retain their position.")
                Layout.fillWidth:true;wrapMode:Text.WordWrap
            }
            ListView {
                id:sequenceList;objectName:"collectionSequenceList";Layout.fillWidth:true;Layout.fillHeight:true;clip:true
                model:sequenceDialog.entries
                QQC.ScrollBar.vertical:QQC.ScrollBar {}
                delegate:Item {
                    id:sequenceRow;required property string modelData;required property int index
                    width:sequenceList.width;height:58
                    Rectangle {anchors.fill:parent;anchors.margins:2;radius:4;color:sequenceDialog.chosen===sequenceRow.modelData?"#49335d":"#25202e"}
                    RowLayout {
                        anchors.fill:parent;anchors.margins:7
                        QQC.Label {text:String(sequenceRow.index+1).padStart(2,"0");color:"#c9bfd2";Layout.preferredWidth:32}
                        Image {
                            readonly property var members:((win.sets[sequenceRow.modelData]||{}).members||{})
                            source:sequenceDialog.forSets?(members[Object.keys(members)[0]]||""):sequenceRow.modelData
                            Layout.preferredWidth:76;Layout.preferredHeight:42;fillMode:Image.PreserveAspectFit;sourceSize.width:152;sourceSize.height:84;asynchronous:true
                        }
                        ColumnLayout {
                            Layout.fillWidth:true;spacing:2
                            QQC.Label {text:win.sequenceLabel(sequenceRow.modelData,sequenceDialog.forSets);color:"#f5e8ef";Layout.fillWidth:true;elide:Text.ElideMiddle}
                            QQC.Label {visible:!sequenceDialog.forSets;text:(win.membership.urls||[]).indexOf(sequenceRow.modelData)>=0?Companions.directory(sequenceRow.modelData):qsTr("Unavailable or outside current folder membership");color:"#c9bfd2";Layout.fillWidth:true;elide:Text.ElideMiddle;font.pixelSize:11}
                        }
                    }
                    MouseArea {anchors.fill:parent;onClicked:sequenceDialog.chosen=sequenceRow.modelData}
                }
            }
            RowLayout {
                Layout.fillWidth:true
                enabled:win.editing&&win.orderMode==="custom"&&sequenceDialog.position>=0
                QQC.Button {text:qsTr("First");enabled:sequenceDialog.position>0;onClicked:win.moveSequence(sequenceDialog.chosen,"first",sequenceDialog.forSets)}
                QQC.Button {text:qsTr("Up");enabled:sequenceDialog.position>0;onClicked:win.moveSequence(sequenceDialog.chosen,"up",sequenceDialog.forSets)}
                QQC.Button {text:qsTr("Down");enabled:sequenceDialog.position<sequenceDialog.entries.length-1;onClicked:win.moveSequence(sequenceDialog.chosen,"down",sequenceDialog.forSets)}
                QQC.Button {text:qsTr("Last");enabled:sequenceDialog.position<sequenceDialog.entries.length-1;onClicked:win.moveSequence(sequenceDialog.chosen,"last",sequenceDialog.forSets)}
                Item {Layout.fillWidth:true}
                QQC.Label {text:qsTr("%1 entries").arg(sequenceDialog.entries.length)}
            }
            QQC.Label {text:qsTr("Close this window, then Save collection to keep your changes.");wrapMode:Text.WordWrap;Layout.fillWidth:true}
        }
    }
    QQC.Dialog {
        id:discard;title:qsTr("Discard unsaved changes?");modal:true;anchors.centerIn:parent
        property string pendingId:""
        property var pendingImages:[]
        property bool createDraft:false
        standardButtons:QQC.Dialog.Yes|QQC.Dialog.No
        onAccepted:{if(createDraft)win.draft(pendingImages);else win.load(pendingId);pendingImages=[];createDraft=false}
        onRejected:{pendingImages=[];createDraft=false}
        QQC.Label {text:qsTr("Your unsaved collection edits will be lost.")}
    }
    QQC.Dialog {
        id:confirmDelete;title:qsTr("Remove collection?");modal:true;anchors.centerIn:parent
        standardButtons:QQC.Dialog.Yes|QQC.Dialog.No
        onAccepted:win.remove()
        QQC.Label {text:qsTr("Only the collection is removed, not wallpapers or sets. A collection used by a saved synchronised arrangement must be detached first.")}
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
            QQC.Label {text:qsTr("Use this collection on a display, or clear its active collection to restore folder rotation. Synchronised playback takes precedence.");Layout.fillWidth:true;wrapMode:Text.WordWrap}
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
                            QQC.Label {text:displayRow.modelData.group?qsTr("Synchronised playback active"):displayRow.currentId && win.collections[displayRow.currentId]?win.collections[displayRow.currentId].name:qsTr("Folder rotation");color:"#c9bfd2";Layout.fillWidth:true;elide:Text.ElideRight}
                            QQC.Label {visible:!displayRow.modelData.available;text:qsTr("Offline — applies when available");color:"#f0cc83";font.pixelSize:11}
                        }
                        QQC.Button {text:displayRow.currentId===win.editId?qsTr("Selected"):qsTr("Use collection");enabled:win.canPlayIndependent&&displayRow.currentId!==win.editId&&!displayRow.modelData.group&&(!displayRow.modelData.available||(displayRow.modelData.local&&!displayRow.modelData.linked));onClicked:win.setDisplay(displayRow.modelData.id,win.editId)}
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
        width:Math.min(win.width-24,940);height:Math.min(win.height-24,640)
        property var chosen:[]
        readonly property var candidates:win.pool.filter(function(u){return !win.images.some(function(v){return catalogue.canonicalImage(v)===catalogue.canonicalImage(u)})&&(engine.filenameFor(u)+" "+u).toLowerCase().indexOf(pickerSearch.text.toLowerCase())>=0})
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
                QQC.Button {text:qsTr("Add selected");enabled:picker.chosen.length>0;onClicked:{win.addManual(picker.chosen);picker.close()}}
            }
        }
    }
    QQC.Dialog {
        id:setPicker;title:qsTr("Add saved sets");modal:true;anchors.centerIn:parent
        width:Math.min(win.width-24,720);height:Math.min(win.height-24,560)
        property var chosen:[]
        readonly property var candidates:win.setList.filter(function(r){return win.setIds.indexOf(r.id)<0})
        onOpened:{win.reload();chosen=[]}
        contentItem:ColumnLayout {
            QQC.Label {text:qsTr("Select coordinated wallpaper sets to add.");Layout.fillWidth:true;wrapMode:Text.WordWrap}
            ListView {
                id:setChoices;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:5
                model:setPicker.candidates
                QQC.ScrollBar.vertical:QQC.ScrollBar {}
                delegate:Rectangle {
                    id:setChoice;required property var modelData
                    width:Math.max(1,setChoices.width-12);height:88;radius:5;color:"#25202e"
                    RowLayout {
                        anchors.fill:parent;anchors.margins:6
                        Repeater {
                            model:Object.keys((win.sets[setChoice.modelData.id]||{}).members||{}).sort()
                            delegate:Image {
                                required property string modelData
                                source:(win.sets[setChoice.modelData.id]||{}).members[modelData]||""
                                Layout.preferredWidth:95;Layout.fillHeight:true
                                fillMode:Image.PreserveAspectFit;sourceSize.width:180;sourceSize.height:100;asynchronous:true
                            }
                        }
                        QQC.CheckBox {
                            Layout.fillWidth:true;text:setChoice.modelData.label
                            checked:setPicker.chosen.indexOf(setChoice.modelData.id)>=0
                            onToggled:{
                                var id=setChoice.modelData.id
                                if(checked&&setPicker.chosen.indexOf(id)<0)setPicker.chosen=setPicker.chosen.concat([id])
                                else if(!checked)setPicker.chosen=setPicker.chosen.filter(function(v){return v!==id})
                            }
                        }
                    }
                }
            }
            QQC.Label {visible:!setChoices.count;text:qsTr("No additional saved sets available.");Layout.fillWidth:true;wrapMode:Text.WordWrap}
            RowLayout {
                Item {Layout.fillWidth:true}
                QQC.Button {text:qsTr("Cancel");onClicked:setPicker.close()}
                QQC.Button {text:qsTr("Add selected (%1)").arg(setPicker.chosen.length);enabled:setPicker.chosen.length>0;onClicked:{setPicker.chosen.forEach(function(id){win.toggleSet(id,true)});setPicker.close()}}
            }
        }
    }
    Dialogs.FolderDialog {
        id:chooseFolder
        title:qsTr("Add collection folder")
        onAccepted:win.addFolder(selectedFolder)
    }
    QQC.Dialog {
        id:foldersDialog
        title:qsTr("Collection folders and exclusions")
        modal:true;anchors.centerIn:parent
        width:Math.min(win.width-24,760);height:Math.min(win.height-24,590)
        contentItem:ColumnLayout {
            spacing:8
            QQC.Label {
                text:qsTr("Folder membership updates automatically. Manual images and sets remain separate. Save the collection to apply these changes to playback.")
                Layout.fillWidth:true;wrapMode:Text.WordWrap;color:"#c9bfd2"
            }
            RowLayout {
                Layout.fillWidth:true
                QQC.Label {text:qsTr("Folders");font.bold:true;Layout.fillWidth:true}
                QQC.Button {text:qsTr("Add folder…");icon.name:"folder-new";onClicked:chooseFolder.open()}
                QQC.ToolButton {icon.name:"view-refresh";enabled:!folderScanner.scanning;onClicked:folderScanner.rescan()}
            }
            ListView {
                id:folderList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:5
                model:Object.keys(win.folders).sort()
                QQC.ScrollBar.vertical:QQC.ScrollBar {}
                delegate:Rectangle {
                    id:folderRow;required property string modelData
                    readonly property var rule:win.folders[modelData]||({})
                    readonly property string status:folderScanner.status[modelData]||"waiting"
                    width:Math.max(1,folderList.width-12);height:folderInfo.implicitHeight+14
                    radius:5;color:"#25202e"
                    ColumnLayout {
                        id:folderInfo;anchors.left:parent.left;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;anchors.margins:7;spacing:3
                        QQC.Label {text:folderRow.modelData;Layout.fillWidth:true;elide:Text.ElideMiddle;color:"#f5e8ef";QQC.ToolTip.visible:folderPathHover.hovered;QQC.ToolTip.text:folderRow.modelData;HoverHandler{id:folderPathHover}}
                        RowLayout {
                            Layout.fillWidth:true
                            QQC.CheckBox {text:qsTr("Enabled");checked:!!folderRow.rule.enabled;onToggled:win.setFolder(folderRow.modelData,checked,!!folderRow.rule.recursive)}
                            QQC.CheckBox {text:qsTr("Include subfolders");checked:!!folderRow.rule.recursive;onToggled:win.setFolder(folderRow.modelData,!!folderRow.rule.enabled,checked)}
                            QQC.Label {
                                Layout.fillWidth:true;elide:Text.ElideRight
                                text:!folderRow.rule.enabled?qsTr("Disabled"):folderRow.status==="ready"?qsTr("%1 images").arg((folderScanner.details[folderRow.modelData]||{}).count||0):folderRow.status==="unavailable"?qsTr("Unavailable"):qsTr("Waiting")
                                color:folderRow.status==="unavailable"?"#f0cc83":"#c9bfd2"
                            }
                            QQC.ToolButton {icon.name:"list-remove";onClicked:win.removeFolder(folderRow.modelData);QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("Remove folder rule")}
                        }
                    }
                }
                QQC.Label {anchors.centerIn:parent;visible:!folderList.count;text:qsTr("No collection folders selected");color:"#c9bfd2"}
            }
            RowLayout {
                Layout.fillWidth:true
                QQC.Label {text:qsTr("Excluded wallpapers (%1)").arg(win.excludedImages.length);font.bold:true;Layout.fillWidth:true}
                QQC.Button {text:qsTr("Restore all");enabled:win.excludedImages.length>0;onClicked:win.excludedImages=[]}
            }
            ListView {
                id:excludedList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:4
                model:win.excludedImages
                QQC.ScrollBar.vertical:QQC.ScrollBar {}
                delegate:Rectangle {
                    id:excludedRow;required property string modelData
                    width:Math.max(1,excludedList.width-12);height:58;radius:5;color:"#25202e"
                    RowLayout {
                        anchors.fill:parent;anchors.margins:5
                        Image {source:excludedRow.modelData;Layout.preferredWidth:72;Layout.fillHeight:true;fillMode:Image.PreserveAspectFit;sourceSize.width:120;sourceSize.height:80;asynchronous:true}
                        QQC.Label {text:engine.filenameFor(excludedRow.modelData);Layout.fillWidth:true;elide:Text.ElideMiddle;color:"#f5e8ef"}
                        QQC.Button {text:qsTr("Restore");onClicked:win.restoreExcluded(excludedRow.modelData)}
                    }
                }
                QQC.Label {anchors.centerIn:parent;visible:!excludedList.count;text:qsTr("No excluded wallpapers");color:"#c9bfd2"}
            }
            QQC.Label {text:qsTr("Removing a folder or excluding an image never deletes the original files.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
            QQC.Button {text:qsTr("Done");Layout.alignment:Qt.AlignRight;onClicked:foldersDialog.close()}
        }
    }
    QQC.Menu {
        id:playMenu
        QQC.MenuItem {text:qsTr("Independent displays…");icon.name:"video-display";enabled:win.canPlayIndependent;onTriggered:displayDialog.open()}
        QQC.MenuItem {text:qsTr("Synchronised displays…");icon.name:"view-grid";enabled:win.setIds.length>0;onTriggered:win.openSync()}
        QQC.MenuSeparator {}
        QQC.MenuItem {text:qsTr("Manage independent playback…");onTriggered:displayDialog.open()}
    }
    QQC.Menu {
        id:itemMenu
        QQC.MenuItem {text:qsTr("Open image");visible:!win.setsMode;enabled:win.selected.length===1;onTriggered:Qt.openUrlExternally(win.selected[0])}
        QQC.MenuItem {text:qsTr("Select all");visible:win.editing;onTriggered:win.selectAll()}
        QQC.MenuItem {text:qsTr("Remove selected from collection (%1)").arg(win.selected.length);visible:win.editing;enabled:win.selected.length>0;onTriggered:win.removeSelected()}
    }
    ColumnLayout {
        anchors.fill:parent;anchors.margins:12;spacing:10
        RowLayout {
            Layout.fillWidth:true
            QQC.Label {text:qsTr("Collections");font.pixelSize:23;font.bold:true;color:"#f5e8ef"}
            Item {Layout.fillWidth:true}
            QQC.Button {objectName:"newCollection";text:qsTr("New collection");icon.name:"list-add";onClicked:win.requestLoad("",true)}
            
        }
        RowLayout {
            Layout.fillWidth:true;Layout.fillHeight:true;spacing:12
            Rectangle {
                Layout.preferredWidth:Math.max(160,Math.min(265,win.width*0.23));Layout.fillHeight:true
                color:"#211c29";radius:6
                ColumnLayout {
                    anchors.fill:parent;anchors.margins:9;spacing:7
                    QQC.Label {text:qsTr("Your collections · %1").arg(win.collectionList.length);font.bold:true;color:"#c9bfd2";Layout.fillWidth:true}
                    ListView {
                        id:sideList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:4
                        model:win.collectionList
                        QQC.ScrollBar.vertical:QQC.ScrollBar {}
                        delegate:Rectangle {
                            id:collectionRow;required property var modelData
                            readonly property var record:win.collections[modelData.id]||({})
                            readonly property var active:win.activeLabels(modelData.id)
                            width:Math.max(1,sideList.width-10);height:Math.max(72,collectionText.implicitHeight+18);radius:5
                            color:win.editId===modelData.id?"#49335d":hover.containsMouse?"#30273b":"transparent"
                            border.color:win.editId===modelData.id?"#b486e6":"transparent"
                            Rectangle {
                                id:cover;anchors.left:parent.left;anchors.leftMargin:7;anchors.verticalCenter:parent.verticalCenter
                                width:52;height:48;radius:4;color:"#19151f"
                                Image {id:coverImage;anchors.fill:parent;anchors.margins:2;source:win.coverFor(collectionRow.modelData.id,collectionRow.record);fillMode:Image.PreserveAspectFit;sourceSize.width:104;sourceSize.height:96;asynchronous:true}
                                QQC.Label {anchors.centerIn:parent;visible:!coverImage.source.toString()||coverImage.status===Image.Error;text:"▣";color:"#b486e6";font.pixelSize:20}
                            }
                            ColumnLayout {
                                id:collectionText;anchors.left:cover.right;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;anchors.margins:8;spacing:3
                                QQC.Label {text:collectionRow.modelData.label;color:"#f5e8ef";font.bold:true;Layout.fillWidth:true;elide:Text.ElideRight}
                                QQC.Label {text:Object.keys(collectionRow.record.folders||{}).length?qsTr("%1 folders · %2 manual · %3 sets").arg(Object.keys(collectionRow.record.folders).length).arg((collectionRow.record.images||[]).length).arg((collectionRow.record.sets||[]).length):qsTr("%1 wallpapers · %2 sets").arg((collectionRow.record.images||[]).length).arg((collectionRow.record.sets||[]).length);color:"#c9bfd2";font.pixelSize:11;Layout.fillWidth:true;elide:Text.ElideRight}
                                QQC.Label {visible:collectionRow.active.length>0;text:qsTr("Active · %1").arg(collectionRow.active.join(", "));color:"#a4d8aa";font.pixelSize:11;Layout.fillWidth:true;elide:Text.ElideRight}
                            }
                            MouseArea {id:hover;anchors.fill:parent;hoverEnabled:true;onClicked:if(win.editId!==collectionRow.modelData.id)win.requestLoad(collectionRow.modelData.id)}
                            QQC.ToolTip.visible:hover.containsMouse
                            QQC.ToolTip.text:collectionRow.modelData.label+(collectionRow.active.length?"\n"+collectionRow.active.join(", "):"")
                        }
                    }
                    QQC.Label {visible:!win.collectionList.length;text:qsTr("Create a collection to organise your wallpapers.");Layout.fillWidth:true;wrapMode:Text.WordWrap;color:"#c9bfd2"}
                    QQC.Label {visible:win.editing&&!win.editId;text:qsTr("New collection draft");color:"#b486e6";Layout.fillWidth:true}
                }
            }
            ColumnLayout {
                Layout.fillWidth:true;Layout.fillHeight:true;spacing:7
                RowLayout {
                    Layout.fillWidth:true;visible:win.showingCollection
                    QQC.Label {visible:!win.editing;text:nameField.text;font.pixelSize:22;font.bold:true;color:"#f5e8ef";Layout.fillWidth:true;elide:Text.ElideRight}
                    QQC.TextField {id:nameField;objectName:"collectionName";visible:win.editing;Layout.fillWidth:true;placeholderText:qsTr("Name your collection");font.pixelSize:19}
                    QQC.Button {text:qsTr("Play on…");icon.name:"media-playback-start";visible:!win.editing;enabled:!!win.editId&&!win.dirty&&(win.canPlayIndependent||win.setIds.length>0);onClicked:playMenu.popup()}
                    QQC.Button {objectName:"editCollection";text:qsTr("Edit");icon.name:"document-edit";visible:!win.editing&&!!win.editId;onClicked:win.beginEdit()}
                    QQC.ToolButton {
                        visible:!!win.editId&&!win.editing;text:"⋮";Accessible.name:qsTr("Collection actions");onClicked:collectionMenu.open()
                        QQC.Menu {id:collectionMenu
                            QQC.MenuItem {text:qsTr("Reload collection");onTriggered:{win.reload();win.requestLoad(win.editId)}}
                            QQC.MenuItem {text:qsTr("Remove collection…");onTriggered:confirmDelete.open()}
                        }
                    }
                }
                QQC.Label {visible:!win.showingCollection;text:qsTr("Your collections");font.pixelSize:22;font.bold:true;color:"#f5e8ef"}
                QQC.Label {visible:!win.showingCollection;text:qsTr("Choose a saved collection or create one to organise your artwork.");Layout.fillWidth:true;wrapMode:Text.WordWrap;color:"#c9bfd2"}
                QQC.Label {visible:win.activeLabels(win.editId).length>0;text:qsTr("Active on: %1").arg(win.activeLabels(win.editId).join(", "));color:"#a4d8aa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                RowLayout {
                    Layout.fillWidth:true;visible:win.showingCollection
                    QQC.TabBar {
                        id:tabs;Layout.fillWidth:true
                        onCurrentIndexChanged:win.clearSelection()
                        QQC.TabButton {text:qsTr("Wallpapers (%1)").arg(win.effectiveImages.length)}
                        QQC.TabButton {text:qsTr("Sets (%1)").arg(win.setIds.length)}
                    }
                    QQC.Button {visible:win.editing;text:win.setsMode?qsTr("Add sets…"):qsTr("Add wallpapers…");icon.name:"list-add";onClicked:win.setsMode?setPicker.open():picker.open()}
                    QQC.Button {visible:win.editing;text:qsTr("Sequence…");icon.name:"view-list";onClicked:sequenceDialog.open()}
                    QQC.Button {visible:win.editing;text:qsTr("Folders (%1)").arg(Object.keys(win.folders).length);icon.name:"folder";onClicked:foldersDialog.open()}
                }
                RowLayout {
                    Layout.fillWidth:true;visible:win.showingCollection
                    QQC.Label {
                        text:win.collectionKind+qsTr(" collection")+(win.hasFolders?qsTr(" · %1 manual · %2 discovered · %3 excluded").arg(win.images.length).arg(win.discoveredImages.length).arg(win.excludedImages.length):"")
                        color:"#c9bfd2";Layout.fillWidth:true;elide:Text.ElideRight
                    }
                    QQC.ToolButton {
                        visible:win.hasFolders
                        icon.name:"view-refresh";enabled:!folderScanner.scanning;onClicked:folderScanner.rescan()
                        QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("Rescan collection folders")
                    }
                    QQC.BusyIndicator {visible:folderScanner.scanning;running:visible;Layout.preferredHeight:20;Layout.preferredWidth:20}
                }
                QQC.Label {
                    visible:win.hasFolders&&win.membership.ready===false
                    text:(win.membership.unavailable||[]).length?qsTr("A collection folder is unavailable. Playback waits until all enabled folders are accessible."):qsTr("Waiting for collection folders to scan…")
                    color:"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap
                }
                Flow {
                    Layout.fillWidth:true;Layout.preferredHeight:childrenRect.height;spacing:5;visible:win.showingCollection
                    QQC.ToolButton {visible:win.editing;text:qsTr("Select all");enabled:win.galleryItems.length>0;onClicked:win.selectAll()}
                    QQC.ToolButton {visible:win.editing;text:qsTr("Clear selection");enabled:win.selected.length>0;onClicked:win.clearSelection()}
                    QQC.ToolButton {visible:win.editing;text:qsTr("Remove selected (%1)").arg(win.selected.length);icon.name:"list-remove";enabled:win.selected.length>0;onClicked:win.removeSelected()}
                    QQC.Label {text:qsTr("Thumbnails");color:"#c9bfd2";height:thumb.height;verticalAlignment:Text.AlignVCenter}
                    QQC.Slider {id:thumb;from:120;to:400;stepSize:10;value:win.thumbnailWidth;width:120;onMoved:win.thumbnailWidth=Math.round(value)}
                }
                GridView {
                    id:gallery;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;focus:true
                    readonly property var metrics:LibraryLayout.thumbnailMetrics(Math.max(1,width-12),win.thumbnailWidth)
                    cellWidth:Math.max(1,(width-12)/metrics.columns)
                    cellHeight:Math.max(110,Math.ceil(cellWidth*0.57)+40)
                    model:win.showingCollection?win.galleryItems:[]
                    QQC.ScrollBar.vertical:QQC.ScrollBar {}
                    Keys.onPressed:function(event){
                        if(win.editing&&event.key===Qt.Key_A&&(event.modifiers&Qt.ControlModifier)){win.selectAll();event.accepted=true}
                        else if(event.key===Qt.Key_Escape){win.clearSelection();event.accepted=true}
                    }
                    delegate:Item {
                        id:tile;required property string modelData
                        width:gallery.cellWidth;height:gallery.cellHeight
                        readonly property var members:win.setsMode?((win.sets[modelData]||{}).members||{}):({"wallpaper":modelData})
                        readonly property string label:win.setsMode?((win.sets[modelData]||{}).name||modelData):engine.filenameFor(modelData)
                        readonly property bool marked:win.editing&&win.selected.indexOf(modelData)>=0
                        Rectangle {anchors.fill:parent;anchors.margins:3;radius:6;color:tile.marked?"#49335d":"#25202e";border.color:tile.marked?"#b486e6":"transparent";border.width:tile.marked?2:1}
                        ColumnLayout {
                            anchors.fill:parent;anchors.margins:9;spacing:4
                            GridLayout {
                                Layout.fillWidth:true;Layout.fillHeight:true
                                columns:Math.min(2,Math.max(1,Object.keys(tile.members).length))
                                Repeater {
                                    model:Object.keys(tile.members).sort()
                                    delegate:Image {
                                        required property string modelData
                                        source:tile.members[modelData]||""
                                        Layout.fillWidth:true;Layout.fillHeight:true
                                        fillMode:Image.PreserveAspectFit;sourceSize.width:Math.ceil(gallery.cellWidth*1.5);sourceSize.height:Math.ceil(gallery.cellHeight)
                                        asynchronous:true
                                    }
                                }
                            }
                            QQC.Label {text:tile.label;Layout.fillWidth:true;elide:Text.ElideMiddle;color:"#f5e8ef"}
                            QQC.Label {visible:win.setsMode||win.hasFolders;text:win.setsMode?qsTr("%1 displays").arg(Object.keys(tile.members).length):win.origin(tile.modelData);font.pixelSize:11;color:"#c9bfd2"}
                        }
                        QQC.Label {visible:tile.marked;anchors.top:parent.top;anchors.right:parent.right;anchors.margins:9;text:"✓";font.bold:true;color:"#e6ccff"}
                        MouseArea {
                            id:tileMouse;anchors.fill:parent;hoverEnabled:true;acceptedButtons:Qt.LeftButton|Qt.RightButton
                            onClicked:function(mouse){gallery.forceActiveFocus();if(win.editing){win.selectItem(tile.modelData,mouse.modifiers,mouse.button===Qt.RightButton);if(mouse.button===Qt.RightButton)itemMenu.popup()}else if(mouse.button===Qt.RightButton&&!win.setsMode){win.selected=[tile.modelData];itemMenu.popup()}}
                            onDoubleClicked:function(mouse){if(!win.setsMode&&mouse.button===Qt.LeftButton&&!(mouse.modifiers&(Qt.ControlModifier|Qt.ShiftModifier)))Qt.openUrlExternally(tile.modelData)}
                        }
                        QQC.ToolTip.visible:tileMouse.containsMouse&&!itemMenu.visible
                        QQC.ToolTip.text:tile.label+(win.setsMode?"\n"+Object.keys(tile.members).map(function(id){return win.displayLabel(id)}).join(", "):"\n"+Companions.directory(tile.modelData))
                    }
                    QQC.Label {anchors.centerIn:parent;visible:win.showingCollection&&!gallery.count;text:win.setsMode?qsTr("No sets in this collection"):qsTr("No wallpapers in this collection");color:"#c9bfd2"}
                }
                QQC.Label {visible:!!win.notice||!!catalogue.error;text:win.notice||catalogue.error;color:win.problem||catalogue.error?"#ffaaaa":"#a4d8aa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                RowLayout {
                    Layout.fillWidth:true
                    QQC.Label {text:win.dirty?qsTr("Unsaved changes"):qsTr("%1 wallpapers · %2 sets").arg(win.effectiveImages.length).arg(win.setIds.length);color:win.dirty?"#f0cc83":"#c9bfd2";Layout.fillWidth:true;elide:Text.ElideRight}
                    QQC.Button {objectName:"discardCollection";visible:win.editing;text:win.dirty?qsTr("Discard changes"):qsTr("Done");onClicked:if(win.editId)win.load(win.editId);else win.browseFallback()}
                    QQC.Button {objectName:"saveCollection";visible:win.editing;text:qsTr("Save collection");enabled:win.dirty&&!!nameField.text.trim();onClicked:win.save()}
                }
            }
        }
    }
}
