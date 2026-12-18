import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Dialogs as Dialogs
import Arcane.Wallpaper.Native 1.0 as Native
import "libraryLayout.js" as LibraryLayout
import "setupDraft.js" as Draft
import "companionDiscovery.js" as Companions
import "monitorMatrix.js" as Matrix
import "monitorTags.js" as MonitorTags
import "wallpaperAssignments.js" as Assignments

// Drafts remain disposable until the explicit Apply action. Catalogue
// persistence and live playback are separate operations with visible results.
QQC.Dialog {
    id:root
    required property var engine
    signal destinationRequested(int pageIndex)
    property bool completedDestinationPending:false
    // Review playback is entirely local to the dialog.
    property var demoTracks:[]
    property real demoSeconds:0
    property int demoSpeed:10
    property bool demoPlaying:false
    readonly property var demoImages:Draft.previewMembers(demoTracks,demoSeconds)
    readonly property bool demoCanAdvance:demoTracks.some(function(t){return !t.paused&&t.frames.length>1})
    readonly property var demoPreviewDisplays:previewDisplays.map(function(row){
        var original=displays[row.sourceIndex]||{},reg=registrations.find(function(r){return r.connector===original.connector&&Draft.current(r,displays)})
        return Object.assign({},row,{id:reg?"draft:"+reg.connector:original.status==="matched"&&original.uniqueConnector&&original.displayId?original.displayId:row.id})
    })
    Timer {
        interval:100;repeat:true
        running:root.visible&&root.step===6&&root.demoPlaying&&root.demoCanAdvance&&root.reviewCurrent&&!root.catalogueApplying
        onTriggered:root.demoSeconds+=interval*root.demoSpeed/1000
    }
    readonly property var wizardScanner:scanner
    readonly property var wizardIndex:index
    property string inspectedDisplayId:""
    readonly property var inspectedDisplay:previewDisplays.find(function(row){return row.id===inspectedDisplayId})||previewDisplays[0]||null
    readonly property var inspectedRegistration:inspectedDisplay?registrations.find(function(r){return r.connector===inspectedDisplay.connector&&Draft.current(r,displays)}):null
    function displayForPreview(id){var row=previewDisplays.find(function(d){return d.id===id});return row?displays[row.sourceIndex]:null}
    function identifyPreview(id){var row=displayForPreview(id);if(row)identifyDisplay(row)}
    title:qsTr("Arcane Wallpaper Engine — Setup")
    background:ArcaneAmbient {radius:9;border.color:Native.Appearance.colors.border}
    modal:true
    anchors.centerIn:parent
    width:Math.min(parent?parent.width-32:900,940)
    height:Math.min(parent?parent.height-32:680,760)
    closePolicy:catalogueApplying||committed||manualPicker.selecting?QQC.Popup.NoAutoClose:QQC.Popup.CloseOnEscape
    property int step:0
    property var visitedPages:[0]
    // Keep internal page IDs stable for the guarded review and recovery
    // protocol. Only expose the pages relevant to the current hardware.
    property int routeMonitorCount:-1
    readonly property int availableMonitorCount:Math.max(displays.length,companionDisplays.length)
    readonly property bool singleDisplayRoute:(routeMonitorCount<0?availableMonitorCount:routeMonitorCount)<=1
    readonly property bool matchingDraftsExist:chosenSets.length>0||collectionDrafts.length>0
    // Skip manual creation when complete scenes are already available. Keep
    // the page reachable if the user entered it to create a manual draft.
    readonly property bool hasUsableScenes:Draft.compatibleSets(companionDisplays.map(function(d){return d.id}),savedSets,chosenSets).length>0
    readonly property bool manualStageNeeded:!hasUsableScenes||step===4||manualScenes.length>0
    readonly property var stageIds:singleDisplayRoute?[0,2,1,9,5,6]:multiIntent==="independent"?[0,2,1,3,9,5,6]:manualStageNeeded?[0,2,1,3,8,4,9,5,6]:[0,2,1,3,8,9,5,6]
    readonly property int stagePosition:stageIds.indexOf(step)
    readonly property var stageTitles:[qsTr("Welcome"),qsTr("Displays"),qsTr("Sources"),qsTr("Playback Mode"),qsTr("Create Scenes (Optional)"),qsTr("Rotation"),qsTr("Review"),qsTr("Finish"),qsTr("Discover Scenes"),qsTr("Create Sets")]
    property string singleChoice:"keep"
    property string singleOrder:"shuffle"
    property string singleSetName:""
    property bool singleChoiceInitialised:false
    property bool showReviewDemo:false
    property int newDisplayChecks:0
    readonly property int maxNewDisplayChecks:20
    property string multiIntent:""
    readonly property var singleTarget:playbackTargets.length===1?playbackTargets[0]:null
    // Central library folders are not a legacy per-display rotation source.
    // Both shuffle and sequential must explicitly bind a usable collection.
    readonly property bool singleSetNeeded:singleChoice==="choose"||singleChoice==="all"
    readonly property var singleSourceFolders:{
        var selected={}
        Object.keys(folders).forEach(function(path){if(folders[path].enabled)selected[path]=folders[path]})
        return selected
    }
    readonly property var singleDraft:singleSetNeeded?{
        draftKey:"draft-set:single",name:singleChoice==="choose"?singleSetName.trim():qsTr("All Wallpapers"),
        sceneRefs:[],images:singleChoice==="choose"?setImages.slice():[],folder:"",tags:{},seen:[],
        folders:singleChoice==="all"?singleSourceFolders:{},orderMode:singleOrder
    }:null
    readonly property bool hasExistingPlayback:liveEndpoints.some(function(row){return row.ready||!!row.current||!!row.group})||Object.keys(catalogueSnapshot.displayCollections||{}).length>0||Object.keys(catalogueSnapshot.rotationGroups||{}).length>0
    readonly property bool freshPlaybackSetup:firstRun&&!catalogueSnapshot.setupInvitationDismissed&&!hasExistingPlayback
    readonly property var allWallpapersDraft:enabledSourceCount>0&&reviewedUrls.length>0?{
        draftKey:"draft-set:all-wallpapers",name:qsTr("All Wallpapers"),sceneRefs:[],images:[],folder:"",tags:{},seen:[],folders:singleSourceFolders,orderMode:"shuffle"
    }:null
    readonly property bool allWallpapersSelected:!!allWallpapersDraft&&Draft.rotationOperations(rotationDraft()).some(function(op){return op.collectionId===allWallpapersDraft.draftKey})
    readonly property var effectiveCollectionDrafts:singleDisplayRoute?(singleDraft?[singleDraft]:[]):collectionDrafts.concat(allWallpapersSelected?[allWallpapersDraft]:[])
    readonly property var effectiveScenes:singleDisplayRoute?[]:reviewedScenes()
    function sectionButton(index){var position=stageIds.indexOf(index);return position<0?null:sectionRepeater.itemAt(position)}
    function initializeSingleChoice(){
        if(singleChoiceInitialised)return
        singleChoiceInitialised=true
        singleChoice=freshPlaybackSetup&&singleTarget&&enabledSourceCount>0?"all":"keep"
        var endpoint=singleTarget&&liveEndpoints.find(function(r){return r.id===singleTarget.id})
        if(endpoint&&endpoint.intervalSeconds>=5){playbackSeconds=endpoint.intervalSeconds;singleDuration.load(playbackSeconds)}
    }
    function singlePlaybackValid(){
        if(singleChoice==="keep")return true
        return !!singleTarget&&sourceReady&&reviewedUrls.length>0&&
            (singleChoice!=="choose"||(!!singleSetName.trim()&&setImages.length>0&&setImages.every(function(u){return reviewedUrls.indexOf(u)>=0})))&&
            playbackSeconds>=5&&playbackSeconds<=86400
    }
    function playbackCard(index){return playbackRepeater.itemAt(index)}
    function playbackModeOption(index){return modeRepeater.itemAt(index)}
    function setSceneCard(index){return setSceneRepeater.itemAt(index)}
    readonly property alias discoverySelectionActions:discoverySelectionMenu
    function discoveryCard(index){return companionList.itemAtIndex(index)}
    readonly property alias displayNameDialog:registrationDialog
    readonly property alias sceneSelectionActions:sceneSelectionMenu
    readonly property alias setNameDialog:setNamingDialog
    readonly property alias setNameField:setNamingField
    function canVisit(index){
        return visible&&!manualPicker.selecting&&!wizardSources.browsing&&!catalogueApplying&&!committed&&Number.isInteger(index)&&
            stageIds.indexOf(index)>=0&&visitedPages.indexOf(index)>=0&&index!==step&&
            (index!==6||playbackValid)
    }
    function visitSection(index){
        if(!canVisit(index))return false
        navigateTo(index)
        return true
    }
    function navigateTo(index){
        if(catalogueApplying||committed||stageIds.indexOf(index)<0||(index===6&&!playbackValid))return
        if(index>=3&&routeMonitorCount<0)routeMonitorCount=availableMonitorCount
        if((index===9||index===5)&&singleDisplayRoute)initializeSingleChoice()
        if(index===9&&!singleDisplayRoute)carryForwardScenes()
        if(index===5&&!singleDisplayRoute)initializeMultiRotation()
        if(index!==6){showReviewDemo=false;resetDemo();reviewSnapshot=null;reviewIssues=[];catalogueApplyResult=null;catalogueApplyError=""}
        step=index
        if(visitedPages.indexOf(index)<0)visitedPages=visitedPages.concat([index])
        if(step!==0)scanStarted=true
        if(step===6)refreshReview()
    }
    property var originalFolders:({})
    property var catalogueSnapshot:({})
    property var reviewSnapshot:null
    property var reviewIssues:[]
    // Retain the committed result for the lifetime of this wizard. Never
    // permit navigation back to a draft that has already been committed.
    property var pendingCataloguePlan:null
    property var catalogueApplyResult:null
    property var playbackHandoffPlan:null
    property var playbackExpected:null
    property var renewalReview:[]
    property string recoveryNotice:""
    property string completionError:""
    readonly property bool firstRun:catalogueSnapshot.setupCompleted===false&&!inventoryError
    readonly property bool committed:!!catalogueApplyResult&&catalogueApplyResult.ok
    readonly property bool canApply:step===6&&!catalogueApplying&&!committed&&reviewCurrent&&sourceReady&&reviewIssues.length===0
    readonly property bool playbackHandoffComplete:Draft.handoffComplete(playbackHandoffPlan)
    property string catalogueApplyError:""
    readonly property bool catalogueApplying:applyController.busy
    readonly property bool reviewCurrent:!!reviewSnapshot&&Draft.same(reviewSnapshot,currentReviewPlan())
    property var folders:({})
    property var displays:[]
    property var registered:({})
    property var displayNames:({})
    property var registrations:[]
    readonly property var staleRegistrations:registrations.filter(function(row){return !Draft.current(row,displays)})
    readonly property var sourceIssues:Draft.issues(folders,scanner.status)
    readonly property bool sourceReady:!scanner.scanning&&sourceIssues.length===0&&!index.indexing
    property string displayNotice:""
    readonly property int readyDisplayCount:displays.filter(function(row){return row.status==="matched"&&row.uniqueConnector}).length
    readonly property int plannedDisplayCount:readyDisplayCount+registrations.filter(function(row){return Draft.current(row,displays)}).length
    readonly property int enabledSourceCount:Object.keys(folders).filter(function(path){return folders[path].enabled}).length
    readonly property bool sourcesChanged:!Draft.same(folders,originalFolders)
    function readyDisplayText(count){return count===1?qsTr("1 display is ready"):qsTr("%1 displays are ready").arg(count)}
    function displaySummary(){
        return displays.filter(function(row){return row.status==="matched"&&row.uniqueConnector}).map(function(row){
            return displayNames[row.displayId]||row.label||row.connector
        }).concat(registrations.filter(function(row){return Draft.current(row,displays)}).map(function(row){return row.label})).join(", ")
    }
    function displayFolderPath(value){
        var path=scanner.localPath(value)||String(value),home=scanner.localPath(scanner.sourceBrowserHome())
        return home&&(path===home||path.indexOf(home+"/")===0)?"~"+path.slice(home.length):path
    }
    function folderName(path){return path.split("/").filter(function(v){return !!v}).pop()||"/"}
    function ratioColour(label){
        var colours={"16:9":Native.Appearance.colors.accent,"21:9":"#557ca6","32:9":"#b96d91","16:10":"#76a78a","4:3":"#ceab70","3:2":"#8a86c1","1:1":"#b2b778","9:16":"#5eaca9","Other ultrawide":"#a9668b","Other landscape":"#7f93a4","Other portrait":"#b48a6f","Unknown":"#696571"}
        return colours[label]||"#696571"
    }
    // Show reviewed draft names without changing the discovered identities or geometry.
    readonly property var previewDisplays:Matrix.screenGeometry(displays.map(function(row){
        var draft=registrations.find(function(r){return r.connector===row.connector&&Draft.current(r,displays)})
        return Object.assign({},row,{label:draft?draft.label:displayNames[row.displayId]||row.label||row.connector})
    }))
    function countText(n,singular,plural){return (n===1?singular:plural).arg(n)}
    function intervalText(seconds){
        var h=Math.floor(seconds/3600),m=Math.floor(seconds%3600/60),s=seconds%60
        return [h?countText(h,qsTr("%1 hour"),qsTr("%1 hours")):"",m?countText(m,qsTr("%1 minute"),qsTr("%1 minutes")):"",s?countText(s,qsTr("%1 second"),qsTr("%1 seconds")):""].filter(function(v){return v}).join(" ")
    }
    function demoClockText(seconds){
        var whole=Math.max(0,Math.floor(seconds))
        function pad(value){return String(value).padStart(2,"0")}
        return pad(Math.floor(whole/3600))+":"+pad(Math.floor(whole%3600/60))+":"+pad(whole%60)
    }
    readonly property int demoNextSeconds:demoCanAdvance?Math.min.apply(null,demoTracks.filter(function(t){
        return !t.paused&&t.frames.length>1
    }).map(function(t){return Draft.previewCountdown(t,root.demoSeconds)})):0
    function resetDemo(){demoPlaying=false;demoSeconds=0;demoTracks=[];demoSpeed=10}
    function moveDemo(direction){demoSeconds=Draft.previewMove(demoTracks,demoSeconds,direction)}
    function demoFrameFor(id,url){var row={};row[id]=url;return row}
    function demoUrlKey(url){return catalogue.canonicalImage(url)||String(url||"")}
    function demoFolderPool(id){
        var target=companionDisplays.find(function(d){return d.id===id})
        if(!target)return []
        return Assignments.eligible(reviewedUrls,id,function(url){return catalogue.assignmentIds(url)},
            function(url){return root.singleDisplayRoute&&id.indexOf("draft:")===0?true:MonitorTags.matches(url,target.monitorTag)})
    }
    function demoCollectionPool(key){
        var row=(catalogueSnapshot.collections||{})[key]||effectiveCollectionDrafts.find(function(c){return c.draftKey===key})
        if(!row)return []
        var excluded=(row.excludedImages||[]).map(function(url){return root.demoUrlKey(url)})
        var urls=(row.images||[]).slice()
        // Existing folder-backed collections can contain files outside the
        // reviewed library. Only include source results already available.
        Object.keys(row.folders||{}).forEach(function(path){
            if(!row.folders[path].enabled)return
            var source=(scanner.details[path]||{}).files||[]
            urls=urls.concat(Array.prototype.slice.call(source))
        })
        var pool=urls.filter(function(url){return excluded.indexOf(demoUrlKey(url))<0})
        if(row.orderMode==="filename")pool.sort(function(a,b){return a.split("/").pop().localeCompare(b.split("/").pop())})
        if(row.orderMode==="custom"){
            var order=(row.imageOrder||[]).map(function(url){return root.demoUrlKey(url)})
            pool.sort(function(a,b){var i=order.indexOf(demoUrlKey(a)),j=order.indexOf(demoUrlKey(b));return (i<0?order.length:i)-(j<0?order.length:j)})
        }
        return pool
    }
    function resetReviewDemo(){
        resetDemo()
        var live=engine.playbackTargets?Array.prototype.slice.call(engine.playbackTargets()||[]):[]
        var tracks=[],used=[],expected=reviewSnapshot||currentReviewPlan()
        var sessions=Draft.rotationOperations(expected.playback)
        function endpoint(id){return root.liveEndpoints.find(function(e){return e.id===id})||{}}
        function liveDisplay(id){return live.find(function(r){return r.kind==="display"&&r.id===id})||{}}
        function solo(id,seconds,collection,planned){
            var e=endpoint(id),r=liveDisplay(id),current=r.current||e.current||"",pool=[],paused=!!e.paused
            if(collection){
                pool=root.demoCollectionPool(collection)
                if((root.catalogueSnapshot.displayCollections||{})[id]===collection){
                    pool=[current].concat(r.upcoming||[],pool,e.eligible||[])
                }
            }else if(planned||!r.kind||(root.sourcesChanged&&!(root.catalogueSnapshot.displayCollections||{})[id])){
                var binding=(root.catalogueSnapshot.displayCollections||{})[id]
                if(binding)pool=root.demoCollectionPool(binding)
                else pool=root.demoFolderPool(id)
                // Unchanged sources use the captured current order.
                if(!root.sourcesChanged&&e.available)pool=[current].concat(r.upcoming||[],e.eligible||[],pool)
            }else pool=[current].concat(r.upcoming||[],e.eligible||[])
            pool=pool.filter(Boolean)
            // A retained paused/legacy/unready session is shown as a still.
            if(!planned&&(r.legacy||r.waiting||e.ready===false||r.timerRunning===false))paused=true
            if(planned&&!collection&&e.ready===false&&e.available&&id.indexOf("draft:")!==0)paused=true
            if(paused&&current)pool=[current].concat(pool)
            var label=root.companionLabel(id)
            tracks.push(Draft.previewTrack([id],seconds||e.intervalSeconds||300,paused,pool.map(function(url){return root.demoFrameFor(id,url)}),label))
            used.push(id)
        }
        sessions.forEach(function(op){
            if(op.kind==="independent"){op.ids.forEach(function(id){solo(id,op.seconds,op.collectionId,true)});return}
            var rows=op.collectionId?Draft.rotationCollectionScenes(op.collectionId,root.savedSets,root.reviewedScenes(),root.catalogueSnapshot.collections,root.collectionDrafts):
                Object.keys(root.savedSets).sort().map(function(id){return root.savedSets[id]}).concat(root.reviewedScenes())
            var scenes=Draft.compatibleSets(op.ids,{},rows)
            tracks.push(Draft.previewTrack(op.ids,op.seconds,false,scenes.map(function(row){return row.members}),op.ids.map(function(id){return root.companionLabel(id)}).join(" + ")))
            used=used.concat(op.ids)
        })
        live.filter(function(row){return row.kind==="group"}).forEach(function(row){
            var ids=Array.prototype.slice.call(row.members||[])
            if(ids.length<2||ids.some(function(id){return used.indexOf(id)>=0}))return
            var current=root.savedSets[row.current],frames=row.images&&Object.keys(row.images).length?[row.images]:current?[current.members]:[]
            frames=frames.concat((row.upcomingRows||[]).map(function(scene){return scene.images}))
            tracks.push(Draft.previewTrack(ids,Number(row.interval)/1000,!!row.paused||row.timerRunning===false,frames,row.label||ids.map(function(id){return root.companionLabel(id)}).join(" + ")))
            used=used.concat(ids)
        })
        demoPreviewDisplays.forEach(function(d){
            if(used.indexOf(d.id)>=0)return
            var e=endpoint(d.id)
            if(e.available&&e.local&&!e.linked)solo(d.id,e.intervalSeconds,"",false)
            else if(e.current)tracks.push(Draft.previewTrack([d.id],e.intervalSeconds,true,[root.demoFrameFor(d.id,e.current)],d.label))
        })
        demoTracks=tracks
    }
    readonly property bool displayDirty:Object.keys(displayNames).some(function(id){return registered[id]&&displayNames[id]!==registered[id].label})
    property int savedSetCount:0
    property var savedSets:({})
    property var liveEndpoints:[]
    property var proposals:[]
    property var approved: []
    property string analysedSignature:""
    property bool scanStarted:false
    property bool multiRotationInitialised:false
    property bool advancedRotation:false
    property string playbackMode:"keep"
    property var playbackIds:[]
    property int playbackSeconds:300
    property string playbackCollectionId:""
    property var plannedRotations:[]
    readonly property var playbackTargets:Draft.physicalPlaybackTargets(Draft.playbackTargets(companionDisplays,liveEndpoints),displays)
    readonly property var usedRotationIds:plannedRotations.reduce(function(ids,row){return ids.concat(row.ids)},[])
    readonly property var availablePlaybackTargets:playbackTargets.filter(function(row){return usedRotationIds.indexOf(row.id)<0})
    readonly property var matchingSets:Draft.compatibleSets(playbackIds,playbackCollectionId?{}:savedSets,
        playbackCollectionId?Draft.rotationCollectionScenes(playbackCollectionId,savedSets,reviewedScenes(),catalogueSnapshot.collections,collectionDrafts):chosenSets)
    readonly property var rotationCollections:Object.keys(catalogueSnapshot.collections||{}).map(function(id){
        return {id:id,name:catalogueSnapshot.collections[id].name}
    }).concat(collectionDrafts.map(function(row){return {id:row.draftKey,name:row.name}})).concat(allWallpapersDraft?[{id:allWallpapersDraft.draftKey,name:allWallpapersDraft.name}]:[])
    readonly property var selectableRotationCollections:rotationCollections.filter(function(row){
        if(playbackMode==="independent")return Draft.independentCollection(row.id,catalogueSnapshot.collections,collectionDrafts.concat(allWallpapersDraft?[allWallpapersDraft]:[]))
        if(playbackMode==="sync")return Draft.compatibleSets(playbackIds,{},Draft.rotationCollectionScenes(row.id,savedSets,reviewedScenes(),catalogueSnapshot.collections,collectionDrafts)).length>0
        return false
    })
    readonly property bool playbackValid:singleDisplayRoute?singlePlaybackValid()&&rotationDraftValid(rotationDraft()):rotationDraftValid(rotationDraft())
    function rotationDraft(){
        if(singleDisplayRoute)return {mode:singleChoice==="keep"?"keep":"independent",
            ids:singleChoice!=="keep"&&singleTarget?[singleTarget.id]:[],seconds:playbackSeconds,
            collectionId:singleChoice!=="keep"&&singleDraft?singleDraft.draftKey:""}
        var active={mode:playbackMode,ids:playbackIds.slice(),seconds:playbackSeconds,collectionId:playbackCollectionId}
        if(!plannedRotations.length)return active
        return {mode:"mixed",ids:[],seconds:300,operations:plannedRotations.concat(Draft.rotationOperations(active))}
    }
    function rotationDraftValid(draft){
        if(!Draft.rotationValid(draft,playbackTargets,savedSets,effectiveScenes,catalogueSnapshot.collections,effectiveCollectionDrafts))return false
        return !Draft.rotationOperations(draft).some(function(row){
            return row.kind==="sync"&&Draft.reservedGroup(row.ids,catalogueSnapshot.rotationGroups)
        })
    }
    function queueRotation(){
        if(playbackMode==="keep"||!playbackValid)return false
        var active=Draft.rotationOperations({mode:playbackMode,ids:playbackIds.slice(),seconds:playbackSeconds,collectionId:playbackCollectionId})[0]
        plannedRotations=plannedRotations.concat([active])
        setPlaybackMode("keep");playbackSeconds=300;duration.load(300);return true
    }
    function removeRotation(i){plannedRotations=plannedRotations.filter(function(row,n){return i!==n})}
    function editRotation(i){
        if(playbackMode!=="keep"||!plannedRotations[i])return false
        var row=copy(plannedRotations[i])
        removeRotation(i);setPlaybackMode(row.kind);playbackIds=row.ids
        playbackCollectionId=row.collectionId||"";playbackSeconds=row.seconds;duration.load(row.seconds)
        return true
    }
    function rotationSummary(row){
        var set=rotationCollections.find(function(c){return c.id===row.collectionId})
        return qsTr("%1 · %2 · every %3").arg(row.ids.map(function(id){return companionLabel(id)}).join(", "))
            .arg(set?set.name:row.kind==="sync"?qsTr("All Compatible Scenes"):qsTr("Current Wallpaper Source")).arg(intervalText(row.seconds))
    }
    function rotationTitle(row){return row.kind==="sync"?qsTr("Multi-Monitor"):qsTr("Single Monitor")}
    function rotationReviewText(){
        if(singleDisplayRoute)return singleChoice==="keep"?(freshPlaybackSetup?qsTr("Configure rotation later — no wallpaper will start automatically."):qsTr("Keep Current Settings")):qsTr("Every %1 · %2").arg(intervalText(playbackSeconds)).arg(singleOrder==="filename"?qsTr("Sequential"):qsTr("Shuffle"))
        var rows=Draft.rotationOperations(rotationDraft())
        return rows.length?rows.map(function(row){return rotationTitle(row)+": "+rotationSummary(row)}).join("\n"):freshPlaybackSetup?qsTr("Rotation will be configured later. No wallpaper will start automatically."):qsTr("Your rotation preferences stay as they are.")
    }
    onPlaybackTargetsChanged: {
        // Remove invalid targets, but do not choose replacements automatically.
        var retained=playbackIds.filter(function(id){return availablePlaybackTargets.some(function(row){return row.id===id})})
        if(retained.length!==playbackIds.length)playbackIds=retained
    }
    readonly property var companionDisplays:Draft.physicalPlaybackTargets(Draft.companionDisplays(liveEndpoints,displayNames,registrations,displays,LibraryLayout.ratioCategory),displays)
    function orderedMemberUrls(members,urls){
        var ordered=companionDisplays.map(function(d){return members[d.id]}).filter(function(u){return !!u})
        return ordered.concat((urls||Object.keys(members).map(function(id){return members[id]})).filter(function(u){return ordered.indexOf(u)<0}))
    }
    readonly property string companionSignature:JSON.stringify([folders,companionDisplays,Array.prototype.slice.call(scanner.files).sort()])
    readonly property bool analysed:!!analysedSignature&&analysedSignature===companionSignature
    property var manualScenes:[]
    property string manualName:""
    property var manualMembers:({})
    property string manualNotice:""
    readonly property var discoveredScenes:analysed?Draft.chosen(proposals,approved):[]
    readonly property var chosenSets:discoveredScenes.concat(manualScenes)
    readonly property var reviewedUrls:Array.prototype.slice.call(scanner.files||[])
    property var collectionDrafts:[]
    property int collectionSerial:0
    property string setName:""
    readonly property bool canNameSet:sourceReady&&(setSceneRefs.length>0||setImages.length>0||!!setFolder)
    function suggestedSetName(){
        if(setName.trim())return setName.trim()
        if(setFolder)return folderName(setFolder)
        var urls=setImages.slice()
        sceneOptions.filter(function(row){return setSceneRefs.indexOf(row.key)>=0}).forEach(function(row){
            Object.keys(row.members).forEach(function(id){if(row.members[id])urls.push(row.members[id])})
        })
        var paths=urls.map(function(u){return LibraryLayout.folder(u)})
        return paths.length&&paths[0]&&paths.every(function(p){return p===paths[0]})?folderName(paths[0]):""
    }
    function openSetNaming(){
        if(!canNameSet)return
        setNamingField.text=suggestedSetName()
        setNamingDialog.open()
    }
    function confirmSetNaming(){
        if(!canNameSet||!setNamingField.text.trim())return
        setName=setNamingField.text
        if(addDraftCollection())setNamingDialog.close()
    }
    property bool setEditorExpanded:true
    property bool manualSceneListExpanded:false
    property var setSceneRefs:[]
    property var offeredDraftScenes:[]
    function carryForwardScenes(){
        var keys=chosenSets.map(function(row){return "draft-scene:"+sceneSignature(row.members)})
        setSceneRefs=setSceneRefs.filter(function(key){return sceneOptions.some(function(s){return s.key===key})})
            .concat(keys.filter(function(key){return offeredDraftScenes.indexOf(key)<0&&setSceneRefs.indexOf(key)<0}))
        offeredDraftScenes=offeredDraftScenes.concat(keys.filter(function(key){return offeredDraftScenes.indexOf(key)<0}))
    }
    property var setImages:[]
    property string setFolder:""
    property var setTags:({})
    property string setNotice:""
    readonly property var sceneOptions:Object.keys(savedSets).sort().map(function(id){
        return {key:id,name:savedSets[id].name,members:savedSets[id].members}
    }).concat(chosenSets.map(function(row){
        return {key:"draft-scene:"+sceneSignature(row.members),name:row.name,members:row.members}
    }))
    readonly property var linkedSourceOptions:Object.keys(folders).sort().filter(function(path){
        return folders[path].enabled&&folders[path].recursive&&scanner.status[path]==="ready"
    })
    function toggleSetScene(key,checked){
        if(checked&&setSceneRefs.indexOf(key)<0)setSceneRefs=setSceneRefs.concat([key])
        else if(!checked)setSceneRefs=setSceneRefs.filter(function(k){return k!==key})
    }
    function toggleSetImage(url,checked){
        if(checked&&reviewedUrls.indexOf(url)>=0&&setImages.indexOf(url)<0)setImages=setImages.concat([url])
        else if(!checked)setImages=setImages.filter(function(k){return k!==url})
    }
    function setFolderTag(id,value){
        var next=copy(setTags),tag=String(value||"").trim().toLowerCase()
        if(tag)next[id]=tag;else delete next[id]
        setTags=next
    }
    function chooseSetFolder(path){
        setFolder=path
        var tags={}
        if(path)companionDisplays.forEach(function(d){if(d.monitorTag)tags[d.id]=d.monitorTag.toLowerCase()})
        setTags=tags
    }
    function folderSeen(path){
        return Array.prototype.slice.call((scanner.details[path]||{}).files||[]).sort()
    }
    function collectionProblem(row){
        if(!String(row.name||"").trim())return qsTr("Enter a set name.")
        if(!row.sceneRefs.length&&!row.images.length&&!row.folder)return qsTr("Select scenes or wallpapers, or link a folder.")
        if(row.sceneRefs.some(function(key){return !sceneOptions.some(function(s){return s.key===key})}))
            return qsTr("A selected scene is no longer available.")
        if(row.images.some(function(url){return reviewedUrls.indexOf(url)<0}))return qsTr("A selected wallpaper is no longer available.")
        if(row.folder){
            if(linkedSourceOptions.indexOf(row.folder)<0)return qsTr("Choose an enabled recursive library source.")
            if(row.images.length)return qsTr("Linked scene sets cannot include individual wallpapers.")
            var ids=Object.keys(row.tags).sort(),tags=ids.map(function(id){return String(row.tags[id]).trim().toLowerCase()})
            if(ids.length<2||tags.some(function(t){return !t})||new Set(tags).size!==tags.length||
                ids.some(function(id){return !companionDisplays.some(function(d){return d.id===id})}))
                return qsTr("Enter a different monitor tag for at least two connected displays.")
            if(row.sceneRefs.some(function(key){
                var scene=sceneOptions.find(function(s){return s.key===key})
                return !Draft.same(Object.keys(scene.members).sort(),ids)
            }))return qsTr("Each selected scene must use exactly the linked displays.")
            if(!Draft.same(row.seen,folderSeen(row.folder)))return qsTr("Linked folder contents changed. Remove and recreate this draft set.")
        }
        return ""
    }
    function addDraftCollection(){
        var row={draftKey:"draft-set:"+(collectionSerial+1),name:setName.trim(),sceneRefs:setSceneRefs.slice(),
            images:setImages.slice(),folder:setFolder,tags:copy(setTags),seen:setFolder?folderSeen(setFolder):[]}
        setNotice=collectionProblem(row)
        if(setNotice)return false
        collectionSerial++;collectionDrafts=collectionDrafts.concat([row])
        resetSetEditor();setEditorExpanded=false;return true
    }
    function removeDraftCollection(key){collectionDrafts=collectionDrafts.filter(function(row){return row.draftKey!==key});if(!collectionDrafts.length)setEditorExpanded=true}
    function resetSetEditor(){setName="";setSceneRefs=[];setImages=[];setFolder="";setTags=({});setNotice=""}
    function resetCollections(){collectionDrafts=[];collectionSerial=0;offeredDraftScenes=[];setEditorExpanded=true;resetSetEditor()}
    function collectionIssues(){return collectionDrafts.some(function(row){return !!collectionProblem(row)})?["draft-collection"]:[]}
    function reviewedScenes(){return chosenSets.map(function(row){return Object.assign({},row,{draftKey:"draft-scene:"+sceneSignature(row.members)})})}
    function sceneSignature(members){
        var canonical={}
        Object.keys(members||{}).forEach(function(id){canonical[id]=catalogue.canonicalImage(members[id])})
        return Draft.stable(canonical)
    }
    function manualSceneProblem(name,members){
        if(!String(name||"").trim())return qsTr("Enter a scene name.")
        var ids=Object.keys(members||{})
        if(ids.length<2)return qsTr("Choose wallpapers for at least two displays.")
        if(!sourceReady)return qsTr("Wait for the wallpaper folders to finish scanning.")
        var available=reviewedUrls.map(function(url){return catalogue.canonicalImage(url)})
        var used=[]
        for(var i=0;i<ids.length;i++){
            var id=ids[i],key=catalogue.canonicalImage(members[id])
            if(!companionDisplays.some(function(d){return d.id===id})||!key||available.indexOf(key)<0||used.indexOf(key)>=0)
                return qsTr("Choose distinct available wallpapers for connected displays.")
            used.push(key)
        }
        var signature=sceneSignature(members)
        if(Object.keys(savedSets).some(function(id){return sceneSignature(savedSets[id].members)===signature})||
            chosenSets.some(function(row){return sceneSignature(row.members)===signature}))
            return qsTr("That scene already exists or is selected for setup.")
        return ""
    }
    function manualArtworkItem(index){return manualPickerGrid.itemAtIndex(index)}
    function manualChooseButton(index){var card=manualRepeater.itemAt(index);return card?card.chooseButton:null}
    function chooseManualWallpaper(id,url){
        if(!companionDisplays.some(function(d){return d.id===id})||reviewedUrls.indexOf(String(url))<0)return false
        var next=copy(manualMembers);next[id]=String(url);manualMembers=next;manualNotice="";return true
    }
    function clearManualWallpaper(id){var next=copy(manualMembers);delete next[id];manualMembers=next;manualNotice=""}
    function addManualScene(){
        manualNotice=manualSceneProblem(manualName,manualMembers)
        if(manualNotice)return false
        manualScenes=manualScenes.concat([{name:manualName.trim(),members:copy(manualMembers)}])
        manualName="";manualMembers=({});return true
    }
    function removeManualScene(i){manualScenes=manualScenes.filter(function(row,n){return i!==n})}
    function manualSceneIssues(){
        var files=reviewedUrls.map(function(url){return catalogue.canonicalImage(url)})
        if(manualScenes.some(function(scene){
            return Object.keys(scene.members).some(function(id){
                return files.indexOf(catalogue.canonicalImage(scene.members[id]))<0||
                    !companionDisplays.some(function(d){return d.id===id})
            })
        }))return ["manual-scene"]
        return []
    }
    function resetManualScenes(){manualScenes=[];manualName="";manualMembers=({});manualNotice="";manualSceneListExpanded=false;resetCollections()}
    onCompanionSignatureChanged:if(analysedSignature&&analysedSignature!==companionSignature)clearCompanions()
    onSourceReadyChanged:{
        if(!sourceReady&&sourceIssues.length)clearCompanions()
        if(sourceReady&&step===5&&!singleDisplayRoute)initializeMultiRotation()
    }
    property bool existingManaged:false
    property string inventoryError:""
    readonly property color accent:engine&&engine.nightshade?Native.Appearance.colors.accent:Native.Appearance.colors.accent
    readonly property var stages:stageIds.map(function(id){return stageTitles[id]})
    readonly property bool dirty:displayDirty||registrations.length>0||chosenSets.length>0||collectionDrafts.length>0||plannedRotations.length>0||playbackMode!=="keep"||singleChoice!=="keep"||JSON.stringify(folders)!==JSON.stringify(originalFolders)
    readonly property var ratios: {
        var counts=Object.create(null),details=index.details
        Array.prototype.forEach.call(scanner.files,function(url){
            var m=details[url]||{},label=LibraryLayout.ratioCategory(m.width,m.height)
            counts[label]=(counts[label]||0)+1
        })
        return Object.keys(counts).sort().map(function(label){return {label:label,count:counts[label]}})
    }
    Native.WallpaperCatalogue {id:catalogue}
    Native.WallpaperCatalogue {id:preflightCatalogue}
    Native.SetupApplyController {
        id:applyController
        onPrepared:{
            if(!root.pendingCataloguePlan||!root.visible||root.step!==6)return
            var problems=root.finalPreflight(root.pendingCataloguePlan)
            root.reviewIssues=problems
            if(!problems.length)approvePrepared()
        }
        onFinished:function(result){
            var plan=root.pendingCataloguePlan
            root.pendingCataloguePlan=null
            if(!plan||!root.visible)return
            root.catalogueApplyResult=root.copy(result)
            root.playbackHandoffPlan=Draft.playbackHandoff(plan,root.catalogueApplyResult)
            root.catalogueApplyError=result.ok?"":String(result.error||qsTr("Catalogue apply failed."))
            root.playbackExpected=result.ok?root.catalogueApplyResult.snapshot:null
            if(result.ok){
                root.newDisplayChecks=0
                root.step=7
                if(root.engine.reloadAssignments)root.engine.reloadAssignments()
                root.attemptReviewedPlayback()
                if(root.awaitingNewDisplay)root.checkNewDisplay()
            }
            // Success closes the wizard automatically; step 7 is recovery only.
        }
    }
    // Keep the discovery provider injectable so the wizard can be exercised
    // against a stable display inventory without depending on the host GPU.
    property var displayDiscoveryProvider:nativeDiscovery
    readonly property var discovery:displayDiscoveryProvider
    Native.DisplayDiscovery {id:nativeDiscovery}
    Native.LibrarySourceScanner {id:scanner;folders:root.visible&&root.scanStarted?root.folders:({})}
    Native.LibraryImageIndex {id:index}
    Connections {target:scanner;function onChanged(){if(root.visible&&root.scanStarted)index.request(scanner.files)}}
    function copy(value){return JSON.parse(JSON.stringify(value||{}))}
    Connections {target:discovery;function onChanged(){if(root.visible)root.refreshDisplays()}}
    function refreshDisplays(){
        displays=Array.prototype.slice.call(discovery.resolve(registered).screens||[])
        liveEndpoints=Array.prototype.slice.call(engine.centralDisplays?engine.centralDisplays():[])
    }
    function renameDraft(id,label){
        if(!registered[id]||!displays.some(function(row){return row.status==="matched"&&row.displayId===id}))return false
        var next=copy(displayNames);next[id]=String(label).trim();displayNames=next;return true
    }
    function stageRegistration(row,label,consent){
        var draft=Draft.registration(row,label,consent)
        if(!draft||!Draft.current(draft,displays))return false
        registrations=registrations.filter(function(r){return r.connector!==draft.connector}).concat([draft])
        return true
    }
    function removeRegistration(connector){registrations=registrations.filter(function(r){return r.connector!==connector})}
    function requestRegistration(row){
        registrationDialog.targetRow=copy(row)
        var prior=registrations.find(function(r){return r.connector===row.connector})
        registrationName.text=prior?prior.label:(row.model||row.connector)
        registrationDialog.open()
    }
    function identifyDisplay(row){
        var staged=registrations.find(function(r){return r.connector===row.connector&&Draft.current(r,displays)})
        if(!row.uniqueConnector||!discovery.identify(row.connector,staged?staged.label:displayNames[row.displayId]||row.label||row.connector))displayNotice=qsTr("This display could not be identified safely.")
        else displayNotice=""
    }
    function clearCompanions(){analysedSignature="";proposals=[];approved=[]}
    function analyseCompanions(){
        multiIntent="together"
        clearCompanions()
        if(!sourceReady||companionDisplays.length<2||scanner.files.length<2||inventoryError)return false
        proposals=Companions.bulkProposals(Array.prototype.slice.call(scanner.files),companionDisplays,savedSets,
            function(u){return catalogue.assignmentIds(u)},index.details,LibraryLayout.bestFit,function(u){return catalogue.canonicalImage(u)})
        analysedSignature=companionSignature
        return true
    }
    function approveCompanion(id,checked){
        if(!analysed)return
        var row=proposals.find(function(p){return p.id===id})
        if(checked&&row&&manualScenes.some(function(s){return sceneSignature(s.members)===sceneSignature(row.members)}))return
        approved=Draft.approval(proposals,approved,id,checked)
    }
    function selectAllReadyScenes(){
        if(!analysed)return
        var next=[]
        proposals.forEach(function(row){
            if(row.status==="ready"&&!manualScenes.some(function(s){return sceneSignature(s.members)===sceneSignature(row.members)}))
                next=Draft.approval(proposals,next,row.id,true)
        })
        approved=next
    }
    function companionLabel(id){var row=companionDisplays.find(function(d){return d.id===id});return row?row.label:id}
    function initializeMultiRotation(){
        if(multiRotationInitialised||!sourceReady)return
        multiRotationInitialised=true
        // A first-run desktop may already have a legacy/local image. A newly
        // created named set is still an explicit setup choice, not existing
        // playback to preserve. Existing configured installations keep defaults.
        if((!freshPlaybackSetup&&!(firstRun&&collectionDrafts.length))||!availablePlaybackTargets.length||!reviewedUrls.length)return
        var ids=availablePlaybackTargets.map(function(row){return row.id})
        // The previous page is the user’s mode choice. Do not silently fall
        // back to independent playback when a synchronised scene is missing.
        if(multiIntent==="together"&&ids.length>=2){
            setPlaybackMode("sync");playbackIds=ids
            var syncSet=selectableRotationCollections.find(function(row){return collectionDrafts.some(function(d){return d.draftKey===row.id})})||selectableRotationCollections[0]
            if(syncSet)playbackCollectionId=syncSet.id
        }else{
            setPlaybackMode("independent");playbackIds=ids
            var soloSet=selectableRotationCollections.find(function(row){return collectionDrafts.some(function(d){return d.draftKey===row.id})})||selectableRotationCollections.find(function(row){return row.id!=="draft-set:all-wallpapers"})
            playbackCollectionId=soloSet?soloSet.id:allWallpapersDraft?allWallpapersDraft.draftKey:""
        }
    }
    function setPlaybackMode(mode){
        if(["keep","independent","sync"].indexOf(mode)<0)return
        multiRotationInitialised=true
        if(playbackMode!==mode)playbackCollectionId=""
        playbackMode=mode
        if(mode==="keep"){playbackIds=[];playbackCollectionId=""}
    }
    function configureSimpleRotation(){
        var ids=availablePlaybackTargets.map(function(row){return row.id})
        setPlaybackMode(multiIntent==="together"&&ids.length>=2?"sync":"independent")
        playbackIds=ids
        var preferred=selectableRotationCollections.find(function(row){return collectionDrafts.some(function(d){return d.draftKey===row.id})})||selectableRotationCollections[0]
        playbackCollectionId=preferred?preferred.id:""
    }
    function togglePlaybackTarget(id,checked){
        if(!availablePlaybackTargets.some(function(row){return row.id===id}))return
        if(checked&&playbackIds.indexOf(id)<0)playbackIds=playbackIds.concat([id])
        else if(!checked)playbackIds=playbackIds.filter(function(k){return k!==id})
    }
    function resetPlayback(){multiRotationInitialised=false;advancedRotation=false;plannedRotations=[];playbackMode="keep";playbackIds=[];playbackCollectionId="";playbackSeconds=300;duration.load(300);singleDuration.load(300);singleChoice="keep";singleOrder="shuffle";singleSetName="";singleChoiceInitialised=false;showReviewDemo=false;multiIntent=""}
    function openDraft(){
        if(catalogueApplying||visible)return
        completionError=""
        step=0;visitedPages=[0];routeMonitorCount=-1;scanStarted=false;inspectedDisplayId="";clearCompanions();resetManualScenes();resetPlayback();inventoryError=""
        if(!catalogue.reload())inventoryError=catalogue.error
        catalogueSnapshot=copy(catalogue.data)
        reviewSnapshot=null;reviewIssues=[];catalogueApplyResult=null;playbackHandoffPlan=null;playbackExpected=null;renewalReview=[];recoveryNotice="";catalogueApplyError=""
        registered=copy(catalogueSnapshot.displays)
        var names={}
        Object.keys(registered).forEach(function(id){names[id]=registered[id].label})
        displayNames=names
        registrations=[]
        displayNotice=""
        discovery.refresh()
        refreshDisplays()
        var config=engine.libraryFolderSettings()
        existingManaged=!!config.managed
        originalFolders=copy(config.folders)
        folders=copy(originalFolders)
        savedSets=copy(catalogue.data.sets)
        savedSetCount=Object.keys(savedSets).length
        open()
    }
    function addFolder(url){
        var path=scanner.localPath(url)
        if(!path||folders[path])return false
        var next=copy(folders);next[path]={enabled:true,recursive:true};folders=next;return true
    }
    function changeFolder(path,key,value){
        if(!folders[path]||["enabled","recursive"].indexOf(key)<0)return
        var next=copy(folders);next[path][key]=!!value;folders=next
    }
    function removeFolder(path){var next=copy(folders);delete next[path];folders=next}
    function currentReviewPlan(){
        return Draft.reviewPlan({expected:catalogueSnapshot,registered:registered,names:displayNames,
            sourceBaseline:{managed:existingManaged,folders:originalFolders},folders:folders,
            registrations:registrations,companions:effectiveScenes,collections:effectiveCollectionDrafts,files:scanner.files,liveEndpoints:liveEndpoints,
            playback:rotationDraft()})
    }
    function refreshReview(){
        // Refresh inventory without writing. Keep the original optimistic
        // catalogue snapshot; never silently accept concurrent edits.
        discovery.refresh()
        refreshDisplays()
        reviewSnapshot=currentReviewPlan()
        var liveSources=engine.libraryFolderSettings()
        reviewIssues=Draft.reviewProblems(reviewSnapshot,{inventoryError:inventoryError,sourceReady:sourceReady,
            liveSources:copy(liveSources),screens:displays,companionDisplays:companionDisplays,
            liveEndpoints:liveEndpoints,savedSets:savedSets}).concat(singleDisplayRoute?[]:manualSceneIssues(),singleDisplayRoute?[]:collectionIssues())
        resetReviewDemo()
    }
    function finalPreflight(plan){
        // Read fresh engine endpoint/source state and a separate native
        // snapshot. Preserve the original review and optimistic baseline.
        discovery.refresh()
        refreshDisplays()
        var loaded=preflightCatalogue.reload()
        var liveSources=engine.libraryFolderSettings()
        return Draft.finalReviewProblems(plan,currentReviewPlan(),{
            inventoryError:!loaded?(preflightCatalogue.error||"unavailable"):inventoryError,
            sourceReady:sourceReady,liveSources:copy(liveSources),screens:displays,
            companionDisplays:companionDisplays,liveEndpoints:liveEndpoints,
            savedSets:copy(preflightCatalogue.data.sets)
        },copy(preflightCatalogue.data)).concat(singleDisplayRoute?[]:manualSceneIssues(),singleDisplayRoute?[]:collectionIssues())
    }
    function beginReviewedCatalogue(){
        if(!visible||step!==6||catalogueApplying||pendingCataloguePlan||committed||!reviewSnapshot)return false
        var plan=copy(reviewSnapshot)
        reviewIssues=finalPreflight(plan)
        if(reviewIssues.length)return false
        pendingCataloguePlan=plan;catalogueApplyResult=null;playbackHandoffPlan=null;catalogueApplyError=""
        if(!applyController.prepareReview(plan)){pendingCataloguePlan=null;return false}
        return true
    }
    function attemptReviewedPlayback(){
        if(!visible||step!==7||applyController.busy||!catalogueApplyResult||!catalogueApplyResult.ok||
            !playbackHandoffPlan||!playbackHandoffPlan.ok)return false
        renewalReview=[];recoveryNotice=""
        var expected=playbackExpected
        playbackHandoffPlan=Draft.attemptHandoff(playbackHandoffPlan,function(){
            if(!engine.setupPlaybackContext)return {error:"inventory"}
            return Draft.handoffContext(expected,root.copy(engine.setupPlaybackContext()))
        },function(op){
            if(!engine.applySetupPlayback)return {ok:false,error:qsTr("Playback control unavailable.")}
            var result=engine.applySetupPlayback(op,expected)
            if(result.ok&&result.snapshot)expected=root.copy(result.snapshot)
            return result
        })
        playbackExpected=expected
        return playbackHandoffComplete?finishSetup():false
    }
    // The flag is global; it is never cleared by reopening, cancellation,
    // a failed apply or closing with outstanding playback operations.
    function persistCompletion(){
        completionError=""
        if(!catalogue.reload()||(!catalogue.data.setupCompleted&&!catalogue.setSetupCompleted(true))){
            completionError=catalogue.error||qsTr("Could not save setup completion. Try again.")
            return false
        }
        if(engine.reloadAssignments)engine.reloadAssignments()
        return true
    }
    function skipSetup(){
        if(!visible||step!==0||!firstRun||catalogueApplying||committed)return false
        if(!persistCompletion())return false
        close();return true
    }
    function finishSetup(){
        if(!visible||step!==7||!committed||!playbackHandoffComplete)return false
        if(!persistCompletion())return false
        completedDestinationPending=true;close();return true
    }
    readonly property bool awaitingNewDisplay:step===7&&committed&&
        !!playbackHandoffPlan&&playbackHandoffPlan.ok&&playbackHandoffPlan.operations.some(function(op){
            return op.status!=="applied"&&op.ids.some(function(id){return !op.baseline[id]})
        })
    // Newly registered endpoints require an explicit confirmation, but
    // a first rotation must not wait for an already running legacy source.
    function checkNewDisplay(){
        if(!awaitingNewDisplay)return false
        newDisplayChecks++
        if(engine.reloadAssignments)engine.reloadAssignments()
        var context=recoveryContext()
        if(context.error==="catalogue-conflict"){
            newDisplayChecks=maxNewDisplayChecks
            recoveryNotice=qsTr("Wallpaper settings changed elsewhere. Check Now Displaying before starting rotation.")
            return false
        }
        renewalReview=Draft.renewedOperations(playbackHandoffPlan,context)
        if(renewalReview.length){
            if(firstRun&&!hasExistingPlayback&&Draft.freshEndpointRenewal(renewalReview,context))return confirmRenewal()
            recoveryNotice=qsTr("Your new displays are ready. Select Start rotation to finish.")
            return true
        }
        if(newDisplayChecks>=maxNewDisplayChecks){
            var pending=playbackHandoffPlan.operations.find(function(op){return op.status!=="applied"})
            var problem=pending?Draft.handoffProblem(pending,context):"inventory"
            recoveryNotice=playbackResultError(problem)||qsTr("The display did not become available. Check its settings and try again.")
        }
        return false
    }
    function retryNewDisplay(){
        newDisplayChecks=0
        recoveryNotice=""
        return checkNewDisplay()
    }
    Timer {
        interval:500;repeat:true
        running:root.visible&&root.awaitingNewDisplay&&!root.renewalReview.length&&root.newDisplayChecks<root.maxNewDisplayChecks
        onTriggered:root.checkNewDisplay()
    }
    function recoveryContext(){
        if(!engine.setupPlaybackContext)return {error:"inventory"}
        return Draft.handoffContext(playbackExpected,copy(engine.setupPlaybackContext()))
    }
    function prepareRenewal(){
        if(!committed||step!==7||playbackHandoffComplete)return false
        if(awaitingNewDisplay)return retryNewDisplay()
        var context=recoveryContext()
        renewalReview=Draft.renewedOperations(playbackHandoffPlan,context)
        recoveryNotice=renewalReview.length?qsTr("Review the current display settings below before confirming."):
            context.error==="catalogue-conflict"?qsTr("Your wallpaper settings changed elsewhere. Close setup and check the remaining changes in Now Displaying."):
            qsTr("The remaining displays aren't ready. Reconnect them or check their settings in Now Displaying.")
        return renewalReview.length>0
    }
    function confirmRenewal(){
        if(!committed||step!==7||!renewalReview.length)return false
        var renewed=Draft.acceptRenewal(playbackHandoffPlan,renewalReview,recoveryContext())
        renewalReview=[]
        if(!renewed){recoveryNotice=qsTr("Playback changed again. Review the current settings before retrying.");return false}
        playbackHandoffPlan=renewed
        return attemptReviewedPlayback()
    }
    function resultLabel(id){
        var row=playbackExpected&&playbackExpected.displays&&playbackExpected.displays[id]
        return row?row.label:companionLabel(id)
    }
    function playbackResultError(code){
        switch(code){
        case "catalogue-conflict":return qsTr("Wallpaper settings changed outside this wizard.")
        case "inventory":return qsTr("Current rotation settings could not be read.")
        case "endpoint-unavailable":return qsTr("Display is disconnected or not ready for local rotation.")
        case "endpoint-review-required":return qsTr("Check the new display's rotation settings before continuing.")
        case "endpoint-changed":return qsTr("Display playback settings changed since review.")
        case "saved-group-conflict":return qsTr("Display belongs to an existing saved arrangement.")
        case "no-compatible-sets":return qsTr("No compatible scenes remain.")
        case "no-compatible-collection":return qsTr("The selected individual wallpaper set is no longer available.")
        case "collection-mapping":return qsTr("The new set could not be matched to its saved identity.")
        case "display-mapping":return qsTr("The new display could not be matched to its saved settings.")
        case "invalid-playback":return qsTr("These rotation choices could not be applied.")
        default:return code||""
        }
    }
    function reviewIssueLabel(code){
        switch(code){
        case "review-changed":return qsTr("Something changed since your review. Check your choices again.")
        case "catalogue-conflict":return qsTr("Your wallpaper settings changed outside this wizard. Reopen setup to check them.")
        case "inventory":return qsTr("Your wallpaper settings could not be read.")
        case "sources":return qsTr("Some wallpaper folders are not ready. Check the Sources page.")
        case "source-conflict":return qsTr("Your wallpaper folders changed outside this wizard. Reopen setup to check them.")
        case "registration":return qsTr("A new display needs to be checked again.")
        case "rename":return qsTr("Check that your renamed display is connected and has a name.")
        case "companion":return qsTr("A display in a selected scene is no longer available.")
        case "manual-scene":return qsTr("A manually created scene contains a wallpaper or display that is no longer available. Review Scenes & Sets.")
        case "draft-collection":return qsTr("A draft set needs attention. Check Scenes & Sets before applying.")
        case "playback":return qsTr("Check your selected displays and scenes on the Rotation page.")
        default:return qsTr("Review required.")
        }
    }
    function next(){
        if(step===3&&!multiIntent)multiIntent="independent"
        var position=stageIds.indexOf(step)
        if(position>=0&&position<stageIds.length-1)navigateTo(stageIds[position+1])
    }
    function back(){
        var position=stageIds.indexOf(step)
        if(position>0)navigateTo(stageIds[position-1])
    }
    onClosed:{
        registrationDialog.close();manualPicker.close();folderPreview.close();setNamingDialog.close();sceneSelectionMenu.close();discoverySelectionMenu.close();wizardSources.closeSourceBrowser()
        resetDemo();completionError="";applyController.cancel();pendingCataloguePlan=null;catalogueApplyResult=null;playbackHandoffPlan=null;playbackExpected=null;renewalReview=[];recoveryNotice="";catalogueApplyError="";reviewSnapshot=null;reviewIssues=[];catalogueSnapshot=({});resetPlayback();clearCompanions();resetManualScenes();scanStarted=false;savedSets=({});liveEndpoints=[];folders=({});originalFolders=({});displays=[];registered=({});displayNames=({});registrations=[];displayNotice="";step=0;visitedPages=[0];routeMonitorCount=-1;inventoryError=""
        if(completedDestinationPending){completedDestinationPending=false;destinationRequested(0)}
    }
    QQC.Dialog {
        id:registrationDialog
        objectName:"wizardNameDisplayDialog"
        parent:root.contentItem
        anchors.centerIn:parent
        modal:true
        width:Math.min(root.width-48,470)
        title:qsTr("Name This Display")
        property var targetRow:({})
        // Hardware identity remains preferred; a unique connector is the
        // automatic fallback. Ambiguous or stale rows still fail validation.
        readonly property bool canSave:!!Draft.registration(targetRow,registrationName.text,true)
        function saveName(){
            if(!canSave)return
            if(root.stageRegistration(targetRow,registrationName.text,true))close()
            else {root.displayNotice=qsTr("The display changed. Refresh and review its identity.");close()}
        }
        background:ArcaneAmbient {radius:8;border.color:Native.Appearance.colors.border}
        onOpened:{registrationName.forceActiveFocus();registrationName.selectAll()}
        contentItem:ColumnLayout {
            spacing:10
            QQC.Label {text:registrationDialog.targetRow.connector||"";font.bold:true;color:Native.Appearance.colors.muted}
            ArcaneTextField {id:registrationName;objectName:"wizardDisplayNameField";Layout.fillWidth:true;placeholderText:qsTr("Display Name");onAccepted:registrationDialog.saveName()}
            RowLayout {
                Layout.fillWidth:true
                Item {Layout.fillWidth:true}
                ArcaneButton {objectName:"wizardCancelDisplayName";text:qsTr("Cancel");onClicked:registrationDialog.close()}
                ArcaneButton {
                    objectName:"wizardSaveDisplayName";text:qsTr("Save Name");highlighted:true
                    enabled:registrationDialog.canSave
                    onClicked:registrationDialog.saveName()
                }
            }
        }
    }
    QQC.Dialog {
        id:setNamingDialog
        objectName:"wizardSetNamingDialog"
        parent:root.contentItem;anchors.centerIn:parent
        width:Math.min(root.width-48,420);modal:true
        title:qsTr("Name Set")
        background:ArcaneAmbient {radius:8;border.color:Native.Appearance.colors.border}
        onOpened:{setNamingField.forceActiveFocus();setNamingField.selectAll()}
        contentItem:ColumnLayout {
            spacing:10
            QQC.Label {text:qsTr("Choose a name for your selected artwork.");Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.muted}
            ArcaneTextField {id:setNamingField;objectName:"wizardSetName";Layout.fillWidth:true;placeholderText:qsTr("Set Name");onAccepted:root.confirmSetNaming()}
            QQC.Label {visible:!!root.setNotice;text:root.setNotice;Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.warning}
            RowLayout {
                Layout.fillWidth:true
                Item {Layout.fillWidth:true}
                ArcaneButton {objectName:"wizardCancelSetName";text:qsTr("Cancel");onClicked:setNamingDialog.close()}
                ArcaneButton {objectName:"wizardConfirmSetName";text:qsTr("Create Set");highlighted:true;enabled:root.canNameSet&&!!setNamingField.text.trim();onClicked:root.confirmSetNaming()}
            }
        }
    }
    QQC.Menu {
        id:discoverySelectionMenu;objectName:"wizardDiscoverySelectionMenu"
        parent:companionList
        QQC.MenuItem {
            objectName:"wizardSelectAllReady";text:qsTr("Select All Ready")
            enabled:root.proposals.some(function(p){return p.status==="ready"&&root.approved.indexOf(p.id)<0&&!root.manualScenes.some(function(s){return root.sceneSignature(s.members)===root.sceneSignature(p.members)})})
            onTriggered:root.selectAllReadyScenes()
        }
        QQC.MenuItem {objectName:"wizardDeselectAll";text:qsTr("Deselect All");enabled:root.approved.length>0;onTriggered:root.approved=[]}
    }
    QQC.Menu {
        id:sceneSelectionMenu;objectName:"wizardSceneSelectionMenu"
        parent:setSceneGallery
        QQC.MenuItem {objectName:"wizardSelectSetScenes";text:qsTr("Select All");enabled:root.setSceneRefs.length<root.sceneOptions.length;onTriggered:root.setSceneRefs=root.sceneOptions.map(function(s){return s.key})}
        QQC.MenuItem {objectName:"wizardDeselectSetScenes";text:qsTr("Deselect All");enabled:root.setSceneRefs.length>0;onTriggered:root.setSceneRefs=[]}
        QQC.MenuSeparator {}
        QQC.MenuItem {text:qsTr("Name Set…");enabled:root.canNameSet;onTriggered:root.openSetNaming()}
    }
    QQC.Dialog {
        id:folderPreview
        property var urls:[]
        z:100
        parent:root.contentItem;anchors.centerIn:parent
        width:Math.min(620,parent.width-24);height:Math.min(420,parent.height-24)
        modal:true;standardButtons:QQC.Dialog.Close
        background:ArcaneAmbient {radius:8;border.color:Native.Appearance.colors.border}
        contentItem:GridView {
            clip:true;model:folderPreview.urls;cellWidth:150;cellHeight:105
            delegate:Image {
                required property string modelData
                width:142;height:97;source:modelData;fillMode:Image.PreserveAspectFit;asynchronous:true
                sourceSize.width:284;sourceSize.height:194
            }
            QQC.ScrollBar.vertical:QQC.ScrollBar {}
        }
    }
    contentItem:RowLayout {
        spacing:16
        Rectangle {
            Layout.preferredWidth:root.width<760?132:172;Layout.fillHeight:true;color:Native.Appearance.colors.panel;radius:8
            ColumnLayout {
                anchors.fill:parent;anchors.margins:12;spacing:8
                QQC.Label {text:qsTr("ARCANE");color:root.accent;font.bold:true;font.pixelSize:20}
                QQC.Label {text:qsTr("WALLPAPER ENGINE");color:Native.Appearance.colors.text;font.pixelSize:11;font.bold:true;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                QQC.Label {text:qsTr("Setup Wizard");color:Native.Appearance.colors.muted}
                Repeater {
                    id:sectionRepeater
                    model:root.stages
                    delegate:ArcaneButton {
                        id:sectionCard
                        required property int index
                        required property string modelData
                        Layout.fillWidth:true;implicitHeight:38
                        text:modelData
                        readonly property int pageId:root.stageIds[index]
                        enabled:root.canVisit(pageId)
                        hoverEnabled:true
                        Accessible.name:qsTr("Go to %1").arg(modelData)
                        onClicked:root.visitSection(pageId)
                        background:Rectangle {
                            radius:5
                            color:root.step===sectionCard.pageId?Native.Appearance.colors.selection:sectionCard.hovered&&sectionCard.enabled?Native.Appearance.colors.hover:"transparent"
                            border.width:sectionCard.activeFocus||root.step===sectionCard.pageId?1:0;border.color:sectionCard.activeFocus?root.accent:Native.Appearance.colors.border
                        }
                        contentItem:RowLayout {
                            spacing:5
                            QQC.Label {text:sectionCard.index<root.stagePosition?"✓":String(sectionCard.index+1);color:sectionCard.index<root.stagePosition?Native.Appearance.colors.success:root.accent;font.bold:true}
                            QQC.Label {text:sectionCard.modelData;color:root.step===sectionCard.pageId?Native.Appearance.colors.text:root.visitedPages.indexOf(sectionCard.pageId)>=0?Native.Appearance.colors.muted:Native.Appearance.colors.disabled;Layout.fillWidth:true;wrapMode:Text.WordWrap;maximumLineCount:2;elide:Text.ElideRight}
                        }
                    }
                }
                Item {Layout.fillHeight:true}
            }
        }
        ColumnLayout {
            Layout.fillWidth:true;Layout.fillHeight:true;spacing:10
            QQC.Label {text:root.stageTitles[root.step];font.pixelSize:25;font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true}
            QQC.ProgressBar {
                id:progress
                from:0;to:root.stages.length;value:(root.step===7?root.stages.length:Math.max(1,root.stagePosition+1));Layout.fillWidth:true;Layout.preferredHeight:6;padding:0
                Accessible.name:qsTr("Setup progress: step %1 of %2").arg((root.step===7?root.stages.length:Math.max(1,root.stagePosition+1))).arg(root.stages.length)
                background:Rectangle {implicitHeight:5;radius:2.5;color:Native.Appearance.colors.border}
                contentItem:Item {
                    Rectangle {width:progress.visualPosition*parent.width;height:parent.height;radius:2.5;color:root.accent}
                }
            }
            QQC.Label {visible:!!root.inventoryError;text:root.inventoryError;color:Native.Appearance.colors.danger;wrapMode:Text.WordWrap;Layout.fillWidth:true}
            StackLayout {
                currentIndex:manualPicker.selecting?10:root.step;Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumHeight:0;Layout.minimumWidth:0;clip:true
                ColumnLayout {
                    spacing:10
                    QQC.Label {text:root.firstRun?qsTr("Make Your Desktop Yours"):qsTr("Review Your Existing Setup");font.pixelSize:20;color:root.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:root.singleDisplayRoute?qsTr("Choose your wallpaper source folders, then decide how you wish to display your wallpapers."):qsTr("Choose your wallpaper source folders, then decide how you wish to display your wallpapers across your monitors.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    Rectangle {
                        Layout.fillWidth:true;implicitHeight:welcomeFeatures.implicitHeight+24;radius:8;color:Native.Appearance.colors.panel
                        ColumnLayout {
                            id:welcomeFeatures;anchors.fill:parent;anchors.margins:12;spacing:12
                            Repeater {
                                model:[{glyph:"sources",title:qsTr("Bring Your Artwork"),detail:qsTr("Choose folders for your wallpaper library.")},
                                    {glyph:"displays",title:qsTr("Make It Fit"),detail:qsTr("Recognise and name your displays.")},
                                    {glyph:"sets",title:qsTr("Bring Your Displays Together"),detail:qsTr("Group wallpapers into scenes that change together.")},
                                    {glyph:"playing",title:qsTr("Make It Yours"),detail:qsTr("Choose how often your wallpapers change.")}].filter(function(row){return !root.singleDisplayRoute||row.glyph!=="sets"})
                                delegate:RowLayout {
                                    required property var modelData
                                    Layout.fillWidth:true
                                    ArcaneGlyph {glyph:modelData.glyph;color:root.accent;Layout.preferredWidth:30;Layout.preferredHeight:30;Accessible.ignored:true}
                                    ColumnLayout {
                                        Layout.fillWidth:true;spacing:2
                                        QQC.Label {text:modelData.title;font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                                        QQC.Label {text:modelData.detail;color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                                    }
                                }
                            }
                        }
                    }
                    ArcaneButton {visible:!root.firstRun;text:qsTr("Review Current Settings");enabled:!root.inventoryError;onClicked:root.navigateTo(5)}
                    Item {Layout.fillHeight:true}
                }
                ColumnLayout {
                    RowLayout {
                        Layout.fillWidth:true
                        QQC.Label {text:root.displays.length===0?qsTr("No displays found yet"):root.readyDisplayCount===root.displays.length?"✓ "+root.readyDisplayText(root.readyDisplayCount):qsTr("%1 found · %2 ready").arg(root.displays.length).arg(root.readyDisplayCount);color:root.displays.length&&root.readyDisplayCount===root.displays.length?Native.Appearance.colors.success:Native.Appearance.colors.warning;font.bold:true;font.pixelSize:16;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                        ArcaneToolButton {
                            id:refreshDisplaysButton
                            text:qsTr("Refresh Displays");display:QQC.AbstractButton.IconOnly;Accessible.name:text
                            Layout.preferredWidth:34;Layout.preferredHeight:34
                            contentItem:ArcaneGlyph {glyph:"refresh";color:Native.Appearance.colors.accentText}
                            QQC.ToolTip {parent:refreshDisplaysButton;z:10000;visible:refreshDisplaysButton.hovered;delay:500;text:refreshDisplaysButton.text}
                            onClicked:{discovery.refresh();root.refreshDisplays()}
                        }
                    }
                    QQC.Label {text:qsTr("Select a display to name or identify it.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    DesktopLayoutPreview {
                        objectName:"wizardDisplayPreview"
                        Layout.fillWidth:true;Layout.preferredHeight:Math.max(120,Math.min(180,root.height*0.24))
                        heading:qsTr("Detected Desktop Arrangement");flat:true;showResolution:true
                        showCropHint:false;interactive:true;identifyActions:true
                        selectedId:root.inspectedDisplay?root.inspectedDisplay.id:""
                        displays:root.previewDisplays
                        onDisplaySelected:function(id){root.inspectedDisplayId=id}
                        onIdentifyRequested:function(id){root.identifyPreview(id)}
                    }
                    ColumnLayout {
                        id:selectedDisplayPanel
                        objectName:"wizardSelectedDisplay"
                        visible:!!root.inspectedDisplay;Layout.fillWidth:true;spacing:8
                        readonly property var row:root.inspectedDisplay||({})
                        readonly property var original:root.inspectedDisplay?root.displayForPreview(root.inspectedDisplay.id):null
                        readonly property bool ready:row.status==="matched"&&!!row.uniqueConnector
                        RowLayout {
                            Layout.fillWidth:true
                            QQC.Label {text:selectedDisplayPanel.row.label||"";font.pixelSize:18;font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true;elide:Text.ElideRight}
                            QQC.Label {text:selectedDisplayPanel.ready?qsTr("Ready"):root.inspectedRegistration?qsTr("Ready to add"):qsTr("Needs setup");color:selectedDisplayPanel.ready||root.inspectedRegistration?Native.Appearance.colors.success:Native.Appearance.colors.warning}
                        }
                        QQC.Label {visible:selectedDisplayPanel.ready;text:qsTr("Display Name");color:Native.Appearance.colors.muted}
                        ArcaneTextField {
                            objectName:"wizardDisplayName"
                            visible:selectedDisplayPanel.ready;Layout.fillWidth:true
                            text:root.displayNames[selectedDisplayPanel.row.displayId]||selectedDisplayPanel.row.label||""
                            onEditingFinished:root.renameDraft(selectedDisplayPanel.row.displayId,text)
                        }
                        GridLayout {
                            id:displayFacts
                            property var row:selectedDisplayPanel.row
                            columns:2;Layout.fillWidth:true;columnSpacing:20;rowSpacing:8
                            Repeater {
                                model:[qsTr("Connection"),qsTr("Resolution"),qsTr("Aspect ratio"),qsTr("Role")]
                                delegate:ColumnLayout {
                                    required property string modelData
                                    required property int index
                                    Layout.fillWidth:true;Layout.preferredWidth:1;spacing:2
                                    QQC.Label {text:modelData;color:Native.Appearance.colors.muted}
                                    QQC.Label {
                                        text:[displayFacts.row.connector||qsTr("Unknown"),
                                            displayFacts.row.width?displayFacts.row.width+" × "+displayFacts.row.height:"—",
                                            displayFacts.row.width?LibraryLayout.exactRatio(displayFacts.row.width,displayFacts.row.height):"—",
                                            displayFacts.row.primary?qsTr("Primary"):qsTr("Secondary")][index]
                                        color:Native.Appearance.colors.text;Layout.fillWidth:true;elide:Text.ElideRight
                                    }
                                }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth:true
                            ArcaneButton {
                                text:qsTr("Name Display…");visible:!selectedDisplayPanel.ready
                                enabled:!!selectedDisplayPanel.original&&!!Draft.registration(selectedDisplayPanel.original,"preview",true)
                                onClicked:root.requestRegistration(selectedDisplayPanel.original)
                            }
                            ArcaneButton {text:qsTr("Undo Setup");visible:!!root.inspectedRegistration;onClicked:root.removeRegistration(root.inspectedRegistration.connector)}
                            ArcaneButton {text:qsTr("Identify");visible:!!selectedDisplayPanel.row.uniqueConnector&&!selectedDisplayPanel.row.positioned;onClicked:root.identifyPreview(selectedDisplayPanel.row.id)}
                        }
                    }
                    Item {Layout.fillHeight:true}
                    QQC.Label {visible:root.registrations.length>0;text:qsTr("Displays to add: %1").arg(root.registrations.map(function(r){return r.label+" ("+r.connector+")"}).join(", "));color:root.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:root.staleRegistrations.length>0;text:qsTr("Some displays have changed or disconnected. Refresh and check them before continuing.");color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:!!root.displayNotice;text:root.displayNotice;color:Native.Appearance.colors.danger;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                }
                ColumnLayout {
                    QQC.Label {visible:Object.keys(root.originalFolders).length>0;text:qsTr("Your existing source folders are available to review.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:qsTr("Choose your wallpaper folders.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    LibraryFoldersPage {
                        id:wizardSources
                        objectName:"wizardSources"
                        Layout.fillWidth:true;Layout.fillHeight:true
                        engine:root.engine;embedded:true;draftMode:true
                        folders:root.folders;committed:root.originalFolders;managed:root.existingManaged
                        draftScanner:root.wizardScanner;draftIndex:root.wizardIndex
                        onDraftAdd:function(url){if(!root.addFolder(url))wizardSources.setNotice(qsTr("Choose a new local folder."),true);else wizardSources.setNotice("",false)}
                        onDraftEdit:function(path,key,value){root.changeFolder(path,key,value)}
                        onDraftRemove:function(path){root.removeFolder(path)}
                        onBrowseSource:function(path,urls){folderPreview.urls=Array.prototype.slice.call(urls||[]);folderPreview.title=path;folderPreview.open()}
                    }
                    QQC.Label {visible:root.sourceIssues.length>0;text:qsTr("Some enabled folders are unavailable. Reconnect, disable or remove them.");color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:index.indexing;text:qsTr("Reading wallpaper sizes…");color:Native.Appearance.colors.muted;Layout.fillWidth:true}
                }
                ColumnLayout {
                    spacing:12
                    QQC.Label {text:qsTr("How Would You Like Your Wallpapers to Change?");font.pixelSize:18;color:root.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    RowLayout {
                        Layout.fillWidth:true;spacing:10
                        Repeater {
                            id:modeRepeater
                            model:[{key:"independent",name:qsTr("Single Monitor"),description:qsTr("Each monitor plays its own selection of wallpapers, with independent rotation intervals and playback controls.")},{key:"together",name:qsTr("Multi-Monitor"),description:qsTr("Group wallpapers into scenes that display across multiple monitors and change together. They do not have to match visually.")}]
                            delegate:ArcaneButton {
                                id:modeOption
                                required property var modelData
                                objectName:"wizardMode_"+modelData.key
                                Layout.fillWidth:true;Layout.preferredWidth:1;Layout.preferredHeight:250
                                checkable:true;checked:root.multiIntent===modelData.key||(!root.multiIntent&&modelData.key==="independent")
                                text:modelData.name;Accessible.description:modelData.description
                                onClicked:root.multiIntent=modelData.key
                                contentItem:ColumnLayout {
                                    spacing:8
                                    Canvas {
                                        Layout.fillWidth:true;Layout.preferredHeight:115
                                        onWidthChanged:requestPaint()
                                        onHeightChanged:requestPaint()
                                        Accessible.ignored:true
                                        onPaint:{
                                            var ctx=getContext("2d");ctx.reset()
                                            var k=Math.min(width/260,height/112)
                                            ctx.save();ctx.translate((width-260*k)/2,(height-112*k)/2);ctx.scale(k,k)
                                            var sync=modeOption.modelData.key==="together"
                                            function screen(x,w,different){
                                                ctx.fillStyle=different?"#31566c":"#76538e";ctx.fillRect(x,8,w,66)
                                                ctx.fillStyle=different?"#c9e4ee":"#f0d9f7";ctx.beginPath();ctx.arc(x+w*.72,25,9,0,2*Math.PI);ctx.fill()
                                                ctx.fillStyle=different?"#203444":"#30223f";ctx.beginPath();ctx.moveTo(x,74);ctx.lineTo(x+w*.32,42);ctx.lineTo(x+w*.54,61);ctx.lineTo(x+w*.83,39);ctx.lineTo(x+w,74);ctx.closePath();ctx.fill()
                                                ctx.strokeStyle="#b8acc8";ctx.lineWidth=2;ctx.strokeRect(x,8,w,66);ctx.beginPath();ctx.moveTo(x+w/2,74);ctx.lineTo(x+w/2,87);ctx.moveTo(x+w/2-15,87);ctx.lineTo(x+w/2+15,87);ctx.stroke()
                                            }
                                            screen(4,142,false);screen(154,102,!sync)
                                            ctx.strokeStyle="#b99adf";ctx.lineWidth=2
                                            ctx.beginPath()
                                            if(sync){ctx.moveTo(75,94);ctx.lineTo(75,103);ctx.lineTo(205,103);ctx.lineTo(205,94)}
                                            else{
                                                function rotation(x,y){ctx.moveTo(x+7,y);ctx.arc(x,y,7,0,Math.PI*1.75);ctx.moveTo(x+5,y-5);ctx.lineTo(x+8,y-5);ctx.lineTo(x+8,y-9)}
                                                rotation(136,65);rotation(246,65)
                                            }
                                            ctx.stroke();ctx.restore()
                                        }
                                    }
                                    QQC.Label {text:modeOption.modelData.name;font.pixelSize:18;font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter}
                                    QQC.Label {text:modeOption.modelData.description;color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                                    Item {Layout.fillHeight:true}
                                }
                            }
                        }
                    }
                    QQC.Label {text:qsTr("You can switch between these modes at any time after setup.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    Item {Layout.fillHeight:true}
                }
                ColumnLayout {
                    spacing:8
                    QQC.Label {text:qsTr("What Is a Scene?");font.pixelSize:18;color:root.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    RowLayout {
                        Layout.fillWidth:true;spacing:12
                        ArcaneGlyph {glyph:"sets";color:root.accent;Layout.preferredWidth:48;Layout.preferredHeight:48}
                        QQC.Label {text:qsTr("A scene groups wallpapers across monitors so they change together. Each monitor has its own wallpaper, and the images do not need to match. Choose a wallpaper for each monitor and give the scene a name.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    }
                    QQC.ScrollView {
                        id:manualScroll
                        Layout.fillWidth:true;Layout.fillHeight:true;clip:true
                        contentWidth:availableWidth;QQC.ScrollBar.horizontal.policy:QQC.ScrollBar.AlwaysOff
                        ColumnLayout {
                            width:manualScroll.availableWidth;spacing:8
                            QQC.Label {text:qsTr("New Scene");font.bold:true;color:Native.Appearance.colors.text}
                            ArcaneTextField {objectName:"wizardManualSceneName";Layout.fillWidth:true;placeholderText:qsTr("Scene Name");text:root.manualName;onTextEdited:root.manualName=text}
                            Repeater {
                                id:manualRepeater
                                model:root.companionDisplays
                                delegate:Rectangle {
                                    id:manualCard
                                    property alias chooseButton:manualChoose
                                    required property var modelData
                                    Layout.fillWidth:true;implicitHeight:74;radius:6;color:Native.Appearance.colors.panel
                                    RowLayout {
                                        anchors.fill:parent;anchors.margins:6;spacing:8
                                        Rectangle {
                                            Layout.preferredWidth:116;Layout.fillHeight:true;color:Native.Appearance.colors.raised;radius:4;clip:true
                                            ArcaneGlyph {anchors.centerIn:parent;width:32;height:32;glyph:"displays";color:Native.Appearance.colors.muted;visible:!root.manualMembers[manualCard.modelData.id]}
                                            ArcanePreview {anchors.fill:parent;anchors.margins:2;originalSource:root.manualMembers[manualCard.modelData.id]||"";fillMode:Image.PreserveAspectFit;asynchronous:true;previewEdge:240;visible:!!root.manualMembers[manualCard.modelData.id]}
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth:true
                                            QQC.Label {text:manualCard.modelData.label;Layout.fillWidth:true;color:Native.Appearance.colors.text;font.bold:true;elide:Text.ElideRight}
                                            QQC.Label {text:root.manualMembers[manualCard.modelData.id]?root.manualMembers[manualCard.modelData.id].split("/").pop():qsTr("No wallpaper selected");Layout.fillWidth:true;color:Native.Appearance.colors.muted;elide:Text.ElideMiddle}
                                        }
                                        ArcaneButton {id:manualChoose;objectName:"wizardChooseScene_"+manualCard.modelData.id;text:qsTr("Choose Wallpaper…");enabled:root.sourceReady&&root.reviewedUrls.length>0;onClicked:manualPicker.openSingle(manualCard.modelData.id)}
                                        ArcaneToolButton {text:qsTr("Clear");display:QQC.AbstractButton.IconOnly;visible:!!root.manualMembers[manualCard.modelData.id];contentItem:ArcaneGlyph {glyph:"cancel";color:root.accent}
                                            onClicked:root.clearManualWallpaper(manualCard.modelData.id)}
                                    }
                                }
                            }
                            QQC.Label {visible:!!root.manualNotice;text:root.manualNotice;Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.warning}
                            ArcaneButton {objectName:"wizardAddManualScene";text:qsTr("Add Scene");highlighted:true;enabled:!root.manualSceneProblem(root.manualName,root.manualMembers);onClicked:root.addManualScene()}
                            ArcaneButton {visible:root.chosenSets.length>0;text:(root.manualSceneListExpanded?"▾ ":"▸ ")+qsTr("Scenes to Save (%1)").arg(root.chosenSets.length);Layout.fillWidth:true;onClicked:root.manualSceneListExpanded=!root.manualSceneListExpanded}
                            Repeater {
                                model:root.manualSceneListExpanded?root.chosenSets:[]
                                delegate:RowLayout {
                                    required property var modelData
                                    required property int index
                                    Layout.fillWidth:true
                                    QQC.Label {text:modelData.name;Layout.fillWidth:true;elide:Text.ElideRight;color:Native.Appearance.colors.text}
                                    QQC.Label {text:qsTr("%1 displays").arg(Object.keys(modelData.members).length);color:Native.Appearance.colors.muted}
                                    ArcaneToolButton {
                                        text:qsTr("Remove Draft Scene");display:QQC.AbstractButton.IconOnly
                                        visible:index>=root.discoveredScenes.length
                                        contentItem:ArcaneGlyph {glyph:"cancel";color:root.accent}
                                        onClicked:root.removeManualScene(index-root.discoveredScenes.length)
                                    }
                                }
                            }
                        }
                    }
                }
                StackLayout {
                    currentIndex:root.singleDisplayRoute?0:1
                    ColumnLayout {
                        objectName:"wizardSingleRotation"
                        spacing:10
                        QQC.Label {visible:root.singleChoice!=="keep";text:qsTr("How Often Should Your Wallpaper Change?");font.pixelSize:18;color:root.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                        Item {
                            visible:root.singleChoice!=="keep";Layout.fillWidth:true;Layout.preferredHeight:width>=470?90:132
                            ClockDurationEditor {id:singleDuration;objectName:"wizardSingleInterval";anchors.fill:parent;onEdited:function(value){root.playbackSeconds=value}}
                        }
                        RowLayout {
                            visible:root.singleChoice!=="keep";Layout.fillWidth:true
                            QQC.Label {text:qsTr("Display Order");font.bold:true;color:Native.Appearance.colors.text}
                            ArcaneComboBox {
                                objectName:"wizardSingleOrder";Layout.fillWidth:true
                                model:[qsTr("Shuffle"),qsTr("Sequential (Filename)")]
                                currentIndex:root.singleOrder==="filename"?1:0
                                onActivated:function(i){root.singleOrder=i===1?"filename":"shuffle"}
                            }
                        }
                        QQC.Label {visible:root.singleChoice==="all"&&root.singleSetNeeded;text:qsTr("Arcane will create an All wallpapers set linked to your selected folders, so new wallpapers can be included automatically.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                        QQC.Label {visible:root.singleChoice!=="keep"&&root.sourceReady&&root.reviewedUrls.length===0;text:qsTr("No wallpapers were found. Add a folder or choose to configure rotation later.");color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                        QQC.Label {visible:root.singleChoice==="choose"&&root.sourceReady&&root.reviewedUrls.length>0&&!root.singlePlaybackValid();text:qsTr("Enter a set name and select at least one wallpaper to continue.");color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                        Item {Layout.fillHeight:true}
                    }
                    ColumnLayout {
                    Layout.minimumHeight:0;Layout.minimumWidth:0
                    QQC.ScrollView {
                    id:rotationScroll;objectName:"wizardRotationScroll";clip:true
                    Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumHeight:0;Layout.minimumWidth:0
                    contentWidth:availableWidth;QQC.ScrollBar.horizontal.policy:QQC.ScrollBar.AlwaysOff
                    rightPadding:QQC.ScrollBar.vertical.visible?QQC.ScrollBar.vertical.implicitWidth+4:0
                    ColumnLayout {
                    width:rotationScroll.availableWidth
                    QQC.Label {text:qsTr("Wallpaper Rotation");font.pixelSize:18;color:root.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    Rectangle {
                        visible:!root.advancedRotation&&root.playbackMode!=="keep"
                        Layout.fillWidth:true;implicitHeight:simpleSummary.implicitHeight+24;radius:6;color:Native.Appearance.colors.panel
                        ColumnLayout {
                            id:simpleSummary;anchors.fill:parent;anchors.margins:12
                            QQC.Label {text:root.playbackMode==="sync"?qsTr("Synchronised Rotation"):qsTr("Independent Rotation");font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true}
                            RowLayout {
                                Layout.fillWidth:true
                                Repeater {
                                    model:root.playbackTargets.filter(function(row){return root.playbackIds.indexOf(row.id)>=0})
                                    delegate:ColumnLayout {
                                        required property var modelData
                                        Layout.fillWidth:true;Layout.preferredWidth:1
                                        ArcaneGlyph {glyph:"displays";color:root.accent;Layout.alignment:Qt.AlignHCenter;Layout.preferredWidth:56;Layout.preferredHeight:42}
                                        QQC.Label {text:modelData.label;Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight;color:Native.Appearance.colors.text}
                                    }
                                }
                            }
                            QQC.Label {text:root.playbackMode==="sync"?qsTr("These displays will change together."):qsTr("These displays will change independently.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                        }
                    }
                    QQC.Label {visible:!root.advancedRotation&&root.playbackMode==="keep"&&!root.plannedRotations.length;text:root.freshPlaybackSetup?qsTr("Automatic wallpaper changes will not start until you configure rotation."):qsTr("Your existing playback settings will be kept.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    ArcaneButton {objectName:"wizardConfigureSimpleRotation";visible:!root.advancedRotation&&root.playbackMode==="keep"&&!root.plannedRotations.length;text:qsTr("Configure Rotation");enabled:root.availablePlaybackTargets.length>0;onClicked:root.configureSimpleRotation()}
                    QQC.ButtonGroup {id:playbackChoice}
                    Repeater {
                        id:playbackRepeater
                        model:[{key:"independent",title:qsTr("Independent Rotation"),detail:qsTr("Each display changes its own wallpapers without affecting other displays. Choose a set and interval for a display or several displays, then add more rotation choices for other displays.")},
                            {key:"sync",title:qsTr("Synchronised Rotation"),detail:qsTr("Selected displays share a scene set and interval. Other displays can still rotate independently or form a separate arrangement.")},
                            {key:"keep",title:qsTr("Keep My Current Settings"),detail:qsTr("Leave displays without a new rotation choice unchanged.")}]
                        delegate:QQC.RadioButton {
                            id:modeCard
                            required property var modelData
                            objectName:"wizardPlayback_"+modelData.key
                            visible:root.advancedRotation
                            Layout.fillWidth:true;leftPadding:40;rightPadding:12;topPadding:8;bottomPadding:8
                            text:modelData.key==="keep"&&root.plannedRotations.length?qsTr("No More Rotation Changes"):modelData.key==="keep"&&root.freshPlaybackSetup?qsTr("Configure Rotation Later"):modelData.title;checked:root.playbackMode===modelData.key
                            QQC.ButtonGroup.group:playbackChoice
                            Accessible.description:modelData.detail
                            onClicked:root.setPlaybackMode(modelData.key)
                            background:Rectangle {radius:6;color:modeCard.checked?Native.Appearance.colors.selection:Native.Appearance.colors.panel;border.color:modeCard.checked||modeCard.activeFocus?root.accent:Native.Appearance.colors.border;border.width:modeCard.activeFocus?2:1}
                            // Native styles position their indicator using leftPadding,
                            // which overlaps the custom content. Own the geometry.
                            indicator:Rectangle {
                                x:12;y:Math.round((modeCard.height-height)/2)
                                implicitWidth:16;implicitHeight:16;width:16;height:16;radius:8
                                color:"transparent";border.width:1.5;border.color:modeCard.checked?root.accent:Native.Appearance.colors.muted
                                Rectangle {
                                    anchors.centerIn:parent;width:8;height:8;radius:4
                                    visible:modeCard.checked;color:root.accent
                                }
                            }
                            contentItem:RowLayout {
                                spacing:12
                                Item {
                                    visible:modeCard.modelData.key!=="keep"
                                    Layout.preferredWidth:92;Layout.preferredHeight:44
                                    readonly property bool linked:modeCard.modelData.key==="sync"
                                    Rectangle {
                                        x:2;y:3;width:49;height:26;radius:3
                                        color:parent.linked?Native.Appearance.colors.selection:Native.Appearance.colors.raised
                                        border.color:root.accent
                                        Rectangle {anchors.horizontalCenter:parent.horizontalCenter;y:parent.height;width:3;height:5;color:root.accent}
                                        Rectangle {anchors.horizontalCenter:parent.horizontalCenter;y:parent.height+5;width:18;height:2;color:root.accent}
                                    }
                                    Rectangle {
                                        x:58;y:7;width:32;height:22;radius:3
                                        color:parent.linked?Native.Appearance.colors.selection:Native.Appearance.colors.panel
                                        border.color:parent.linked?root.accent:Native.Appearance.colors.muted
                                        Rectangle {anchors.horizontalCenter:parent.horizontalCenter;y:parent.height;width:3;height:5;color:parent.border.color}
                                        Rectangle {anchors.horizontalCenter:parent.horizontalCenter;y:parent.height+5;width:14;height:2;color:parent.border.color}
                                    }
                                    Rectangle {visible:parent.linked;x:49;y:16;width:11;height:2;color:root.accent}
                                }
                                ColumnLayout {
                                    Layout.fillWidth:true;spacing:2
                                    QQC.Label {text:modeCard.text;font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                                    QQC.Label {text:modeCard.modelData.detail;color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                                }
                            }
                        }
                    }
                    QQC.Label {visible:root.advancedRotation&&root.playbackMode!=="keep";text:qsTr("Choose available displays for this rotation. Add another rotation to configure remaining displays separately.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    ArcaneButton {objectName:"wizardSelectAllDisplays";visible:root.advancedRotation&&root.playbackMode!=="keep"&&root.availablePlaybackTargets.length>1;text:qsTr("Select All");enabled:root.playbackIds.length<root.availablePlaybackTargets.length;onClicked:root.playbackIds=root.availablePlaybackTargets.map(function(row){return row.id})}
                    ListView {
                        id:playbackList;visible:root.advancedRotation&&root.playbackMode!=="keep";Layout.fillWidth:true;Layout.preferredHeight:Math.min(contentHeight,Math.max(90,root.height*0.25));Layout.minimumHeight:Math.min(contentHeight,90);clip:true;spacing:4
                        model:root.availablePlaybackTargets
                        QQC.ScrollBar.vertical:QQC.ScrollBar {}
                        delegate:ArcaneCheckBox {
                            required property var modelData
                            width:Math.max(1,playbackList.width-12)
                            text:modelData.label+(modelData.id.indexOf("draft:")===0?qsTr(" (new display)"):"")
                            checked:root.playbackIds.indexOf(modelData.id)>=0
                            onToggled:root.togglePlaybackTarget(modelData.id,checked)
                        }
                    }
                    RowLayout {
                        visible:root.playbackMode!=="keep";Layout.fillWidth:true
                        QQC.Label {text:qsTr("Wallpaper Set");font.bold:true;color:Native.Appearance.colors.text}
                        QQC.ComboBox {
                            id:rotationSetChoice
                            objectName:"wizardRotationSet"
                            Layout.fillWidth:true
                            model:[{id:"",name:root.playbackMode==="sync"?qsTr("All Compatible Scenes"):qsTr("Keep Current Source")}].concat(root.selectableRotationCollections)
                            textRole:"name";valueRole:"id"
                            currentIndex:Math.max(0,root.selectableRotationCollections.findIndex(function(c){return c.id===root.playbackCollectionId})+1)
                            onActivated:function(i){root.playbackCollectionId=i>0?root.selectableRotationCollections[i-1].id:""}
                        }
                    }
                    QQC.Label {visible:!!root.playbackCollectionId&&!root.selectableRotationCollections.some(function(c){return c.id===root.playbackCollectionId});text:qsTr("The previously selected set is not compatible. Choose another set.");color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    RowLayout {
                        visible:root.playbackMode!=="keep";Layout.fillWidth:true
                        QQC.Label {text:qsTr("Change Every");font.bold:true;color:Native.Appearance.colors.text}
                        Item {
                            Layout.fillWidth:true;Layout.minimumWidth:220
                            Layout.preferredHeight:width>=470?90:132
                            ClockDurationEditor {id:duration;objectName:"wizardIntervalEditor";anchors.fill:parent;onEdited:function(value){root.playbackSeconds=value}}
                        }
                        Item {Layout.fillWidth:true}
                    }
                    QQC.Label {visible:root.advancedRotation&&root.playbackMode==="independent";text:qsTr("Selected displays use this interval independently. Add a separate rotation for a different interval. Paused displays stay paused.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:root.playbackMode==="sync"&&root.playbackIds.length>=2&&root.matchingSets.length===0;text:qsTr("No compatible scenes are available for this arrangement.");color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:!root.playbackValid;text:root.playbackMode==="sync"&&root.playbackIds.length<2?qsTr("Choose at least two displays for synchronised rotation."):qsTr("Choose a compatible set, displays and interval. Use Advanced Rotation Options to adjust the arrangement.");color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:root.freshPlaybackSetup&&root.rotationDraft().mode==="keep";text:qsTr("No wallpaper will start automatically. Choose a rotation above, or continue to configure it later.");color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    RowLayout {
                        visible:root.advancedRotation&&root.playbackMode!=="keep";Layout.fillWidth:true
                        Item {Layout.fillWidth:true}
                        ArcaneButton {
                        objectName:"wizardAddRotation"
                        visible:root.playbackMode!=="keep"
                        text:qsTr("Add Rotation");highlighted:true;enabled:root.playbackValid
                        onClicked:root.queueRotation()
                        }
                    }
                    QQC.Label {visible:root.plannedRotations.length>0;text:qsTr("Planned Rotations · %1").arg(root.plannedRotations.length);font.bold:true;color:Native.Appearance.colors.text}
                    ListView {
                        id:plannedList
                        visible:root.plannedRotations.length>0
                        Layout.fillWidth:true
                        Layout.preferredHeight:Math.min(132,contentHeight)
                        Layout.minimumHeight:visible?48:0
                        clip:true;spacing:3;model:root.plannedRotations
                        QQC.ScrollBar.vertical:QQC.ScrollBar {}
                        delegate:RowLayout {
                            id:plannedRow
                            required property var modelData
                            required property int index
                            width:Math.max(1,plannedList.width-12)
                            ColumnLayout {
                                Layout.fillWidth:true;spacing:2
                                QQC.Label {text:root.rotationTitle(plannedRow.modelData);font.bold:true;color:Native.Appearance.colors.text}
                                QQC.Label {text:root.rotationSummary(plannedRow.modelData);Layout.fillWidth:true;elide:Text.ElideRight;color:Native.Appearance.colors.muted}
                            }
                            ArcaneButton {text:qsTr("Edit");enabled:root.playbackMode==="keep";onClicked:root.editRotation(plannedRow.index)}
                            ArcaneToolButton {text:qsTr("Remove");display:QQC.AbstractButton.IconOnly
                                contentItem:ArcaneGlyph {glyph:"cancel";color:root.accent}
                                onClicked:root.removeRotation(plannedRow.index)}
                        }
                    }
                    }
                    }
                    ArcaneButton {objectName:"wizardAdvancedRotation";text:(root.advancedRotation?"▾ ":"▸ ")+qsTr("Advanced Rotation Options");onClicked:{root.advancedRotation=!root.advancedRotation;rotationScroll.contentItem.contentY=0}}
                    }
                }
                QQC.ScrollView {
                    id:reviewScroll
                    objectName:"wizardReviewScroll"
                    clip:true
                    Layout.minimumWidth:0
                    contentWidth:availableWidth
                    QQC.ScrollBar.horizontal.policy:QQC.ScrollBar.AlwaysOff
                    QQC.ScrollBar.vertical.policy:QQC.ScrollBar.AsNeeded
                    rightPadding:QQC.ScrollBar.vertical.visible?QQC.ScrollBar.vertical.implicitWidth+4:0
                    ColumnLayout {
                    width:Math.max(0,reviewScroll.availableWidth)
                    QQC.Label {text:qsTr("You're Almost Ready!");font.pixelSize:20;color:root.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:qsTr("Here’s how your desktop will be configured. Check your choices before applying.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    Repeater {
                        model:[
                            {glyph:"sources",name:qsTr("Wallpaper Sources"),value:qsTr("%1 from %2").arg(root.countText(scanner.files.length,qsTr("%1 wallpaper"),qsTr("%1 wallpapers"))).arg(root.countText(root.enabledSourceCount,qsTr("%1 folder"),qsTr("%1 folders"))),detail:"",good:root.sourceReady},
                            {glyph:"displays",name:qsTr("Displays"),value:root.plannedDisplayCount?root.readyDisplayText(root.plannedDisplayCount):qsTr("No displays ready"),detail:root.displaySummary(),good:root.plannedDisplayCount===root.displays.length&&root.plannedDisplayCount>0},
                            {glyph:"sets",name:root.singleDisplayRoute?qsTr("Wallpapers"):qsTr("Scenes and Sets"),value:root.singleDisplayRoute?(root.singleChoice==="choose"?qsTr("%1 selected · %2").arg(root.setImages.length).arg(root.singleSetName):root.singleChoice==="all"?qsTr("All Wallpapers"):qsTr("Keep Current Selection")):qsTr("%1 · %2").arg(root.countText(root.savedSetCount+root.chosenSets.length,qsTr("%1 scene"),qsTr("%1 scenes"))).arg(root.countText(root.effectiveCollectionDrafts.length,qsTr("%1 new set"),qsTr("%1 new sets"))),detail:"",good:true},
                            {glyph:"playing",name:qsTr("Wallpaper Rotation"),value:root.singleDisplayRoute?root.rotationReviewText():Draft.rotationOperations(root.rotationDraft()).length?root.countText(Draft.rotationOperations(root.rotationDraft()).length,qsTr("%1 rotation configured"),qsTr("%1 rotations configured")):(root.freshPlaybackSetup?qsTr("Configure Rotation Later"):qsTr("Keep Current Settings")),detail:root.singleDisplayRoute?"":root.rotationReviewText(),good:root.playbackValid}
                        ]
                        delegate:Rectangle {
                            required property var modelData
                            Layout.fillWidth:true;implicitHeight:reviewFields.implicitHeight+12;radius:6;color:Native.Appearance.colors.panel
                            RowLayout {
                                id:reviewFields;anchors.fill:parent;anchors.margins:6;spacing:10
                                ArcaneGlyph {glyph:modelData.glyph;color:root.accent;Layout.preferredWidth:28;Layout.preferredHeight:28;Accessible.ignored:true}
                                ColumnLayout {
                                    Layout.fillWidth:true;spacing:2
                                    QQC.Label {text:modelData.name;color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                                    QQC.Label {text:modelData.value;font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                                    QQC.Label {visible:!!modelData.detail&&!root.singleDisplayRoute;text:modelData.detail;color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                                }
                                QQC.Label {text:modelData.good?"✓":"!";color:modelData.good?Native.Appearance.colors.success:Native.Appearance.colors.warning;font.pixelSize:20;Accessible.name:modelData.good?qsTr("Ready"):qsTr("Check Settings")}
                            }
                        }
                    }
                    ArcaneButton {
                        objectName:"wizardToggleDemo"
                        visible:false
                        text:root.showReviewDemo?qsTr("Hide desktop preview"):qsTr("Preview wallpaper changes")
                        onClicked:{root.showReviewDemo=!root.showReviewDemo;if(!root.showReviewDemo)root.demoPlaying=false}
                    }
                    ColumnLayout {
                        visible:root.showReviewDemo&&root.demoTracks.some(function(t){return t.frames.length>0})
                        Layout.fillWidth:true
                    DesktopLayoutPreview {
                        objectName:"wizardReviewPreview";visible:root.demoPreviewDisplays.length>0
                        Layout.fillWidth:true;Layout.minimumWidth:0;Layout.preferredHeight:150
                        heading:qsTr("Desktop Demonstration");headingDetail:qsTr("Preview only")
                        flat:true;showResolution:true;showCropHint:false
                        displays:root.demoPreviewDisplays;members:root.demoImages
                    }
                    Flow {
                        Layout.fillWidth:true;Layout.preferredHeight:childrenRect.height;spacing:6
                        visible:root.demoPreviewDisplays.some(function(row){return !row.positioned})
                        Repeater {
                            model:root.demoPreviewDisplays.filter(function(row){return !row.positioned})
                            delegate:ColumnLayout {
                                id:unpositionedPreview
                                required property var modelData
                                width:Math.min(150,reviewScroll.availableWidth)
                                Image {Layout.fillWidth:true;Layout.preferredHeight:75;source:root.demoImages[unpositionedPreview.modelData.id]||"";fillMode:Image.PreserveAspectFit;asynchronous:true;sourceSize.width:300;sourceSize.height:150}
                                QQC.Label {text:unpositionedPreview.modelData.label;Layout.fillWidth:true;elide:Text.ElideRight;color:Native.Appearance.colors.muted}
                            }
                        }
                    }
                    RowLayout {
                        objectName:"wizardDemoTransport"
                        Layout.fillWidth:true;Layout.minimumWidth:0;spacing:6
                        ArcaneToolButton {
                            objectName:"wizardDemoPrevious";text:qsTr("Previous");icon.name:"media-skip-backward"
                            Accessible.name:qsTr("Previous Preview Change")
                            Layout.fillWidth:true;Layout.minimumWidth:0;Layout.preferredWidth:1
                            enabled:root.demoSeconds>0&&root.demoCanAdvance;onClicked:root.moveDemo(-1)
                        }
                        ArcaneToolButton {
                            objectName:"wizardDemoPlay";text:root.demoPlaying?qsTr("Pause"):qsTr("Play")
                            icon.name:root.demoPlaying?"media-playback-pause":"media-playback-start"
                            Accessible.name:root.demoPlaying?qsTr("Pause preview"):qsTr("Play preview")
                            Layout.fillWidth:true;Layout.minimumWidth:0;Layout.preferredWidth:1
                            enabled:root.demoCanAdvance&&root.reviewCurrent&&!root.catalogueApplying
                            onClicked:root.demoPlaying=!root.demoPlaying
                        }
                        ArcaneToolButton {
                            objectName:"wizardDemoNext";text:qsTr("Next");icon.name:"media-skip-forward"
                            Accessible.name:qsTr("Next Preview Change")
                            Layout.fillWidth:true;Layout.minimumWidth:0;Layout.preferredWidth:1
                            enabled:root.demoCanAdvance;onClicked:root.moveDemo(1)
                        }
                    }
                    RowLayout {
                        objectName:"wizardDemoTiming"
                        Layout.fillWidth:true;Layout.minimumWidth:0;spacing:8
                        ColumnLayout {
                            Layout.fillWidth:true;Layout.minimumWidth:0;Layout.preferredWidth:1;spacing:2
                            QQC.Label {text:qsTr("Simulated Elapsed");color:Native.Appearance.colors.muted;Layout.fillWidth:true;Layout.minimumWidth:0;elide:Text.ElideRight}
                            QQC.Label {objectName:"wizardDemoElapsed";text:root.demoClockText(root.demoSeconds);font.family:"monospace";color:Native.Appearance.colors.text;Layout.fillWidth:true;Layout.minimumWidth:0;elide:Text.ElideRight}
                        }
                        ColumnLayout {
                            Layout.fillWidth:true;Layout.minimumWidth:0;Layout.preferredWidth:1;spacing:2
                            QQC.Label {text:qsTr("Next Change In");color:Native.Appearance.colors.muted;Layout.fillWidth:true;Layout.minimumWidth:0;elide:Text.ElideRight}
                            QQC.Label {objectName:"wizardDemoCountdown";text:root.demoCanAdvance?root.demoClockText(root.demoNextSeconds):"—";font.family:"monospace";color:Native.Appearance.colors.text;Layout.fillWidth:true;Layout.minimumWidth:0;elide:Text.ElideRight}
                        }
                        ColumnLayout {
                            Layout.fillWidth:true;Layout.minimumWidth:0;Layout.preferredWidth:1;spacing:2
                            QQC.Label {text:qsTr("Preview Speed");color:Native.Appearance.colors.muted;Layout.fillWidth:true;Layout.minimumWidth:0;elide:Text.ElideRight}
                            QQC.ComboBox {objectName:"wizardDemoSpeed";Layout.fillWidth:true;Layout.minimumWidth:0;model:["1×","10×","60×"];currentIndex:[1,10,60].indexOf(root.demoSpeed);onActivated:function(i){root.demoSpeed=[1,10,60][i]}}
                        }
                    }
                    Repeater {
                        model:root.demoTracks
                        delegate:RowLayout {
                            required property var modelData
                            Layout.fillWidth:true;Layout.minimumWidth:0
                            QQC.Label {text:modelData.label;Layout.fillWidth:true;Layout.minimumWidth:0;Layout.preferredWidth:1;elide:Text.ElideRight;color:Native.Appearance.colors.text}
                            QQC.Label {text:!modelData.frames.length?qsTr("No artwork available"):modelData.paused?qsTr("Paused"):modelData.frames.length<2?qsTr("One wallpaper or scene"):qsTr("Next in %1").arg(root.demoClockText(Draft.previewCountdown(modelData,root.demoSeconds)));Layout.fillWidth:true;Layout.minimumWidth:0;Layout.preferredWidth:1;horizontalAlignment:Text.AlignRight;elide:Text.ElideRight;color:Native.Appearance.colors.muted}
                        }
                    }
                    QQC.Label {text:qsTr("This demonstration uses a separate clock and sample rotation order. Nothing on your real desktop changes until Apply. Artwork not available to the preview is left blank.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap;font.pixelSize:11}
                    QQC.Label {visible:!root.demoTracks.length;text:qsTr("No active display rotation is available to demonstrate.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    }
                    QQC.Label {visible:!root.reviewCurrent;text:qsTr("Something has changed. Check the updated choices before applying.");color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    Repeater {
                        model:root.reviewIssues
                        delegate:QQC.Label {
                            required property string modelData
                            text:root.reviewIssueLabel(modelData);color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap
                        }
                    }
                    ArcaneButton {objectName:"wizardRefreshReview";visible:!root.reviewCurrent||root.reviewIssues.length>0||!!root.catalogueApplyError;text:qsTr("Check Again");enabled:!root.catalogueApplying;onClicked:root.refreshReview()}
                    QQC.Label {visible:!!root.catalogueApplyError;text:root.catalogueApplyError;color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:root.catalogueApplying;text:qsTr("Checking your choices…");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    }
                }
                ColumnLayout {
                    QQC.Label {text:root.awaitingNewDisplay?qsTr("Start Your Wallpaper Rotation"):qsTr("Setup Needs Attention");font.pixelSize:25;font.bold:true;color:root.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:root.awaitingNewDisplay?qsTr("Your wallpaper folders and displays have been saved. Arcane is checking that the displays are ready for your chosen rotation."):root.playbackHandoffComplete?qsTr("Your settings have been saved, but setup completion could not be recorded. Retry completion below."):root.catalogueApplyResult&&root.catalogueApplyResult.catalogueSaved?qsTr("Your wallpaper settings have been saved. Check the remaining rotation changes."):qsTr("Your existing catalogue settings are unchanged. Check the remaining rotation changes.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:!!root.playbackHandoffPlan&&!root.playbackHandoffPlan.ok;text:root.playbackResultError(root.playbackHandoffPlan?root.playbackHandoffPlan.error:"");color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    ListView {
                        id:resultList
                        Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:8
                        model:root.playbackHandoffPlan?root.playbackHandoffPlan.operations:[]
                        QQC.ScrollBar.vertical:QQC.ScrollBar {}
                        delegate:ColumnLayout {
                            required property var modelData
                            width:Math.max(1,resultList.width-12)
                            QQC.Label {text:modelData.ids.map(function(id){return root.resultLabel(id)}).join(" + ")+" · "+root.intervalText(modelData.seconds);font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                            QQC.Label {text:modelData.status==="applied"?qsTr("Applied"):root.awaitingNewDisplay?root.renewalReview.length?qsTr("Ready to start"):root.newDisplayChecks>=root.maxNewDisplayChecks?qsTr("Display needs attention"):qsTr("Checking display…"):qsTr("Not applied: %1").arg(root.playbackResultError(modelData.error));color:modelData.status==="applied"?Native.Appearance.colors.success:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                        }
                    }
                    QQC.Label {visible:!root.playbackHandoffComplete&&!root.awaitingNewDisplay;text:qsTr("Your saved settings and successful rotation changes will be kept. You can retry the remaining changes or finish them later in Now Displaying.");color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:!!root.recoveryNotice;text:root.recoveryNotice;color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    ListView {
                        id:renewalList
                        visible:root.renewalReview.length>0
                        Layout.fillWidth:true;Layout.preferredHeight:Math.min(150,contentHeight);clip:true
                        model:root.renewalReview
                        delegate:QQC.Label {
                            required property var modelData
                            width:Math.max(1,renewalList.width-12);wrapMode:Text.WordWrap;color:Native.Appearance.colors.text
                            text:modelData.operation.ids.map(function(id,i){
                                var b=modelData.operation.baseline[id]
                                return modelData.labels[i]+": "+qsTr("%1 s, %2, %3 → %4 s").arg(b.intervalSeconds).arg(b.paused?qsTr("paused"):qsTr("running")).arg(b.playbackLabel).arg(modelData.operation.seconds)
                            }).join("; ")+(modelData.operation.kind==="sync"?qsTr(" (start synchronised rotation)"):"")
                        }
                    }
                    GridLayout {
                        columns:root.width<830?1:3
                        Layout.fillWidth:true
                        visible:!!root.playbackHandoffPlan&&root.playbackHandoffPlan.ok&&!root.playbackHandoffComplete
                        ArcaneButton {objectName:"wizardRetryPlayback";text:qsTr("Try Again");visible:!root.awaitingNewDisplay||!root.renewalReview.length;Layout.fillWidth:true;onClicked:root.awaitingNewDisplay?root.retryNewDisplay():root.attemptReviewedPlayback()}
                        ArcaneButton {objectName:"wizardRenewPlayback";visible:!root.awaitingNewDisplay;text:qsTr("Check Display Settings");Layout.fillWidth:true;onClicked:root.prepareRenewal()}
                        ArcaneButton {objectName:"wizardConfirmRenewal";visible:root.renewalReview.length>0&&!root.awaitingNewDisplay;text:qsTr("Confirm and Retry");highlighted:true;Layout.fillWidth:true;onClicked:root.confirmRenewal()}
                    }
                }
                ColumnLayout {
                    QQC.Label {text:qsTr("Find Companion Wallpapers Automatically");font.pixelSize:18;color:root.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:qsTr("Filename tags and folder organisation help Arcane discover scenes. Review the results or create your own scenes manually on the next page. Discovery is optional.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    ArcaneButton {
                        id:namingHelp
                        visible:root.multiIntent==="together"
                        checkable:true;checked:false;text:checked?qsTr("Hide Naming Examples"):qsTr("Show Naming Examples")
                    }
                    ColumnLayout {
                        visible:root.multiIntent==="together"&&namingHelp.checked;Layout.fillWidth:true;spacing:4
                        QQC.Label {text:qsTr("Matching Filenames in the Same Folder");font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                        QQC.Label {text:"01 - Mountain Sunset - 16x9.jpg\n01 - Mountain Sunset - 21x9.jpg";color:Native.Appearance.colors.muted;font.family:"monospace";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                        QQC.Label {text:qsTr("Tags can also appear at the beginning of existing filenames. Alternatively, put uniquely tagged wallpapers together in a subfolder.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                        QQC.Label {text:"Forest Lake/\n  Forest - 16x9.jpg\n  Lake - 21x9.jpg";font.family:"monospace";color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    }
                    RowLayout {
                        visible:root.multiIntent==="together";Layout.fillWidth:true
                        QQC.Label {text:qsTr("%1 wallpapers · %2 available displays").arg(scanner.files.length).arg(root.companionDisplays.length);Layout.fillWidth:true;color:Native.Appearance.colors.muted;elide:Text.ElideRight}
                        ArcaneButton {text:qsTr("Find Scenes");enabled:root.sourceReady&&root.companionDisplays.length>=2&&scanner.files.length>=2&&!root.inventoryError;onClicked:root.analyseCompanions()}
                    }
                    QQC.Label {visible:root.multiIntent==="together"&&root.analysed;text:qsTr("%1 selected · %2 need a closer look · %3 already saved").arg(root.discoveredScenes.length).arg(root.proposals.filter(function(p){return p.status==="review"}).length).arg(root.proposals.filter(function(p){return p.status==="existing"}).length);Layout.fillWidth:true;color:root.accent;wrapMode:Text.WordWrap}
                    GridView {
                        id:companionList;objectName:"wizardDiscoveryGallery";visible:root.multiIntent==="together";Layout.fillWidth:true;Layout.fillHeight:true;clip:true
                        readonly property int columns:Math.max(1,Math.floor((width-8)/290))
                        readonly property int previewRows:Math.max(1,root.proposals.reduce(function(n,p){return Math.max(n,Math.ceil(Math.min(6,p.urls.length)/3))},1))
                        cellWidth:Math.max(1,Math.floor((width-8)/columns))
                        cellHeight:76+84*previewRows+(root.proposals.some(function(p){return p.urls.length>6})?20:0)
                        model:root.analysed?root.proposals:[]
                        ScrollTooltipGuard {id:discoveryTipGuard;viewport:companionList}
                        QQC.ScrollBar.vertical:QQC.ScrollBar {}
                        TapHandler {acceptedButtons:Qt.RightButton;enabled:root.analysed;onTapped:discoverySelectionMenu.popup()}
                        Shortcut {sequence:StandardKey.SelectAll;enabled:root.visible&&root.step===8&&root.analysed;onActivated:root.selectAllReadyScenes()}
                        delegate:Rectangle {
                            id:proposalCard
                            required property var modelData
                            width:Math.max(1,companionList.cellWidth-8);height:companionList.cellHeight-8;radius:6
                            readonly property bool selected:root.approved.indexOf(modelData.id)>=0
                            color:selected?Native.Appearance.colors.selection:Native.Appearance.colors.panel
                            border.width:selected?2:1;border.color:selected?root.accent:Native.Appearance.colors.border
                            TapHandler {
                                enabled:proposalCard.modelData.status==="ready"
                                onTapped:root.approveCompanion(proposalCard.modelData.id,root.approved.indexOf(proposalCard.modelData.id)<0)
                            }
                            ColumnLayout {
                                id:proposalDetails;anchors.fill:parent;anchors.margins:8;spacing:5
                                RowLayout {
                                    Layout.fillWidth:true
                                    ArcaneCheckBox {visible:proposalCard.modelData.status==="ready";enabled:!root.manualScenes.some(function(s){return root.sceneSignature(s.members)===root.sceneSignature(proposalCard.modelData.members)});checked:root.approved.indexOf(proposalCard.modelData.id)>=0;onToggled:root.approveCompanion(proposalCard.modelData.id,checked)}
                                    QQC.Label {text:proposalCard.modelData.name;Layout.fillWidth:true;Layout.minimumWidth:0;color:Native.Appearance.colors.text;font.bold:true;elide:Text.ElideRight}
                                    QQC.Label {text:proposalCard.modelData.status==="ready"?qsTr("Ready"):proposalCard.modelData.status==="existing"?qsTr("Saved"):qsTr("Needs Review");color:proposalCard.modelData.status==="review"?Native.Appearance.colors.warning:Native.Appearance.colors.success}
                                }
                                QQC.Label {id:proposalFolder;text:root.displayFolderPath(proposalCard.modelData.folder);color:Native.Appearance.colors.muted;Layout.fillWidth:true;elide:Text.ElideMiddle;HoverHandler {id:proposalFolderHover} QQC.ToolTip.visible:proposalFolderHover.hovered&&discoveryTipGuard.allows(proposalFolder,proposalFolderHover.point.position);QQC.ToolTip.delay:600;QQC.ToolTip.text:scanner.localPath(proposalCard.modelData.folder)||proposalCard.modelData.folder}
                                GridLayout {
                                    Layout.fillWidth:true;columns:Math.max(1,Math.min(3,proposalCard.modelData.urls.length));columnSpacing:4;rowSpacing:4
                                    Repeater {
                                        model:root.orderedMemberUrls(proposalCard.modelData.members,proposalCard.modelData.urls).slice(0,6)
                                        delegate:ColumnLayout {
                                            required property string modelData
                                            Layout.fillWidth:true;Layout.preferredWidth:1;Layout.minimumWidth:0
                                            ArcanePreview {originalSource:modelData;Layout.fillWidth:true;Layout.preferredHeight:64;fillMode:Image.PreserveAspectFit;asynchronous:true;previewEdge:240}
                                            QQC.Label {
                                                readonly property var target:Object.keys(proposalCard.modelData.members).find(function(id){return proposalCard.modelData.members[id]===modelData})
                                                text:target?root.companionLabel(target):qsTr("Unassigned");color:Native.Appearance.colors.muted;Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight;font.pixelSize:11
                                            }
                                        }
                                    }
                                }
                                QQC.Label {visible:proposalCard.modelData.urls.length>6;text:qsTr("Showing 6 of %1 candidates").arg(proposalCard.modelData.urls.length);color:Native.Appearance.colors.muted}
                            }
                        }
                    }
                    QQC.Label {visible:root.multiIntent==="together"&&root.analysed;text:qsTr("Select the scenes you want to keep. Right-click for selection actions. You can also create your own scenes.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                }
                StackLayout {
                    currentIndex:root.singleDisplayRoute?0:1
                    ColumnLayout {
                        spacing:10
                        QQC.Label {text:qsTr("Choose a Wallpaper Set");font.pixelSize:18;color:root.accent;Layout.fillWidth:true}
                        QQC.ButtonGroup {id:singleChoiceGroup}
                        QQC.RadioButton {objectName:"wizardSingleAll";text:qsTr("Use All My Wallpapers");checked:root.singleChoice==="all";QQC.ButtonGroup.group:singleChoiceGroup;enabled:!!root.singleTarget&&root.enabledSourceCount>0;onClicked:root.singleChoice="all"}
                        QQC.RadioButton {objectName:"wizardSingleChoose";text:qsTr("Choose Specific Wallpapers");checked:root.singleChoice==="choose";QQC.ButtonGroup.group:singleChoiceGroup;enabled:!!root.singleTarget&&root.enabledSourceCount>0;onClicked:root.singleChoice="choose"}
                        RowLayout {
                            visible:root.singleChoice==="choose";Layout.fillWidth:true
                            ArcaneTextField {objectName:"wizardSingleSetName";placeholderText:qsTr("Set Name");text:root.singleSetName;onTextEdited:root.singleSetName=text;Layout.fillWidth:true}
                            ArcaneButton {objectName:"wizardSingleChooseImages";text:qsTr("Choose Wallpapers… (%1)").arg(root.setImages.length);enabled:root.sourceReady;onClicked:manualPicker.openSet()}
                        }
                        QQC.RadioButton {objectName:"wizardSingleKeep";text:root.freshPlaybackSetup?qsTr("Configure Rotation Later"):qsTr("Keep My Current Settings");checked:root.singleChoice==="keep";QQC.ButtonGroup.group:singleChoiceGroup;onClicked:root.singleChoice="keep"}
                        QQC.Label {visible:!root.singleTarget;text:qsTr("Remember an available display on the Displays page to start rotation, or finish setup and configure it later.");color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                        QQC.Label {visible:root.singleChoice!=="keep"&&!root.sourceReady;text:qsTr("Waiting for wallpaper folders to finish scanning…");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                        QQC.Label {text:qsTr("A set is a collection of wallpapers. Choose all wallpapers to keep the set linked to your selected sources, or choose specific artwork.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                        Item {Layout.fillHeight:true}
                    }
                ColumnLayout {
                    QQC.Label {text:qsTr("Organise Your Artwork into Sets");font.pixelSize:18;color:root.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.ScrollView {
                        id:setScroll;objectName:"wizardSetScroll";Layout.fillWidth:true;Layout.fillHeight:true;clip:true
                        Connections {target:root;function onSetEditorExpandedChanged(){if(setScroll.contentItem)setScroll.contentItem.contentY=0}}
                        contentWidth:availableWidth;QQC.ScrollBar.horizontal.policy:QQC.ScrollBar.AlwaysOff
                        ColumnLayout {
                            width:setScroll.availableWidth;spacing:8
                            QQC.Label {text:qsTr("A scene groups wallpapers across displays. A set groups scenes or individual wallpapers for rotation. Scenes selected earlier are preselected for your first set.");Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.muted}
                            ColumnLayout {
                                visible:root.setEditorExpanded;Layout.fillWidth:true;spacing:8
                            RowLayout {
                                Layout.fillWidth:true
                                QQC.Label {text:root.sceneOptions.length?qsTr("Select Scenes"):qsTr("Select Wallpapers");font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true}
                                QQC.Label {visible:root.sceneOptions.length>0;text:qsTr("%1 selected").arg(root.setSceneRefs.length);color:Native.Appearance.colors.muted}
                                ArcaneButton {objectName:"wizardAddSet";text:qsTr("Name Set");highlighted:true;enabled:root.canNameSet;onClicked:root.openSetNaming()}
                            }
                            GridLayout {
                                id:setSceneGallery;objectName:"wizardSetSceneGallery"
                                visible:root.sceneOptions.length>0
                                Layout.fillWidth:true
                                columns:Math.max(1,Math.floor((width+8)/290))
                                columnSpacing:8;rowSpacing:8
                                TapHandler {acceptedButtons:Qt.RightButton;onTapped:sceneSelectionMenu.popup()}
                                Shortcut {
                                    sequence:StandardKey.SelectAll
                                    enabled:root.visible&&root.step===9&&!root.singleDisplayRoute&&root.setEditorExpanded&&!setNamingDialog.visible&&!manualPicker.visible
                                    onActivated:root.setSceneRefs=root.sceneOptions.map(function(s){return s.key})
                                }
                                Repeater {
                                    id:setSceneRepeater
                                    model:root.sceneOptions
                                    delegate:ArcaneButton {
                                        id:sceneChoice
                                        required property var modelData
                                        required property int index
                                        objectName:"wizardSetSceneCard_"+index
                                        Layout.fillWidth:true;Layout.preferredWidth:1;Layout.minimumWidth:0
                                        Layout.preferredHeight:108
                                        text:modelData.name
                                        checkable:true
                                        checked:root.setSceneRefs.indexOf(modelData.key)>=0
                                        Accessible.name:text;Accessible.description:checked?qsTr("Selected"):qsTr("Not selected")
                                        onToggled:root.toggleSetScene(modelData.key,checked)
                                        background:Rectangle {
                                            radius:6;color:sceneChoice.down?Native.Appearance.colors.pressed:sceneChoice.checked?Native.Appearance.colors.selection:sceneChoice.hovered?Native.Appearance.colors.hover:Native.Appearance.colors.panel
                                            border.width:sceneChoice.checked||sceneChoice.activeFocus?2:1
                                            border.color:sceneChoice.checked||sceneChoice.activeFocus?root.accent:Native.Appearance.colors.border
                                        }
                                        contentItem:ColumnLayout {
                                            spacing:4
                                            RowLayout {
                                                Layout.fillWidth:true;Layout.fillHeight:true;spacing:4
                                                Repeater {
                                                    model:root.orderedMemberUrls(sceneChoice.modelData.members)
                                                    delegate:ArcanePreview {required property string modelData;originalSource:modelData;Layout.fillWidth:true;Layout.fillHeight:true;Layout.preferredWidth:1;Layout.minimumWidth:0;previewEdge:320;fillMode:Image.PreserveAspectFit;asynchronous:true}
                                                }
                                            }
                                            RowLayout {
                                                Layout.fillWidth:true;spacing:6
                                                Rectangle {
                                                    Layout.preferredWidth:16;Layout.preferredHeight:16;radius:3
                                                    color:sceneChoice.checked?Native.Appearance.colors.primary:Native.Appearance.colors.input
                                                    border.color:sceneChoice.checked?root.accent:Native.Appearance.colors.border
                                                    ArcaneGlyph {anchors.centerIn:parent;width:14;height:14;visible:sceneChoice.checked;glyph:"apply";color:Native.Appearance.colors.onPrimary}
                                                }
                                                QQC.Label {text:sceneChoice.text;Layout.fillWidth:true;color:Native.Appearance.colors.text;elide:Text.ElideRight}
                                            }
                                        }
                                    }
                                }
                            }
                            QQC.Label {visible:root.sceneOptions.length>0;text:qsTr("Right-click for selection actions.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                            RowLayout {
                                Layout.fillWidth:true
                                QQC.Label {text:qsTr("%1 individual wallpapers selected").arg(root.setImages.length);Layout.fillWidth:true;color:Native.Appearance.colors.muted}
                                ArcaneButton {objectName:"wizardChooseSetImages";text:qsTr("Choose Wallpapers…");enabled:root.sourceReady&&root.reviewedUrls.length>0&&!root.setFolder;onClicked:manualPicker.openSet()}
                                ArcaneButton {text:qsTr("Clear");visible:root.setImages.length>0;onClicked:root.setImages=[]}
                            }
                            QQC.Label {visible:!!root.setNotice;text:root.setNotice;Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.warning}
                            }
                            QQC.Label {visible:root.collectionDrafts.length>0;text:qsTr("Sets to Save · %1").arg(root.collectionDrafts.length);font.bold:true;color:Native.Appearance.colors.text}
                            Repeater {
                                model:root.collectionDrafts
                                delegate:RowLayout {
                                    id:draftSetRow
                                    required property var modelData
                                    Layout.fillWidth:true
                                    ColumnLayout {
                                        Layout.fillWidth:true
                                        QQC.Label {text:draftSetRow.modelData.name;font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true;elide:Text.ElideRight}
                                        QQC.Label {text:[draftSetRow.modelData.sceneRefs.length?root.countText(draftSetRow.modelData.sceneRefs.length,qsTr("%1 scene"),qsTr("%1 scenes")):"",draftSetRow.modelData.images.length?root.countText(draftSetRow.modelData.images.length,qsTr("%1 wallpaper"),qsTr("%1 wallpapers")):""].filter(Boolean).join(" · ");color:Native.Appearance.colors.muted;Layout.fillWidth:true;elide:Text.ElideRight}
                                        QQC.Label {visible:text!=="";text:root.collectionProblem(draftSetRow.modelData);color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                                    }
                                    ArcaneToolButton {text:qsTr("Remove Draft Set");display:QQC.AbstractButton.IconOnly
                                        contentItem:ArcaneGlyph {glyph:"cancel";color:root.accent}
                                        onClicked:root.removeDraftCollection(draftSetRow.modelData.draftKey)}
                                }
                            }
                            ArcaneButton {objectName:"wizardCreateAnotherSet";visible:!root.setEditorExpanded;text:qsTr("Create Another Set");onClicked:root.setEditorExpanded=true}
                        }
                    }
                 }
                }
                ColumnLayout {
                    id:manualPicker
                    objectName:"wizardManualPicker"
                    property string targetId:""
                    property bool selecting:false
                    property int tileSize:150
                    property bool multiSelect:false
                    property var draftImages:[]
                    function openSingle(id){targetId=id;multiSelect=false;draftImages=[];open()}
                    function openSet(){targetId="";multiSelect=true;draftImages=root.setImages.slice();open()}
                    function open(){selecting=true;manualPickerGrid.forceActiveFocus()}
                    function toggle(url){
                        if(draftImages.indexOf(url)>=0)draftImages=draftImages.filter(function(u){return u!==url})
                        else draftImages=draftImages.concat([url])
                    }
                    function acceptSelection(){
                        if(!multiSelect||!root.sourceReady)return
                        root.setImages=draftImages.filter(function(u){return root.reviewedUrls.indexOf(u)>=0})
                        close()
                    }
                    Keys.onEscapePressed:function(event){close();event.accepted=true}
                    function close(){draftImages=[];multiSelect=false;selecting=false}
                    QQC.Label {text:manualPicker.multiSelect?qsTr("Choose Wallpapers"):qsTr("Choose Wallpaper for %1").arg(root.companionLabel(manualPicker.targetId));font.pixelSize:18;color:root.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    RowLayout {
                        Layout.fillWidth:true
                        QQC.Label {text:qsTr("%1 wallpapers from your selected sources").arg(root.reviewedUrls.length);color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                        GalleryZoomBar {from:100;to:320;stepSize:10;value:manualPicker.tileSize;onMoved:manualPicker.tileSize=Math.round(value)}
                    }
                    RowLayout {
                        visible:manualPicker.multiSelect;Layout.fillWidth:true
                        QQC.Label {text:qsTr("%1 selected").arg(manualPicker.draftImages.length);Layout.fillWidth:true;color:Native.Appearance.colors.muted}
                        ArcaneButton {text:qsTr("Select All");onClicked:manualPicker.draftImages=root.reviewedUrls.slice()}
                        ArcaneButton {text:qsTr("Clear Selection");onClicked:manualPicker.draftImages=[]}
                    }
                    GridView {
            id:manualPickerGrid
            Layout.fillWidth:true;Layout.fillHeight:true;clip:true;model:root.reviewedUrls;cellWidth:manualPicker.tileSize;cellHeight:Math.round(manualPicker.tileSize*0.78)
            delegate:ArcaneButton {
                id:pickerImage
                objectName:"wizardManualPickerArtwork"
                required property string modelData
                width:manualPickerGrid.cellWidth-8;height:manualPickerGrid.cellHeight-8
                text:root.engine.filenameFor?root.engine.filenameFor(modelData):modelData.split("/").pop()
                Accessible.name:text
                highlighted:manualPicker.multiSelect&&manualPicker.draftImages.indexOf(modelData)>=0
                contentItem:ColumnLayout {
                    ArcanePreview {originalSource:pickerImage.modelData;Layout.fillWidth:true;Layout.fillHeight:true;fillMode:Image.PreserveAspectFit;asynchronous:true;previewEdge:250}
                    QQC.Label {text:pickerImage.text;Layout.fillWidth:true;elide:Text.ElideMiddle;color:Native.Appearance.colors.text;font.pixelSize:11}
                }
                onClicked:if(manualPicker.multiSelect)manualPicker.toggle(modelData);else if(root.chooseManualWallpaper(manualPicker.targetId,modelData))manualPicker.close()
            }
            QQC.ScrollBar.vertical:QQC.ScrollBar {}
        }
                    // A separate footer owns the picker's accept/cancel actions.
                    // Do not share the wizard's navigation row while selecting.
                    RowLayout {
                        Layout.fillWidth:true
                        ArcaneButton {
                            objectName:"wizardCancelArtworkSelection";text:qsTr("Cancel")
                            onClicked:manualPicker.close()
                        }
                        Item {Layout.fillWidth:true}
                        ArcaneButton {
                            objectName:"wizardAcceptSetImages";visible:manualPicker.multiSelect
                            text:qsTr("Use Selected Wallpapers");highlighted:true
                            enabled:root.sourceReady;onClicked:manualPicker.acceptSelection()
                        }
                    }
                }
            }
            QQC.Label {visible:!!root.completionError;text:root.completionError;color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
            RowLayout {
                visible:!manualPicker.selecting
                Layout.fillWidth:true
                ArcaneButton {objectName:"wizardCancel";visible:!root.committed;text:qsTr("Cancel");onClicked:manualPicker.selecting?manualPicker.close():wizardSources.browsing?wizardSources.closeSourceBrowser():root.close()}
                ArcaneButton {objectName:"wizardSkip";visible:root.step===0&&root.firstRun;text:qsTr("Skip Setup");onClicked:root.skipSetup()}
                Item {Layout.fillWidth:true}
                ArcaneButton {objectName:"wizardBack";visible:!root.committed;text:qsTr("Back");enabled:root.step>0&&!root.catalogueApplying;onClicked:manualPicker.selecting?manualPicker.close():wizardSources.browsing?wizardSources.closeSourceBrowser():root.back()}
                ArcaneButton {
                    objectName:"wizardNext"
                    visible:!manualPicker.selecting&&!wizardSources.browsing
                    highlighted:true
                    text:root.step===4&&root.manualScenes.length===0?qsTr("Skip This Step"):root.step===7?(root.awaitingNewDisplay&&root.renewalReview.length?qsTr("Start Rotation"):root.playbackHandoffComplete?qsTr("Retry Completion"):qsTr("Close and Finish Later")):root.step===6?qsTr("Finish"):qsTr("Next")
                    enabled:root.step===6?root.canApply:!root.catalogueApplying&&(root.step!==5||root.playbackValid)
                    onClicked:if(root.step===7){if(root.awaitingNewDisplay&&root.renewalReview.length)root.confirmRenewal();else if(root.playbackHandoffComplete)root.finishSetup();else root.close()}else if(root.step===6)root.beginReviewedCatalogue();else root.next()
                }
            }
        }
    }
}
