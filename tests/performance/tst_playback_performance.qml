import QtQuick
import QtTest
import "../../contents/ui" as UI

Item {
    id: host
    width: 1150
    height: 620
    QtObject {
        id: fake
        property string assignmentDisplayId: "normal"
        property var assignmentDisplays: ({normal:{label:"Other display"},wide:{label:"Ultrawide"}})
        property var rows: []
        property int position: 0
        function scene(index) {
            return {id:"scene"+index,name:"Benchmark scene "+index,images:perfScenes[index]}
        }
        function select(index) {
            position=index
            var next=[],back=[]
            for(var i=index+1;i<perfScenes.length;i++)next.push(scene(i))
            for(var j=index-1;j>=0;j--)back.push(scene(j))
            rows=[{kind:"group",id:"benchmark",label:"Benchmark",available:true,
                members:["normal","wide"],interval:300000,timerRunning:false,
                canNext:true,canPrevious:true,count:perfScenes.length,
                setName:"Benchmark",current:"scene"+index,images:perfScenes[index],
                upcomingRows:next,historyRows:back}]
        }
        function reloadAssignments(){}
        function playbackTargets(){return rows}
        function playbackRemaining(kind,id){return 15000}
        function playbackTargetForWindow(window){return "group:benchmark"}
        function followWindowDisplay(){return false}
        function saveFollowWindowDisplay(value){return ""}
        function filenameFor(url){return String(url).split("/").pop()}
        function requestPlaybackCommand(kind,id,action){
            select(Math.max(0,Math.min(perfScenes.length-1,position+(action==="next"?1:-1))))
            return ""
        }
        function requestPlaybackInterval(kind,id,seconds){return ""}
    }
    UI.PlaybackPage {id:page;anchors.fill:parent;engine:fake;visible:false}
    TestCase {
        name:"PlaybackPerformance"
        when:windowShown
        function ready(id,url) {
            var image=findChild(page,"currentPreview_"+id)
            return !!image && String(image.originalSource!==undefined?image.originalSource:image.source)===String(url) &&
                   image.status===Image.Ready && image.visible &&
                   image.paintedWidth>0 && image.paintedHeight>0
        }
        function measure(label,index,operation) {
            var start=Date.now(),normal=-1,wide=-1
            operation()
            var update=Date.now()-start
            // Measure readiness of the requested artwork, never the outgoing scene.
            while(Date.now()-start<15000) {
                if(normal<0&&ready("normal",perfScenes[index].normal))normal=Date.now()-start
                if(wide<0&&ready("wide",perfScenes[index].wide))wide=Date.now()-start
                if(normal>=0&&wide>=0)break
                wait(1)
            }
            verify(normal>=0&&wide>=0,"Preview timeout for "+label+" scene "+index)
            console.log("ARCANE_PERF "+JSON.stringify({case:label,scene:index,
                updateMs:update,normalMs:normal,wideMs:wide,bothMs:Math.max(normal,wide)}))
        }
        function test_previewTimings() {
            console.log("ARCANE_PERF_RSS_START_KIB "+perfMetrics.peakRssKiB())
            fake.select(0)
            measure("first",0,function(){page.visible=true;page.refresh()})
            for(var i=1;i<=6;i++) {
                wait(250)
                measure("forward",i,function(){fake.select(i);page.refresh()})
            }
            for(var j=5;j>=1;j--) {
                wait(250)
                measure("reverse",j,function(){fake.select(j);page.refresh()})
            }
            for(var k=0;k<5;k++) {
                page.visible=false
                wait(250)
                measure("tab-return",1,function(){page.visible=true;page.refresh()})
            }
            // Visit every scene, then repeat from the beginning in this process.
            // This tests retained Image instances, not disk-cache restart speed.
            for(var cycle=1;cycle<=2;cycle++){
                for(var n=0;n<perfScenes.length;n++){
                    let index=n
                    measure("cycle-"+cycle,index,function(){fake.select(index);page.refresh()})
                }
            }
            var normal=findChild(page,"previewMonitor_normal"),wide=findChild(page,"previewMonitor_wide")
            if(normal&&wide&&normal.retainedBytes!==undefined)
                console.log("ARCANE_PLAYBACK_CACHE "+JSON.stringify({normal:normal.cachedCount,wide:wide.cachedCount,estimatedBytes:normal.retainedBytes+wide.retainedBytes}))
            console.log("ARCANE_PERF_RSS_END_KIB "+perfMetrics.peakRssKiB())
            page.visible=false
        }
    }
}
