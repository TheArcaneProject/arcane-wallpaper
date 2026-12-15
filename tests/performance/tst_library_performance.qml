import QtQuick
import QtTest
import "../../contents/ui" as UI
import "../../contents/ui/libraryLayout.js" as Layout

Item {
    id:host;width:1150;height:620
    property var urls:perfScenes.reduce(function(out,scene){return out.concat([scene.normal,scene.wide])},[])
    property bool denseMode:false
    property int denseEdge:512
    // The same harness is copied into older revisions, where the new
    // Library-only component is absent. Keep their original image path.
    property var layeredPreview:Qt.createComponent("../../contents/ui/LibraryTilePreview.qml")
    readonly property bool hasLayeredPreview:layeredPreview.status===Component.Ready
    Component {id:legacyPreview;UI.ArcanePreview {retainWhileLoading:false}}
    UI.LibraryGalleryViewport {
        id:gallery;anchors.fill:parent
        tileWidth:240;tileHeight:169
        rows:Layout.packRows([{key:"",items:host.denseMode?perfDenseUrls:host.urls}],0,Math.max(1,Math.floor((width-12)/tileWidth)),[],false)
        cacheBuffer:Layout.galleryCacheBuffer(tileHeight+3,480)
        tileDelegate:Item {
            id:tile
            required property string artworkUrl
            required property real itemX
            required property real itemY
            required property real itemWidth
            required property real itemHeight
            readonly property int status:picture.item?picture.item.status:Image.Loading
            readonly property var previewItem:picture.item
            x:itemX;y:itemY;width:itemWidth;height:itemHeight
            Loader {
                id:picture;anchors.fill:parent
                sourceComponent:host.hasLayeredPreview?host.layeredPreview:legacyPreview
                onLoaded:{
                    item.originalSource=Qt.binding(function(){return tile.artworkUrl})
                    item.previewEdge=Qt.binding(function(){return host.denseMode?host.denseEdge:512})
                }
            }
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
        function test_denseScroll(){
            if(!perfDenseUrls.length)skip("Dense fixtures unavailable")
            host.denseMode=true
            // Optional property for compatibility with archived revisions.
            if(typeof gallery.retainedTileLimit!=="undefined")
                gallery.retainedTileLimit=Layout.retainedGalleryTiles(256)
            // Both revisions run identical positions. The new tier selection
            // helper is optional so the same harness can measure the baseline.
            host.denseEdge=typeof Layout.galleryPreviewEdge==="function"?Layout.galleryPreviewEdge(80,1,512):512
            gallery.tileWidth=80;gallery.tileHeight=78
            gallery.positionViewAtBeginning()
            tryVerify(ready,15000)
            var samples=[],created=gallery.createdTileCount
            var recycled=gallery.recycledTileCount||0
            var limit=gallery.contentHeight-gallery.height
            for(var pass=0;pass<2;pass++){
                var times=[]
                for(var i=1;i<=12;i++){
                    var start=Date.now()
                    gallery.contentY=limit*(pass===0?i/12:1-i/12)
                    tryVerify(ready,15000)
                    times.push(Date.now()-start)
                }
                samples.push(times)
            }
            console.log("ARCANE_LIBRARY_SCROLL "+JSON.stringify({artworkCount:perfDenseUrls.length,previewEdge:host.denseEdge,samplesMs:samples,created:gallery.createdTileCount-created,recycled:(gallery.recycledTileCount||0)-recycled,retainedHits:gallery.retainedTileHits||0,retained:gallery.retainedTileCount||0,peakRssKiB:perfMetrics.peakRssKiB()}))
            host.denseMode=false
            if(typeof gallery.retainedTileLimit!=="undefined")gallery.retainedTileLimit=0
            gallery.tileWidth=240;gallery.tileHeight=169
            gallery.positionViewAtBeginning()
            tryVerify(ready,15000)
        }
        function test_resolutionHandoff(){
            if(!host.hasLayeredPreview)skip("Layered preview unavailable in this revision")
            host.denseMode=true;host.denseEdge=256
            gallery.tileWidth=80;gallery.tileHeight=78
            gallery.positionViewAtBeginning()
            tryVerify(ready,15000)
            var entries=gallery.visibleArtwork()
            var start=Date.now(),blankSamples=0
            host.denseEdge=512
            while(!ready()&&Date.now()-start<15000){
                entries.forEach(function(entry){
                    var tile=gallery.tileForUrl(entry.artworkUrl)
                    if(!tile||!tile.previewItem.hasArtwork)blankSamples++
                })
                wait(10)
            }
            verify(ready())
            compare(blankSamples,0)
            console.log("ARCANE_LIBRARY_HANDOFF "+JSON.stringify({artworkCount:entries.length,elapsedMs:Date.now()-start,blankSamples:blankSamples,peakRssKiB:perfMetrics.peakRssKiB()}))
            host.denseMode=false;gallery.tileWidth=240;gallery.tileHeight=169
            gallery.positionViewAtBeginning()
            tryVerify(ready,15000)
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
