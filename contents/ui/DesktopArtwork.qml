import QtQuick

// The playback selection is not the same thing as the last successfully
// decoded image. Keep a single visible texture during a temporary outage,
// without presenting the unavailable file as an eligible playback member.
Item {
    id:artwork
    property string source:""
    property string contextKey:""
    property bool suspended:false
    property int transitionMs:0
    property int frontIndex:-1
    property int pendingIndex:-1
    property string requestedSource:""
    property string requestedContext:""
    readonly property var front:frontIndex===0?first:frontIndex===1?second:null
    readonly property var pending:pendingIndex===0?first:pendingIndex===1?second:null
    readonly property bool hasArtwork:!!front&&front.status===Image.Ready
    readonly property string displayedSource:hasArtwork?String(front.source):""
    signal imageReady()

    function clearLayer(layer){
        layer.opacity=0
        layer.artworkContext=""
        layer.source=""
    }
    function cancelTransition(){
        fade.stop()
        pendingIndex=-1
        // A decode which completes after cancellation cannot promote itself.
        if(front!==first)clearLayer(first)
        if(front!==second)clearLayer(second)
        if(front){front.opacity=1;front.z=1}
    }
    function syncRequest(){
        var changed=source!==requestedSource||contextKey!==requestedContext
        var previous=requestedSource
        requestedSource=source
        requestedContext=contextKey
        if(!source){
            cancelTransition()
            if(front&&(!suspended||front.artworkContext!==contextKey)){
                var old=front
                frontIndex=-1
                clearLayer(old)
            }
            return
        }
        if(!changed)return
        // Revalidate the original on recovery, even when its URL is the same.
        cancelTransition()
        if(previous&&hasArtwork&&displayedSource===source){
            front.artworkContext=contextKey
            return
        }
        pendingIndex=frontIndex===0?1:0
        var incoming=pending
        incoming.z=2
        incoming.artworkContext=contextKey
        incoming.source=source
        consider(incoming)
    }
    function consider(layer){
        if(layer!==pending||!layer||String(layer.source)!==source||
           layer.artworkContext!==contextKey)return
        if(layer.status===Image.Error){
            pendingIndex=-1
            console.warn("Arcane image failed: "+layer.source)
            clearLayer(layer)
            return
        }
        if(layer.status!==Image.Ready)return
        frontIndex=pendingIndex
        pendingIndex=-1
        imageReady()
        fade.target=layer
        fade.duration=Math.max(0,transitionMs)
        fade.start()
    }
    // Selection, source availability and group identity can change together.
    // Read the settled state once, rather than briefly clearing a valid image.
    function queueRequest(){Qt.callLater(syncRequest)}
    onSourceChanged:queueRequest()
    onContextKeyChanged:queueRequest()
    onSuspendedChanged:if(!source)queueRequest()
    Component.onCompleted:queueRequest()

    component ArtworkLayer:Image {
        id:layer
        property string artworkContext:""
        anchors.fill:parent
        fillMode:Image.PreserveAspectCrop
        asynchronous:true
        cache:false
        opacity:0
        onStatusChanged:artwork.consider(layer)
    }
    ArtworkLayer {id:first;objectName:"desktopArtworkLayerA"}
    ArtworkLayer {id:second;objectName:"desktopArtworkLayerB"}
    NumberAnimation {
        id:fade
        property:"opacity";from:0;to:1;easing.type:Easing.InOutQuad
        onFinished:{
            var old=artwork.front===first?second:first
            artwork.clearLayer(old)
        }
    }
}
