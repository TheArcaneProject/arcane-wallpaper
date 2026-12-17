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
    // Extra, hidden URL-keyed slots retain ready textures for short reversals.
    // Production supplies a resolution-aware limit; zero preserves the
    // ordinary strictly viewport-sized pool for other callers.
    property int retainedTileLimit:0
    property int retainedTileCount:0
    property int retainedTileHits:0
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
    function artworkAt(x,y){
        return Layout.artworkAt(galleryGeometry.tiles,x+contentX,y+contentY)
    }
    function headerAt(x,y){
        var px=x+contentX,py=y+contentY
        var candidates=Layout.viewportEntries(galleryGeometry.headers,py,py+0.001)
        for(var i=0;i<candidates.length;i++){
            var h=candidates[i]
            if(px>=h.itemX&&px<h.itemX+h.itemWidth&&py>=h.itemY&&py<h.itemY+h.itemHeight)return h.groupKey
        }
        return null
    }
    function cachedTileForUrl(url){
        for(var i=0;i<tiles.count;i++)if(tiles.get(i).entryKey===url)return artwork.itemAt(i)
        return null
    }
    function tileForUrl(url){
        for(var i=0;i<tiles.count;i++){
            var row=tiles.get(i)
            if(row.entryKey===url&&!row.parked)return artwork.itemAt(i)
        }
        return null
    }
    function queueSync(){if(visible&&!syncFrame.running)syncFrame.start()}
    onGalleryGeometryChanged:{geometryDirty=true;queueSync()}
    onContentYChanged:queueSync()
    onHeightChanged:queueSync()
    onCacheBufferChanged:queueSync()
    onRetainedTileLimitChanged:{geometryDirty=true;queueSync()}
    onVisibleChanged:queueSync()
    onMovingChanged:queueSync()
    Component.onCompleted:queueSync()
    Timer {id:syncFrame;interval:16;onTriggered:gallery.syncVisible()}
    function reconcile(model,desired,countRecycled){
        var wanted=Object.create(null),existing=Object.create(null),free=[],incoming=[]
        desired.forEach(function(item){wanted[item.entryKey]=true})
        for(var i=0;i<model.count;i++){
            var row=model.get(i),key=row.entryKey
            if(wanted[key])existing[key]=i
            else free.push({index:i,y:row.itemY,height:row.itemHeight})
        }
        desired.forEach(function(item){
            var index=existing[item.entryKey]
            if(index===undefined){incoming.push(item);return}
            var current=model.get(index),changed=!!current.parked
            if(current.parked&&countRecycled)gallery.retainedTileHits++
            Object.keys(item).forEach(function(role){if(current[role]!==item[role])changed=true})
            if(changed)model.set(index,Object.assign({},item,{parked:false}))
        })
        // Retain the nearest departed URLs, not arbitrary stale geometry.
        // A filter/zoom/layout change drops old parked entries; it cannot
        // leave a hidden tile positioned over a different piece of artwork.
        var limit=countRecycled&&!geometryDirty?Math.max(0,retainedTileLimit):0
        var centre=contentY+height/2
        free.sort(function(a,b){
            return Math.abs(a.y+a.height/2-centre)-Math.abs(b.y+b.height/2-centre)||a.index-b.index
        })
        var keep=free.slice(0,limit),reusable=free.slice(keep.length)
        var used=0
        incoming.forEach(function(item){
            var data=Object.assign({},item,{parked:false})
            if(used<reusable.length){
                model.set(reusable[used++].index,data)
                if(countRecycled)gallery.recycledTileCount++
            }else model.append(data)
        })
        keep.forEach(function(slot){
            if(!model.get(slot.index).parked)model.setProperty(slot.index,"parked",true)
        })
        // Never accumulate an unbounded gallery of invisible delegates.
        reusable.slice(used).map(function(slot){return slot.index}).sort(function(a,b){return b-a}).forEach(function(index){model.remove(index)})
        if(countRecycled)gallery.retainedTileCount=keep.length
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
