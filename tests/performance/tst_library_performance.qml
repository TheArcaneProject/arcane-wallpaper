import QtQuick
import QtTest
import "../../contents/ui" as UI
import "../../contents/ui/libraryLayout.js" as Layout

Item {
    id:host;width:1150;height:620
    property var urls:perfScenes.reduce(function(out,scene){return out.concat([scene.normal,scene.wide])},[])
    UI.LibraryGalleryViewport {
        id:gallery;anchors.fill:parent
        tileWidth:240;tileHeight:169
        rows:Layout.packRows([{key:"",items:host.urls}],0,Math.max(1,Math.floor((width-12)/tileWidth)),[],false)
        cacheBuffer:Layout.galleryCacheBuffer(tileHeight+3,480)
        tileDelegate:UI.ArcanePreview {
            required property string artworkUrl
            required property real itemX
            required property real itemY
            required property real itemWidth
            required property real itemHeight
            originalSource:artworkUrl;previewEdge:512
            x:itemX;y:itemY;width:itemWidth;height:itemHeight
        }
        headerDelegate:Item {}
    }
    TestCase {
        name:"LibraryZoomPerformance";when:windowShown
        function ready(){
            var visible=gallery.visibleArtwork()
            return visible.length>0&&visible.every(function(entry){
                var item=gallery.tileForUrl(entry.artworkUrl)
                return item&&item.status===Image.Ready&&item.width===entry.itemWidth&&item.height===entry.itemHeight
            })
        }
        function test_zoomSweep(){
            tryVerify(ready,15000)
            var first=gallery.tileForUrl(host.urls[0]),samples=[],created=gallery.createdTileCount
            for(var i=80;i<=400;i+=10){
                var start=Date.now()
                gallery.tileWidth=i;gallery.tileHeight=Math.ceil(i*0.57+32)
                tryVerify(ready,15000)
                compare(gallery.tileForUrl(host.urls[0]),first)
                samples.push(Date.now()-start)
            }
            console.log("ARCANE_LIBRARY "+JSON.stringify({case:"zoom-sweep",samplesMs:samples,created:gallery.createdTileCount-created,artworkCount:host.urls.length,peakRssKiB:perfMetrics.peakRssKiB()}))
        }
    }
}
