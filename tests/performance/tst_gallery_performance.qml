import QtQuick
import QtTest
import Arcane.Wallpaper.Native 1.0 as Native
import "../../contents/ui" as UI

Item {
    id:host
    width:1150
    height:620
    Native.WallpaperCatalogue {id:catalogue}
    QtObject {
        id:fake
        property string assignmentError:""
        property var libraryImageMetadata:({})
        property string assignmentDisplayId:"normal"
        property var assignmentDisplays:({normal:{label:"Other display"},wide:{label:"Ultrawide"}})
        property var rows:[]
        property var displayRows:[]
        function reloadAssignments(){}
        function centralFiles(){
            var urls=[]
            for(var i=0;i<perfScenes.length;i++)urls.push(perfScenes[i].normal,perfScenes[i].wide)
            return urls
        }
        function centralDisplays(){return displayRows}
        function savedWallpaperSets(){return catalogue.data.sets||{}}
        function assignmentIds(url){return []}
        function filenameFor(url){return String(url).split("/").pop()}
        function playbackTargets(){return rows}
        function playbackRemaining(kind,id){return 15000}
        function playbackTargetForWindow(window){return "group:benchmark"}
        function followWindowDisplay(){return false}
        function saveFollowWindowDisplay(value){return ""}
        function requestPlaybackInterval(kind,id,seconds){return ""}
        function requestPlaybackCommand(kind,id,action){return ""}
        function preparePlayback(index){
            var next=[]
            for(var i=0;i<perfScenes.length;i++)
                if(i!==index)next.push({id:"scene"+i,name:"Scene "+i,images:perfScenes[i]})
            rows=[{kind:"group",id:"benchmark",label:"Benchmark",available:true,
                members:["normal","wide"],interval:300000,timerRunning:false,
                canNext:true,canPrevious:true,count:perfScenes.length,setName:"Benchmark",
                current:"scene"+index,images:perfScenes[index],upcomingRows:next,historyRows:[]}]
        }
    }
    UI.CollectionsPage {id:setsPage;anchors.fill:parent;engine:fake;embeddedWorkspace:true;visible:false}
    UI.PlaybackPage {id:playback;anchors.fill:parent;engine:fake;visible:false}
    TestCase {
        name:"GalleryPerformance"
        when:windowShown
        function readyImages(item){
            var result=[]
            if(!item)return result
            if(item.source!==undefined&&item.status!==undefined&&item.paintedWidth!==undefined&&
                String(item.source)!=="")result.push(item)
            var children=item.children||[]
            for(var i=0;i<children.length;i++)result=result.concat(readyImages(children[i]))
            return result
        }
        function tileReady(gallery,index){
            var tile=gallery.itemAtIndex(index)
            var images=readyImages(tile)
            return images.length===2&&images.every(function(image){
                return image.status===Image.Ready&&image.paintedWidth>0&&image.paintedHeight>0
            })
        }
        function measureTile(label,gallery,index,operation){
            var start=Date.now()
            operation()
            while(Date.now()-start<15000&&!tileReady(gallery,index))wait(1)
            verify(tileReady(gallery,index),"Gallery tile not ready: "+label+" "+index)
            console.log("ARCANE_GALLERY "+JSON.stringify({case:label,ms:Date.now()-start,
                index:index,cellWidth:gallery.cellWidth,cellHeight:gallery.cellHeight,
                cacheBuffer:gallery.cacheBuffer,peakRssKiB:perfMetrics.peakRssKiB()}))
        }
        function previewReady(id,index){
            var image=findChild(playback,"currentPreview_"+id)
            return !!image&&String(image.originalSource!==undefined?image.originalSource:image.source)===String(perfScenes[index][id])&&
                image.status===Image.Ready&&image.visible&&image.paintedWidth>0&&image.paintedHeight>0
        }
        function test_galleryAndTabContention(){
            // All catalogue writes are confined to the benchmark runner's temporary XDG root.
            var normal=catalogue.createDisplay("Other display","PERF-NORMAL","perf-normal")
            var wide=catalogue.createDisplay("Ultrawide","PERF-WIDE","perf-wide")
            verify(normal!==""&&wide!=="",catalogue.error)
            fake.displayRows=[{id:normal,label:"Other display",width:2560,height:1440,available:true,local:true,ready:true},
                {id:wide,label:"Ultrawide",width:3440,height:1440,available:true,local:true,ready:true}]
            var ids=[]
            for(var i=0;i<perfScenes.length;i++){
                var members={}
                members[normal]=perfScenes[i].normal
                members[wide]=perfScenes[i].wide
                var id=catalogue.saveSet("","Benchmark "+i,members)
                verify(id!=="",catalogue.error)
                ids.push(id)
            }
            setsPage.visible=true
            setsPage.reload()
            setsPage.monitorMode="multi"
            setsPage.draft([])
            setsPage.thumbnailWidth=240
            var gallery=findChild(setsPage,"setsPreviewGallery")
            verify(gallery)
            var last=ids.length-1
            measureTile("first-tile",gallery,0,function(){setsPage.setIds=ids})
            tryVerify(function(){return gallery.contentHeight>gallery.height},4000,"Gallery must overflow")
            measureTile("scroll-last",gallery,last,function(){gallery.positionViewAtEnd()})
            measureTile("scroll-first",gallery,0,function(){gallery.positionViewAtBeginning()})
            measureTile("zoom-large",gallery,0,function(){setsPage.thumbnailWidth=400;gallery.positionViewAtBeginning()})
            // Change size/scroll, then switch immediately instead of waiting for all buffered tiles.
            setsPage.thumbnailWidth=180
            gallery.positionViewAtEnd()
            fake.preparePlayback(0)
            var start=Date.now()
            setsPage.visible=false
            playback.visible=true
            playback.refresh()
            while(Date.now()-start<15000&&!(previewReady("normal",0)&&previewReady("wide",0)))wait(1)
            verify(previewReady("normal",0)&&previewReady("wide",0),"Playback previews not ready after gallery switch")
            console.log("ARCANE_GALLERY "+JSON.stringify({case:"sets-to-playback",ms:Date.now()-start,
                peakRssKiB:perfMetrics.peakRssKiB()}))
            playback.visible=false
        }
    }
}
