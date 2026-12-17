import QtQuick

MouseArea {
    id:input
    acceptedButtons:Qt.LeftButton
    preventStealing:true
    scrollGestureEnabled:false
    hoverEnabled:false
    property bool cancelled:false
    property bool dragged:false
    property bool additive:false
    property point origin:Qt.point(0,0)
    property point endpoint:Qt.point(0,0)
    readonly property bool selecting:pressed&&dragged&&!cancelled
    readonly property rect selectionRect:Qt.rect(
        Math.max(0,Math.min(origin.x,endpoint.x)),
        Math.max(0,Math.min(origin.y,endpoint.y)),
        Math.max(0,Math.min(width,Math.max(origin.x,endpoint.x))-Math.max(0,Math.min(origin.x,endpoint.x))),
        Math.max(0,Math.min(height,Math.max(origin.y,endpoint.y))-Math.max(0,Math.min(origin.y,endpoint.y))))
    signal selectionStarted(bool add)
    signal selectionChanged(rect rect,bool add)
    signal artworkClicked(real x,real y,int modifiers)
    signal artworkDoubleClicked(real x,real y,int modifiers)
    function cancelSelection(){
        if(!pressed||cancelled)return false
        var hadDrag=dragged
        cancelled=true
        return hadDrag
    }
    function updateSelection(x,y){
        if(!pressed||cancelled)return
        endpoint=Qt.point(x,y)
        if(!dragged&&Math.max(Math.abs(x-origin.x),Math.abs(y-origin.y))>=8){
            dragged=true
            selectionStarted(additive)
        }
        if(dragged)selectionChanged(selectionRect,additive)
    }
    onPressed:function(mouse){
        cancelled=false;dragged=false
        origin=Qt.point(mouse.x,mouse.y);endpoint=origin
        additive=!!(mouse.modifiers&Qt.ControlModifier)
    }
    onPositionChanged:function(mouse){updateSelection(mouse.x,mouse.y)}
    onReleased:function(mouse){
        if(dragged&&!cancelled){
            endpoint=Qt.point(mouse.x,mouse.y)
            selectionChanged(selectionRect,additive)
        }
    }
    onClicked:function(mouse){if(!dragged&&!cancelled)artworkClicked(mouse.x,mouse.y,mouse.modifiers)}
    onDoubleClicked:function(mouse){if(!dragged&&!cancelled)artworkDoubleClicked(mouse.x,mouse.y,mouse.modifiers)}
    onCanceled:{cancelled=true;dragged=false}
    onWheel:function(wheel){wheel.accepted=false}
}
