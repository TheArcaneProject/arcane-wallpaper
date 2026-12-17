import QtQuick

// One guard per scrolling viewport, rather than a timer on each artwork.
QtObject {
    id:guard
    property Item viewport:null
    readonly property bool suspended:!viewport||!viewport.visible||!!viewport.moving||settle.running
    property Timer settle:Timer {interval:250;repeat:false}
    property Connections observe:Connections {
        target:guard.viewport
        ignoreUnknownSignals:true
        function onContentXChanged(){settle.restart()}
        function onContentYChanged(){settle.restart()}
    }
    function allows(owner,position){
        if(suspended||!owner||!owner.visible)return false
        var pos=position||Qt.point(owner.width/2,owner.height/2)
        var mapped=owner.mapToItem(viewport,pos.x,pos.y)
        return mapped.x>=0&&mapped.y>=0&&mapped.x<viewport.width&&mapped.y<viewport.height
    }
}
