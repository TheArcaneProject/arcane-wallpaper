import QtQuick
import QtTest
import "../../contents/ui" as UI

Item {
    id:host
    width:1200;height:850
    QtObject {
        id:fake
        property string assignmentDisplayId:"wide"
        property var assignmentDisplays:({wide:{label:"Ultrawide"},normal:{label:"Other display"},third:{label:"Third display"}})
        property int commands:0
        property int intervalWrites:0
        property int submittedInterval:0
        property string submittedTarget:""
        property bool follow:false
        property var rows:[]
        function reset(){
            commands=0;intervalWrites=0;submittedInterval=0;submittedTarget=""
            rows=[
                {kind:"display",id:"wide",label:"Ultrawide",available:true,local:true,interval:300000,timerRunning:true,canNext:true,canShuffle:true,count:3,upcoming:[testFixture.urls.starWide,testFixture.urls.parkWide]},
                {kind:"display",id:"normal",label:"Other display",available:true,local:true,interval:60000,timerRunning:true,count:2},
                {kind:"group",id:"duo",label:"Test arrangement",available:true,members:["normal","third"],interval:900000,timerRunning:true,count:3,setName:"Batman and Joker",upcomingRows:[{id:"scene2",name:"A long scene name to check the queue layout",images:{normal:testFixture.urls.starRegular,third:testFixture.urls.starWide}}],images:{normal:testFixture.urls.starRegular,third:testFixture.urls.starWide}}
            ]
        }
        function reloadAssignments(){}
        function playbackTargets(){return rows}
        function playbackRemaining(kind,id){return 15000}
        function playbackTargetForWindow(window){return "display:wide"}
        function followWindowDisplay(){return follow}
        function saveFollowWindowDisplay(value){follow=value;return ""}
        function filenameFor(url){return String(url).split("/").pop()}
        function requestPlaybackCommand(kind,id,action){commands++;return ""}
        function requestPlaybackInterval(kind,id,seconds){
            intervalWrites++;submittedInterval=seconds;submittedTarget=kind+":"+id
            rows=rows.map(function(row){return row.kind===kind&&row.id===id?Object.assign({},row,{interval:seconds*1000}):row})
            return ""
        }
    }
    UI.PlaybackPage {id:page;anchors.fill:parent;engine:fake;visible:false}
    TestCase {
        name:"PlaybackWorkspace";when:windowShown
        function init(){
            fake.reset();page.visible=true
            page.intervalDirty=false;page.sessionView="";page.targetKey=""
            page.lastIndependent="";page.lastSynchronised="";page.refresh()
        }
        function cleanup(){page.visible=false;host.width=1200;host.height=850}
        function click(name){
            var item=findChild(page,name)
            verify(item,name)
            tryVerify(function(){return item.visible&&item.enabled&&item.width>0&&item.height>0},2000,name)
            wait(50);mouseClick(item)
        }
        function test_sessionInspection(){
            compare(page.targetKey,"display:wide")
            compare(page.sessionTargets.length,2)
            click("synchronisedSession")
            compare(page.sessionView,"group")
            compare(page.targetKey,"group:duo")
            compare(page.sessionTargets.length,1)
            compare(fake.commands,0)
            compare(fake.intervalWrites,0)
            click("independentSession")
            compare(page.targetKey,"display:wide")
            page.inspectTarget(fake.rows[1])
            click("synchronisedSession")
            click("independentSession")
            compare(page.targetKey,"display:normal")
            fake.rows=fake.rows.filter(function(row){return row.kind!=="group"})
            click("synchronisedSession")
            compare(page.targetKey,"")
            page.refresh()
            compare(page.targetKey,"")
            compare(fake.commands,0)
        }
        function test_compactDesktopLayout(){
            host.width=1150;host.height=620
            click("synchronisedSession")
            var viewport=findChild(page,"playbackViewport")
            var artwork=findChild(page,"currentArtworkArea")
            var apply=findChild(page,"applyInterval")
            var preset=findChild(page,"intervalPreset1800")
            var preview=findChild(page,"currentPreview_normal")
            var queueName=findChild(page,"queueSceneName")
            verify(viewport&&artwork&&apply&&preset&&preview&&queueName)
            tryVerify(function(){return artwork.height>=170&&preview.paintedWidth>=200&&preview.paintedHeight>=85},3000,"Current artwork should use available space")
            tryVerify(function(){return apply.mapToItem(page,0,apply.height).y<=page.height&&preset.mapToItem(page,0,preset.height).y<=page.height},3000,"Interval controls must fit at desktop size")
            verify(queueName.width>=120,"Queue names need readable space")
            host.height=360
            tryVerify(function(){return viewport.contentHeight>viewport.height})
            viewport.contentY=viewport.contentHeight-viewport.height
            tryVerify(function(){return preset.mapToItem(page,0,preset.height).y<=page.height+1},2000,"Controls remain accessible in a shorter window")
        }
        function test_intervalWheelAndIcons(){
            var editor=findChild(page,"playbackInterval")
            var hours=findChild(editor,"clockHours")
            var minutes=findChild(editor,"clockMinutes")
            var seconds=findChild(editor,"clockSeconds")
            var cancel=findChild(page,"cancelInterval")
            var apply=findChild(page,"applyInterval")
            verify(hours&&minutes&&seconds&&cancel&&apply)
            verify(findChild(cancel,"cancelIntervalGlyph"))
            verify(findChild(apply,"applyIntervalGlyph"))
            compare(cancel.enabled,false)
            compare(apply.enabled,false)
            tryCompare(editor,"seconds",300)
            wait(80)
            mouseWheel(minutes,minutes.width/2,minutes.height/2,0,120)
            compare(minutes.value,6)
            compare(editor.seconds,360)
            verify(page.intervalDirty)
            compare(fake.intervalWrites,0)
            mouseWheel(hours,hours.width/2,hours.height/2,0,120)
            compare(hours.value,1)
            mouseWheel(seconds,seconds.width/2,seconds.height/2,0,120)
            compare(seconds.value,1)
            mouseWheel(seconds,seconds.width/2,seconds.height/2,0,-120)
            compare(seconds.value,0)
            mouseWheel(seconds,seconds.width/2,seconds.height/2,0,-120)
            compare(seconds.value,0)
            compare(editor.seconds,3960)
            compare(fake.intervalWrites,0)
            // The arrow area is not a wheel target.
            mouseWheel(minutes,minutes.width/2,5,0,120)
            compare(minutes.value,6)
            click("cancelInterval")
            compare(editor.seconds,300)
            compare(fake.intervalWrites,0)
            mouseWheel(minutes,minutes.width/2,minutes.height/2,0,-120)
            compare(editor.seconds,240)
            click("applyInterval")
            compare(fake.submittedInterval,240)
            compare(fake.intervalWrites,1)
            verify(!page.intervalDirty)
        }
        function test_intervalDraft(){
            var editor=findChild(page,"playbackInterval")
            verify(editor)
            tryCompare(editor,"seconds",300)
            click("intervalPreset30")
            compare(editor.seconds,30)
            verify(page.intervalDirty)
            compare(fake.intervalWrites,0)
            verify(!findChild(page,"synchronisedSession").enabled)
            click("cancelInterval")
            compare(editor.seconds,300)
            verify(!page.intervalDirty)
            click("intervalPreset60")
            click("applyInterval")
            compare(fake.intervalWrites,1)
            compare(fake.submittedInterval,60)
            compare(fake.submittedTarget,"display:wide")
            verify(!page.intervalDirty)
            editor.load(5)
            compare(editor.draftSeconds,5)
            editor.load(86401)
            compare(editor.draftSeconds,86400)
            editor.load(3661)
            compare(findChild(editor,"clockHours").value,1)
            compare(findChild(editor,"clockMinutes").value,1)
            compare(findChild(editor,"clockSeconds").value,1)
        }
    }
}
