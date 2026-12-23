import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import QtQuick.Controls as QQC
import QtQuick.Templates as T
import QtQuick.Layouts
import QtQuick.Window

Item {
    id:page
    required property var engine
    property var artworkDetailsFor:null
    property bool expertControls:true
    signal returnToLibrary()
    property var targets:[]
    property string targetKey:""
    property string sessionView:""
    property string lastIndependent:""
    property string lastSynchronised:""
    readonly property var sessionTargets:targets.filter(function(t){return t.kind===(sessionView==="group"?"group":"display")})
    function targetId(row){return row.kind+":"+row.id}
    function inspectTarget(row){
        if(!row)return
        sessionView=row.kind==="group"?"group":"display"
        targetKey=targetId(row)
        if(sessionView==="group")lastSynchronised=targetKey
        else lastIndependent=targetKey
    }
    function inspectSession(kind){
        applyInterval()
        refresh()
        if(kind===sessionView)return
        sessionView=kind
        var remembered=kind==="group"?lastSynchronised:lastIndependent
        var row=sessionTargets.find(function(t){return targetId(t)===remembered})||sessionTargets[0]
        if(row)inspectTarget(row)
        else targetKey=""
        notice="";showHistory=false;syncQueueRows()
    }
    // Opt-in diagnostics: timings only; no paths or image contents.
    property bool transitionDiagnostics:false
    property var transitionTrace:null
    property int transitionSerial:0
    property bool transitionFramePending:false
    property var lastTransitionTrace:({})
    function setTransitionDiagnostics(enabled){
        transitionDiagnostics=enabled
        if(engine&&engine.displayEndpoint&&typeof engine.displayEndpoint.setPlaybackDiagnostics==="function")
            engine.displayEndpoint.setPlaybackDiagnostics(enabled)
        if(!enabled){transitionTrace=null;transitionFramePending=false;transitionTimeout.stop()}
    }
    function traceStage(stage,extra){
        if(!transitionTrace)return
        var next=Object.assign({},transitionTrace)
        next[stage+"Ms"]=Date.now()-next.started
        if(extra)Object.keys(extra).forEach(function(k){next[k]=extra[k]})
        transitionTrace=next
    }
    function finishTransitionTrace(result){
        if(!transitionTrace)return
        traceStage("finished",{result:result})
        lastTransitionTrace=transitionTrace
        var report=Object.assign({},lastTransitionTrace)
        delete report.before
        delete report.target
        console.log("ARCANE_TRANSITION "+JSON.stringify(report))
        transitionTrace=null;transitionFramePending=false;transitionTimeout.stop()
    }
    function considerTransitionReady(){
        if(!transitionTrace||transitionFramePending||!previewsReady)return
        if(targetKey!==transitionTrace.target){finishTransitionTrace("target-changed");return}
        if(JSON.stringify(currentImages)===transitionTrace.before)return
        traceStage("previewsReady")
        transitionFramePending=true
    }
    Timer {id:transitionTimeout;interval:3000;onTriggered:page.finishTransitionTrace("timeout-or-no-change")}
    Connections {
        target:page.workspaceWindow
        enabled:page.transitionFramePending
        ignoreUnknownSignals:true
        function onFrameSwapped(){if(page.transitionFramePending)page.finishTransitionTrace("frame-swapped")}
    }
    onTransitionDiagnosticsChanged:if(!transitionDiagnostics&&transitionTrace)finishTransitionTrace("disabled")
    property string notice:""
    property bool showHistory:false
    property bool queueOpen:true
    property int queueWidth:0
    property bool queuePreferencesLoaded:false
    readonly property real effectiveQueueWidth:Math.min(Math.max(260,queueWidth||Math.max(320,playbackBody.width*0.27)),Math.max(260,playbackBody.width-340),1000)
    function loadQueuePreferences(){
        if(queuePreferencesLoaded)return
        var p=renameCatalogue.data.libraryPreferences||{}
        queueOpen=p.playbackSidebarOpen!==false
        queueWidth=p.playbackSidebarWidth||0
        queuePreferencesLoaded=true
    }
    function saveQueuePreferences(){
        if(!renameCatalogue.savePlaybackSidebar(queueOpen,queueWidth))notice=renameCatalogue.error
    }
    function toggleQueue(){queueOpen=!queueOpen;saveQueuePreferences()}
    property var liveMonitorGeometry:({})
    // Use the same uniquely matched screen geometry as Displays. The maps
    // carrying scene artwork are keyed by ID, not by physical position.
    Native.DisplayDiscovery {id:playbackDiscovery}
    readonly property var detectedMonitorPositions:{
        var screens=playbackDiscovery.screens
        var resolved=playbackDiscovery.resolve(engine.assignmentDisplays||{})
        var positions={}
        Array.prototype.forEach.call(resolved.screens||[],function(screen){
            if(screen.displayId&&Number.isFinite(screen.x)&&Number.isFinite(screen.y)&&screen.width>0&&screen.height>0)
                positions[screen.displayId]={x:screen.x,y:screen.y}
        })
        return positions
    }
    property var monitorPositions:detectedMonitorPositions
    function orderedMonitorIds(ids){
        // Unknown or disconnected displays remain visible after positioned
        // ones, with a stable ID order; never infer their physical location.
        return Array.prototype.slice.call(ids||[]).sort(function(a,b){
            var left=monitorPositions[a],right=monitorPositions[b]
            if(!!left!==!!right)return left?-1:1
            if(left&&right){
                var position=left.x-right.x||left.y-right.y
                if(position)return position
            }
            return a<b?-1:a>b?1:0
        })
    }
    function monitorAspect(id){
        var d=liveMonitorGeometry[id]||(engine.assignmentDisplays||{})[id]||{}
        return d.width>0&&d.height>0?d.width/d.height:16/9
    }
    property var pendingInterval:null
    readonly property bool intervalDirty:pendingInterval!==null
    Timer {id:intervalSave;interval:450;onTriggered:page.applyInterval()}
    property bool followDisplay:true
    property int remainingMs:-1
    property var renderedQueue:[]
    ListModel {id:queueModel}
    // Update rows in place, preserving the thumbnails of surviving queue entries.
    property bool queueDragging:false
    readonly property bool queueEditable:!!selected.id&&!!selected.available&&!selected.waiting&&!selected.suspended&&!selected.legacy&&!selected.superSet&&(grouped||!!selected.local)
    function syncQueueRows(){
        if(!queueModel||queueDragging||(queueMenu&&queueMenu.visible))return
        var rows=(showHistory?previous:upcoming)||[]
        if(JSON.stringify(rows)===JSON.stringify(renderedQueue))return
        renderedQueue=rows
        // Remove entries which have left the queue before moving survivors.
        // Count occurrences as playback history can contain repeated IDs.
        var counts=Object.create(null)
        rows.forEach(function(row){var key=String(row.id||"");counts[key]=(counts[key]||0)+1})
        for(var n=0;n<queueModel.count;){
            var key=queueModel.get(n).queueId
            if(counts[key]>0){counts[key]--;n++}
            else queueModel.remove(n)
        }
        for(var i=0;i<rows.length;i++){
            var row=rows[i],id=String(row.id||""),name=String(row.name||""),images=JSON.stringify(row.images||{})
            var match=-1
            for(var j=i;j<queueModel.count;j++){
                if(queueModel.get(j).queueId===id){match=j;break}
            }
            if(match<0)queueModel.insert(i,{queueId:id,queueName:name,queueImagesJson:images})
            else {
                if(match!==i)queueModel.move(match,i,1)
                if(queueModel.get(i).queueName!==name)queueModel.setProperty(i,"queueName",name)
                if(queueModel.get(i).queueImagesJson!==images)queueModel.setProperty(i,"queueImagesJson",images)
            }
        }
        if(queueModel.count>rows.length)queueModel.remove(rows.length,queueModel.count-rows.length)
    }
    function queueContext(item){
        return {target:targetKey,item:item||"",current:selected.current||"",
            expected:upcoming.map(function(row){return row.id})}
    }
    function queueEdit(action,context,relative){
        if(!context||context.target!==targetKey||!queueEditable||showHistory){
            notice=qsTr("Playback target changed. Try the queue action again.")
            return
        }
        notice=engine.requestQueueEdit(selected.kind,selected.id,action,context.item,relative||"",context.expected,context.current)
        refresh()
    }
    function openQueueMenu(item){
        if(!queueEditable||showHistory)return
        queueMenu.context=queueContext(item)
        queueMenu.popup()
    }
    function finishQueueDrag(){
        queueDragging=false
        syncQueueRows()
    }
    // Several dependent bindings can change during a single snapshot update.
    // Reconcile only after they settle, not against an intermediate queue.
    onShowHistoryChanged:Qt.callLater(syncQueueRows)
    onUpcomingChanged:Qt.callLater(syncQueueRows)
    onPreviousChanged:Qt.callLater(syncQueueRows)
    function sampleCountdown(){
        var row=selected
        remainingMs=row.id&&row.available&&(row.paused||row.timerRunning)&&!row.legacy?engine.playbackRemaining(row.kind,row.id):-1
    }
    function countdownText(ms){
        var seconds=Math.max(0,Math.ceil(ms/1000))
        var h=Math.floor(seconds/3600),m=Math.floor(seconds%3600/60),sec=seconds%60
        function pad(n){return n<10?"0"+n:String(n)}
        return h?pad(h)+":"+pad(m)+":"+pad(sec):pad(m)+":"+pad(sec)
    }
    readonly property bool seekable:!!selected.id&&!!selected.available&&!selected.waiting&&!selected.legacy&&(grouped?selected.count>1:!!selected.local&&!!selected.canNext)&&(selected.paused||selected.timerRunning)&&selected.interval>0
    readonly property bool countdownActive:seekable&&remainingMs>=0
    function seekRotation(fraction,expectedTarget,expectedCurrent){
        if(!seekable||targetKey!==expectedTarget||String(selected.current||"")!==expectedCurrent)return
        applyInterval()
        if(typeof engine.requestPlaybackSeek!=="function")return
        notice=engine.requestPlaybackSeek(selected.kind,selected.id,Math.round(selected.interval*(1-Math.max(0,Math.min(1,fraction)))),expectedCurrent)
        sampleCountdown()
    }
    readonly property real rotationProgress:countdownActive?Math.max(0,Math.min(1,1-remainingMs/selected.interval)):0
    readonly property var workspaceWindow:page.Window.window
    readonly property var keyboardFocusItem:workspaceWindow?workspaceWindow.activeFocusItem:null
    // A window shortcut works after clicking a preview or transport button,
    // but must never steal arrows from a focused value editor or popup.
    function focusUsesArrows(item){
        for(var current=item;current;current=current.parent){
            if(current instanceof TextInput||current instanceof TextEdit||
               current instanceof T.ComboBox||current instanceof T.SpinBox||
               current instanceof T.Slider||current instanceof T.RangeSlider||
               current instanceof T.Dial||current instanceof T.Tumbler||
               current instanceof T.Switch||current instanceof T.ScrollBar||
               current instanceof T.TabBar)return true
        }
        return false
    }
    readonly property bool transportKeysAvailable:visible&&!!workspaceWindow&&
        !focusUsesArrows(keyboardFocusItem)&&
        !(QQC.Overlay.overlay&&QQC.Overlay.overlay.visible)&&
        !queueMenu.visible&&!arrangementMenu.visible&&!synchronise.visible&&
        !arrangementPicker.visible&&!renameDialog.visible&&!advanced.visible&&
        !choice.popup.visible&&!orderChoice.popup.visible
    Shortcut {
        objectName:"previousPlaybackShortcut"
        sequence:"Left";context:Qt.WindowShortcut;autoRepeat:false
        enabled:page.transportKeysAvailable&&transport.canPrevious
        onActivated:page.command("previous")
    }
    Shortcut {
        objectName:"nextPlaybackShortcut"
        sequence:"Right";context:Qt.WindowShortcut;autoRepeat:false
        enabled:page.transportKeysAvailable&&transport.canNext
        onActivated:page.command("next")
    }
    function followWindow(){
        if(!followDisplay||!workspaceWindow)return
        applyInterval()
        var key=engine.playbackTargetForWindow(workspaceWindow)
        var row=targets.find(function(t){return targetId(t)===key})
        if(row)inspectTarget(row)
    }
    Connections {
        target:page.workspaceWindow
        function onScreenChanged(){page.refresh();page.followWindow()}
    }
    function setFollow(value){
        var error=engine.saveFollowWindowDisplay(value)
        if(error){notice=error;followDisplay=engine.followWindowDisplay();return}
        followDisplay=value
        if(value)followWindow()
    }
    readonly property var activeGroups:targets.filter(function(t){return t.kind==="group"})
    readonly property var independentTargets:targets.filter(function(t){return t.kind==="display"&&!t.legacy&&(!t.available||t.local)})
    readonly property bool hasLegacy:targets.some(function(t){return t.kind==="display"&&t.legacy})
    function sessionLabel(row,disambiguate){
        if(row.kind!=="group")return row.label
        var name=row.collectionName||qsTr("All Compatible Scenes")
        if(expertControls)return row.collectionName&&row.collectionName!==row.label?name+" — "+row.label:row.label
        var duplicates=sessionTargets.filter(function(t){return (t.collectionName||"")===(row.collectionName||"")}).length>1
        return disambiguate&&duplicates?name+" — "+groupMembers(row):name
    }
    function groupMembers(row){
        return orderedMonitorIds(row.members||[]).map(function(id){
            var display=engine.assignmentDisplays[id]
            return display?display.label:id
        }).join(" + ")
    }
    function startSync(row){
        if(row&&row.superSet){notice=qsTr("Stop the Catalogue before changing its arrangement.");return}
        applyInterval()
        synchronise.openFor(row?row.collectionId||"":"",row?row.members:[],row&&row.interval?row.interval/1000:300,row?row.id:"")
    }
    Native.WallpaperCatalogue {id:renameCatalogue}
    function renameArrangement(row){
        if(!row||!row.id)return
        if(row.superSet){notice=qsTr("Rename the Catalogue from the Sets page.");return}
        if(!renameCatalogue.reload()){notice=renameCatalogue.error;return}
        var record=(renameCatalogue.data.rotationGroups||{})[row.id]
        if(!record){notice=qsTr("This arrangement no longer exists.");return}
        renameDialog.targetId=row.id;renameDialog.originalName=record.name;renameField.text=record.name;renameDialog.problem="";renameDialog.open()
    }
    function chooseArrangement(action){
        applyInterval()
        refresh()
        if(!activeGroups.length)return
        if(activeGroups.length===1){
            if(action==="stop")stopSync(activeGroups[0].id)
            else if(action==="rename")renameArrangement(activeGroups[0])
            else startSync(activeGroups[0])
            return
        }
        arrangementPicker.action=action
        arrangementPicker.open()
    }
    function stopSync(id){
        applyInterval()
        notice=engine.displayEndpoint.stopSynchronisedPlayback(id)
        engine.reloadAssignments();refresh()
        if(!notice){
            if(followDisplay)followWindow()
            showHistory=false
        }
    }
    readonly property int observedInterval:selected.interval||0
    onObservedIntervalChanged:if(duration&&!intervalDirty&&observedInterval>0)duration.load(observedInterval/1000)
    onTargetKeyChanged:{applyInterval();if(duration)duration.load(observedInterval>0?observedInterval/1000:300);sampleCountdown()}
    readonly property var selected:targets.find(function(t){return t.kind+":"+t.id===targetKey})||({})
    readonly property bool grouped:selected.kind==="group"
    readonly property bool emptyPlayback:!!selected.id&&!!selected.available&&!selected.legacy&&!selected.waiting&&selected.count===0
    readonly property bool sourceSuspended:!!selected.available&&!!selected.suspended
    readonly property string emptyPlaybackMessage:sourceSuspended?qsTr("Artwork is temporarily unavailable. Playback will resume automatically when files return."):grouped?(selected.linkedSource?qsTr("Waiting for compatible scenes in the linked folder. Playback will recover automatically."):qsTr("No readable scenes in this set. Restore its files or edit the set to add available scenes.")):qsTr("No readable wallpapers in this source. Restore the files or choose a different set.")
    readonly property string effectiveOrderMode:selected.superSet?(selected.childOrder||"shuffle"):(selected.orderMode||"shuffle")
    readonly property bool sequentialPlayback:effectiveOrderMode==="custom"||effectiveOrderMode==="filename"
    readonly property string orderStatusText:{
        if(!sequentialPlayback)return qsTr("Shuffled Playback")
        if(selected.superSet)return qsTr("Sequential Playback")
        var position=Number(selected.sequencePosition||0),count=Number(selected.sequenceCount||0)
        if(position<1||position>count)return qsTr("Sequential Playback")
        return qsTr("Sequential Playback — %1").arg(grouped?qsTr("Scene %1 of %2").arg(position).arg(count):qsTr("Image %1 of %2").arg(position).arg(count))
    }
    readonly property var upcoming:grouped?(selected.upcomingRows||[]):(selected.upcoming||[]).map(function(u){return {id:u,name:engine.filenameFor(u),images:{"display":u}}})
    readonly property var previous:grouped?(selected.historyRows||[]):(selected.history||[]).map(function(u){return {id:u,name:engine.filenameFor(u),images:{"display":u}}})
    readonly property var currentImages:grouped?(selected.images||{}):(selected.current?{"display":selected.current}:({}))
    // Keep one preview column per monitor, even when a new scene is selected.
    readonly property var candidateMonitorIds:orderedMonitorIds(Object.keys(currentImages))
    property var previewMonitorIds:[]
    function syncPreviewMonitors(){
        if(JSON.stringify(previewMonitorIds)!==JSON.stringify(candidateMonitorIds))previewMonitorIds=candidateMonitorIds.slice()
    }
    onCandidateMonitorIdsChanged:syncPreviewMonitors()
    // Approximate retained decoded pixels + GPU texture bytes, shared
    // between the visible monitor columns. Protected previews may exceed
    // their allowance temporarily; never evict the displayed/current pair.
    property int previewMemoryBudgetMiB:512
    readonly property int previewEntryLimit:48
    readonly property real monitorPreviewBudget:Math.max(0,previewMemoryBudgetMiB)*1048576/Math.max(1,previewMonitorIds.length)
    property var presentedImages:({})
    property string presentedTarget:""
    function rememberPresented(){
        if(!previewsReady||!targetKey||!visible)return
        var images=Object.assign({},currentImages)
        if(presentedTarget===targetKey&&JSON.stringify(images)===JSON.stringify(presentedImages))return
        presentedTarget=targetKey
        presentedImages=images
    }
    onCurrentImagesChanged:{Qt.callLater(rememberPresented);Qt.callLater(considerTransitionReady)}
    function previewSources(id){
        if(!visible)return []
        var next=upcoming.length?(upcoming[0].images||{})[id]:""
        var back=previous.length?(previous[0].images||{})[id]:""
        var urls=[currentImages[id],next,back].filter(function(url){return !!url}).map(String)
        return urls.filter(function(url,i){return urls.indexOf(url)===i})
    }
    readonly property bool previewsReady:{
        var revision=monitorPreviews.revision
        if(!previewMonitorIds.length||monitorPreviews.count!==previewMonitorIds.length)return false
        for(var i=0;i<monitorPreviews.count;i++){
            var item=monitorPreviews.itemAt(i)
            if(!item||!item.readyForCurrent)return false
        }
        return true
    }
    // Delay the first queue thumbnail requests until current artwork has loaded.
    // Once started, the queue remains warm across scene and tab changes.
    property bool queuePreviewsStarted:false
    function startQueuePreviews(){
        if(visible&&selected.id&&(previewsReady||!candidateMonitorIds.length))
            queuePreviewsStarted=true
    }
    onPreviewsReadyChanged:{
        Qt.callLater(startQueuePreviews)
        if(previewsReady){Qt.callLater(rememberPresented);Qt.callLater(considerTransitionReady)}
    }
    onSelectedChanged:Qt.callLater(startQueuePreviews)
    function refresh(){
        var tracing=!!transitionTrace&&!transitionFramePending
        var rows=engine.playbackTargets()
        if(tracing&&transitionTrace.snapshotMs===undefined)traceStage("snapshot")
        if(JSON.stringify(rows)!==JSON.stringify(targets))targets=rows
        if(!Object.keys(liveMonitorGeometry).length&&typeof engine.centralDisplays==="function"){
            var geometry={}
            engine.centralDisplays().forEach(function(d){geometry[d.id]={width:d.width,height:d.height}})
            liveMonitorGeometry=geometry
        }
        if(!targets.some(function(t){return t.kind+":"+t.id===targetKey})){
            var key=followDisplay&&workspaceWindow?engine.playbackTargetForWindow(workspaceWindow):""
            var preferred
            if(!sessionView)preferred=targets.find(function(t){return targetId(t)===key})||targets.find(function(t){return t.id===engine.assignmentDisplayId})||targets[0]
            else {
                var remembered=sessionView==="group"?lastSynchronised:lastIndependent
                preferred=sessionTargets.find(function(t){return targetId(t)===remembered})||sessionTargets[0]
            }
            if(preferred)inspectTarget(preferred)
            else targetKey=""
        }
        sampleCountdown()
        syncQueueRows()
        if(tracing&&transitionTrace&&transitionTrace.queueMs===undefined)traceStage("queue")
        Qt.callLater(startQueuePreviews)
        if(tracing)Qt.callLater(considerTransitionReady)
    }
    function command(action){
        if(transitionDiagnostics&&(action==="next"||action==="previous")){
            if(transitionTrace)finishTransitionTrace("superseded")
            transitionTrace={serial:++transitionSerial,action:action,started:Date.now(),target:targetKey,before:JSON.stringify(currentImages)}
            transitionTimeout.restart()
        }
        notice=engine.requestPlaybackCommand(selected.kind,selected.id,action)
        if(transitionTrace)traceStage("commandReturned")
        refresh()
        if(transitionTrace&&notice)finishTransitionTrace("command-error")
    }
    function displayName(id){return engine.assignmentDisplays[id]?engine.assignmentDisplays[id].label:selected.label||""}
    function period(ms){
        if(!ms)return ""
        var s=Math.round(ms/1000),h=Math.floor(s/3600),m=Math.floor(s%3600/60),r=s%60
        return [h?qsTr("%1 h").arg(h):"",m?qsTr("%1 m").arg(m):"",r?qsTr("%1 s").arg(r):""].filter(function(v){return v}).join(" ")
    }
    function stageInterval(value){
        if(!selected.id||!duration.enabled)return
        pendingInterval={kind:selected.kind,id:selected.id,seconds:value}
        intervalSave.restart()
    }
    function applyInterval(){
        intervalSave.stop()
        if(!pendingInterval)return
        var draft=pendingInterval
        pendingInterval=null
        var error=engine.requestPlaybackInterval(draft.kind,draft.id,draft.seconds)
        notice=error
        if(error&&targetKey===draft.kind+":"+draft.id&&duration)duration.load(observedInterval>0?observedInterval/1000:300)
        Qt.callLater(page.refresh)
    }
    readonly property string playingSetId:selected.superSet?"":grouped?selected.collectionId||"":(renameCatalogue.data.displayCollections||{})[selected.id]||""
    function changePlaybackOrder(mode){
        var id=playingSetId
        if(!id||!renameCatalogue.reload()){notice=renameCatalogue.error;return}
        var record=(renameCatalogue.data.collections||{})[id]
        if(!record){notice=qsTr("The playing set no longer exists.");return}
        if((record.orderMode||"shuffle")===mode)return
        var saved=renameCatalogue.saveCollectionOrdered(id,record,record.name,record.images||[],record.sets||[],record.folders||{},record.excludedImages||[],mode,record.imageOrder||[],record.setOrder||[])
        if(!saved){notice=renameCatalogue.error;return}
        engine.reloadAssignments();refresh()
    }
    onVisibleChanged:{if(visible){engine.reloadAssignments();followDisplay=engine.followWindowDisplay();liveMonitorGeometry={};refresh();renameCatalogue.reload();loadQueuePreferences()}else applyInterval()}
    Component.onCompleted:{syncPreviewMonitors();if(visible){followDisplay=engine.followWindowDisplay();refresh();loadQueuePreferences();followWindow()}}
    QQC.Menu {
        id:queueMenu
        property var context:null
        readonly property int position:context?context.expected.indexOf(context.item):-1
        onClosed:Qt.callLater(page.syncQueueRows)
        QQC.MenuItem {text:qsTr("Play Now");icon.name:"media-playback-start";onTriggered:page.queueEdit("playNow",queueMenu.context,"")}
        QQC.MenuItem {text:qsTr("Play Next");icon.name:"media-skip-forward";enabled:queueMenu.position>0;onTriggered:page.queueEdit("playNext",queueMenu.context,"")}
        QQC.MenuSeparator {}
        QQC.MenuItem {
            text:qsTr("Move Up");icon.name:"go-up";enabled:queueMenu.position>0
            onTriggered:page.queueEdit("moveBefore",queueMenu.context,queueMenu.context.expected[queueMenu.position-1])
        }
        QQC.MenuItem {
            text:qsTr("Move Down");icon.name:"go-down";enabled:queueMenu.position>=0&&queueMenu.position<queueMenu.context.expected.length-1
            onTriggered:page.queueEdit("moveAfter",queueMenu.context,queueMenu.context.expected[queueMenu.position+1])
        }
        QQC.MenuSeparator {}
        QQC.MenuItem {text:qsTr("Skip This Cycle");icon.name:"list-remove";onTriggered:page.queueEdit("skip",queueMenu.context,"")}
    }
    SyncPlaybackDialog {
        id:synchronise;anchors.centerIn:parent;width:Math.min(page.width-24,620);height:Math.min(page.height-24,530)
        onStarted:{engine.reloadAssignments();page.refresh();page.inspectSession("group");page.followWindow()}
    }
    QQC.Dialog {
        id:arrangementPicker
        property string action:"stop"
        title:action==="stop"?qsTr("Return displays to independent playback"):action==="rename"?qsTr("Rename Arrangement"):qsTr("Change synchronised playback")
        modal:true;anchors.centerIn:parent
        width:Math.min(page.width-24,600);height:Math.min(page.height-24,420)
        contentItem:ColumnLayout {
            spacing:8
            QQC.Label {
                text:arrangementPicker.action==="stop"?qsTr("Choose which arrangement to stop. Its displays will return to their previous independent collections or folders. Other arrangements are unchanged."):qsTr("Choose the synchronised arrangement to configure.")
                Layout.fillWidth:true;wrapMode:Text.WordWrap
            }
            ListView {
                id:arrangements;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:6
                model:page.activeGroups
                QQC.ScrollBar.vertical:QQC.ScrollBar {}
                delegate:Rectangle {
                    id:arrangementRow;required property var modelData
                    width:Math.max(1,arrangements.width-12);height:arrangementDetails.implicitHeight+20
                    color:Native.Appearance.colors.panel;radius:5
                    RowLayout {
                        id:arrangementDetails
                        anchors.left:parent.left;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;anchors.margins:10
                        ColumnLayout {
                            Layout.fillWidth:true
                            QQC.Label {text:page.sessionLabel(arrangementRow.modelData,false);Layout.fillWidth:true;font.bold:true;color:Native.Appearance.colors.text;elide:Text.ElideRight}
                            QQC.Label {text:page.groupMembers(arrangementRow.modelData);Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.muted}
                            QQC.Label {visible:page.expertControls;text:arrangementRow.modelData.collectionName||qsTr("All Compatible Scenes");Layout.fillWidth:true;elide:Text.ElideRight;color:Native.Appearance.colors.muted}
                        }
                        ArcaneButton {
                            text:arrangementPicker.action==="stop"?qsTr("Return to independent"):arrangementPicker.action==="rename"?qsTr("Rename…"):qsTr("Change…")
                            onClicked:{
                                var row=arrangementRow.modelData
                                arrangementPicker.close()
                                if(arrangementPicker.action==="stop")page.stopSync(row.id)
                                else if(arrangementPicker.action==="rename")page.renameArrangement(row)
                                else page.startSync(row)
                            }
                        }
                    }
                }
            }
            QQC.Label {visible:!arrangements.count;text:qsTr("No active synchronised arrangements.");Layout.fillWidth:true}
            ArcaneButton {text:qsTr("Cancel");Layout.alignment:Qt.AlignRight;onClicked:arrangementPicker.close()}
        }
    }
    QQC.Dialog {
        id:renameDialog;objectName:"renameArrangementDialog";title:qsTr("Rename Arrangement");modal:true;anchors.centerIn:parent
        width:Math.min(page.width-24,460)
        property string targetId:""
        property string originalName:""
        property string problem:""
        onOpened:{renameField.forceActiveFocus();renameField.selectAll()}
        function save(){
            if(!renameField.text.trim()||renameField.text.trim()===originalName)return
            if(!renameCatalogue.renameArrangement(targetId,originalName,renameField.text)){problem=renameCatalogue.error;return}
            close();engine.reloadAssignments();page.refresh()
        }
        contentItem:ColumnLayout {
            QQC.Label {text:qsTr("Only the name changes. Wallpaper playback continues unchanged.");Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.muted}
            ArcaneTextField {id:renameField;objectName:"arrangementName";Layout.fillWidth:true;placeholderText:qsTr("Arrangement Name");onAccepted:renameDialog.save()}
            QQC.Label {visible:!!renameDialog.problem;text:renameDialog.problem;color:Native.Appearance.colors.danger;Layout.fillWidth:true;wrapMode:Text.WordWrap}
            RowLayout {
                Item {Layout.fillWidth:true}
                ArcaneButton {text:qsTr("Cancel");onClicked:renameDialog.close()}
                ArcaneButton {objectName:"saveArrangementName";text:qsTr("Rename");enabled:!!renameField.text.trim()&&renameField.text.trim()!==renameDialog.originalName;onClicked:renameDialog.save()}
            }
        }
    }
    QQC.Dialog {
        id:advanced;title:qsTr("Advanced Playback");modal:true;anchors.centerIn:parent
        width:Math.min(page.width-24,920);height:Math.min(page.height-24,660)
        contentItem:Loader {
            id:advancedLoader;active:advanced.visible;source:"RotationGroupsPage.qml"
            Connections {target:advancedLoader.item;function onReturnToLibrary(){advanced.close()}}
        }
        footer:QQC.DialogButtonBox {
            ArcaneCheckBox {
                objectName:"transitionDiagnostics"
                text:qsTr("Log Playback Transition Timings")
                checked:page.transitionDiagnostics
                onToggled:page.setTransitionDiagnostics(checked)
            }
        }
        onClosed:{engine.reloadAssignments();page.refresh()}
    }
    Timer {interval:500;repeat:true;running:page.visible;onTriggered:page.refresh()}
    Timer {interval:200;repeat:true;running:page.visible;onTriggered:page.sampleCountdown()}
    Flickable {
        id:viewport
        objectName:"playbackViewport"
        anchors.fill:parent;clip:true
        contentWidth:width
        contentHeight:Math.max(height,workspace.Layout.minimumHeight+24)
        boundsBehavior:Flickable.StopAtBounds
        QQC.ScrollBar.vertical:QQC.ScrollBar {}
    ColumnLayout {
        id:workspace
        x:12;y:12;width:viewport.width-24;height:viewport.contentHeight-24;spacing:5
        Flow {
            Layout.fillWidth:true;Layout.preferredHeight:childrenRect.height;spacing:6
            Row {
                spacing:5
                ArcaneToolButton {
                    objectName:"independentSession";text:qsTr("Independent")
                    onClicked:page.inspectSession("display")
                    opacity:page.sessionView==="group"?0.65:1
                    QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("View Independent Playback")
                }
                QQC.Switch {
                    id:sessionSwitch;objectName:"playbackModeSwitch"
                    checked:page.sessionView==="group"
                    Accessible.name:qsTr("Playback View")
                    onToggled:page.inspectSession(checked?"group":"display")
                    indicator:Rectangle {
                        implicitWidth:60;implicitHeight:28;radius:14
                        x:sessionSwitch.leftPadding;y:(sessionSwitch.height-height)/2
                        color:Native.Appearance.colors.selection;border.color:Native.Appearance.colors.border
                        Rectangle {
                            width:24;height:24;radius:12;y:2;x:sessionSwitch.checked?parent.width-width-2:2
                            color:Native.Appearance.colors.accent
                            Behavior on x {NumberAnimation {duration:120}}
                            ArcaneGlyph {anchors.centerIn:parent;width:20;height:20;glyph:sessionSwitch.checked?"linked":"unlinked";color:Native.Appearance.colors.onPrimary}
                        }
                    }
                    QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("Choose which playback sessions to view. Does not start or stop playback.")
                }
                ArcaneToolButton {
                    objectName:"synchronisedSession";text:qsTr("Synchronised")
                    onClicked:page.inspectSession("group")
                    opacity:page.sessionView==="group"?1:0.65
                    QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("View Synchronised Playback")
                }
            }
            Row {
                spacing:6
                QQC.Label {
                    objectName:"playbackTargetLabel";text:page.sessionView==="group"?(page.emptyPlayback?qsTr("Set"):qsTr("Playing")):qsTr("Display")
                    color:Native.Appearance.colors.muted;anchors.verticalCenter:parent.verticalCenter
                }
                ArcaneComboBox {
                    id:choice;objectName:"sessionTarget"
                    width:Math.min(245,Math.max(150,page.width*0.20))
                    enabled:page.sessionTargets.length>0
                    model:page.sessionTargets.map(function(t){return {key:page.targetId(t),label:page.sessionLabel(t,true)+(!t.available?qsTr(" (offline)"):t.legacy?qsTr(" (legacy duo)"):"")}})
                    textRole:"label"
                    displayText:currentIndex>=0?currentText:page.sessionView==="group"?qsTr("Not Playing"):qsTr("No Independent Displays")
                    currentIndex:page.sessionTargets.findIndex(function(t){return page.targetId(t)===page.targetKey})
                    onActivated:{var row=page.sessionTargets[currentIndex];if(row){page.applyInterval();page.inspectTarget(row);page.notice="";page.showHistory=false}}
                }
            }
            ArcaneToolButton {
                objectName:"arrangementActions"
                text:page.activeGroups.length?"⋮":qsTr("Start Synchronised Playback…")
                Accessible.name:qsTr("Playback Options")
                QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("Playback Options")
                onClicked:if(page.activeGroups.length)arrangementMenu.open();else page.startSync(null)
                QQC.Menu {
                    id:arrangementMenu
                    QQC.MenuItem {text:qsTr("Start Synchronised Playback…");onTriggered:page.startSync(null)}
                    QQC.MenuItem {visible:!page.selected.superSet;text:qsTr("Change Set or Displays…");onTriggered:page.grouped?page.startSync(page.selected):page.chooseArrangement("change")}
                    QQC.MenuItem {visible:page.expertControls&&!page.selected.superSet;text:qsTr("Rename Playback Session…");onTriggered:page.grouped?page.renameArrangement(page.selected):page.chooseArrangement("rename")}
                    QQC.MenuItem {text:qsTr("Return to Independent…");onTriggered:page.grouped?page.stopSync(page.selected.id):page.chooseArrangement("stop")}
                }
            }
            ArcaneToolButton {visible:page.expertControls;text:qsTr("Advanced…");icon.name:"configure";onClicked:advanced.open();QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("Advanced Playback")}
        }
        QQC.Label {
            visible:page.hasLegacy;text:qsTr("Legacy duo is active. Open Displays to return legacy peers to independent playback, then start a synchronised arrangement here.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap
        }
        QQC.Label {
            objectName:"synchronisedDisplaySummary";visible:page.grouped&&!!page.selected.id
            text:qsTr("Synchronised Across %1").arg(page.groupMembers(page.selected));color:Native.Appearance.colors.accentText
            Layout.fillWidth:true;Layout.preferredHeight:Math.max(24,implicitHeight);verticalAlignment:Text.AlignVCenter;wrapMode:Text.WordWrap
        }
        QQC.Label {
            visible:!page.selected.id
            text:page.sessionView==="group"?qsTr("Start synchronised playback to rotate scenes together."):qsTr("No independent display available. Register a display or return linked displays to independent playback.")
            color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap
        }
        Item {visible:!page.selected.id;Layout.fillHeight:true}
        RowLayout {
            id:playbackBody
            Layout.fillWidth:true;Layout.fillHeight:true;spacing:12;visible:!!page.selected.id
            Layout.minimumHeight:390
            ColumnLayout {
                id:artworkColumn
                Layout.fillWidth:true;Layout.fillHeight:true;Layout.preferredWidth:Math.max(280,playbackBody.width-(page.queueOpen?page.effectiveQueueWidth+20:44));Layout.minimumWidth:280;spacing:4
                RowLayout {
                    Layout.fillWidth:true;Layout.preferredHeight:36
                    QQC.Label {
                        text:(page.grouped?page.selected.setName:engine.filenameFor(page.selected.current||""))||(page.grouped?qsTr("Current Scene"):qsTr("Current Wallpaper"))
                        font.pixelSize:17;font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true;elide:Text.ElideMiddle
                    }
                    QQC.Label {text:page.selected.superSet?(page.selected.collectionName+" — "+(page.selected.childName||"")):page.grouped?(page.selected.collectionName||qsTr("All Compatible Scenes")):(page.selected.source||qsTr("Unavailable"));color:Native.Appearance.colors.muted;Layout.maximumWidth:artworkColumn.width*0.43;elide:Text.ElideRight}
                }
                QQC.Label {
                    objectName:"catalogueProgress";visible:!!page.selected.superSet;Layout.fillWidth:true
                    text:[page.selected.childPosition>0&&page.selected.childCount>=page.selected.childPosition?qsTr("Set %1 of %2").arg(page.selected.childPosition).arg(page.selected.childCount):"",
                        page.selected.entryPosition>0?(page.selected.childKind==="single"?qsTr("Wallpaper %1 of %2"):qsTr("Scene %1 of %2")).arg(page.selected.entryPosition).arg(page.selected.entryCount):page.selected.entryCount>0?(page.selected.childKind==="single"?qsTr("%1 eligible wallpapers"):qsTr("%1 eligible scenes")).arg(page.selected.entryCount):"",
                        page.selected.childOrder==="custom"?qsTr("Custom Order"):page.selected.childOrder==="filename"?qsTr("Name Order"):qsTr("Shuffle")].filter(function(t){return !!t}).join(" · ")
                    color:Native.Appearance.colors.muted;elide:Text.ElideRight
                }
                Rectangle {
                    id:artworkArea;objectName:"currentArtworkArea"
                    Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumHeight:125;Layout.preferredHeight:230;radius:6;color:"transparent"
                    GridLayout {
                        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;anchors.margins:2
                        columnSpacing:8;rowSpacing:4;columns:Math.max(1,Math.min(2,Object.keys(page.currentImages).length))
                        Repeater {
                            id:monitorPreviews
                            property int revision:0
                            onItemAdded:revision++
                            onItemRemoved:revision++
                            model:page.previewMonitorIds
                            delegate:ColumnLayout {
                                id:monitorPreview
                                required property string modelData
                                objectName:"previewMonitor_"+modelData
                                Layout.fillWidth:true;Layout.alignment:Qt.AlignTop;Layout.preferredWidth:page.monitorAspect(modelData)*100;Layout.minimumWidth:0;spacing:3
                                readonly property string currentSource:String(page.currentImages[modelData]||"")
                                readonly property var wantedSources:page.previewSources(modelData)
                                readonly property string heldSource:page.presentedTarget===page.targetKey?String(page.presentedImages[modelData]||""):""
                                readonly property string displayedSource:page.previewsReady?currentSource:heldSource
                                // Recently displayed URLs survive changes to current/next/back.
                                // Keep the existing Image instances: a warm promotion is just visibility.
                                ListModel {id:previewCache}
                                property var recentSources:[]
                                property string cacheTarget:""
                                function estimateBytes(url){
                                    var item=cachedItemFor(url)
                                    if(item&&item.status===Image.Error)return 0
                                    var size=item?item.sourceSize:null
                                    var pixels=size&&size.width>0&&size.height>0?Math.min(2048*2048,size.width*size.height):2048*2048
                                    // Four bytes per decoded pixel, plus a conservative texture copy.
                                    return pixels*8
                                }
                                readonly property real retainedBytes:{
                                    var version=previewImages.revision
                                    var total=0
                                    for(var i=0;i<previewImages.count;i++){
                                        var item=previewImages.itemAt(i)
                                        if(item)total+=estimateBytes(item.previewUrl)
                                    }
                                    return total
                                }
                                function evict(protectedUrls){
                                    var total=0
                                    for(var i=0;i<previewCache.count;i++)total+=estimateBytes(previewCache.get(i).previewUrl)
                                    while(total>page.monitorPreviewBudget||previewCache.count>page.previewEntryLimit){
                                        var victim=-1,rank=Infinity
                                        for(var j=0;j<previewCache.count;j++){
                                            var url=previewCache.get(j).previewUrl
                                            if(protectedUrls.indexOf(url)>=0)continue
                                            var priority=recentSources.indexOf(url)
                                            // Unvisited speculative entries are first to leave.
                                            if(priority<rank){rank=priority;victim=j}
                                        }
                                        if(victim<0)break
                                        var removed=previewCache.get(victim).previewUrl
                                        total-=estimateBytes(removed)
                                        previewCache.remove(victim)
                                        recentSources=recentSources.filter(function(url){return url!==removed})
                                    }
                                }
                                function syncCache(){
                                    if(!previewCache||!page||!page.visible)return
                                    if(cacheTarget!==page.targetKey){
                                        previewCache.clear();recentSources=[];cacheTarget=page.targetKey
                                    }
                                    var urls=wantedSources.slice()
                                    if(heldSource&&urls.indexOf(heldSource)<0)urls.push(heldSource)
                                    if(currentSource){
                                        recentSources=recentSources.filter(function(url){return url!==currentSource}).concat([currentSource])
                                    }
                                    // Remove unused speculative entries, but keep visited artwork.
                                    for(var i=previewCache.count-1;i>=0;i--){
                                        var url=previewCache.get(i).previewUrl
                                        if(urls.indexOf(url)<0&&recentSources.indexOf(url)<0)previewCache.remove(i)
                                    }
                                    for(var j=0;j<urls.length;j++){
                                        var found=false
                                        for(var k=0;k<previewCache.count;k++)
                                            if(previewCache.get(k).previewUrl===urls[j]){found=true;break}
                                        if(!found&&(urls[j]===currentSource||page.previewsReady))
                                            previewCache.append({previewUrl:urls[j]})
                                    }
                                    evict(urls)
                                }
                                // Coalesce changes from the same playback snapshot.
                                onWantedSourcesChanged:Qt.callLater(syncCache)
                                onHeldSourceChanged:Qt.callLater(syncCache)
                                Connections {
                                    target:page
                                    function onPreviewsReadyChanged(){
                                        if(page.previewsReady)Qt.callLater(monitorPreview.syncCache)
                                    }
                                    function onMonitorPreviewBudgetChanged(){Qt.callLater(monitorPreview.syncCache)}
                                    function onTargetKeyChanged(){Qt.callLater(monitorPreview.syncCache)}
                                }
                                Component.onCompleted:syncCache()
                                function cachedItemFor(url){
                                    var revision=previewImages.revision
                                    for(var i=0;i<previewImages.count;i++){
                                        var item=previewImages.itemAt(i)
                                        if(item&&item.previewUrl===url)return item
                                    }
                                    return null
                                }
                                readonly property int cachedCount:previewCache.count
                                readonly property var currentItem:cachedItemFor(currentSource)
                                readonly property bool readyForCurrent:!currentSource||!!currentItem&&(currentItem.status===Image.Ready||currentItem.status===Image.Error)
                                Item {
                                    Layout.fillWidth:true;Layout.minimumHeight:0;Layout.preferredHeight:Math.max(0,Math.min(monitorPreview.width/page.monitorAspect(monitorPreview.modelData),(artworkArea.height-8)/Math.ceil(Math.max(1,page.previewMonitorIds.length)/2)-25))
                                    Repeater {
                                        id:previewImages
                                        property int revision:0
                                        onItemAdded:revision++
                                        onItemRemoved:revision++
                                        model:previewCache
                                        delegate:ArcanePreview {
                                            required property string previewUrl
                                            readonly property bool current:previewUrl===monitorPreview.currentSource
                                            objectName:current?"currentPreview_"+monitorPreview.modelData:"cachedPreview"
                                            anchors.fill:parent
                                            originalSource:previewUrl
                                            fillMode:Image.PreserveAspectFit
                                            previewEdge:2048;retainWhileLoading:false
                                            asynchronous:true;cache:true
                                            onStatusChanged:Qt.callLater(monitorPreview.syncCache)
                                            visible:previewUrl===monitorPreview.displayedSource&&status===Image.Ready
                                        }
                                    }
                                    ArtworkHoverDetails {
                                        anchors.fill:parent;artworkUrl:monitorPreview.displayedSource;engine:page.engine;detailsFor:page.artworkDetailsFor
                                        suspended:page.queueDragging||queueMenu.visible
                                    }
                                    QQC.Label {
                                        anchors.centerIn:parent
                                        visible:page.previewsReady&&monitorPreview.currentItem&&monitorPreview.currentItem.status===Image.Error
                                        text:qsTr("Preview unavailable");color:Native.Appearance.colors.muted
                                    }
                                }
                                QQC.Label {text:page.displayName(modelData);color:Native.Appearance.colors.muted;Layout.alignment:Qt.AlignHCenter}
                            }
                        }
                    }
                    QQC.Label {anchors.centerIn:parent;objectName:"emptyArtworkMessage";visible:!page.previewMonitorIds.length;text:page.emptyPlayback||page.sourceSuspended?page.emptyPlaybackMessage:qsTr("No Current Wallpaper Available");width:Math.max(0,parent.width-32);horizontalAlignment:Text.AlignHCenter;wrapMode:Text.WordWrap;color:Native.Appearance.colors.muted}
                    QQC.Label {
                        objectName:"previewLoading"
                        readonly property bool holding:page.presentedTarget===page.targetKey&&Object.keys(page.presentedImages).length>0
                        anchors.horizontalCenter:parent.horizontalCenter
                        anchors.verticalCenter:holding?undefined:parent.verticalCenter
                        anchors.top:holding?parent.top:undefined
                        visible:page.previewMonitorIds.length>0&&!page.previewsReady
                        text:holding?qsTr("Updating previews…"):qsTr("Loading previews…")
                        color:Native.Appearance.colors.muted
                        background:Rectangle {visible:parent.holding;color:Native.Appearance.colors.panel;radius:3}
                    }
                }
                RowLayout {
                    Layout.fillWidth:true
                    ColumnLayout {
                        Layout.fillWidth:true;Layout.minimumWidth:0;spacing:1
                        QQC.Label {
                            id:orderStatus;objectName:"playbackOrderStatus"
                            visible:!!page.selected.id&&!!page.selected.available&&!page.selected.legacy&&!!page.selected.orderMode
                            text:page.orderStatusText
                            color:Native.Appearance.colors.accentText;font.bold:true
                            Layout.fillWidth:true;elide:Text.ElideRight
                        }
                        QQC.Label {
                            objectName:"rotationStatus"
                            text:!page.selected.available?qsTr("Offline"):page.sourceSuspended?qsTr("Playback Suspended"):page.emptyPlayback?(page.grouped?qsTr("No Available Scenes"):qsTr("No Available Wallpapers")):page.selected.waiting?(page.selected.unavailableFolders||[]).length?qsTr("Waiting for Unavailable Folder"):qsTr("Waiting for Folder Scan"):page.selected.paused?qsTr("Paused"):page.selected.timerRunning?"":qsTr("Not Advancing Automatically")
                            visible:!!text
                            color:Native.Appearance.colors.muted;Layout.fillWidth:true;elide:Text.ElideRight
                        }
                    }
                    QQC.Label {objectName:"rotationCountdown";visible:page.countdownActive;text:page.selected.paused?qsTr("%1 remaining").arg(page.countdownText(page.remainingMs)):qsTr("Next in %1").arg(page.countdownText(page.remainingMs));color:Native.Appearance.colors.text;font.bold:true}
                }
                QQC.Slider {
                    id:seekBar;objectName:"rotationSeek"
                    Layout.fillWidth:true;Layout.preferredHeight:20
                    from:0;to:1;stepSize:0;live:true
                    enabled:page.seekable
                    property string seekTarget:""
                    property string seekCurrent:""
                    property real seekDraft:0
                    onPressedChanged:{
                        if(pressed){
                            seekTarget=page.targetKey;seekCurrent=String(page.selected.current||"");seekDraft=value
                        }else if(seekTarget){
                            Qt.callLater(function(){
                                if(!seekBar.pressed&&seekBar.seekTarget){
                                    page.seekRotation(seekBar.seekDraft,seekBar.seekTarget,seekBar.seekCurrent)
                                    seekBar.seekTarget=""
                                }
                            })
                        }
                    }
                    onMoved:{
                        if(seekTarget)seekDraft=value
                        else if(!pressed)page.seekRotation(value,page.targetKey,String(page.selected.current||""))
                    }
                    Binding {target:seekBar;property:"value";value:page.rotationProgress;when:!seekBar.pressed&&!seekBar.seekTarget;restoreMode:Binding.RestoreNone}
                    Accessible.name:qsTr("Adjust Rotation Countdown")
                    QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("Seek to %1 remaining").arg(page.countdownText(page.selected.interval*(1-value)))
                    background:Rectangle {
                        x:seekBar.leftPadding;y:seekBar.topPadding+(seekBar.availableHeight-height)/2
                        width:seekBar.availableWidth;height:5;radius:height/2;color:Native.Appearance.colors.border
                        Rectangle {width:parent.width*seekBar.visualPosition;height:parent.height;radius:parent.radius;color:Native.Appearance.colors.accent}
                    }
                    handle:Item {
                        x:seekBar.leftPadding+seekBar.visualPosition*(seekBar.availableWidth-width)
                        y:seekBar.topPadding+(seekBar.availableHeight-height)/2
                        width:18;height:18
                        Rectangle {anchors.centerIn:parent;width:12;height:12;rotation:45;radius:2;color:Native.Appearance.colors.accent;opacity:seekBar.enabled?1:0.45;border.width:seekBar.hovered||seekBar.pressed?1:0;border.color:Native.Appearance.colors.accentText}
                    }
                }
                Item {
                    id:rotationControls;objectName:"rotationControls"
                    Layout.fillWidth:true;Layout.minimumHeight:implicitHeight;Layout.preferredHeight:implicitHeight
                    readonly property real sideWidth:Math.max(duration.width,orderChoice.visible?orderChoice.width:nextSuperSetChild.visible?nextSuperSetChild.width:0)
                    readonly property bool singleRow:width>=2*sideWidth+transport.width+24
                    readonly property bool sidesTogether:(!orderChoice.visible&&!nextSuperSetChild.visible)||width>=duration.width+(nextSuperSetChild.visible?nextSuperSetChild.width:orderChoice.width)+12
                    readonly property real sidesHeight:Math.max(duration.height,orderChoice.visible?orderChoice.height:nextSuperSetChild.visible?nextSuperSetChild.height:0)
                    implicitHeight:singleRow?Math.max(transport.height,sidesHeight):
                        transport.height+6+(sidesTogether?sidesHeight:duration.height+6+(nextSuperSetChild.visible?nextSuperSetChild.height:orderChoice.height))
                    ClockDurationEditor {
                        id:duration;objectName:"playbackInterval"
                        compact:true
                        width:Math.min(rotationControls.width,Math.max(220,presetMinimumWidth))
                        height:implicitHeight
                        x:0;y:rotationControls.singleRow?(rotationControls.height-height)/2:transport.height+6
                        enabled:!!page.selected.available&&(page.grouped||page.selected.local&&!page.selected.legacy)
                        onEdited:function(value){page.stageInterval(value)}
                        onPresetSelected:function(value){page.applyInterval()}
                    }
                    PlaybackTransport {
                        id:transport;objectName:"playbackTransport";keyboardNavigation:true
                        width:implicitWidth;height:implicitHeight
                        x:(rotationControls.width-width)/2
                        y:rotationControls.singleRow?(rotationControls.height-height)/2:0
                        paused:!!page.selected.paused
                        canPrevious:!!page.selected.available&&!!page.selected.canPrevious
                        canPause:!!page.selected.available&&!page.emptyPlayback&&!page.sourceSuspended&&(page.grouped?page.selected.count>0:!!page.selected.local&&!page.selected.legacy)
                        canNext:!!page.selected.available&&!!page.selected.canNext
                        onCommand:function(action){page.command(action)}
                    }
                    ArcaneButton {
                        id:nextSuperSetChild;objectName:"nextSuperSetChild";text:qsTr("Next Set");visible:!!page.selected.superSet
                        enabled:!!page.selected.canNextSet
                        x:rotationControls.width-width;y:rotationControls.singleRow?(rotationControls.height-height)/2:
                            rotationControls.sidesTogether?transport.height+6+(rotationControls.sidesHeight-height)/2:duration.y+duration.height+6
                        onClicked:page.command("nextSet")
                    }
                    ArcaneComboBox {
                        id:orderChoice;objectName:"playbackOrderMode"
                        width:Math.min(rotationControls.width,Math.max(116,orderMeasure.implicitWidth+58))
                        height:implicitHeight
                        x:rotationControls.width-width
                        y:rotationControls.singleRow?(rotationControls.height-height)/2:
                            rotationControls.sidesTogether?transport.height+6+(rotationControls.sidesHeight-height)/2:duration.y+duration.height+6
                        leftPadding:30
                        ArcaneGlyph {anchors.left:parent.left;anchors.leftMargin:7;anchors.verticalCenter:parent.verticalCenter;width:16;height:16;glyph:["shuffle","custom-order","name-order"][orderChoice.currentIndex];color:Native.Appearance.colors.accentText}
                        visible:!!page.playingSetId
                        model:[qsTr("Shuffle"),qsTr("Custom Order"),qsTr("Filename Order")]
                        currentIndex:Math.max(0,["shuffle","custom","filename"].indexOf(page.selected.orderMode||"shuffle"))
                        onActivated:page.changePlaybackOrder(["shuffle","custom","filename"][currentIndex])
                        Accessible.name:qsTr("Set Playback Order")
                        QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("Changes the saved playback order for this set.")
                    }
                    QQC.Label {id:orderMeasure;visible:false;text:[qsTr("Shuffle"),qsTr("Custom Order"),qsTr("Filename Order")].sort(function(a,b){return b.length-a.length})[0]}
                }
            }
            Rectangle {
                visible:page.queueOpen;Layout.fillHeight:true;Layout.preferredWidth:5;radius:2;color:Native.Appearance.colors.border
                MouseArea {
                    anchors.fill:parent;cursorShape:Qt.SizeHorCursor
                    property real originX:0;property real originWidth:0
                    onPressed:function(mouse){originX=mapToItem(null,mouse.x,mouse.y).x;originWidth=page.effectiveQueueWidth}
                    onPositionChanged:function(mouse){if(pressed)page.queueWidth=Math.round(Math.max(260,Math.min(1000,playbackBody.width-340,originWidth+originX-mapToItem(null,mouse.x,mouse.y).x)))}
                    onReleased:page.saveQueuePreferences()
                }
            }
            ArcaneSidebarToggle {
                visible:!page.queueOpen;expanded:false;rightSide:true;sidebarName:qsTr("playback queue")
                objectName:"showPlaybackQueue";Layout.alignment:Qt.AlignTop;Layout.preferredWidth:36;Layout.preferredHeight:36
                onClicked:page.toggleQueue()
            }
            ColumnLayout {
                visible:page.queueOpen;Layout.fillHeight:true;Layout.preferredWidth:page.effectiveQueueWidth;Layout.minimumWidth:page.effectiveQueueWidth;Layout.maximumWidth:page.effectiveQueueWidth;spacing:4
                RowLayout {
                    Layout.fillWidth:true;Layout.preferredHeight:36;spacing:2
                    ArcaneToolButton {text:qsTr("Up Next (%1)").arg(page.upcoming.length);checkable:true;checked:!page.showHistory;onClicked:page.showHistory=false;Layout.fillWidth:true;padding:3}
                    ArcaneToolButton {text:qsTr("History (%1)").arg(page.previous.length);checkable:true;checked:page.showHistory;onClicked:page.showHistory=true;Layout.fillWidth:true;padding:3}
                    ArcaneToolButton {
                        objectName:"reshuffleQueue";text:qsTr("Reshuffle");icon.name:"media-playlist-shuffle";display:QQC.AbstractButton.IconOnly;padding:4;Accessible.name:text
                        QQC.ToolTip.visible:hovered;QQC.ToolTip.text:text
                        enabled:!!page.selected.available&&!!page.selected.canShuffle
                        onClicked:page.command("reshuffle")
                    }
                    ArcaneToolButton {
                        visible:!page.showHistory&&page.queueEditable
                        enabled:!!page.selected.canUndoQueue&&!page.queueDragging
                        icon.name:"edit-undo";text:qsTr("Undo");display:QQC.AbstractButton.IconOnly;padding:4;Accessible.name:text
                        onClicked:page.queueEdit("undo",page.queueContext(""),"")
                        QQC.ToolTip.visible:hovered
                        QQC.ToolTip.text:qsTr("Undo the Last Queue Edit")
                    }
                    ArcaneSidebarToggle {objectName:"hidePlaybackQueue";expanded:true;rightSide:true;sidebarName:qsTr("playback queue");Layout.preferredWidth:30;Layout.preferredHeight:34;onClicked:page.toggleQueue()}
                }
                ListView {
                    id:queueList;objectName:"playbackQueue";Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:5
                    cacheBuffer:150
                    model:queueModel
                    ScrollTooltipGuard {id:queueTipGuard;viewport:queueList}
                    QQC.ScrollBar.vertical:QQC.ScrollBar {}
                    delegate:Rectangle {
                        id:queueRow;required property string queueId;required property string queueName;required property string queueImagesJson;required property int index
                        readonly property var modelData:({id:queueId,name:queueName,images:JSON.parse(queueImagesJson||"{}")})
                        width:Math.max(1,queueList.width-16);height:72;radius:7;color:"transparent"
                        ArcaneSelectionSurface {anchors.fill:parent;hovered:queueHover.hovered}
                        HoverHandler {id:queueHover}
                        Rectangle {anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right;height:1;color:Native.Appearance.colors.border;opacity:0.5}
                        readonly property bool editable:page.queueEditable&&!page.showHistory
                        readonly property int imageCount:Object.keys(modelData.images).length
                        readonly property real nameMinimum:Math.min(120,Math.max(70,width*0.42))
                        readonly property real previewWidth:Math.min(100,Math.max(12,Math.min(width*0.40,width-nameMinimum-(editable?88:66))/Math.max(1,imageCount)))
                        RowLayout {
                            anchors.fill:parent;anchors.margins:6;spacing:6
                            Item {
                                id:handle
                                visible:queueRow.editable
                                Layout.preferredWidth:18;Layout.fillHeight:true
                                QQC.Label {anchors.centerIn:parent;text:"⋮⋮";font.pixelSize:20;color:Native.Appearance.colors.muted}
                                Rectangle {
                                    id:dragProxy
                                    width:handle.width;height:handle.height;radius:4
                                    color:Native.Appearance.colors.selection;opacity:0.85;z:5
                                    visible:dragHandle.drag.active
                                    property var payload:null
                                    Drag.active:dragHandle.drag.active
                                    Drag.source:dragProxy
                                    Drag.keys:["arcane-playback-queue"]
                                    Drag.supportedActions:Qt.MoveAction
                                    Drag.hotSpot.x:width/2
                                    Drag.hotSpot.y:height/2
                                    QQC.Label {anchors.centerIn:parent;text:"⋮⋮";font.pixelSize:20;color:Native.Appearance.colors.text}
                                }
                                MouseArea {
                                    id:dragHandle
                                    anchors.fill:parent;preventStealing:true;hoverEnabled:true
                                    cursorShape:drag.active?Qt.ClosedHandCursor:Qt.OpenHandCursor
                                    drag.target:dragProxy;drag.axis:Drag.YAxis
                                    onPressed:{
                                        dragProxy.x=0;dragProxy.y=0
                                        dragProxy.payload=page.queueContext(queueRow.modelData.id)
                                        page.queueDragging=true
                                    }
                                    onReleased:{
                                        if(dragProxy.Drag.active)dragProxy.Drag.drop()
                                        dragProxy.x=0;dragProxy.y=0
                                        Qt.callLater(page.finishQueueDrag)
                                    }
                                    onCanceled:{
                                        dragProxy.Drag.cancel()
                                        dragProxy.x=0;dragProxy.y=0
                                        Qt.callLater(page.finishQueueDrag)
                                    }
                                }
                            }
                            QQC.Label {text:(queueRow.index<9?"0":"")+String(queueRow.index+1);color:Native.Appearance.colors.muted;Layout.preferredWidth:24;horizontalAlignment:Text.AlignHCenter}
                            Repeater {
                                objectName:"queueMonitorPreviews"
                                model:page.orderedMonitorIds(Object.keys(queueRow.modelData.images||{}))
                                delegate:ArcanePreview {
                                    required property string modelData
                                    objectName:"queuePreview";originalSource:page.queuePreviewsStarted?queueRow.modelData.images[modelData]:"";Layout.minimumWidth:0;Layout.preferredWidth:queueRow.previewWidth;Layout.maximumWidth:queueRow.previewWidth;Layout.fillHeight:true;fillMode:Image.PreserveAspectFit;previewEdge:256;retainWhileLoading:false;asynchronous:true
                                    ArtworkHoverDetails {anchors.fill:parent;artworkUrl:String(parent.originalSource);engine:page.engine;detailsFor:page.artworkDetailsFor;scrollGuard:queueTipGuard;suspended:queueList.moving||page.queueDragging||queueMenu.visible}
                                }
                            }
                            QQC.Label {id:queueSceneLabel;objectName:"queueSceneName";text:queueRow.modelData.name||"";color:Native.Appearance.colors.text;Layout.fillWidth:true;Layout.minimumWidth:queueRow.nameMinimum;wrapMode:Text.Wrap;maximumLineCount:2;elide:Text.ElideRight
                                QQC.ToolTip.visible:nameHover.hovered&&truncated&&!queueMenu.visible&&queueTipGuard.allows(queueSceneLabel,nameHover.point.position);QQC.ToolTip.delay:600;QQC.ToolTip.text:text
                                HoverHandler {id:nameHover}
                            }
                        }
                        MouseArea {
                            anchors.fill:parent
                            enabled:queueRow.editable
                            acceptedButtons:Qt.RightButton
                            onClicked:page.openQueueMenu(queueRow.modelData.id)
                        }
                        DropArea {
                            id:dropTarget
                            anchors.fill:parent
                            enabled:queueRow.editable
                            keys:["arcane-playback-queue"]
                            property bool insertAfter:false
                            readonly property bool validDrop:containsDrag&&drag.source&&drag.source.payload&&drag.source.payload.item!==queueRow.modelData.id
                            onEntered:function(event){insertAfter=event.y>height/2}
                            onPositionChanged:function(event){insertAfter=event.y>height/2}
                            onDropped:function(event){
                                var payload=event.source?event.source.payload:null
                                if(payload&&payload.item!==queueRow.modelData.id){
                                    event.acceptProposedAction()
                                    page.queueEdit(event.y>height/2?"moveAfter":"moveBefore",payload,queueRow.modelData.id)
                                }
                            }
                            Rectangle {
                                visible:dropTarget.validDrop
                                width:parent.width;height:3;radius:1;color:Native.Appearance.colors.accent;z:10
                                y:dropTarget.insertAfter?parent.height-height:0
                            }
                        }
                    }
                }
                QQC.Label {
                    visible:!page.showHistory&&page.queueEditable&&page.upcoming.length>0
                    text:(page.selected.orderMode==="custom"||page.selected.orderMode==="filename")?qsTr("Queue edits are temporary. Edit the set to change its permanent sequence."):qsTr("Drag to reorder, or right-click for playback actions.")
                    color:Native.Appearance.colors.muted;font.pixelSize:11;Layout.fillWidth:true;wrapMode:Text.WordWrap
                }
                QQC.Label {
                    objectName:"emptyQueueMessage";visible:queueList.count===0;Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.muted
                    text:page.sourceSuspended?qsTr("Waiting for artwork to become available."):page.emptyPlayback?(page.grouped?qsTr("No available scenes to queue."):qsTr("No available wallpapers to queue.")):page.selected.legacy?qsTr("Legacy duo queue is not exposed. Use the desktop controls."):page.showHistory?qsTr("No recorded history yet."):((page.selected.orderMode==="custom"||page.selected.orderMode==="filename")?qsTr("End of sequence. The next cycle starts at the first eligible saved entry."):qsTr("No remaining items in this cycle. A new shuffled queue is generated when the next cycle starts."))
                }
            }
        }
        QQC.Label {visible:!!page.notice;text:page.notice;color:Native.Appearance.colors.danger;Layout.fillWidth:true;wrapMode:Text.WordWrap}
    }
    }
}
