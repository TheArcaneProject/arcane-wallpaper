import QtQuick
import QtTest
import "../../contents/ui" as UI
import "../../contents/ui/libraryLayout.js" as Layout

Item {
    id:host
    width:600;height:320
    property var urls:Array.from({length:190},function(_,i){return "file:///art/"+i+".jpg"})
    UI.LibraryGalleryViewport {
        id:gallery;anchors.fill:parent
        tileWidth:120;tileHeight:100;cacheBuffer:120
        rows:Layout.packRows([{key:"",items:host.urls}],0,Math.max(1,Math.floor((width-12)/tileWidth)),[],false)
        tileDelegate:Item {
            required property bool parked
            visible:!parked
            required property string artworkUrl
            required property real itemX
            required property real itemY
            required property real itemWidth
            required property real itemHeight
            x:itemX;y:itemY;width:itemWidth;height:itemHeight
        }
        headerDelegate:Item {}
    }
    TestCase {
        name:"LibraryGalleryViewport";when:windowShown
        function test_parkedArtworkReused(){
            gallery.retainedTileLimit=24
            gallery.tileWidth=120;gallery.tileHeight=100
            gallery.positionViewAtBeginning()
            tryVerify(function(){return !!gallery.tileForUrl(host.urls[0])})
            var first=gallery.tileForUrl(host.urls[0])
            compare(gallery.artworkAt(1,1),host.urls[0])
            gallery.contentY=350
            tryVerify(function(){return gallery.retainedTileCount>0&&!gallery.tileForUrl(host.urls[0])})
            compare(gallery.cachedTileForUrl(host.urls[0]),first)
            verify(!first.visible)
            var hits=gallery.retainedTileHits
            gallery.positionViewAtBeginning()
            tryVerify(function(){return gallery.tileForUrl(host.urls[0])===first&&first.visible})
            verify(gallery.retainedTileHits>hits)
            gallery.contentY=gallery.contentHeight-gallery.height
            tryVerify(function(){return !!gallery.tileForUrl(host.urls[189])})
            verify(gallery.retainedTileCount<=24)
            gallery.retainedTileLimit=0
            tryCompare(gallery,"retainedTileCount",0)
            gallery.positionViewAtBeginning()
            tryVerify(function(){return !!gallery.tileForUrl(host.urls[0])})
        }
        function test_recyclesDuringDenseScroll(){
            gallery.tileWidth=80;gallery.tileHeight=78
            gallery.positionViewAtBeginning()
            tryVerify(function(){return !!gallery.tileForUrl(host.urls[0])})
            var initial=gallery.createdTileCount,recycled=gallery.recycledTileCount
            var limit=gallery.contentHeight-gallery.height
            gallery.contentY=Math.floor(limit/2)
            tryVerify(function(){return gallery.visibleArtwork().every(function(e){return !!gallery.tileForUrl(e.artworkUrl)})})
            verify(gallery.recycledTileCount>recycled)
            verify(!gallery.tileForUrl(host.urls[0]))
            // The recycled first slot may be in the buffer rather than the viewport.
            verify(gallery.createdTileCount-initial<=gallery.liveTileCount)
            gallery.contentY=limit
            tryVerify(function(){return !!gallery.tileForUrl(host.urls[189])})
            gallery.positionViewAtBeginning()
            tryVerify(function(){return !!gallery.tileForUrl(host.urls[0])})
            verify(gallery.liveTileCount<host.urls.length)
            gallery.visibleArtwork().forEach(function(e){
                var item=gallery.tileForUrl(e.artworkUrl)
                verify(!!item)
                compare(item.artworkUrl,e.artworkUrl)
                compare(item.x,e.itemX);compare(item.y,e.itemY)
            })
            gallery.tileWidth=120;gallery.tileHeight=100
            gallery.positionViewAtBeginning()
            tryCompare(gallery.tileForUrl(host.urls[0]),"width",120)
        }
        function test_zoomKeepsArtworkIdentity(){
            tryVerify(function(){return !!gallery.tileForUrl(host.urls[0])})
            var first=gallery.tileForUrl(host.urls[0])
            var second=gallery.tileForUrl(host.urls[1])
            verify(first&&second)
            verify(gallery.liveTileCount<host.urls.length)
            gallery.tileWidth=250;gallery.tileHeight=170
            tryCompare(first,"width",250)
            compare(gallery.tileForUrl(host.urls[0]),first)
            compare(gallery.tileForUrl(host.urls[1]),second)
            compare(second.x,250)
            gallery.tileWidth=100;gallery.tileHeight=80
            tryCompare(first,"width",100)
            compare(gallery.tileForUrl(host.urls[0]),first)
            compare(gallery.visibleArtwork()[0].artworkUrl,host.urls[0])
            gallery.contentY=gallery.contentHeight-gallery.height
            tryVerify(function(){return !!gallery.tileForUrl(host.urls[189])})
            verify(!gallery.tileForUrl(host.urls[0]))
            verify(gallery.liveTileCount<host.urls.length)
            gallery.positionViewAtBeginning()
            tryVerify(function(){return !!gallery.tileForUrl(host.urls[0])})
        }
    }
}
