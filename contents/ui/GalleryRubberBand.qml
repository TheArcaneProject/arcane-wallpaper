import QtQuick

// Share a passive mouse grab with the tile click handler until the drag threshold
// is crossed. Do not intercept wheel input, right clicks or touch scrolling.
DragHandler {
    id:band
    target:null
    acceptedDevices:PointerDevice.Mouse|PointerDevice.TouchPad
    acceptedButtons:Qt.LeftButton
    grabPermissions:PointerHandler.CanTakeOverFromItems|PointerHandler.CanTakeOverFromHandlersOfDifferentType|PointerHandler.ApprovesTakeOverByAnything
    acceptedModifiers:Qt.NoModifier
    readonly property bool additive:acceptedModifiers===Qt.ControlModifier
    property bool cancelled:false
    readonly property bool selecting:active&&!cancelled
    function cancelSelection(){
        if(!active||cancelled)return false
        cancelled=true
        return true
    }
    readonly property rect selectionRect:Qt.rect(
        Math.max(0,Math.min(centroid.pressPosition.x,centroid.position.x)),
        Math.max(0,Math.min(centroid.pressPosition.y,centroid.position.y)),
        Math.max(0,Math.min(parent.width,Math.max(centroid.pressPosition.x,centroid.position.x))-Math.max(0,Math.min(centroid.pressPosition.x,centroid.position.x))),
        Math.max(0,Math.min(parent.height,Math.max(centroid.pressPosition.y,centroid.position.y))-Math.max(0,Math.min(centroid.pressPosition.y,centroid.position.y))))
    signal selectionStarted(bool add)
    signal selectionChanged(rect rect,bool add)
    onActiveChanged:{
        cancelled=false
        if(active){
            selectionStarted(additive)
            selectionChanged(selectionRect,additive)
        }
    }
    onSelectionRectChanged:if(selecting)selectionChanged(selectionRect,additive)
}
