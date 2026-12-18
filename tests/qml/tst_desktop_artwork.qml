import QtQuick
import QtTest
import "../../contents/ui" as UI

Item {
    width:480;height:320
    UI.DesktopArtwork {id:artwork;anchors.fill:parent}
    TestCase {
        name:"DesktopArtwork";when:windowShown
        function init(){
            artwork.source="";artwork.contextKey="group:one";artwork.suspended=false
            artwork.transitionMs=0
            tryCompare(artwork,"displayedSource","")
        }
        function load(url){
            artwork.source=String(url)
            tryCompare(artwork,"displayedSource",String(url),4000)
            tryCompare(artwork.front,"opacity",1)
        }
        function test_suspendAndRecover(){
            load(testFixture.urls.starWide)
            var last=artwork.front
            // Clear the live playback selection just as the runtime does.
            artwork.suspended=true;artwork.source=""
            tryCompare(artwork,"requestedSource","")
            compare(artwork.front,last)
            compare(artwork.displayedSource,String(testFixture.urls.starWide))
            compare(last.status,Image.Ready)
            compare(last.opacity,1)
            compare(artwork.pendingIndex,-1)
            artwork.suspended=false
            artwork.source=String(testFixture.urls.starWide)
            // Same URL must get a fresh decode, not reuse a stale source.
            // The retained frame already has this URL, so wait for promotion.
            tryVerify(function(){return artwork.front!==last&&artwork.hasArtwork},4000)
            compare(artwork.displayedSource,String(testFixture.urls.starWide))
            tryVerify(function(){return String(last.source)===""})
        }
        function test_differentSetDoesNotInheritSuspendedArtwork(){
            load(testFixture.urls.starWide)
            artwork.suspended=true;artwork.source=""
            tryCompare(artwork,"requestedSource","")
            verify(artwork.hasArtwork)
            artwork.contextKey="group:two"
            tryCompare(artwork,"displayedSource","")
            verify(!artwork.hasArtwork)
        }
        function test_deliberateEmptyClears(){
            load(testFixture.urls.starWide)
            artwork.suspended=true;artwork.source=""
            tryCompare(artwork,"requestedSource","")
            verify(artwork.hasArtwork)
            artwork.suspended=false
            tryCompare(artwork,"displayedSource","")
        }
        function test_failedDecodeLeavesLastImage(){
            load(testFixture.urls.starRegular)
            var last=artwork.front
            artwork.source="file:///nonexistent-arcane-desktop-test.png"
            tryCompare(artwork,"requestedSource",artwork.source)
            tryCompare(artwork,"pendingIndex",-1,4000)
            compare(artwork.front,last)
            compare(last.opacity,1)
            artwork.suspended=true;artwork.source=""
            tryCompare(artwork,"requestedSource","")
            compare(artwork.displayedSource,String(testFixture.urls.starRegular))
            artwork.suspended=false
            load(testFixture.urls.parkRegular)
            tryVerify(function(){return String(last.source)===""})
        }
    }
}
