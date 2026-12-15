import QtQuick

// Place above the gallery as a sibling, never inside the Flickable.
// Pass ordinary wheel input and mouse buttons through to the gallery.
MouseArea {
    acceptedButtons:Qt.NoButton
    scrollGestureEnabled:true
    z:1
    signal zoomRequested(real steps)
    onWheel:function(event){
        if(!(event.modifiers&Qt.ControlModifier)){event.accepted=false;return}
        event.accepted=true
        var delta=event.angleDelta.y
        if(delta===0)delta=event.pixelDelta.y*3
        if(delta!==0)zoomRequested(delta/120)
    }
}
