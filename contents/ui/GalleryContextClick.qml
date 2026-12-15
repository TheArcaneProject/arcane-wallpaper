import QtQuick

// Right-button-only overlay; left clicks, rubber-band drags and wheel/touch
// scrolling pass through. Resolve artwork from current geometry, not a
// recycled delegate that may still be synchronising to the viewport.
MouseArea {
    id:context
    required property var gallery
    property var bands:[]
    property bool cancelledDrag:false
    signal clearRequested()
    signal artworkRequested(string url)
    acceptedButtons:Qt.RightButton
    scrollGestureEnabled:false
    onWheel:function(wheel){wheel.accepted=false}
    function cancelDrag(){
        var cancelled=false
        bands.forEach(function(band){if(band.cancelSelection())cancelled=true})
        return cancelled
    }
    onPressed:function(mouse){
        cancelledDrag=cancelDrag()
        if(cancelledDrag)clearRequested()
    }
    onClicked:function(mouse){
        if(cancelledDrag||cancelDrag()){
            if(!cancelledDrag)clearRequested()
            cancelledDrag=false
            return
        }
        var url=gallery.artworkAt(mouse.x,mouse.y)
        if(url)artworkRequested(url)
        else clearRequested()
    }
    onCanceled:cancelledDrag=false
}
