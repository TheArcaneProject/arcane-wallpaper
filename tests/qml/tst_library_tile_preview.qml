import QtQuick
import QtTest
import "../../contents/ui" as UI

Item {
    id:host
    width:480;height:320
    property bool watchContinuity:false
    property int blankFrames:0
    UI.LibraryTilePreview {
        id:preview
        width:240;height:160
        onHasArtworkChanged:if(host.watchContinuity&&!hasArtwork)host.blankFrames++
    }
    TestCase {
        name:"LibraryTilePreview";when:windowShown
        function init(){
            host.watchContinuity=false;host.blankFrames=0
            preview.suspended=false;preview.originalSource="";preview.previewEdge=256
            tryCompare(preview,"displayedArtwork","")
        }
        function loadArtwork(url){
            preview.originalSource=url
            tryCompare(preview,"status",Image.Ready,4000)
            compare(preview.displayedArtwork,String(url))
        }
        function test_resolutionChangeKeepsArtwork(){
            loadArtwork(testFixture.urls.starWide)
            var old=preview.front
            host.watchContinuity=true
            preview.previewEdge=512
            compare(preview.displayedArtwork,String(testFixture.urls.starWide))
            tryCompare(preview,"displayedEdge",512,4000)
            verify(preview.front!==old)
            compare(String(old.source),"")
            preview.previewEdge=1024
            preview.previewEdge=256
            tryCompare(preview,"displayedEdge",256,4000)
            verify(preview.requestedReady)
            compare(host.blankFrames,0)
        }
        function test_recycledIdentityNeverShowsOldArtwork(){
            loadArtwork(testFixture.urls.starWide)
            preview.previewEdge=1024
            preview.originalSource=testFixture.urls.parkWide
            verify(preview.displayedArtwork!==String(testFixture.urls.starWide))
            tryCompare(preview,"status",Image.Ready,4000)
            compare(preview.displayedArtwork,String(testFixture.urls.parkWide))
            compare(preview.displayedEdge,1024)
            preview.originalSource="file:///nonexistent-arcane-preview-test.png"
            verify(!preview.hasArtwork)
            tryCompare(preview,"status",Image.Error,4000)
            verify(!preview.hasArtwork)
        }
        function test_parkedArtworkDefersUpgrade(){
            loadArtwork(testFixture.urls.starRegular)
            preview.suspended=true
            preview.previewEdge=512
            wait(100)
            compare(preview.displayedEdge,256)
            verify(preview.hasArtwork)
            compare(preview.pendingIndex,-1)
            host.watchContinuity=true
            preview.suspended=false
            tryCompare(preview,"displayedEdge",512,4000)
            compare(host.blankFrames,0)
        }
    }
}
