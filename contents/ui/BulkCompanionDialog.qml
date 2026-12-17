import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Dialogs as Dialogs
import Arcane.Wallpaper.Native 1.0 as Native
import "companionDiscovery.js" as Companions
import "libraryLayout.js" as LibraryLayout

QQC.Dialog {
    id:win
    required property var engine
    signal saved(int count)
    signal reviewRequested(var urls,string name)
    signal existingRequested(string id)
    title:qsTr("Discover wallpaper scenes")
    modal:true
    property var selectedScope:[]
    property string folderPath:""
    property bool recursive:true
    readonly property var scope:folderPath?Array.prototype.slice.call(scanner.files):selectedScope
    property var proposals:[]
    property var approved:[]
    property var names:({})
    property var displays:[]
    property string notice:""
    property bool problem:false
    property bool analysed:false
    property string scopeSignature:""
    readonly property var collections:catalogue.data.collections||({})
    readonly property var destinations:[{id:"",label:qsTr("Do not add to a collection")}].concat(Object.keys(collections).map(function(id){return {id:id,label:collections[id].name}}).sort(function(a,b){return a.label.localeCompare(b.label)}))
    readonly property int readyCount:proposals.filter(function(p){return p.status==="ready"}).length
    readonly property int reviewCount:proposals.filter(function(p){return p.status==="review"}).length
    readonly property int existingCount:proposals.filter(function(p){return p.status==="existing"}).length
    Native.WallpaperCatalogue {id:catalogue}
    Native.LibrarySourceScanner {
        id:scanner
        objectName:"bulkScanner"
        folders:win.visible&&win.folderPath?({[win.folderPath]:{enabled:true,recursive:win.recursive}}):({})
    }
    Native.LibraryImageIndex {id:metadata;objectName:"bulkMetadata"}
    function resetResults(){
        proposals=[];approved=[];names={};notice="";problem=false;analysed=false
    }
    function openFor(urls){
        selectedScope=Array.prototype.slice.call(urls||[])
        folderPath="";recursive=true;resetResults()
        catalogue.reload();destination.currentIndex=0
        open()
        if(!selectedScope.length)chooseFolder.open()
    }
    onFolderPathChanged:resetResults()
    onRecursiveChanged:resetResults()
    function updateScope(){
        var signature=JSON.stringify(scope.slice().sort())
        if(scopeSignature!==signature){
            scopeSignature=signature
            resetResults()
            metadata.request(scope)
        }
    }
    onScopeChanged:if(visible)updateScope()
    onOpened:{scopeSignature="";updateScope()}
    function analyse(){
        resetResults()
        engine.reloadAssignments()
        if(!catalogue.reload()||engine.assignmentError){notice=catalogue.error||engine.assignmentError;problem=true;return}
        displays=engine.centralDisplays()
        if(displays.length<2){notice=qsTr("Register at least two displays before discovering scenes.");problem=true;return}
        if(folderPath&&scanner.status[folderPath]!=="ready"){notice=qsTr("Wait for a readable folder scan.");problem=true;return}
        var rows=Companions.bulkProposals(scope,displays,catalogue.data.sets||{},
            function(u){return catalogue.assignmentIds(u)},metadata.details,LibraryLayout.bestFit,
            function(u){return catalogue.canonicalImage(u)})
        proposals=rows
        analysed=true
        notice=rows.length?qsTr("Review the previews and tick the scenes you want to create."):qsTr("No companion candidates found.")
    }
    function toggle(id,checked){
        if(checked&&approved.indexOf(id)<0)approved=approved.concat([id])
        else if(!checked)approved=approved.filter(function(k){return k!==id})
    }
    function setName(id,value){
        var next=Object.assign({},names);next[id]=value;names=next
    }
    function displayName(id){
        var d=displays.find(function(row){return row.id===id});return d?d.label:id
    }
    function chosenDrafts(){
        return proposals.filter(function(p){return p.status==="ready"&&approved.indexOf(p.id)>=0})
            .map(function(p){return {name:names[p.id]===undefined?p.name:names[p.id],members:p.members}})
    }
    function save(){
        var drafts=chosenDrafts()
        var row=destinations[destination.currentIndex]
        if(!row){notice=qsTr("Choose a destination.");problem=true;return}
        var ids=catalogue.saveCompanionBatch(drafts,row.id)
        if(!ids.length){notice=catalogue.error||qsTr("No scenes saved.");problem=true;return}
        engine.reloadAssignments()
        close();saved(ids.length)
    }
    Dialogs.FolderDialog {
        id:chooseFolder
        title:qsTr("Choose companion wallpaper folder")
        onAccepted:{var path=scanner.localPath(selectedFolder);if(path)win.folderPath=path}
    }
    contentItem:ColumnLayout {
        spacing:7
        QQC.Label {
            text:qsTr("Find companion candidates in the selected images or a folder. Nothing is created until you approve and save. Aspect ratio can suggest a display, but never establishes a companion relationship.")
            Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.muted
        }
        RowLayout {
            Layout.fillWidth:true
            QQC.Label {
                text:win.folderPath||qsTr("%1 selected library images").arg(win.selectedScope.length)
                Layout.fillWidth:true;elide:Text.ElideMiddle;color:Native.Appearance.colors.text
            }
            QQC.Button {text:qsTr("Choose folder…");onClicked:chooseFolder.open()}
            QQC.Button {text:qsTr("Use selection");visible:!!win.folderPath&&win.selectedScope.length>0;onClicked:win.folderPath=""}
        }
        RowLayout {
            Layout.fillWidth:true
            ArcaneCheckBox {visible:!!win.folderPath;text:qsTr("Include subfolders");checked:win.recursive;onToggled:win.recursive=checked}
            QQC.Label {
                Layout.fillWidth:true;elide:Text.ElideRight
                text:scanner.scanning?qsTr("Scanning…"):metadata.indexing?qsTr("Reading image sizes…"):win.folderPath&&scanner.status[win.folderPath]==="unavailable"?qsTr("Folder unavailable"):qsTr("%1 images in scope").arg(win.scope.length)
                color:Native.Appearance.colors.muted
            }
            QQC.Button {objectName:"discoverCompanions";text:qsTr("Discover companions");enabled:win.scope.length>1&&!scanner.scanning&&!metadata.indexing;onClicked:win.analyse()}
        }
        RowLayout {
            Layout.fillWidth:true
            QQC.Label {text:qsTr("%1 ready · %2 need review · %3 existing").arg(win.readyCount).arg(win.reviewCount).arg(win.existingCount);Layout.fillWidth:true;color:Native.Appearance.colors.muted;elide:Text.ElideRight}
            QQC.Button {objectName:"approveAllReady";text:qsTr("Approve all ready");enabled:win.readyCount>0;onClicked:win.approved=win.proposals.filter(function(p){return p.status==="ready"}).map(function(p){return p.id})}
            QQC.Button {objectName:"clearApprovals";text:qsTr("Clear");enabled:win.approved.length>0;onClicked:win.approved=[]}
        }
        ListView {
            id:results;objectName:"companionResults";Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:7
            model:win.proposals
            QQC.ScrollBar.vertical:QQC.ScrollBar {}
            delegate:Rectangle {
                id:row;required property var modelData
                width:Math.max(1,results.width-12)
                height:rowDetails.implicitHeight+16;radius:6;color:Native.Appearance.colors.panel
                ColumnLayout {
                    id:rowDetails
                    anchors.left:parent.left;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;anchors.margins:8;spacing:5
                    RowLayout {
                        Layout.fillWidth:true
                        ArcaneCheckBox {visible:row.modelData.status==="ready";checked:win.approved.indexOf(row.modelData.id)>=0;onToggled:win.toggle(row.modelData.id,checked)}
                        QQC.TextField {
                            objectName:"proposalName"
                            visible:row.modelData.status==="ready"
                            Layout.fillWidth:true
                            text:win.names[row.modelData.id]===undefined?row.modelData.name:win.names[row.modelData.id]
                            onTextEdited:win.setName(row.modelData.id,text)
                        }
                        QQC.Label {visible:row.modelData.status!=="ready";text:row.modelData.name;Layout.fillWidth:true;elide:Text.ElideRight;font.bold:true;color:Native.Appearance.colors.text}
                        QQC.Label {
                            text:row.modelData.status==="existing"?qsTr("Already saved"):row.modelData.status==="ready"?qsTr("Ready for approval"):qsTr("Needs review")
                            color:row.modelData.status==="review"?Native.Appearance.colors.warning:Native.Appearance.colors.success
                        }
                        QQC.Button {
                            visible:row.modelData.status!=="ready"
                            text:row.modelData.status==="existing"?qsTr("Open scene"):qsTr("Review manually…")
                            onClicked:{
                                var proposal=row.modelData
                                win.close()
                                if(proposal.existingId)win.existingRequested(proposal.existingId)
                                else win.reviewRequested(proposal.urls,proposal.name)
                            }
                        }
                    }
                    QQC.Label {
                        text:(row.modelData.evidence==="stem"?qsTr("Matching filename stem"):row.modelData.evidence==="folder"?qsTr("Explicit companion folder"):qsTr("No reliable match"))+" · "+row.modelData.folder
                        color:Native.Appearance.colors.muted;font.pixelSize:11;Layout.fillWidth:true;elide:Text.ElideMiddle
                    }
                    QQC.Label {
                        visible:row.modelData.status==="review"&&row.modelData.urls.length>8
                        text:qsTr("Showing 8 of %1 candidates; open manual review for the full selection.").arg(row.modelData.urls.length)
                        color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap
                    }
                    GridLayout {
                        Layout.fillWidth:true
                        columns:Math.max(1,Math.min(4,row.modelData.urls.length))
                        Repeater {
                            model:row.modelData.status==="review"?row.modelData.urls.slice(0,8):row.modelData.urls
                            delegate:ColumnLayout {
                                required property string modelData
                                readonly property string mapped:Object.keys(row.modelData.members).find(function(id){return row.modelData.members[id]===modelData})||""
                                Layout.fillWidth:true;Layout.preferredWidth:1
                                ArcanePreview {originalSource:modelData;Layout.fillWidth:true;Layout.preferredHeight:90;fillMode:Image.PreserveAspectFit;previewEdge:256;asynchronous:true
                                    ArtworkHoverDetails {anchors.fill:parent;artworkUrl:String(parent.originalSource);engine:win.engine}
                                }
                                QQC.Label {text:mapped?win.displayName(mapped):qsTr("Unassigned");color:mapped?Native.Appearance.colors.muted:Native.Appearance.colors.warning;Layout.fillWidth:true;elide:Text.ElideRight}
                                QQC.Label {text:engine.filenameFor(modelData);color:Native.Appearance.colors.muted;font.pixelSize:11;Layout.fillWidth:true;elide:Text.ElideMiddle}
                            }
                        }
                    }
                }
            }
            QQC.Label {anchors.centerIn:parent;visible:!results.count;text:win.analysed?qsTr("No proposals"):qsTr("Choose a scope and discover companions");color:Native.Appearance.colors.muted}
        }
        QQC.Label {visible:!!win.notice;text:win.notice;color:win.problem?Native.Appearance.colors.danger:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
        RowLayout {
            Layout.fillWidth:true
            QQC.Label {text:qsTr("Add to collection");color:Native.Appearance.colors.muted}
            QQC.ComboBox {id:destination;objectName:"collectionDestination";Layout.fillWidth:true;model:win.destinations;textRole:"label"}
        }
        RowLayout {
            Item {Layout.fillWidth:true}
            QQC.Button {objectName:"cancelCompanions";text:qsTr("Cancel");onClicked:win.close()}
            QQC.Button {objectName:"createCompanions";text:qsTr("Create %1 approved scenes").arg(win.approved.length);enabled:win.approved.length>0&&win.chosenDrafts().every(function(p){return !!p.name.trim()});onClicked:win.save()}
        }
    }
}
