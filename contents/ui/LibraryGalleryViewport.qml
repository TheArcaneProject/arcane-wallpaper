import QtQuick
import "libraryLayout.js" as Layout

// Virtualise by artwork identity during zoom; recycle slots during scrolling.
// The model order is deliberately independent of visual geometry.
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
    property int recycledTileCount:0
    property int syncCount:0
    property real lastSyncY:0
    property int scrollDirection:0
    property bool geometryDirty:true
    property string lastTileSpan:""
    property string lastHeaderSpan:""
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
    onGalleryGeometryChanged:{geometryDirty=true;queueSync()}
    onContentYChanged:queueSync()
    onHeightChanged:queueSync()
    onCacheBufferChanged:queueSync()
    onVisibleChanged:queueSync()
    onMovingChanged:queueSync()
    Component.onCompleted:queueSync()
    Timer {id:syncFrame;interval:16;onTriggered:gallery.syncVisible()}
    function reconcile(model,desired,countRecycled){
        var wanted=Object.create(null),existing=Object.create(null),free=[]
        desired.forEach(function(item){wanted[item.entryKey]=true})
        for(var i=0;i<model.count;i++){
            var key=model.get(i).entryKey
            if(wanted[key])existing[key]=i
            else free.push(i)
        }
        var used=0
        desired.forEach(function(item){
            var index=existing[item.entryKey]
            if(index===undefined){
                if(used<free.length){
                    // Change URL and geometry in one model update. The image
                    // delegate must not retain the previous URL's pixels.
                    model.set(free[used++],item)
                    if(countRecycled)gallery.recycledTileCount++
                }else model.append(item)
                return
            }
            var current=model.get(index),changed=false
            Object.keys(item).forEach(function(role){if(current[role]!==item[role])changed=true})
            if(changed)model.set(index,item)
        })
        // Keep the pool bounded by the buffered viewport; do not keep every
        // visited item alive. Remove only surplus slots, never survivors.
        for(var j=free.length-1;j>=used;j--)model.remove(free[j])
    }
    function span(entries){
        return entries.length?entries[0].entryKey+"\n"+entries[entries.length-1].entryKey+"\n"+entries.length:""
    }
    function syncVisible(){
        if(!visible)return
        var delta=contentY-lastSyncY
        if(delta!==0)scrollDirection=delta>0?1:-1
        lastSyncY=contentY
        // Shift, rather than grow, the existing buffer during a scroll.
        var bias=moving?scrollDirection:0
        var before=cacheBuffer*(bias>0?0.5:bias<0?1.5:1)
        var after=2*cacheBuffer-before
        var top=contentY-before,bottom=contentY+height+after
        var desired=Layout.viewportEntries(galleryGeometry.tiles,top,bottom)
        var headings=Layout.viewportEntries(galleryGeometry.headers,top,bottom)
        var tileSpan=span(desired),headerSpan=span(headings)
        if(geometryDirty||tileSpan!==lastTileSpan)
            reconcile(tiles,Layout.prioritiseViewport(desired,contentY,contentY+height,scrollDirection),true)
        if(geometryDirty||headerSpan!==lastHeaderSpan)reconcile(headers,headings,false)
        if(geometryDirty||tileSpan!==lastTileSpan||headerSpan!==lastHeaderSpan)syncCount++
        geometryDirty=false;lastTileSpan=tileSpan;lastHeaderSpan=headerSpan
    }
    ListModel {id:tiles}
    ListModel {id:headers}
    Repeater {id:artwork;model:tiles;delegate:gallery.tileDelegate;onItemAdded:gallery.createdTileCount++}
    Repeater {model:headers;delegate:gallery.headerDelegate}
}
