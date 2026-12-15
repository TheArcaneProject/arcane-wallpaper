import QtQuick
import "libraryLayout.js" as Layout

// Virtualise by artwork identity, not by a row's current column count.
Flickable {
    id:gallery
    property var rows:[]
    property real tileWidth:240
    property real tileHeight:170
    property real cacheBuffer:480
    property real rowSpacing:3
    property Component tileDelegate
    property Component headerDelegate
    readonly property var galleryGeometry:Layout.galleryGeometry(rows,Math.max(1,width-12),tileWidth,tileHeight,rowSpacing)
    readonly property int liveTileCount:tiles.count
    readonly property int liveHeaderCount:headers.count
    property int createdTileCount:0
    contentWidth:width
    contentHeight:galleryGeometry.height
    flickableDirection:Flickable.VerticalFlick
    clip:true
    function positionViewAtBeginning(){cancelFlick();contentY=0}
    function visibleArtwork(){return Layout.viewportEntries(galleryGeometry.tiles,contentY,contentY+height)}
    function tileForUrl(url){
        for(var i=0;i<tiles.count;i++)if(tiles.get(i).entryKey===url)return artwork.itemAt(i)
        return null
    }
    function queueSync(){if(visible&&!syncFrame.running)syncFrame.start()}
    onGalleryGeometryChanged:queueSync()
    onContentYChanged:queueSync()
    onHeightChanged:queueSync()
    onCacheBufferChanged:queueSync()
    onVisibleChanged:queueSync()
    Component.onCompleted:queueSync()
    // Keep existing delegates and textures when only their geometry changes.
    Timer {id:syncFrame;interval:16;onTriggered:gallery.syncVisible()}
    function reconcile(model,desired){
        var wanted=Object.create(null),existing=Object.create(null)
        desired.forEach(function(item){wanted[item.entryKey]=item})
        for(var i=model.count-1;i>=0;i--)if(!wanted[model.get(i).entryKey])model.remove(i)
        for(var j=0;j<model.count;j++)existing[model.get(j).entryKey]=j
        desired.forEach(function(item){
            var index=existing[item.entryKey]
            if(index===undefined){model.append(item);return}
            var current=model.get(index)
            Object.keys(item).forEach(function(role){if(current[role]!==item[role])model.setProperty(index,role,item[role])})
        })
    }
    function syncVisible(){
        if(!visible)return
        var top=contentY-cacheBuffer,bottom=contentY+height+cacheBuffer
        reconcile(tiles,Layout.viewportEntries(galleryGeometry.tiles,top,bottom))
        reconcile(headers,Layout.viewportEntries(galleryGeometry.headers,top,bottom))
    }
    ListModel {id:tiles}
    ListModel {id:headers}
    Repeater {id:artwork;model:tiles;delegate:gallery.tileDelegate;onItemAdded:gallery.createdTileCount++}
    Repeater {model:headers;delegate:gallery.headerDelegate}
}
