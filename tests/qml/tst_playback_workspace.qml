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
        property string lastCommand:""
        property string commandTarget:""
        property int seekWrites:0
        property int soughtRemaining:-1
        property string seekTarget:""
        property int intervalWrites:0
        property int submittedInterval:0
        property string submittedTarget:""
        property bool follow:false
        property var rows:[]
        function reset(){
            commands=0;lastCommand="";commandTarget="";intervalWrites=0;submittedInterval=0;submittedTarget=""
            seekWrites=0;soughtRemaining=-1;seekTarget=""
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
        function requestPlaybackCommand(kind,id,action){commands++;lastCommand=action;commandTarget=kind+":"+id;return ""}
        function requestPlaybackSeek(kind,id,remaining,expected){seekWrites++;soughtRemaining=remaining;seekTarget=kind+":"+id;return ""}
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
            fake.reset();page.expertControls=true;page.visible=true
            page.queueOpen=true;page.queueWidth=0
            page.pendingInterval=null;page.sessionView="";page.targetKey=""
            page.lastIndependent="";page.lastSynchronised="";page.refresh()
        }
        function cleanup(){page.setTransitionDiagnostics(false);page.visible=false;page.previewMemoryBudgetMiB=512;host.width=1200;host.height=850}
        function click(name){
            var item=findChild(page,name)
            verify(item,name)
            tryVerify(function(){return item.visible&&item.enabled&&item.width>0&&item.height>0},2000,name)
            wait(50);mouseClick(item)
        }
        function test_superSetNextChild(){
            fake.rows=[{kind:"group",id:"super",label:"Story rotation",collectionName:"Story rotation",
                childName:"Warcraft",superSet:true,available:true,interval:300000,count:35,
                orderMode:"custom",childOrder:"shuffle",childKind:"single",childPosition:2,childCount:3,entryPosition:1,entryCount:34,
                canNext:true,canNextSet:true,canPrevious:true,members:["wide","normal"],
                images:{normal:testFixture.urls.starRegular},current:"child:entry"}]
            page.inspectSession("group")
            page.refresh()
            tryVerify(function(){return page.selected.superSet===true})
            verify(!page.queueEditable)
            compare(page.orderStatusText,"Shuffled Playback")
            compare(findChild(page,"catalogueProgress").text,"Set 2 of 3 · Wallpaper 1 of 34 · Shuffle")
            click("nextSuperSetChild")
            compare(fake.lastCommand,"nextSet")
            compare(fake.commandTarget,"group:super")
        }
        function test_seekAndQueueCollapse(){
            fake.rows=fake.rows.map(function(row){return Object.assign({},row,{current:"seek-test"})})
            page.refresh()
            var seek=findChild(page,"rotationSeek")
            verify(seek)
            tryCompare(seek,"enabled",true)
            // Exercise the actual seek handle, not just its adapter.
            mouseClick(seek,Math.round(seek.width*0.75),Math.round(seek.height/2))
            tryCompare(fake,"seekWrites",1)
            verify(Math.abs(fake.soughtRemaining-75000)<10000)
            compare(fake.seekTarget,"display:wide")
            compare(fake.intervalWrites,0)
            page.seekRotation(0.5,page.targetKey,"stale")
            compare(fake.seekWrites,1)
            page.inspectSession("group")
            page.seekRotation(0.75,page.targetKey,"seek-test")
            compare(fake.soughtRemaining,225000)
            compare(fake.seekTarget,"group:duo")
            fake.rows=fake.rows.map(function(row){return Object.assign({},row,{paused:true,timerRunning:false})})
            page.refresh()
            page.seekRotation(0.5,page.targetKey,"seek-test")
            compare(fake.soughtRemaining,450000)
            compare(fake.commands,0)
            var artwork=findChild(page,"currentArtworkArea")
            var queue=findChild(page,"playbackQueue")
            var oldWidth=artwork.width
            click("hidePlaybackQueue")
            tryVerify(function(){return !queue.visible&&artwork.width>oldWidth})
            click("showPlaybackQueue")
            tryCompare(queue,"visible",true)
            compare(fake.commands,0)
        }
        function test_transportKeyboardNavigation(){
            var left=findChild(page,"previousPlaybackShortcut")
            var right=findChild(page,"nextPlaybackShortcut")
            verify(left&&right)
            page.forceActiveFocus()
            tryVerify(function(){return page.activeFocus&&right.enabled})
            verify(!left.enabled)
            keyClick(Qt.Key_Left)
            compare(fake.commands,0)
            keyClick(Qt.Key_Right)
            tryCompare(fake,"commands",1)
            compare(fake.lastCommand,"next")
            compare(fake.commandTarget,"display:wide")
            fake.rows=fake.rows.map(function(row){
                return Object.assign({},row,{canPrevious:true,canNext:true})
            })
            page.refresh()
            tryCompare(left,"enabled",true)
            keyClick(Qt.Key_Left)
            tryCompare(fake,"commands",2)
            compare(fake.lastCommand,"previous")
            compare(fake.commandTarget,"display:wide")
            page.inspectSession("group")
            page.forceActiveFocus()
            tryCompare(right,"enabled",true)
            keyClick(Qt.Key_Right)
            tryCompare(fake,"commands",3)
            compare(fake.commandTarget,"group:duo")
            keyClick(Qt.Key_Left)
            tryCompare(fake,"commands",4)
            compare(fake.lastCommand,"previous")
            compare(fake.commandTarget,"group:duo")
            var field=findChild(page,"clockMinutes")
            field.contentItem.forceActiveFocus()
            tryCompare(right,"enabled",false)
            keyClick(Qt.Key_Right)
            keyClick(Qt.Key_Left)
            compare(fake.commands,4)
            var combo=findChild(page,"sessionTarget")
            combo.forceActiveFocus()
            tryCompare(left,"enabled",false)
            keyClick(Qt.Key_Left)
            compare(fake.commands,4)
            combo.popup.open()
            tryCompare(combo.popup,"visible",true)
            verify(!right.enabled)
            combo.popup.close()
            page.forceActiveFocus()
            tryCompare(right,"enabled",true)
            var dialog=findChild(page,"renameArrangementDialog")
            dialog.open()
            tryCompare(dialog,"visible",true)
            tryCompare(right,"enabled",false)
            keyClick(Qt.Key_Right)
            compare(fake.commands,4)
            dialog.close()
            page.forceActiveFocus()
            tryCompare(right,"enabled",true)
            page.visible=false
            tryCompare(right,"enabled",false)
            keyClick(Qt.Key_Right)
            compare(fake.commands,4)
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
        function test_emptySetAndRecovery(){
            click("synchronisedSession")
            var original=fake.rows[2]
            fake.rows=[fake.rows[0],fake.rows[1],Object.assign({},original,{count:0,current:"",images:{},upcomingRows:[],historyRows:[],timerRunning:false,linkedSource:false})]
            page.refresh()
            tryCompare(page,"emptyPlayback",true)
            compare(findChild(page,"playbackTargetLabel").text,"Set")
            compare(findChild(page,"rotationStatus").text,"No Available Scenes")
            compare(findChild(page,"emptyQueueMessage").text,"No available scenes to queue.")
            verify(findChild(page,"emptyArtworkMessage").text.indexOf("edit the set")>=0)
            verify(!findChild(page,"togglePlayback").enabled)
            fake.rows=[fake.rows[0],fake.rows[1],Object.assign({},fake.rows[2],{linkedSource:true})]
            page.refresh()
            verify(findChild(page,"emptyArtworkMessage").text.indexOf("linked folder")>=0)
            fake.rows=[fake.rows[0],fake.rows[1],Object.assign({},fake.rows[2],{suspended:true})]
            page.refresh()
            tryCompare(page,"sourceSuspended",true)
            compare(findChild(page,"rotationStatus").text,"Playback Suspended")
            verify(findChild(page,"emptyArtworkMessage").text.indexOf("resume automatically")>=0)
            verify(!findChild(page,"togglePlayback").enabled)
            fake.rows=[fake.rows[0],fake.rows[1],original]
            page.refresh()
            tryCompare(page,"emptyPlayback",false)
            compare(page.sourceSuspended,false)
            tryCompare(findChild(page,"playbackTargetLabel"),"text","Playing")
            tryCompare(findChild(page,"togglePlayback"),"enabled",true)
            compare(fake.commands,0)
        }
        function test_playbackOrderStatus(){
            fake.rows=fake.rows.map(function(row){return row.kind==="group"?Object.assign({},row,{collectionId:"test-playing-set",orderMode:"filename",sequencePosition:2,sequenceCount:3}):row})
            page.refresh()
            click("synchronisedSession")
            var status=findChild(page,"playbackOrderStatus"),choice=findChild(page,"playbackOrderMode")
            verify(status&&choice)
            tryVerify(function(){return status.visible&&choice.visible})
            compare(status.text,"Sequential Playback — Scene 2 of 3")
            compare(choice.displayText,"Filename Order")
            for(var mode of ["custom","shuffle"]){
                fake.rows=fake.rows.map(function(row){return row.kind==="group"?Object.assign({},row,{orderMode:mode}):row})
                page.refresh()
                compare(status.text,mode==="custom"?"Sequential Playback — Scene 2 of 3":"Shuffled Playback")
                compare(choice.displayText,mode==="custom"?"Custom Order":"Shuffle")
            }
            // Position is supplied by the runtime, independent of the editable queue.
            fake.rows=fake.rows.map(function(row){return row.kind==="display"&&row.id==="wide"?Object.assign({},row,{orderMode:"filename",sequencePosition:1,sequenceCount:10,upcoming:[]}):row})
            page.refresh();page.inspectSession("display");page.inspectTarget(fake.rows[0])
            tryCompare(status,"text","Sequential Playback — Image 1 of 10")
            compare(fake.commands,0)
        }
        function test_transportLayout(){
            fake.rows=fake.rows.map(function(row){return row.kind==="group"?Object.assign({},row,{collectionId:"test-layout-set",orderMode:"custom",sequencePosition:1,sequenceCount:3}):row})
            page.refresh();click("synchronisedSession")
            var controls=findChild(page,"rotationControls"),toggle=findChild(page,"togglePlayback")
            var seek=findChild(page,"rotationSeek"),status=findChild(page,"playbackOrderStatus")
            var countdown=findChild(page,"rotationCountdown"),duration=findChild(page,"playbackInterval")
            var choice=findChild(page,"playbackOrderMode")
            verify(controls&&toggle&&seek&&status&&countdown&&duration&&choice)
            for(var w of [1900,1200,800]){
                host.width=w
                tryVerify(function(){
                    var centre=toggle.mapToItem(controls,toggle.width/2,toggle.height/2)
                    return Math.abs(centre.x-controls.width/2)<2
                },3000,"Transport remains centred at "+w)
                tryVerify(function(){
                    var left=status.mapToItem(page,0,0),right=countdown.mapToItem(page,countdown.width,0)
                    return left.x<right.x&&left.y<seek.mapToItem(page,0,0).y
                })
                verify(duration.x===0)
                verify(Math.abs(choice.x+choice.width-controls.width)<2)
                if(controls.singleRow){
                    verify(duration.x+duration.width<=toggle.mapToItem(controls,0,0).x)
                    verify(toggle.mapToItem(controls,toggle.width,0).x<=choice.x)
                }
            }
        }
        function test_normalPlaybackLabels(){
            var row=Object.assign({},fake.rows[2],{collectionName:"Assassins Creed"})
            fake.rows=[fake.rows[0],fake.rows[1],row]
            page.refresh()
            click("synchronisedSession")
            var combo=findChild(page,"sessionTarget")
            verify(combo)
            tryCompare(combo,"displayText","Assassins Creed — Test arrangement")
            page.expertControls=false
            tryCompare(combo,"displayText","Assassins Creed")
            compare(page.groupMembers(row),"Other display + Third display")
            tryCompare(findChild(page,"synchronisedDisplaySummary"),"text","Synchronised Across Other display + Third display")
        }
        function test_compactDesktopLayout(){
            host.width=1150;host.height=620
            click("synchronisedSession")
            var viewport=findChild(page,"playbackViewport")
            var artwork=findChild(page,"currentArtworkArea")
            var preset=findChild(page,"intervalPreset1800")
            var preview=findChild(page,"currentPreview_normal")
            var queue=findChild(page,"playbackQueue")
            verify(viewport&&artwork&&preset&&preview&&queue)
            tryVerify(function(){return queue.count===1&&queue.itemAtIndex(0)&&queue.itemAtIndex(0).queueId==="scene2"})
            var queueName=findChild(queue.itemAtIndex(0),"queueSceneName")
            verify(queueName)
            compare(queueName.text,"A long scene name to check the queue layout")
            tryCompare(page,"queuePreviewsStarted",true)
            tryVerify(function(){var image=findChild(queue.itemAtIndex(0),"queuePreview");return image&&image.status===Image.Ready},4000,"Queue thumbnails must load after current artwork")
            tryVerify(function(){return artwork.height>=170&&preview.paintedWidth>=200&&preview.paintedHeight>=85},3000,"Current artwork should use available space")
            tryVerify(function(){return preset.mapToItem(page,0,preset.height).y<=page.height},3000,"Interval controls must fit at desktop size")
            var editor=findChild(page,"playbackInterval")
            var enclosure=findChild(editor,"clockEnclosure"),presets=findChild(editor,"intervalPresets")
            verify(enclosure&&presets)
            tryVerify(function(){return Math.abs(enclosure.x+enclosure.width/2-presets.x-presets.width/2)<2})
            for(var seconds of [30,60,300,900,1800]){
                var button=findChild(editor,"intervalPreset"+seconds)
                verify(button&&button.visible)
                verify(button.contentItem.width+1>=button.contentItem.implicitWidth,
                    "Preset label fits: "+button.text)
            }
            tryVerify(function(){return queueName.width>=120},3000,"Queue names need readable space")
            host.height=360
            tryVerify(function(){return viewport.contentHeight>viewport.height})
            viewport.contentY=viewport.contentHeight-viewport.height
            tryVerify(function(){return preset.mapToItem(page,0,preset.height).y<=page.height+1},2000,"Controls remain accessible in a shorter window")
        }
        function test_physicalMonitorOrder(){
            // IDs and insertion order intentionally disagree with desktop
            // positions. Both the current scene and queue must agree.
            page.monitorPositions={normal:{x:1920,y:0},third:{x:-2560,y:0}}
            try {
                page.inspectSession("group")
                tryCompare(page,"previewMonitorIds",["third","normal"])
                var left=findChild(page,"previewMonitor_third")
                var right=findChild(page,"previewMonitor_normal")
                verify(left&&right)
                tryVerify(function(){return left.width>0&&right.width>0&&left.x<right.x})
                compare(left.currentSource,testFixture.urls.starWide)
                compare(right.currentSource,testFixture.urls.starRegular)
                compare(page.groupMembers(page.selected),"Third display + Other display")
                var queue=findChild(page,"playbackQueue")
                tryVerify(function(){return !!queue.itemAtIndex(0)})
                var previews=findChild(queue.itemAtIndex(0),"queueMonitorPreviews")
                verify(previews)
                tryCompare(previews,"count",2)
                compare(previews.itemAt(0).modelData,"third")
                compare(previews.itemAt(1).modelData,"normal")
                // Change map insertion order: no monitor delegate recreation.
                fake.rows=fake.rows.map(function(row){return row.kind==="group"?Object.assign({},row,{images:{third:testFixture.urls.parkWide,normal:testFixture.urls.parkRegular}}):row})
                page.refresh()
                compare(page.previewMonitorIds,["third","normal"])
                verify(findChild(page,"previewMonitor_third")===left)
                verify(findChild(page,"previewMonitor_normal")===right)
                // A geometry change updates the display order, not assignment.
                page.monitorPositions={normal:{x:0,y:-1080},third:{x:0,y:0}}
                tryCompare(page,"previewMonitorIds",["normal","third"])
                tryVerify(function(){return previews.itemAt(0)&&previews.itemAt(0).modelData==="normal"})
                compare(page.groupMembers(page.selected),"Other display + Third display")
                page.monitorPositions={third:{x:0,y:0}}
                compare(page.orderedMonitorIds(["normal","third"]),["third","normal"])
                page.monitorPositions={}
                compare(page.orderedMonitorIds(["third","normal"]),["normal","third"])
            } finally {
                page.monitorPositions=Qt.binding(function(){return page.detectedMonitorPositions})
            }
        }
        function test_preloadAndPromoteScenes(){
            var first={normal:testFixture.urls.starRegular,third:testFixture.urls.starWide}
            var second={normal:testFixture.urls.parkRegular,third:testFixture.urls.parkWide}
            var group=Object.assign({},fake.rows[2],{
                images:first,current:"scene1",setName:"First",
                upcomingRows:[{id:"scene2",name:"Second",images:second},{id:"scene3",name:"Third",images:first}],
                historyRows:[]
            })
            fake.rows=[fake.rows[0],fake.rows[1],group]
            page.refresh()
            click("synchronisedSession")
            var normal=findChild(page,"previewMonitor_normal")
            var third=findChild(page,"previewMonitor_third")
            var queue=findChild(page,"playbackQueue")
            verify(normal&&third&&queue)
            tryCompare(page,"previewsReady",true,4000)
            tryVerify(function(){
                var a=normal.cachedItemFor(second.normal),b=third.cachedItemFor(second.third)
                return a&&b&&a.status===Image.Ready&&b.status===Image.Ready
            },4000)
            var warmedNormal=normal.cachedItemFor(second.normal),warmedThird=third.cachedItemFor(second.third)
            var oldNormal=normal.currentItem
            var oldThird=third.currentItem
            // Capture the actual surviving scene after the ListView has
            // applied the new queue, not a delegate from the previous test.
            tryCompare(queue,"count",2)
            queue.positionViewAtBeginning()
            queue.forceLayout()
            tryVerify(function(){
                var firstRow=queue.itemAtIndex(0),secondRow=queue.itemAtIndex(1)
                return firstRow&&firstRow.queueId==="scene2"&&secondRow&&secondRow.queueId==="scene3"
            })
            var survivingQueueRow=queue.itemAtIndex(1)
            group=Object.assign({},group,{images:second,current:"scene2",setName:"Second",
                upcomingRows:[{id:"scene3",name:"Third",images:first}],
                historyRows:[{id:"scene1",name:"First",images:first}]})
            fake.rows=[fake.rows[0],fake.rows[1],group]
            page.refresh()
            tryCompare(page,"previewsReady",true)
            tryCompare(queue,"count",1)
            queue.forceLayout()
            tryVerify(function(){return queue.itemAtIndex(0)&&queue.itemAtIndex(0).queueId==="scene3"})
            verify(findChild(page,"previewMonitor_normal")===normal,"Retain normal across playback changes")
            verify(findChild(page,"previewMonitor_third")===third,"Retain third across playback changes")
            verify(normal.currentItem===warmedNormal,"Retain warmedNormal across playback changes")
            verify(third.currentItem===warmedThird,"Retain warmedThird across playback changes")
            compare(normal.currentItem.visible,true)
            compare(third.currentItem.visible,true)
            compare(oldNormal.visible,false)
            compare(oldThird.visible,false)
            tryVerify(function(){return queue.itemAtIndex(0)===survivingQueueRow},2000,"Retain survivingQueueRow across playback changes")
            verify(normal.cachedCount<=3&&third.cachedCount<=3)
            // A tab round trip must not discard the current or adjacent previews.
            page.visible=false
            wait(250)
            verify(normal.currentItem===warmedNormal&&third.currentItem===warmedThird)
            verify(normal.cachedItemFor(first.normal)===oldNormal&&third.cachedItemFor(first.third)===oldThird)
            verify(normal.cachedCount<=3&&third.cachedCount<=3)
            page.visible=true
            tryCompare(page,"previewsReady",true)
            verify(normal.currentItem===warmedNormal&&third.currentItem===warmedThird)
            // Reverse playback should promote the still-cached previous scene.
            group=Object.assign({},group,{images:first,current:"scene1",setName:"First",
                upcomingRows:[{id:"scene2",name:"Second",images:second},{id:"scene3",name:"Third",images:first}],historyRows:[]})
            fake.rows=[fake.rows[0],fake.rows[1],group]
            page.refresh()
            tryCompare(page,"previewsReady",true)
            verify(normal.currentItem===oldNormal,"Retain oldNormal across playback changes")
            verify(third.currentItem===oldThird,"Retain oldThird across playback changes")
            compare(normal.currentItem.visible,true)
            compare(third.currentItem.visible,true)
            // A failed image must not leave its healthy companion hidden indefinitely.
            group=Object.assign({},group,{images:{normal:"file:///nonexistent/arcane-missing-preview.png",third:first.third},current:"missing"})
            fake.rows=[fake.rows[0],fake.rows[1],group]
            page.refresh()
            tryVerify(function(){return normal.currentItem&&normal.currentItem.status===Image.Error},4000)
            tryCompare(page,"previewsReady",true)
            compare(third.currentItem.visible,true)
            compare(normal.currentItem.visible,false)
        }
        function test_retainVisitedScenesWithinBudget(){
            var pairs=[
                {normal:testFixture.urls.starRegular,third:testFixture.urls.starWide},
                {normal:testFixture.urls.parkRegular,third:testFixture.urls.parkWide},
                {normal:testFixture.urls.ambiguousRegular,third:testFixture.urls.ambiguousWide},
                {normal:testFixture.urls.extra0,third:testFixture.urls.extra1},
                {normal:testFixture.urls.extra2,third:testFixture.urls.extra3},
                {normal:testFixture.urls.extra4,third:testFixture.urls.extra5}
            ]
            var group=fake.rows[2]
            function selectScene(index){
                var upcoming=[],history=[]
                for(var i=index+1;i<pairs.length;i++)upcoming.push({id:"s"+i,name:"Scene "+i,images:pairs[i]})
                for(var j=index-1;j>=0;j--)history.push({id:"s"+j,name:"Scene "+j,images:pairs[j]})
                group=Object.assign({},group,{images:pairs[index],current:"s"+index,upcomingRows:upcoming,historyRows:history})
                fake.rows=[fake.rows[0],fake.rows[1],group]
                page.refresh()
            }
            selectScene(0)
            click("synchronisedSession")
            tryCompare(page,"previewsReady",true,4000)
            var normal=findChild(page,"previewMonitor_normal"),third=findChild(page,"previewMonitor_third")
            verify(normal&&third)
            tryVerify(function(){return page.presentedImages.normal===pairs[0].normal})
            var firstNormal=normal.currentItem,firstThird=third.currentItem
            selectScene(3)
            if(!page.previewsReady){
                compare(firstNormal.visible,true)
                compare(firstThird.visible,true)
            }
            tryCompare(page,"previewsReady",true,4000)
            tryVerify(function(){return page.presentedImages.normal===pairs[3].normal})
            for(var k=1;k<pairs.length;k++){
                selectScene(k)
                tryCompare(page,"previewsReady",true,4000)
            }
            tryVerify(function(){return page.presentedImages.normal===pairs[5].normal})
            verify(normal.cachedCount>3&&third.cachedCount>3)
            verify(normal.cachedItemFor(pairs[0].normal)===firstNormal)
            verify(third.cachedItemFor(pairs[0].third)===firstThird)
            selectScene(0)
            tryCompare(page,"previewsReady",true,4000)
            compare(normal.currentItem,firstNormal)
            compare(third.currentItem,firstThird)
            compare(firstNormal.visible,true)
            compare(firstThird.visible,true)
            tryVerify(function(){return page.presentedImages.normal===pairs[0].normal})
            // An artificially tiny budget must evict unprotected visited entries.
            page.previewMemoryBudgetMiB=0
            tryVerify(function(){return normal.cachedCount<=3&&third.cachedCount<=3})
            compare(normal.currentItem,firstNormal)
            compare(third.currentItem,firstThird)
            verify(!normal.cachedItemFor(pairs[3].normal))
            verify(!third.cachedItemFor(pairs[3].third))
            page.previewMemoryBudgetMiB=512
        }
        function test_transitionDiagnostics(){
            click("synchronisedSession")
            tryCompare(page,"previewsReady",true,4000)
            page.setTransitionDiagnostics(true)
            page.command("next")
            verify(page.transitionTrace!==null)
            verify(page.transitionTrace.commandReturnedMs>=0)
            verify(page.transitionTrace.snapshotMs>=0)
            verify(page.transitionTrace.queueMs>=0)
            var group=Object.assign({},fake.rows[2],{images:{normal:testFixture.urls.parkRegular,third:testFixture.urls.parkWide},current:"diagnostic"})
            fake.rows=[fake.rows[0],fake.rows[1],group]
            page.refresh()
            tryVerify(function(){return page.transitionFramePending||page.lastTransitionTrace.result==="frame-swapped"},4000)
            if(page.transitionFramePending)page.finishTransitionTrace("test-frame")
            verify(page.lastTransitionTrace.previewsReadyMs>=0)
            page.setTransitionDiagnostics(false)
            compare(page.transitionTrace,null)
        }
        function test_intervalWheelAutosave(){
            var editor=findChild(page,"playbackInterval")
            var hours=findChild(editor,"clockHours")
            var minutes=findChild(editor,"clockMinutes")
            var seconds=findChild(editor,"clockSeconds")
            verify(hours&&minutes&&seconds)
            verify(!findChild(page,"cancelInterval"))
            verify(!findChild(page,"applyInterval"))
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
            // The arrow area is not a wheel target.
            mouseWheel(minutes,minutes.width/2,5,0,120)
            compare(minutes.value,6)
            tryCompare(fake,"intervalWrites",1,2000)
            compare(fake.submittedInterval,3960)
            verify(!page.intervalDirty)
        }
        function test_intervalAutosaveAndTargetSwitch(){
            var editor=findChild(page,"playbackInterval")
            verify(editor)
            tryCompare(editor,"seconds",300)
            click("intervalPreset30")
            compare(editor.seconds,30)
            compare(fake.intervalWrites,1)
            compare(fake.submittedInterval,30)
            compare(fake.submittedTarget,"display:wide")
            verify(!page.intervalDirty)
            editor.load(60)
            editor.edited(60)
            verify(page.intervalDirty)
            verify(findChild(page,"synchronisedSession").enabled)
            // A pending edit belongs to the original display, never the new target.
            click("synchronisedSession")
            tryCompare(fake,"intervalWrites",2)
            compare(fake.submittedInterval,60)
            compare(fake.submittedTarget,"display:wide")
            compare(page.targetKey,"group:duo")
            tryCompare(editor,"seconds",900)
            verify(!page.intervalDirty)
            click("intervalPreset60")
            compare(fake.intervalWrites,3)
            compare(fake.submittedTarget,"group:duo")
            compare(fake.submittedInterval,60)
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
