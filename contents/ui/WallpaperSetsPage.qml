import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import "companionDiscovery.js" as Companions
import "libraryLayout.js" as LibraryLayout
import "librarySelection.js" as Selection

Item {
    id:win
    required property var engine
    property var artworkDetailsFor:null
    signal returnToLibrary()
    property bool embedded:false
    property bool sharedSettings:false
    readonly property Item settingsHost:sceneFooter
    property bool editing:false
    property string galleryQuery:""
    readonly property var gallerySets:setList.filter(function(row){return row.label.toLowerCase().indexOf(galleryQuery.toLowerCase())>=0})
    property var sets: ({})
    property var displays: []
    property var members: ({})
    property var suggestedUrls: []
    property bool explicitSelection: false
    // Only a reviewed draft gets relaxed suggestions; automatic discovery keeps its strict matcher.
    property real suggestionCropLimit:0.10
    function suggestMissing(){
        if(!editing||!suggestedUrls.length)return
        var occupied=Object.keys(members),used=occupied.map(function(id){return Companions.key(members[id])})
        var remaining=suggestedUrls.filter(function(u){return used.indexOf(Companions.key(u))<0})
        var suggested=Companions.draftMembers(remaining,displays,function(u){return engine.assignmentIds(u)},
            engine.libraryImageMetadata,function(w,h,d){return LibraryLayout.bestFit(w,h,d,suggestionCropLimit)})
        var next=Object.assign({},members),added=0
        Object.keys(suggested).forEach(function(id){if(!next[id]){next[id]=suggested[id];added++}})
        members=next
        announce(added?qsTr("%1 missing display assignments suggested. Review before saving.").arg(added):qsTr("No additional unambiguous suggestions. You can choose images manually."),false)
    }
    function cropFor(url,display){
        var m=(engine.libraryImageMetadata||{})[url]||{}
        return LibraryLayout.cropFraction(m.width,m.height,display.width,display.height)
    }
    readonly property var unplacedImages: explicitSelection?Selection.missing(suggestedUrls,members):[]
    property string editId: ""
    property string original: ""
    property string notice: ""
    property bool problem: false
    property bool initialised: false
    property var setList: Object.keys(sets).map(function(id){return {id:id,label:sets[id].name}}).sort(function(a,b){return a.label.localeCompare(b.label)||a.id.localeCompare(b.id)})
    readonly property int memberCount: Object.keys(members).length
    readonly property bool dirty: signature({name:nameField.text.trim(),members:members})!==original
    function displayName(id){var row=displays.find(function(d){return d.id===id});return row?row.label:qsTr("Registered display")}
    function signature(record) {
        if(!record)return ""
        var map=record.members || {}
        return JSON.stringify([record.name,Object.keys(map).sort().map(function(id){return [id,map[id]]})])
    }
    function announce(message,isError) {notice=message;problem=isError}
    function refreshData() {
        engine.reloadAssignments()
        sets=engine.savedWallpaperSets()
        var next=engine.centralDisplays()
        if(JSON.stringify(displays)!==JSON.stringify(next)) displays=next
    }
    function load(id) {
        var record=sets[id]
        editing=false
        editId=record?id:""
        suggestedUrls=[]
        explicitSelection=false
        suggestionCropLimit=0.10
        nameField.text=record?record.name:""
        members=record?Object.assign({},record.members):({})
        original=signature({name:nameField.text,members:members})
        announce("",false)

    }
    function requestLoad(id) {
        if(!initialised){refreshData();load("");initialised=true}
        if(dirty) {discard.leaveEditor=false;discard.pendingId=id;discard.draftUrls=[];discard.explicitDraft=false;discard.open();return}
        load(id);editing=true
    }
    function requestDraft(urls,name,explicit) {
        refreshData()
        if(!initialised){load("");initialised=true}
        if(dirty) {discard.leaveEditor=false;discard.pendingId="";discard.draftUrls=urls;discard.draftName=name;discard.explicitDraft=!!explicit;discard.open();return}
        loadDraft(urls,name,!!explicit)
    }
    function loadDraft(urls,name,explicit) {
        load("")
        editing=true
        suggestedUrls=urls.slice()
        explicitSelection=!!explicit
        nameField.text=name||""
        suggestionCropLimit=explicitSelection?0.10:0.05
        members=Companions.draftMembers(suggestedUrls,displays,function(u){return engine.assignmentIds(u)},engine.libraryImageMetadata,
            explicitSelection?function(w,h,d){return LibraryLayout.bestFit(w,h,d,suggestionCropLimit)}:LibraryLayout.bestFit)
        announce(explicitSelection?qsTr("Assign every selected image to a display, then save."):qsTr("Review the suggested display assignments. Choose any missing images, then save the scene."),false)
    }
    function setImage(id,url) {
        if(!editing)return
        var next=Object.assign({},members)
        if(url)next[id]=url;else delete next[id]
        members=next
    }
    readonly property bool hasUnsavedSet:editing&&dirty
    readonly property bool canSaveUnsavedSet:hasUnsavedSet&&memberCount>=2&&unplacedImages.length===0&&!!nameField.text.trim()&&!engine.assignmentError
    function discardUnsavedSet(){load(editId)}
    function saveUnsavedSet(){return save()}
    function save() {
        if(!editing)return false
        refreshData()
        if(engine.assignmentError){announce(engine.assignmentError,true);return false}
        if(editId && signature(sets[editId])!==original){announce(qsTr("This scene changed elsewhere. Reload it before saving."),true);return false}
        if(unplacedImages.length){announce(qsTr("Assign every selected image before saving."),true);return false}
        if(memberCount<2 || !nameField.text.trim()){announce(qsTr("Enter a name and choose images for at least two displays."),true);return false}
        var result=engine.saveWallpaperSet(editId,nameField.text.trim(),members)
        if(result.error){announce(result.error,true);return false}
        refreshData();load(result.id);announce(qsTr("wallpaper scene saved."),false)
        return true
    }
    function activateFromGallery(id){
        if(editing||dirty)return
        load(id);activate()
    }
    function deleteFromGallery(id){
        if(editing||dirty)return
        load(id);confirmDelete.open()
    }
    function backToGallery(){
        if(dirty){discard.leaveEditor=true;discard.open();return}
        load("");editing=false
    }
    function activate() {
        refreshData()
        if(dirty || !editId || signature(sets[editId])!==original) {announce(qsTr("Save or reload the scene before activating it."),true);return}
        var error=engine.activateWallpaperSet(editId)
        announce(error || qsTr("wallpaper scene requested on all member displays."),!!error)
    }
    function remove() {
        refreshData()
        if(signature(sets[editId])!==original){announce(qsTr("This scene changed elsewhere. Reload before deleting."),true);return}
        var error=engine.deleteWallpaperSet(editId)
        if(error){announce(error,true);return}
        refreshData();load("");announce(qsTr("Scene deleted. Original wallpapers are unchanged."),false)
    }
    function openBulk(urls){bulk.openFor(urls||[])}
    BulkCompanionDialog {
        id:bulk;engine:win.engine;anchors.centerIn:parent
        width:Math.min(win.width-24,1020);height:Math.min(win.height-24,760)
        onSaved:function(count){win.refreshData();win.announce(qsTr("%1 scenes created.").arg(count),false)}
        onReviewRequested:function(urls,name){win.requestDraft(urls,name,false)}
        onExistingRequested:function(id){win.requestLoad(id)}
    }
    function chooseImage(id) {
        picker.displayId=id
        var pool=engine.centralFiles().slice()
        suggestedUrls.forEach(function(u){if(pool.indexOf(u)<0)pool.push(u)})
        picker.pool=pool.sort(function(a,b){return engine.filenameFor(a).localeCompare(engine.filenameFor(b))||a.localeCompare(b)})
        imageSearch.text=""
        picker.chosen=members[id] || ""
        suggestedOnly.checked=suggestedUrls.length>0
        picker.open()
    }
    onVisibleChanged: if(visible) {
        refreshData()
        if(!initialised){load("");initialised=true}
    }
    Component.onCompleted:if(visible&&!initialised){refreshData();load("");initialised=true}
    Timer {interval:2000;repeat:true;running:win.visible;onTriggered:win.refreshData()}
    QQC.Dialog {
        id:discard;title:qsTr("Discard unsaved changes?");modal:true;anchors.centerIn:parent
        property string pendingId:""
        property var draftUrls:[]
        property string draftName:""
        property bool explicitDraft:false
        property bool leaveEditor:false
        standardButtons:QQC.Dialog.Yes|QQC.Dialog.No
        onAccepted:{if(leaveEditor){win.load("");win.editing=false}else if(draftUrls.length)win.loadDraft(draftUrls,draftName,explicitDraft);else{win.load(pendingId);win.editing=true}draftUrls=[];leaveEditor=false}
        onRejected:{draftUrls=[];leaveEditor=false}
        QQC.Label {text:qsTr("Your unsaved scene edits will be lost.")}
    }
    QQC.Dialog {
        id:confirmDelete;title:qsTr("Delete wallpaper scene?");modal:true;anchors.centerIn:parent
        standardButtons:QQC.Dialog.Yes|QQC.Dialog.No
        onAccepted:win.remove()
        QQC.Label {text:qsTr("Only the saved scene is removed, not its image files.")}
    }
    QQC.Dialog {
        id:picker;title:qsTr("Choose wallpaper");modal:true;anchors.centerIn:parent
        width:Math.min(win.width-32,760);height:Math.min(win.height-32,560)
        property string displayId:""
        property var pool:[]
        property string chosen:""
        property var filtered:pool.filter(function(u){
            return (!(win.explicitSelection || suggestedOnly.checked) || win.suggestedUrls.indexOf(u)>=0) && (engine.filenameFor(u)+" "+u).toLowerCase().indexOf(imageSearch.text.toLowerCase())>=0
        })
        contentItem:ColumnLayout {
            spacing:8
            ArcaneTextField {id:imageSearch;Layout.fillWidth:true;placeholderText:qsTr("Search the central library…")}
            ArcaneCheckBox {id:suggestedOnly;visible:win.suggestedUrls.length>0 && !win.explicitSelection;text:qsTr("Suggested images only")}
            QQC.Label {text:qsTr("%1 images").arg(picker.filtered.length)}
            GridView {
                id:imageGrid;Layout.fillWidth:true;Layout.fillHeight:true;clip:true
                cellWidth:width/Math.max(1,Math.floor(width/150));cellHeight:116
                model:picker.filtered
                QQC.ScrollBar.vertical:QQC.ScrollBar {}
                delegate:Item {
                    required property string modelData
                    width:imageGrid.cellWidth;height:imageGrid.cellHeight
                    Rectangle {anchors.fill:parent;anchors.margins:3;radius:5;color:picker.chosen===modelData?Native.Appearance.colors.selection:Native.Appearance.colors.panel}
                    ColumnLayout {
                        anchors.fill:parent;anchors.margins:7
                        ArcanePreview {originalSource:modelData;Layout.fillWidth:true;Layout.fillHeight:true;fillMode:Image.PreserveAspectFit;previewEdge:256;asynchronous:true
                            ArtworkHoverDetails {anchors.fill:parent;artworkUrl:String(parent.originalSource);engine:win.engine;detailsFor:win.artworkDetailsFor}
                        }
                        QQC.Label {text:engine.filenameFor(modelData);Layout.fillWidth:true;elide:Text.ElideMiddle;font.pixelSize:11;color:Native.Appearance.colors.text}
                    }
                    MouseArea {
                        anchors.fill:parent;onClicked:picker.chosen=modelData
                        onDoubleClicked:{win.setImage(picker.displayId,modelData);picker.close()}
                    }
                }
            }
            RowLayout {
                QQC.Label {text:picker.chosen?engine.filenameFor(picker.chosen):qsTr("Select an image");Layout.fillWidth:true;elide:Text.ElideMiddle}
                ArcaneButton {text:qsTr("Cancel");onClicked:picker.close()}
                ArcaneButton {text:qsTr("Choose");enabled:picker.chosen!=="";onClicked:{win.setImage(picker.displayId,picker.chosen);picker.close()}}
            }
        }
    }
    ColumnLayout {
        anchors.fill:parent;anchors.margins:12;spacing:10
        RowLayout {
            Layout.fillWidth:true
            ArcaneToolButton {objectName:"backToSets";visible:win.editing;text:qsTr("Back");icon.name:"go-previous";onClicked:win.backToGallery()}
            QQC.Label {text:win.editing?(win.editId?qsTr("Edit wallpaper scene"):qsTr("New wallpaper scene")):qsTr("wallpaper scenes");font.pixelSize:22;font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true;elide:Text.ElideRight}
            ArcaneButton {objectName:"discoverSets";visible:!win.editing;text:qsTr("Discover scenes…");icon.name:"view-grid";onClicked:win.openBulk([])}
            ArcaneButton {objectName:"newSet";visible:!win.editing;text:qsTr("New scene");icon.name:"list-add";onClicked:win.requestLoad("")}
        }
        QQC.Label {visible:!win.editing;text:qsTr("Coordinated wallpapers for your displays.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
        RowLayout {
            visible:!win.editing;Layout.fillWidth:true
            ArcaneTextField {objectName:"setSearch";Layout.fillWidth:true;placeholderText:qsTr("Search saved scenes…");text:win.galleryQuery;onTextChanged:win.galleryQuery=text}
            QQC.Label {text:qsTr("%1 scenes").arg(win.gallerySets.length);color:Native.Appearance.colors.muted}
        }
        GridView {
            id:gallery;objectName:"setGallery";visible:!win.editing;Layout.fillWidth:true;Layout.fillHeight:true;clip:true
            cellWidth:width/Math.max(1,Math.floor(width/330));cellHeight:220
            model:win.gallerySets
            QQC.ScrollBar.vertical:QQC.ScrollBar {}
            delegate:Item {
                id:card;required property var modelData
                readonly property var record:win.sets[modelData.id]||({})
                readonly property var memberMap:record.members||({})
                width:gallery.cellWidth;height:gallery.cellHeight
                Rectangle {anchors.fill:parent;anchors.margins:4;radius:7;color:"transparent"}
                ColumnLayout {
                    anchors.fill:parent;anchors.margins:12;spacing:6
                    GridLayout {
                        Layout.fillWidth:true;Layout.fillHeight:true;columns:Math.max(1,Math.min(2,Object.keys(card.memberMap).length))
                        Repeater {
                            model:Object.keys(card.memberMap).sort(function(a,b){var x=win.displays.findIndex(function(d){return d.id===a}),y=win.displays.findIndex(function(d){return d.id===b});return x-y||a.localeCompare(b)})
                            delegate:ColumnLayout {
                                required property string modelData
                                Layout.fillWidth:true;Layout.fillHeight:true;Layout.preferredWidth:1
                                ArcanePreview {originalSource:card.memberMap[modelData]||"";Layout.fillWidth:true;Layout.fillHeight:true;fillMode:Image.PreserveAspectFit;previewEdge:512;asynchronous:true
                                    ArtworkHoverDetails {anchors.fill:parent;artworkUrl:String(parent.originalSource);engine:win.engine;detailsFor:win.artworkDetailsFor;suspended:gallery.moving}
                                }
                                QQC.Label {text:win.displayName(modelData);color:Native.Appearance.colors.muted;font.pixelSize:10;Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight}
                            }
                        }
                    }
                    QQC.Label {text:card.modelData.label;font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true;elide:Text.ElideRight}
                    RowLayout {
                        Layout.fillWidth:true
                        QQC.Label {text:qsTr("%1 displays").arg(Object.keys(card.memberMap).length);color:Native.Appearance.colors.muted;Layout.fillWidth:true;elide:Text.ElideRight}
                        ArcaneButton {text:qsTr("Activate");icon.name:"media-playback-start";enabled:!engine.assignmentError;onClicked:win.activateFromGallery(card.modelData.id);QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("Activate on member displays; offline activation requires a matching synchronised arrangement.")}
                        ArcaneToolButton {text:qsTr("Edit");icon.name:"document-edit";onClicked:win.requestLoad(card.modelData.id)}
                        ArcaneToolButton {text:"⋮";Accessible.name:qsTr("Scene actions");onClicked:cardMenu.open()
                            QQC.Menu {id:cardMenu;QQC.MenuItem {text:qsTr("Delete scene…");enabled:!engine.assignmentError;onTriggered:win.deleteFromGallery(card.modelData.id)}}
                        }
                    }
                }
            }
            QQC.Label {anchors.centerIn:parent;visible:!gallery.count;text:win.setList.length?qsTr("No scenes match your search."):qsTr("No saved scenes. Create one or discover companions.");color:Native.Appearance.colors.muted;wrapMode:Text.WordWrap;width:Math.max(1,parent.width-20);horizontalAlignment:Text.AlignHCenter}
        }
        RowLayout {
            visible:win.editing;Layout.fillWidth:true
            QQC.Label {text:qsTr("Scene name");color:Native.Appearance.colors.text}
            ArcaneTextField {id:nameField;objectName:"setName";Layout.fillWidth:true;placeholderText:qsTr("e.g. Star Wars")}
        }
        QQC.Label {visible:win.editing;text:qsTr("%1 displays selected · at least 2 required").arg(win.memberCount);color:Native.Appearance.colors.muted}
        QQC.Label {visible:win.editing&&win.explicitSelection;text:qsTr("%1 of %2 selected images assigned").arg(win.suggestedUrls.length-win.unplacedImages.length).arg(win.suggestedUrls.length);color:win.unplacedImages.length?Native.Appearance.colors.warning:Native.Appearance.colors.success}
        RowLayout {
            visible:win.editing&&win.suggestedUrls.length>0;Layout.fillWidth:true
            QQC.Label {text:qsTr("Suggestion crop limit");color:Native.Appearance.colors.muted}
            ArcaneComboBox {
                objectName:"setCropTolerance"
                model:[qsTr("Strict (5%)"),qsTr("Balanced (10%)"),qsTr("Relaxed (20%)")]
                currentIndex:win.suggestionCropLimit<=0.05?0:win.suggestionCropLimit<=0.10?1:2
                onActivated:win.suggestionCropLimit=[0.05,0.10,0.20][currentIndex]
            }
            ArcaneButton {text:qsTr("Suggest missing");onClicked:win.suggestMissing()}
            Item {Layout.fillWidth:true}
        }
        GridView {
            id:displayList;visible:win.editing;Layout.fillWidth:true;Layout.fillHeight:true;clip:true
            cellWidth:width/Math.max(1,Math.floor(width/340));cellHeight:260
            model:win.displays
            QQC.ScrollBar.vertical:QQC.ScrollBar {}
            delegate:Item {
                id:displayCard;required property var modelData
                readonly property string imageUrl:win.members[modelData.id]||""
                width:displayList.cellWidth;height:displayList.cellHeight
                Rectangle {anchors.fill:parent;anchors.margins:4;radius:6;color:Native.Appearance.colors.panel}
                ColumnLayout {
                    anchors.fill:parent;anchors.margins:12;spacing:5
                    Item {
                        Layout.fillWidth:true;Layout.fillHeight:true
                        Rectangle {
                            anchors.centerIn:parent
                            readonly property real ratio:displayCard.modelData.width>0&&displayCard.modelData.height>0?displayCard.modelData.width/displayCard.modelData.height:16/9
                            width:Math.min(parent.width,parent.height*ratio);height:width/ratio
                            color:Native.Appearance.colors.background;radius:4;border.color:Native.Appearance.colors.border;clip:true
                            ArcanePreview {id:preview;anchors.fill:parent;anchors.margins:3;originalSource:displayCard.imageUrl;fillMode:Image.PreserveAspectCrop;clip:true;previewEdge:1024;asynchronous:true
                                ArtworkHoverDetails {anchors.fill:parent;artworkUrl:String(parent.originalSource);engine:win.engine;detailsFor:win.artworkDetailsFor}
                            }
                            QQC.Label {anchors.centerIn:parent;visible:!displayCard.imageUrl||preview.status===Image.Error;text:displayCard.imageUrl?qsTr("Image unavailable"):qsTr("No image selected");color:Native.Appearance.colors.muted}
                        }
                    }
                    QQC.Label {text:displayCard.modelData.label;font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true;elide:Text.ElideRight}
                    QQC.Label {
                        text:(displayCard.modelData.width>0&&displayCard.modelData.height>0?displayCard.modelData.width+" × "+displayCard.modelData.height+" · ":"")+(!displayCard.modelData.available?qsTr("Offline or unavailable"):displayCard.modelData.group?qsTr("Synchronised rotation"):displayCard.modelData.linked?qsTr("Legacy duo active"):displayCard.modelData.local&&displayCard.modelData.ready?qsTr("Ready"):qsTr("Local source not ready"))
                        color:displayCard.modelData.available&&displayCard.modelData.local&&displayCard.modelData.ready&&!displayCard.modelData.linked?Native.Appearance.colors.success:Native.Appearance.colors.warning;Layout.fillWidth:true;elide:Text.ElideRight
                    }
                    QQC.Label {text:displayCard.imageUrl?engine.filenameFor(displayCard.imageUrl):qsTr("Not included in scene");color:Native.Appearance.colors.accentText;Layout.fillWidth:true;elide:Text.ElideMiddle}
                    QQC.Label {
                        readonly property var loss:win.cropFor(displayCard.imageUrl,displayCard.modelData)
                        visible:!!displayCard.imageUrl&&loss!==null
                        text:loss===null?"":loss<0.005?qsTr("Native aspect fit"):qsTr("Estimated crop: %1%").arg(Math.round(loss*100))
                        color:loss!==null&&loss>0.10?Native.Appearance.colors.warning:Native.Appearance.colors.muted;Layout.fillWidth:true;elide:Text.ElideRight
                    }
                    RowLayout {
                        Layout.fillWidth:true
                        ArcaneButton {text:displayCard.imageUrl?qsTr("Change image…"):qsTr("Choose image…");onClicked:win.chooseImage(displayCard.modelData.id)}
                        ArcaneToolButton {text:qsTr("Remove");visible:!!displayCard.imageUrl;onClicked:win.setImage(displayCard.modelData.id,"")}
                    }
                }
            }
        }
        QQC.Label {visible:engine.assignmentError!=="";text:engine.assignmentError;color:Native.Appearance.colors.danger;Layout.fillWidth:true;wrapMode:Text.WordWrap}
        QQC.Label {visible:win.notice!=="";text:win.notice;color:win.problem?Native.Appearance.colors.danger:Native.Appearance.colors.success;Layout.fillWidth:true;wrapMode:Text.WordWrap}
        RowLayout {
            id:sceneFooter
            Layout.fillWidth:true;visible:win.editing||!win.embedded||win.sharedSettings
            QQC.Label {visible:win.editing;text:win.dirty?qsTr("Unsaved changes"):qsTr("No unsaved changes");color:win.dirty?Native.Appearance.colors.warning:Native.Appearance.colors.muted;Layout.fillWidth:true}
            Item {visible:!win.editing;Layout.fillWidth:true}
            ArcaneButton {visible:win.editing;text:qsTr("Discard");onClicked:win.backToGallery()}
            ArcaneButton {objectName:"saveSet";visible:win.editing;text:qsTr("Save scene");enabled:win.memberCount>=2&&win.unplacedImages.length===0&&nameField.text.trim()!==""&&!engine.assignmentError&&win.dirty;onClicked:win.save()}
            ArcaneButton {visible:!win.embedded&&!win.editing;text:qsTr("Close");onClicked:win.returnToLibrary()}
        }
    }
}
