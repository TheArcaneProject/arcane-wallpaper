import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import QtQuick.Controls as QQC
import QtQuick.Layouts
import "libraryLayout.js" as LibraryLayout

// Embedded editor: collection draft and persistence belong to CollectionsPage.
ColumnLayout {
    id:view
    property bool editing:false
    property var artworkEngine:null
    property var artworkDetailsFor:null
    property bool forSets:false
    property string orderMode:"shuffle"
    property var entries:[]
    property var setRecords:({})
    property var readableImages:[]
    property int thumbnailWidth:300
    property var labelFor:function(id){return id}
    property var folderFor:function(id){return ""}
    property string chosen:""
    readonly property int position:entries.indexOf(chosen)
    readonly property bool canMove:editing&&orderMode==="custom"&&position>=0
    signal modeRequested(string mode)
    signal moveRequested(string id,string where)
    signal dropRequested(string id,string target,bool after,var expected)
    readonly property bool dragEnabled:editing&&orderMode==="custom"
    function requestDrop(id,target,after,expected,wasSets){
        if(!dragEnabled||wasSets!==forSets||id===target||
           entries.indexOf(id)<0||entries.indexOf(target)<0||
           JSON.stringify(entries)!==JSON.stringify(expected))return
        chosen=id
        dropRequested(id,target,after,expected)
        Qt.callLater(reveal)
    }
    signal thumbnailWidthRequested(int value)
    spacing:7
    function selectFirst(){chosen=entries[0]||""}
    function select(id){if(entries.indexOf(id)>=0){chosen=id;reveal()}}
    function reveal(){
        if(position>=0&&grid.count>position)grid.positionViewAtIndex(position,GridView.Contain)
    }
    function requestMove(where){
        if(!canMove)return
        if((where==="first"||where==="up")&&position===0)return
        if((where==="last"||where==="down")&&position===entries.length-1)return
        if(["first","up","down","last"].indexOf(where)<0)return
        moveRequested(chosen,where)
        Qt.callLater(reveal)
    }
    onEntriesChanged:{
        if(entries.indexOf(chosen)<0)selectFirst()
        Qt.callLater(reveal)
    }
    onForSetsChanged:selectFirst()
    QQC.Label {
        text:qsTr("Display Order");font.pixelSize:19;font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true
    }
    RowLayout {
        Layout.fillWidth:true
        DisplayOrderButtons {
            objectName:"collectionOrderMode"
            Layout.fillWidth:true;Layout.minimumWidth:0
            mode:view.orderMode;enabled:view.editing&&view.entries.length>=2
            onModeRequested:function(mode){view.modeRequested(mode)}
        }
        GalleryZoomBar {id:sizeSlider;sliderName:"sequenceThumbnailSize";from:180;to:500;stepSize:20;value:view.thumbnailWidth;onMoved:view.thumbnailWidthRequested(Math.round(value))}
    }
    QQC.Label {
        text:(view.forSets?qsTr("Synchronised playback uses the saved scene order."):qsTr("Independent playback uses the saved order."))+" "+(view.orderMode==="shuffle"?qsTr("Shuffle remains active; custom order is retained."):view.orderMode==="filename"?(view.forSets?qsTr("Scenes play sequentially by scene name."):qsTr("Wallpapers play sequentially by filename.")):qsTr("Each cycle starts at the first saved entry. New entries follow in natural name order."))
        wrapMode:Text.WordWrap;Layout.fillWidth:true;color:Native.Appearance.colors.muted
    }
    Item {
        Layout.fillWidth:true;Layout.fillHeight:true
    GridView {
        id:grid;objectName:"collectionSequenceGrid"
        anchors.fill:parent;clip:true;focus:true
        readonly property var metrics:({columns:Math.max(1,Math.floor(width/cellWidth))})
        cellWidth:Math.min(Math.max(1,width-12),view.thumbnailWidth)
        cellHeight:Math.max(150,Math.ceil(cellWidth*0.57)+54)
        model:view.entries
        ScrollTooltipGuard {id:sequenceTipGuard;viewport:grid}
        QQC.ScrollBar.vertical:QQC.ScrollBar {}
        Keys.onPressed:function(event){
            var next=view.position
            if(event.key===Qt.Key_Left)next--
            else if(event.key===Qt.Key_Right)next++
            else if(event.key===Qt.Key_Up)next-=grid.metrics.columns
            else if(event.key===Qt.Key_Down)next+=grid.metrics.columns
            else return
            if(view.entries.length)view.select(view.entries[Math.max(0,Math.min(view.entries.length-1,next))])
            event.accepted=true
        }
        delegate:Item {
            id:tile;required property string modelData;required property int index
            objectName:"sequenceTile"+index
            width:grid.cellWidth;height:grid.cellHeight
            readonly property bool marked:view.chosen===modelData
            readonly property var members:view.forSets?((view.setRecords[modelData]||{}).members||{}):({"wallpaper":modelData})
            Rectangle {anchors.fill:parent;anchors.margins:3;radius:6;color:tile.marked?Native.Appearance.colors.selection:Native.Appearance.colors.panel;border.color:tile.marked?Native.Appearance.colors.accent:"transparent";border.width:tile.marked?2:1}
            ColumnLayout {
                anchors.fill:parent;anchors.margins:9;spacing:5
                GridLayout {
                    Layout.fillWidth:true;Layout.fillHeight:true
                    columns:Math.max(1,Math.min(2,Object.keys(tile.members).length))
                    Repeater {
                        model:Object.keys(tile.members).sort()
                        delegate:ArcanePreview {
                            required property string modelData
                            objectName:"sequenceArtworkPreview"
                            originalSource:tile.members[modelData]||""
                            showUnavailable:true
                            ArtworkHoverDetails {anchors.fill:parent;artworkUrl:String(parent.originalSource);engine:view.artworkEngine;detailsFor:view.artworkDetailsFor;scrollGuard:sequenceTipGuard;suspended:grid.moving||tileMouse.pressed}
                            Layout.fillWidth:true;Layout.fillHeight:true
                            fillMode:Image.PreserveAspectFit;previewEdge:1024
                            asynchronous:true
                        }
                    }
                }
                QQC.Label {text:view.labelFor(tile.modelData);textFormat:Text.PlainText;Layout.fillWidth:true;elide:Text.ElideMiddle;color:Native.Appearance.colors.text}
                QQC.Label {
                    objectName:"sequenceMembershipLabel"
                    text:view.forSets?qsTr("%1 displays").arg(Object.keys(tile.members).length):view.readableImages.indexOf(tile.modelData)>=0?view.folderFor(tile.modelData):qsTr("Unavailable or outside current folder membership")
                    textFormat:Text.PlainText;Layout.fillWidth:true;elide:Text.ElideMiddle;color:Native.Appearance.colors.muted;font.pixelSize:11
                }
            }
            Rectangle {
                anchors.top:parent.top;anchors.left:parent.left;anchors.margins:10
                width:Math.max(34,numberLabel.implicitWidth+14);height:27;radius:4;color:"#e622192d"
                QQC.Label {id:numberLabel;anchors.centerIn:parent;text:String(tile.index+1).padStart(2,"0");font.bold:true;color:Native.Appearance.colors.text}
            }
            QQC.Label {anchors.top:parent.top;anchors.right:parent.right;anchors.margins:12;visible:tile.marked;text:"✓";font.bold:true;color:Native.Appearance.colors.accentText;font.pixelSize:22}
            Rectangle {
                id:dragProxy
                width:Math.min(tile.width-12,180);height:38;radius:5;z:20
                color:"#654782";opacity:0.9
                visible:tileMouse.drag.active
                property var payload:null
                Drag.active:tileMouse.drag.active
                Drag.source:dragProxy
                Drag.keys:["arcane-collection-sequence"]
                Drag.supportedActions:Qt.MoveAction
                Drag.hotSpot.x:width/2;Drag.hotSpot.y:height/2
                QQC.Label {anchors.fill:parent;anchors.margins:7;text:view.labelFor(tile.modelData);color:"white";elide:Text.ElideMiddle;verticalAlignment:Text.AlignVCenter}
            }
            MouseArea {
                id:tileMouse;anchors.fill:parent;hoverEnabled:true
                preventStealing:view.dragEnabled
                cursorShape:!view.dragEnabled?Qt.ArrowCursor:drag.active?Qt.ClosedHandCursor:Qt.OpenHandCursor
                drag.target:view.dragEnabled?dragProxy:null
                drag.axis:Drag.XAndYAxis
                onPressed:function(mouse){
                    dragProxy.x=mouse.x-dragProxy.width/2;dragProxy.y=mouse.y-dragProxy.height/2
                    dragProxy.payload={id:tile.modelData,entries:view.entries.slice(),forSets:view.forSets}
                    if(view.dragEnabled)view.chosen=tile.modelData
                }
                onReleased:{
                    if(dragProxy.Drag.active)dragProxy.Drag.drop()
                    dragProxy.payload=null
                }
                onCanceled:{dragProxy.Drag.cancel();dragProxy.payload=null}
                onClicked:{grid.forceActiveFocus();view.select(tile.modelData)}
                onDoubleClicked:if(!view.forSets&&view.readableImages.indexOf(tile.modelData)>=0)Qt.openUrlExternally(tile.modelData)
            }
            DropArea {
                id:dropTarget
                anchors.fill:parent
                enabled:view.dragEnabled
                keys:["arcane-collection-sequence"]
                property bool insertAfter:false
                readonly property bool validDrop:containsDrag&&drag.source&&drag.source.payload&&drag.source.payload.id!==tile.modelData
                onEntered:function(event){insertAfter=event.x>width/2}
                onPositionChanged:function(event){insertAfter=event.x>width/2}
                onDropped:function(event){
                    var payload=event.source?event.source.payload:null
                    var target=tile.modelData,after=event.x>width/2
                    if(!payload||payload.id===target)return
                    event.acceptProposedAction()
                    // Rebuilding the grid may destroy its drag source; defer
                    // the model change until the mouse release has completed.
                    Qt.callLater(function(){view.requestDrop(payload.id,target,after,payload.entries,payload.forSets)})
                }
                Rectangle {
                    visible:dropTarget.validDrop
                    width:4;height:parent.height-8;y:4;radius:2;color:Native.Appearance.colors.accent;z:30
                    x:dropTarget.insertAfter?parent.width-width:0
                }
            }
            // ArtworkHoverDetails provides the filename and folder; do not
            // show a second, overlapping tooltip over the same artwork.
        }
        QQC.Label {anchors.centerIn:parent;visible:!grid.count;text:view.forSets?qsTr("No scenes in this set"):qsTr("No wallpapers in this collection");color:Native.Appearance.colors.muted}
    }
    GalleryZoomWheel {anchors.fill:parent;onZoomRequested:function(steps){view.thumbnailWidthRequested(Math.max(180,Math.min(500,Math.round(view.thumbnailWidth+20*steps))))}}
    }
    Flow {
        Layout.fillWidth:true;Layout.preferredHeight:childrenRect.height;spacing:5
        ArcaneButton {objectName:"sequenceFirst";text:qsTr("First");enabled:view.canMove&&view.position>0;onClicked:view.requestMove("first")}
        ArcaneButton {objectName:"sequenceUp";text:qsTr("Up");enabled:view.canMove&&view.position>0;onClicked:view.requestMove("up")}
        ArcaneButton {objectName:"sequenceDown";text:qsTr("Down");enabled:view.canMove&&view.position<view.entries.length-1;onClicked:view.requestMove("down")}
        ArcaneButton {objectName:"sequenceLast";text:qsTr("Last");enabled:view.canMove&&view.position<view.entries.length-1;onClicked:view.requestMove("last")}
        QQC.Label {height:28;verticalAlignment:Text.AlignVCenter;text:view.position>=0?qsTr("Selected %1 of %2").arg(view.position+1).arg(view.entries.length):qsTr("%1 entries").arg(view.entries.length);color:Native.Appearance.colors.muted}
    }
    QQC.Label {
        text:view.position>=0?qsTr("Selected: %1").arg(view.labelFor(view.chosen)):qsTr("Select a wallpaper or scene to reorder.")
        textFormat:Text.PlainText;Layout.fillWidth:true;elide:Text.ElideMiddle;color:Native.Appearance.colors.accentText
    }
    QQC.Label {visible:view.dragEnabled;text:qsTr("Drag a tile onto the left or right half of another tile to insert before or after it.");Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.muted}
    QQC.Label {text:qsTr("Save set to keep the playback order. Back to set preserves unsaved edits.");Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.muted}
}
