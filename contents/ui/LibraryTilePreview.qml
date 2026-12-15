import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native

// Library-only double buffer. The displayed layer is tied to its original
// artwork URL, not the current resolution or the recycled delegate slot.
Item {
    id:preview
    property url originalSource:""
    property int previewEdge:512
    property bool suspended:false
    readonly property url desiredSource:{
        var revision=Native.PreviewCache.revision
        return Native.PreviewCache.sourceFor(originalSource,previewEdge)
    }
    property int frontIndex:-1
    property int pendingIndex:-1
    readonly property var front:frontIndex===0?first:frontIndex===1?second:null
    readonly property var pending:pendingIndex===0?first:pendingIndex===1?second:null
    readonly property bool hasArtwork:!!front&&front.status===Image.Ready&&
        front.artworkIdentity===String(originalSource)&&String(originalSource)!==""
    readonly property string displayedArtwork:hasArtwork?front.artworkIdentity:""
    readonly property int displayedEdge:hasArtwork?front.loadedEdge:0
    readonly property bool requestedReady:hasArtwork&&String(front.source)===String(desiredSource)
    readonly property int status:requestedReady?Image.Ready:pending?pending.status:
        String(originalSource)===""?Image.Null:Image.Loading

    function layer(index){return index===0?first:second}
    function clearLayer(item){
        item.artworkIdentity=""
        item.loadedEdge=0
        item.source=""
    }
    function cancelPending(){
        var item=pending
        pendingIndex=-1
        if(item&&item!==front)clearLayer(item)
    }
    function consider(item){
        // A late response from a cancelled URL, tier or cache revision
        // cannot become the displayed layer.
        if(suspended||item!==pending||item.status!==Image.Ready||
           item.artworkIdentity!==String(originalSource)||
           String(item.source)!==String(desiredSource))return
        var old=front
        frontIndex=pendingIndex
        pendingIndex=-1
        if(old&&old!==front)clearLayer(old)
    }
    function syncRequest(){
        var identity=String(originalSource),wanted=String(desiredSource)
        if(front&&front.artworkIdentity!==identity){
            var old=front
            frontIndex=-1
            clearLayer(old)
        }
        if(suspended||!identity||!wanted){
            cancelPending()
            return
        }
        if(requestedReady){
            cancelPending()
            return
        }
        if(pending&&pending.artworkIdentity===identity&&String(pending.source)===wanted){
            consider(pending)
            return
        }
        cancelPending()
        pendingIndex=frontIndex===0?1:0
        var item=pending
        item.artworkIdentity=identity
        item.loadedEdge=previewEdge
        item.source=desiredSource
        // Cached responses may be ready synchronously.
        consider(item)
    }
    function queueRequest(){Qt.callLater(syncRequest)}
    onOriginalSourceChanged:queueRequest()
    onDesiredSourceChanged:queueRequest()
    onPreviewEdgeChanged:queueRequest()
    onSuspendedChanged:queueRequest()
    Component.onCompleted:queueRequest()

    component PreviewLayer:Image {
        id:layerImage
        property string artworkIdentity:""
        property int loadedEdge:0
        anchors.fill:parent
        asynchronous:true
        cache:true
        retainWhileLoading:false
        fillMode:Image.PreserveAspectFit
        visible:preview.front===layerImage&&preview.hasArtwork
        onStatusChanged:preview.consider(layerImage)
    }
    PreviewLayer {id:first;objectName:"libraryPreviewLayerA"}
    PreviewLayer {id:second;objectName:"libraryPreviewLayerB"}
}
