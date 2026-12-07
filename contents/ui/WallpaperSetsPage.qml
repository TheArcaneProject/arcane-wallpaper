import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import "companionDiscovery.js" as Companions
import "libraryLayout.js" as LibraryLayout
import "librarySelection.js" as Selection

Item {
    id:win
    required property var engine
    signal returnToLibrary()
    property var sets: ({})
    property var displays: []
    property var members: ({})
    property var suggestedUrls: []
    property bool explicitSelection: false
    readonly property var unplacedImages: explicitSelection?Selection.missing(suggestedUrls,members):[]
    property string editId: ""
    property string original: ""
    property string notice: ""
    property bool problem: false
    property bool initialised: false
    property var setList: Object.keys(sets).map(function(id){return {id:id,label:sets[id].name}}).sort(function(a,b){return a.label.localeCompare(b.label)||a.id.localeCompare(b.id)})
    readonly property int memberCount: Object.keys(members).length
    readonly property bool dirty: signature({name:nameField.text.trim(),members:members})!==original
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
        editId=record?id:""
        suggestedUrls=[]
        explicitSelection=false
        nameField.text=record?record.name:""
        members=record?Object.assign({},record.members):({})
        original=signature({name:nameField.text,members:members})
        announce("",false)
        var index=setList.findIndex(function(s){return s.id===editId})
        savedChoice.currentIndex=index
    }
    function requestLoad(id) {
        if(dirty) {discard.pendingId=id;discard.draftUrls=[];discard.explicitDraft=false;discard.open();return}
        load(id)
    }
    function requestDraft(urls,name,explicit) {
        refreshData()
        if(dirty) {discard.pendingId="";discard.draftUrls=urls;discard.draftName=name;discard.explicitDraft=!!explicit;discard.open();return}
        loadDraft(urls,name,!!explicit)
    }
    function loadDraft(urls,name,explicit) {
        load("")
        suggestedUrls=urls.slice()
        explicitSelection=!!explicit
        nameField.text=name||""
        members=Companions.draftMembers(suggestedUrls,displays,function(u){return engine.assignmentIds(u)},engine.libraryImageMetadata,LibraryLayout.bestFit)
        announce(explicitSelection?qsTr("Assign every selected image to a display, then save."):qsTr("Review the suggested display assignments. Choose any missing images, then save the set."),false)
    }
    function setImage(id,url) {
        var next=Object.assign({},members)
        if(url)next[id]=url;else delete next[id]
        members=next
    }
    function save() {
        refreshData()
        if(engine.assignmentError){announce(engine.assignmentError,true);return}
        if(editId && signature(sets[editId])!==original){announce(qsTr("This set changed elsewhere. Reload it before saving."),true);return}
        if(unplacedImages.length){announce(qsTr("Assign every selected image before saving."),true);return}
        if(memberCount<2 || !nameField.text.trim()){announce(qsTr("Enter a name and choose images for at least two displays."),true);return}
        var result=engine.saveWallpaperSet(editId,nameField.text.trim(),members)
        if(result.error){announce(result.error,true);return}
        refreshData();load(result.id);announce(qsTr("Wallpaper set saved."),false)
    }
    function activate() {
        refreshData()
        if(dirty || !editId || signature(sets[editId])!==original) {announce(qsTr("Save or reload the set before activating it."),true);return}
        var error=engine.activateWallpaperSet(editId)
        announce(error || qsTr("Wallpaper set requested on all member displays."),!!error)
    }
    function remove() {
        refreshData()
        if(signature(sets[editId])!==original){announce(qsTr("This set changed elsewhere. Reload before deleting."),true);return}
        var error=engine.deleteWallpaperSet(editId)
        if(error){announce(error,true);return}
        refreshData();load("");announce(qsTr("Set deleted. Original wallpapers are unchanged."),false)
    }
    function openBulk(urls){bulk.openFor(urls||[])}
    BulkCompanionDialog {
        id:bulk;engine:win.engine;anchors.centerIn:parent
        width:Math.min(win.width-24,1020);height:Math.min(win.height-24,760)
        onSaved:function(count){win.refreshData();win.announce(qsTr("%1 companion sets created.").arg(count),false)}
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
    Timer {interval:2000;repeat:true;running:win.visible;onTriggered:win.refreshData()}
    QQC.Dialog {
        id:discard;title:qsTr("Discard unsaved changes?");modal:true;anchors.centerIn:parent
        property string pendingId:""
        property var draftUrls:[]
        property string draftName:""
        property bool explicitDraft:false
        standardButtons:QQC.Dialog.Yes|QQC.Dialog.No
        onAccepted:{if(draftUrls.length)win.loadDraft(draftUrls,draftName,explicitDraft);else win.load(pendingId);draftUrls=[]}
        onRejected:savedChoice.currentIndex=win.setList.findIndex(function(s){return s.id===win.editId})
        QQC.Label {text:qsTr("Your unsaved set edits will be lost.")}
    }
    QQC.Dialog {
        id:confirmDelete;title:qsTr("Delete wallpaper set?");modal:true;anchors.centerIn:parent
        standardButtons:QQC.Dialog.Yes|QQC.Dialog.No
        onAccepted:win.remove()
        QQC.Label {text:qsTr("Only the saved set is removed, not its image files.")}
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
            QQC.TextField {id:imageSearch;Layout.fillWidth:true;placeholderText:qsTr("Search the central library…")}
            QQC.CheckBox {id:suggestedOnly;visible:win.suggestedUrls.length>0 && !win.explicitSelection;text:qsTr("Suggested images only")}
            QQC.Label {text:qsTr("%1 images").arg(picker.filtered.length)}
            GridView {
                id:imageGrid;Layout.fillWidth:true;Layout.fillHeight:true;clip:true
                cellWidth:width/Math.max(1,Math.floor(width/150));cellHeight:116
                model:picker.filtered
                QQC.ScrollBar.vertical:QQC.ScrollBar {}
                delegate:Item {
                    required property string modelData
                    width:imageGrid.cellWidth;height:imageGrid.cellHeight
                    Rectangle {anchors.fill:parent;anchors.margins:3;radius:5;color:picker.chosen===modelData?"#503366":"#25202e"}
                    ColumnLayout {
                        anchors.fill:parent;anchors.margins:7
                        Image {source:modelData;Layout.fillWidth:true;Layout.fillHeight:true;fillMode:Image.PreserveAspectFit;sourceSize.width:220;sourceSize.height:130;asynchronous:true}
                        QQC.Label {text:engine.filenameFor(modelData);Layout.fillWidth:true;elide:Text.ElideMiddle;font.pixelSize:11;color:"#f5e8ef"}
                    }
                    MouseArea {
                        anchors.fill:parent;onClicked:picker.chosen=modelData
                        onDoubleClicked:{win.setImage(picker.displayId,modelData);picker.close()}
                    }
                }
            }
            RowLayout {
                QQC.Label {text:picker.chosen?engine.filenameFor(picker.chosen):qsTr("Select an image");Layout.fillWidth:true;elide:Text.ElideMiddle}
                QQC.Button {text:qsTr("Cancel");onClicked:picker.close()}
                QQC.Button {text:qsTr("Choose");enabled:picker.chosen!=="";onClicked:{win.setImage(picker.displayId,picker.chosen);picker.close()}}
            }
        }
    }
    ColumnLayout {
        anchors.fill:parent;anchors.margins:16;spacing:10
        QQC.Label {text:qsTr("Wallpaper sets");font.pixelSize:24;color:"#f5e8ef"}
        QQC.Label {text:qsTr("Choose one image for each display you want in the set. Save the combination without changing filenames or individual assignments.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
        RowLayout {
            Layout.fillWidth:true
            QQC.ComboBox {
                id:savedChoice;Layout.fillWidth:true;model:win.setList;textRole:"label"
                currentIndex:-1;displayText:currentIndex>=0?currentText:qsTr("Select a saved set")
                onActivated:{var row=win.setList[currentIndex];if(row)win.requestLoad(row.id)}
            }
            QQC.Button {text:qsTr("New set");onClicked:win.requestLoad("")}
            QQC.Button {text:qsTr("Bulk discover…");icon.name:"view-grid";onClicked:win.openBulk([])}
            QQC.Button {text:qsTr("Reload");enabled:win.editId!=="";onClicked:{win.refreshData();win.requestLoad(win.editId)}}
            QQC.Button {text:qsTr("Delete…");enabled:win.editId!=="" && !win.dirty;onClicked:confirmDelete.open()}
        }
        RowLayout {
            QQC.Label {text:qsTr("Set name");color:"#f5e8ef"}
            QQC.TextField {id:nameField;Layout.fillWidth:true;placeholderText:qsTr("e.g. Star Wars")}
        }
        QQC.Label {text:qsTr("%1 displays selected · at least 2 required").arg(win.memberCount);color:"#c9bfd2"}
        QQC.Label {visible:win.explicitSelection;text:qsTr("%1 of %2 selected images assigned").arg(win.suggestedUrls.length-win.unplacedImages.length).arg(win.suggestedUrls.length);color:win.unplacedImages.length?"#f0cc83":"#a4d8aa"}
        ListView {
            id:displayList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:8
            model:win.displays
            QQC.ScrollBar.vertical:QQC.ScrollBar {}
            delegate:Rectangle {
                id:displayCard
                required property var modelData
                readonly property string imageUrl:win.members[modelData.id] || ""
                width:Math.max(1,displayList.width-12);height:156;radius:6;color:"#25202e"
                RowLayout {
                    anchors.fill:parent;anchors.margins:10;spacing:12
                    Rectangle {
                        Layout.preferredWidth:Math.min(displayCard.width*0.36,230);Layout.fillHeight:true;color:"#19151f";radius:4
                        Image {id:preview;anchors.fill:parent;anchors.margins:4;source:displayCard.imageUrl;fillMode:Image.PreserveAspectFit;sourceSize.width:440;sourceSize.height:250;asynchronous:true}
                        QQC.Label {anchors.centerIn:parent;visible:!displayCard.imageUrl || preview.status===Image.Error;text:displayCard.imageUrl?qsTr("Image unavailable"):qsTr("No image selected");color:"#c9bfd2"}
                    }
                    ColumnLayout {
                        Layout.fillWidth:true;Layout.fillHeight:true
                        QQC.Label {text:displayCard.modelData.label;font.bold:true;color:"#f5e8ef";Layout.fillWidth:true;elide:Text.ElideRight}
                        QQC.Label {
                            text:!displayCard.modelData.available?qsTr("Offline or unavailable"):displayCard.modelData.group?qsTr("Named-set rotation"):displayCard.modelData.linked?qsTr("Legacy duo active"):displayCard.modelData.local && displayCard.modelData.ready?qsTr("Ready"):qsTr("Local source not ready")
                            color:displayCard.modelData.available && displayCard.modelData.local && displayCard.modelData.ready && !displayCard.modelData.linked?"#a4d8aa":"#f0cc83"
                            Layout.fillWidth:true;elide:Text.ElideRight
                        }
                        QQC.Label {text:displayCard.imageUrl?engine.filenameFor(displayCard.imageUrl):qsTr("Not included in set");color:"#d8c2f0";Layout.fillWidth:true;elide:Text.ElideMiddle}
                        Item {Layout.fillHeight:true}
                        RowLayout {
                            QQC.Button {text:qsTr("Choose image…");onClicked:win.chooseImage(displayCard.modelData.id)}
                            QQC.Button {text:qsTr("Remove");enabled:displayCard.imageUrl!=="";onClicked:win.setImage(displayCard.modelData.id,"")}
                        }
                    }
                }
            }
        }
        QQC.Label {visible:engine.assignmentError!=="";text:engine.assignmentError;color:"#ffaaaa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
        QQC.Label {visible:win.notice!=="";text:win.notice;color:win.problem?"#ffaaaa":"#a4d8aa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
        QQC.Label {text:qsTr("An enabled matching group activates this set for all its members, including offline members when they return. Otherwise activation is a one-off selection requiring all members to be ready and independent.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
        RowLayout {
            Item {Layout.fillWidth:true}
            QQC.Button {text:qsTr("Save set");enabled:win.memberCount>=2 && win.unplacedImages.length===0 && nameField.text.trim()!=="" && !engine.assignmentError && win.dirty;onClicked:win.save()}
            QQC.Button {text:qsTr("Activate set");enabled:win.editId!=="" && !win.dirty && !engine.assignmentError;onClicked:win.activate()}
            QQC.Button {text:qsTr("Close");onClicked:win.returnToLibrary()}
        }
    }
}
