import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import "stats.js" as Stats
import org.kde.plasma.core as PlasmaCore
import Qt.labs.folderlistmodel
import org.kde.plasma.plasmoid
import "rotation.js" as Rotation
import "collectionSequence.js" as Sequence
import "independentPlayback.js" as Independent
import "playbackBatch.js" as PlaybackBatch
import "queueEditing.js" as QueueEditing
import "monitorTags.js" as MonitorTags
import "wallpaperPairs.js" as Pairs
import "wallpaperAssignments.js" as Assignments
WallpaperItem {
    id: root
    property bool nativeMenuReady: false
    property QtObject nativeMenuBridge: null
    // Keep the same action objects in the native menu and the fallback.
    readonly property var wallpaperActions: [libraryAction, playbackAction, nextAction, previousAction, pauseAction, reshuffleAction, openImageAction, openFolderAction, favouriteAction, displaysAction, statisticsAction]
    readonly property var groupedWallpaperActions: [libraryAction, playbackAction, librarySeparator, nextAction, previousAction, pauseAction, reshuffleAction, playbackSeparator, openImageAction, openFolderAction, favouriteAction, imageSeparator, displaysAction, statisticsAction]
    PlasmaCore.Action { id: librarySeparator; isSeparator: true }
    PlasmaCore.Action { id: playbackSeparator; isSeparator: true }
    PlasmaCore.Action { id: imageSeparator; isSeparator: true }
    contextualActions: nativeMenuReady ? [arcaneMenuAction] : wallpaperActions
    PlasmaCore.Action {
        id: arcaneMenuAction
        text: qsTr("Arcane Wallpaper")
        icon.name: "preferences-desktop-wallpaper"
    }
    property QtObject discoveryWindow: null
    property QtObject displayEndpoint: null
    property string assignmentDisplayId: ""
    property var assignmentDisplays: ({})
    property string assignmentError: ""
    property int assignmentRevision: 0
    property var libraryEligibleSnapshot: []
    property var libraryUsageSnapshot: ({})
    property var playbackSnapshot:({})
    property var playbackBatch:PlaybackBatch.create()
    function requestConfigurationWrite(){
        if(PlaybackBatch.defer(playbackBatch,"configuration"))return
        wallpaper.configuration.writeConfig()
    }
    function runPlaybackBatch(operation){
        return PlaybackBatch.run(playbackBatch,operation,function(pending){
            // Configuration properties have already been staged. Flush once,
            // before returning from the command, even on an early return.
            var started=playbackDiagnosticsEnabled()?Date.now():0
            if(pending.configuration){
                wallpaper.configuration.writeConfig()
                traceDesktop("configuration-flush",started)
            }
            // A full snapshot includes the playback snapshot; don't do both.
            if(pending.library)refreshLibrary()
            else if(pending.snapshot)updatePlaybackSnapshot()
            if(started)console.log("ARCANE_TRANSITION "+JSON.stringify({
                stage:"playback-batch",at:Date.now(),elapsedMs:Date.now()-started,
                display:assignmentDisplayId,writeRequests:pending.configuration||0,
                snapshotRequests:pending.snapshot||0,libraryRequests:pending.library||0,
                actualWrites:pending.configuration?1:0}))
        })
    }
    function updatePlaybackSnapshot(available){
        if(!initialized)return
        if(PlaybackBatch.defer(playbackBatch,"snapshot"))return
        if(available===undefined)available=eligible()
        var queue=linkedRequested?[]:QueueEditing.order(state,forward,currentImage,available)
        var history=linkedRequested?[]:back.slice().reverse().filter(function(u){return available.indexOf(u)>=0})
        var sequence=sequentialCollection?sequenceOrder(available):[]
        var next={sequencePosition:sequence.indexOf(currentImage)+1,sequenceCount:sequence.length,current:currentImage,source:collectionActive?collectionState.name:linkedRequested?qsTr("Legacy duo"):sourceMode===1?qsTr("Wallhaven"):qsTr("Folder rotation"),
            paused:effectivePaused,interval:rotationSeconds*1000,timerRunning:rotationRunning,count:available.length,
            waiting:collectionWaiting,suspended:collectionSourceUnavailable,unavailableFolders:collectionWaiting?(collectionState.unavailable||[]):[],
            upcoming:queue,history:history,legacy:linkedRequested,local:sourceMode===0,
            canNext:!linkedRequested&&playbackReady&&available.length>1,canPrevious:!linkedRequested&&playbackReady&&history.length>0,
            orderMode:collectionOrderMode,canShuffle:!linkedRequested&&!sequentialCollection&&playbackReady&&state.queue.length>1,canUndoQueue:playbackReady&&canUndoIndependentQueue(available)}
        if(JSON.stringify(next)!==JSON.stringify(playbackSnapshot))playbackSnapshot=next
    }
    function independentPlaybackCommand(action){
        if(groupActive||linkedRequested||sourceMode!==0)return
        if(action==="next"||action==="previous")
            return runPlaybackBatch(function(){return independentPlaybackCommandImpl(action)})
        return independentPlaybackCommandImpl(action)
    }
    function independentPlaybackCommandImpl(action){
        if(groupActive||linkedRequested||sourceMode!==0)return
        if(independentKey!==playbackKey)sync(false)
        if(independentKey!==playbackKey||!independentKey)return
        if(action==="next")advance(true)
        else if(action==="previous")previous()
        else if(action==="pause")togglePause()
        else if(action==="reshuffle")reshufflePlayback()
        updatePlaybackSnapshot()
    }
    function playbackTargets(){return displayEndpoint?displayEndpoint.playbackTargets(assignmentDisplays):[]}
    function playbackRemaining(kind,id){
        return displayEndpoint?displayEndpoint.playbackRemaining(kind,id,assignmentDisplays):-1
    }
    function playbackTargetForWindow(window){
        return displayEndpoint?displayEndpoint.playbackTargetForWindow(window,assignmentDisplays):""
    }
    function followWindowDisplay(){
        return !displayEndpoint||!displayEndpoint.catalogue||displayEndpoint.catalogue.data.followWindowDisplay!==false
    }
    function saveFollowWindowDisplay(enabled){
        if(!displayEndpoint||!displayEndpoint.catalogue)return qsTr("Library catalogue unavailable.")
        var store=displayEndpoint.catalogue
        return store.saveFollowWindowDisplay(enabled)?"":store.error
    }
    // Setup-only bridge; the draft and normal playback UI never call this.
    function setupPlaybackContext(){
        return displayEndpoint?displayEndpoint.setupPlaybackContext():{error:qsTr("Display control unavailable.")}
    }
    function applySetupPlayback(operation,expected){
        return displayEndpoint?displayEndpoint.applySetupPlayback(operation,expected):{ok:false,error:qsTr("Display control unavailable.")}
    }
    function applySetupInterval(seconds,suppliesSource){
        // The native setup adapter validates the reviewed catalogue, endpoint
        // and binding. An explicit new collection can bootstrap an empty source.
        if(!initialized||sourceMode!==0||linkedRequested||groupActive||(!playbackReady&&!suppliesSource)||
            !Number.isInteger(seconds)||seconds<5||seconds>86400)return false
        setRotationSeconds(seconds)
        return rotationSeconds===seconds
    }
    function requestPlaybackSeek(kind,id,remaining,expected){
        if(!displayEndpoint)return qsTr("Display control unavailable.")
        return displayEndpoint.seekPlaybackRemaining(kind,id,assignmentDisplays,remaining,expected)
    }
    function requestPlaybackInterval(kind,id,seconds){
        if(!displayEndpoint)return qsTr("Display control unavailable.")
        return displayEndpoint.setPlaybackInterval(kind,id,assignmentDisplays,seconds)
    }
    function requestQueueEdit(kind,id,action,item,relative,expected,current){
        if(!displayEndpoint)return qsTr("Display control unavailable.")
        return displayEndpoint.editPlaybackQueue(kind,id,assignmentDisplays,action,item,relative,expected,current)
    }
    function requestPlaybackCommand(kind,id,action){
        if(!displayEndpoint)return qsTr("Display control unavailable.")
        return kind==="group"?displayEndpoint.rotationCommand(id,action,""):displayEndpoint.displayPlaybackCommand(id,assignmentDisplays,action)
    }
    function updateLibraryUsage() {
        var next={}
        Stats.rows(statistics,"all").forEach(function(r){next[r.url]={views:r.views||0,seconds:r.seconds||0,favourite:false}})
        favourites.forEach(function(u){
            if(!next[u]) next[u]={views:0,seconds:0,favourite:true}
            else next[u].favourite=true
        })
        if(JSON.stringify(next)!==JSON.stringify(libraryUsageSnapshot)) libraryUsageSnapshot=next
    }
    function centralUsage() {
        return sourceMode===0 && displayEndpoint ? displayEndpoint.libraryUsage() : libraryUsageSnapshot
    }
    function libraryPreferences() {
        return displayEndpoint && displayEndpoint.catalogue ? displayEndpoint.catalogue.data.libraryPreferences || {} : {}
    }
    function saveLibraryPreferences(group,sort,size) {
        if (!displayEndpoint || !displayEndpoint.catalogue) return qsTr("Library catalogue unavailable.")
        var store=displayEndpoint.catalogue
        return store.saveLibraryPreferences(group,sort,size) ? "" : store.error
    }
    function saveLibrarySidebarWidth(width) {
        if(!displayEndpoint || !displayEndpoint.catalogue)return qsTr("Library catalogue unavailable.")
        var store=displayEndpoint.catalogue
        return store.saveLibrarySidebarWidth(width)?"":store.error
    }
    function saveLibrarySidebarOpen(open) {
        if(!displayEndpoint || !displayEndpoint.catalogue)return qsTr("Library catalogue unavailable.")
        var store=displayEndpoint.catalogue
        return store.saveLibrarySidebarOpen(open)?"":store.error
    }
    function saveLibrarySectionOptions(sections,sort,compact) {
        if(!displayEndpoint || !displayEndpoint.catalogue)return qsTr("Library catalogue unavailable.")
        var store=displayEndpoint.catalogue
        return store.saveLibrarySectionOptions(sections,sort,compact)?"":store.error
    }
    property string manualOverride: ""
    property var groupState: ({})
    property var collectionState: ({})
    readonly property bool collectionActive: sourceMode===0 && !linkedRequested && !groupActive && !!collectionState.id
    readonly property bool collectionWaiting:collectionActive&&collectionState.ready===false
    readonly property bool collectionSourceUnavailable:collectionActive&&(
        (collectionState.unavailable||[]).length>0||
        (!collectionWaiting&&Number(collectionState.total||0)>0&&(collectionState.urls||[]).length===0))
    readonly property bool sourceSuspended:groupActive?!!groupState.suspended:collectionSourceUnavailable
    readonly property string artworkContext:groupActive?"group:"+groupState.id+":"+String(groupState.collectionId||"")+":"+JSON.stringify(groupState.members||[]):
        String(sourceMode)+":"+playbackKey
    readonly property string collectionOrderMode:collectionActive?(collectionState.orderMode||"shuffle"):"shuffle"
    readonly property bool sequentialCollection:collectionOrderMode==="custom"||collectionOrderMode==="filename"
    function sequenceOrder(available){
        return Sequence.effectiveOrder(available,Array.prototype.slice.call(collectionState.imageOrder||[]),available,collectionOrderMode)
    }
    function reconcileRotation(available){
        if(sequentialCollection)Sequence.reconcileRotation(state,sequenceOrder(available),collectionOrderMode)
        else {
            Sequence.leaveRotation(state,available)
            Rotation.reconcile(state,available)
        }
    }
    function advanceRotation(available){
        if(sequentialCollection)Sequence.advanceRotation(state,sequenceOrder(available),collectionOrderMode)
        else Rotation.next(state,available)
    }
    readonly property bool playbackReady: collectionActive ? !collectionWaiting : sourceReady
    readonly property string playbackKey: collectionActive?"collection:"+collectionState.id:folderUrl
    function applyCollectionState(next){
        if(!initialized || JSON.stringify(next)===JSON.stringify(collectionState))return
        collectionState=next
        refresh.restart()
        refreshLibrary()
    }
    onPlaybackKeyChanged: if(initialized) {
        suspendIndependent()
        manualOverride=""
        if(rotationRunning)restartRotationTimer()
        refresh.restart()
    }

    readonly property bool groupActive: sourceMode===0 && !linkedRequested && !!groupState.id
    readonly property bool effectivePaused: groupActive?!!groupState.paused:wallpaper.configuration.Paused
    function applyGroupState(next) {
        if(!initialized || JSON.stringify(next)===JSON.stringify(groupState))return
        var wasActive=groupActive
        if(!wasActive&&next.id)suspendIndependent()
        if(wasActive!==!!next.id || effectivePaused!==!!next.paused)account()
        groupState=next
        if(groupActive) {
            manualOverride=""
            wasPaused=effectivePaused
            // Keep logical playback empty while the source is unavailable.
            // DesktopArtwork can retain the last decoded texture independently.
            if(next.url)display(next.url,false)
            else if(next.count===0)display("",false)
            refreshLibrary()
        } else if(wasActive) {
            manualOverride=""
            wasPaused=effectivePaused
            if(missingLocalFolder)display("",false)
            refresh.restart()
            refreshLibrary()
        }
    }
    function groupCommand(action) {
        if(!groupActive || !displayEndpoint)return
        var error=displayEndpoint.rotationCommand(groupState.id,action,"")
        if(error)console.warn("Arcane group playback: "+error)
    }
    function centralFiles() {
        if (sourceMode!==0) return files()
        if (displayEndpoint && displayEndpoint.managedLibrary) return Array.prototype.slice.call(displayEndpoint.sourceScanner.files)
        var result=displayEndpoint ? Array.prototype.slice.call(displayEndpoint.libraryFiles()) : []
        allLocalFiles().forEach(function(u){if(result.indexOf(u)<0) result.push(u)})
        return result
    }
    // Library eligibility must not depend on the currently playing collection.
    function libraryFilesForDisplay() {
        return Assignments.eligible(centralFiles(),assignmentDisplayId,
            function(url){return root.assignmentIds(url);},
            function(url){return MonitorTags.matches(url,root.monitorTag);});
    }
    function libraryFolderSettings() {
        if(!displayEndpoint || !displayEndpoint.catalogue)return {managed:false,folders:{}}
        var managed=displayEndpoint.managedLibrary
        return {managed:managed,folders:managed?displayEndpoint.catalogue.data.libraryFolders:displayEndpoint.legacyFolders()}
    }
    function saveLibraryFolders(managed,expected,folders) {
        if(!displayEndpoint || !displayEndpoint.catalogue)return qsTr("Local catalogue unavailable.")
        var store=displayEndpoint.catalogue
        return store.saveLibraryFolders(managed,expected,folders)?"":store.error
    }
    function libraryFolderPath(url) {
        return displayEndpoint?displayEndpoint.sourceScanner.localPath(url):""
    }
    function rescanLibraryFolders() {
        if(displayEndpoint)displayEndpoint.sourceScanner.rescan()
    }
    function libraryFolderStatus() {
        return displayEndpoint?displayEndpoint.sourceScanner.status:{}
    }
    readonly property var libraryImageMetadata: displayEndpoint && displayEndpoint.imageIndex ? displayEndpoint.imageIndex.details : ({})
    readonly property bool libraryImageIndexing: !!(displayEndpoint && displayEndpoint.imageIndex && displayEndpoint.imageIndex.indexing)
    function indexLibraryImages(urls) {if(displayEndpoint && displayEndpoint.imageIndex)displayEndpoint.imageIndex.request(urls)}
    function refreshLibraryImageIndex() {if(displayEndpoint && displayEndpoint.imageIndex)displayEndpoint.imageIndex.refresh()}
    function savedWallpaperSets() {
        return displayEndpoint && displayEndpoint.catalogue ? displayEndpoint.catalogue.data.sets || {} : {}
    }
    function saveWallpaperSet(id,name,members) {
        if (!displayEndpoint || !displayEndpoint.catalogue || sourceMode!==0) return {error:qsTr("Local catalogue unavailable.")}
        var store=displayEndpoint.catalogue
        var saved=store.saveSet(id,name,members)
        return saved?{id:saved}:{error:store.error || qsTr("Could not save wallpaper set.")}
    }
    function deleteWallpaperSet(id) {
        if (!displayEndpoint || !displayEndpoint.catalogue) return qsTr("Local catalogue unavailable.")
        var store=displayEndpoint.catalogue
        return store.removeSet(id)?"":store.error
    }
    function activateWallpaperSet(id) {
        reloadAssignments()
        if (!displayEndpoint || assignmentError) return assignmentError || qsTr("Local catalogue unavailable.")
        var set=savedWallpaperSets()[id]
        if (!set) return qsTr("Wallpaper set no longer exists.")
        return displayEndpoint.activateNamedSet(id,set.members,assignmentDisplays)
    }
    function centralDisplays() {
        return displayEndpoint ? displayEndpoint.libraryDisplays(assignmentDisplays) : []
    }
    function requestLibraryWallpaper(id,url) {
        reloadAssignments()
        if (!displayEndpoint || assignmentError) return assignmentError || qsTr("Display control unavailable.")
        return displayEndpoint.requestWallpaper(id,assignmentDisplays,url)
    }
    function updateLibrarySnapshot() {
        updateLibraryUsage()
        var next=eligible()
        updatePlaybackSnapshot(next)
        if (JSON.stringify(next)!==JSON.stringify(libraryEligibleSnapshot)) libraryEligibleSnapshot=next.slice()
    }
    function displayFromLibrary(url) {
        if (!initialized || sourceMode!==0 || !playbackReady || groupActive) return
        clearIndependentQueueUndo()
        if (eligible().indexOf(url)>=0) {
            manualOverride=""
            selectWallpaper(url)
        } else if (!linkedRequested) {
            // A one-off choice does not change assignments, exclusions or the queue.
            if (currentImage && eligible().indexOf(currentImage)>=0) back=back.concat([currentImage]).slice(-200)
            forward=[]
            manualOverride=url
            display(url,false)
            if (rotationRunning) restartRotationTimer()
            refreshLibrary()
        }
    }
    function updateAssignmentContext(id,displays,error) {
        assignmentDisplayId=id
        assignmentDisplays=displays
        assignmentError=error
        assignmentRevision++
        if (initialized && sourceMode===0 && !linkedRequested) refresh.restart()
        refreshLibrary()
    }
    function reloadAssignments() {
        if (displayEndpoint) displayEndpoint.reloadCatalogue()
    }
    function assignmentIds(url) {
        // Establish a dependency for library labels and eligible-count bindings.
        var revision=assignmentRevision
        return displayEndpoint && displayEndpoint.catalogue && sourceMode===0
            ? displayEndpoint.catalogue.assignmentIds(url) : []
    }
    function assignmentLabel(url) {
        var ids=assignmentIds(url)
        return ids.map(function(id) {
            return assignmentDisplays[id] ? assignmentDisplays[id].label : id
        }).join(", ")
    }
    function saveAssignments(urls,ids) {
        if (sourceMode!==0 || !displayEndpoint || !displayEndpoint.catalogue)
            return qsTr("Local wallpaper catalogue unavailable.")
        var store=displayEndpoint.catalogue
        var all=centralFiles()
        if (!urls.length || urls.some(function(u){return all.indexOf(u)<0}))
            return qsTr("The selected images are no longer in the local library.")
        if (!store.assignMany(urls,ids)) return store.error || qsTr("Could not save assignments.")
        displayEndpoint.publishCatalogue()
        refreshLibrary()
        return ""
    }
    function setupDisplayEndpoint() {
        var component=Qt.createComponent("DisplayEndpoint.qml")
        if (component.status!==Component.Ready) {
            console.warn("Arcane display control unavailable: "+component.errorString())
            return
        }
        displayEndpoint=component.createObject(root,{engine:root})
    }
    function applyDisplaySettings(patch) {
        if (!initialized) return
        if (patch.linked!==undefined) {
            wallpaper.configuration.LinkedPlayback=patch.linked
        } else if(patch.monitorTag!==undefined&&patch.companionTag!==undefined&&patch.folder===undefined){
            // Save tags alone; do not change the fallback source, timer or set.
            if(linkedRequested)return
            runPlaybackBatch(function(){
                wallpaper.configuration.MonitorTag=patch.monitorTag
                wallpaper.configuration.CompanionTag=patch.companionTag
                requestConfigurationWrite()
                refreshLibrary()
            })
            return
        } else if(patch.seconds!==undefined&&patch.folder===undefined){
            if(sourceMode!==0||linkedRequested||groupActive)return
            setRotationSeconds(patch.seconds)
            return
        } else {
            if (sourceMode!==0 || linkedRequested) return
            wallpaper.configuration.Folder=patch.folder
            wallpaper.configuration.MonitorTag=patch.monitorTag
            wallpaper.configuration.CompanionTag=patch.companionTag
            wallpaper.configuration.IncludeSubfolders=patch.recursive
            setRotationSeconds(patch.seconds!==undefined?patch.seconds:patch.minutes*60)
        }
        requestConfigurationWrite()
        refresh.restart()
    }
    PlasmaCore.Action {
        id: displaysAction
        text: qsTr("Displays")
        icon.name: "video-display"
        onTriggered: root.openLibrary(4)
    }
    PlasmaCore.Action { id: libraryAction; text: qsTr("Wallpaper Library"); icon.name: "view-grid"; onTriggered: { root.openLibrary() } }
    PlasmaCore.Action { id: playbackAction; text: qsTr("Playback and queue"); icon.name:"view-media-playlist"; enabled:root.sourceMode===0; onTriggered:root.openLibrary(3) }
    PlasmaCore.Action { id: previousAction; text: qsTr("Previous Wallpaper"); icon.name: "go-previous"; enabled: root.groupActive ? !!root.groupState.canPrevious : root.linkedRequested ? !!root.linkedState.canPrevious : root.back.length > 0; onTriggered: root.previous() }
    PlasmaCore.Action { id: pauseAction; text: root.effectivePaused ? qsTr("Resume Slideshow") : qsTr("Pause Slideshow"); icon.name: root.effectivePaused ? "media-playback-start" : "media-playback-pause"; enabled: root.groupActive ? root.groupState.count>0 : !root.linkedRequested || !!root.linkedState.ready; onTriggered: root.togglePause() }
    PlasmaCore.Action { id: openImageAction; text: qsTr("Open Current Image"); icon.name: "image-x-generic"; enabled: root.currentImage !== ""; onTriggered: Qt.openUrlExternally(root.currentImage) }
    PlasmaCore.Action { id: favouriteAction; text: root.favourites.indexOf(root.currentImage)>=0 ? qsTr("Remove from Favourites") : qsTr("Add to Favourites"); icon.name: "rating"; enabled: root.currentImage !== ""; onTriggered: root.toggleFavourite() }
    PlasmaCore.Action { id: statisticsAction; text: qsTr("View Wallpaper Statistics"); icon.name: "view-statistics"; onTriggered: { root.account(); dashboard.refresh(); dashboard.show(); dashboard.raise(); dashboard.requestActivate() } }
    PlasmaCore.Action { id: reshuffleAction; text: qsTr("Reshuffle Remaining Wallpapers"); icon.name: "view-refresh"; enabled: root.groupActive ? !!root.groupState.canShuffle : root.linkedRequested ? (root.linkedState.remaining || []).length > 1 : !root.sequentialCollection && root.state.queue.length > 1; onTriggered: root.reshufflePlayback() }
    PlasmaCore.Action { id: nextAction;
            text: qsTr("Next Wallpaper")
            icon.name: "go-next"
            enabled: root.initialized && (root.groupActive ? !!root.groupState.canNext : root.playbackReady && (root.linkedRequested ? !!root.linkedState.canNext : root.eligible().length > 1))
            onTriggered: {
                root.advance(true)
            }
        }
    PlasmaCore.Action { id: openFolderAction;
            text: qsTr("Open Wallpaper Folder")
            icon.name: "folder-open"
            enabled: root.currentImage.indexOf("file:") === 0 && root.currentImage.lastIndexOf("/") > 7
            onTriggered: {
                var imageUrl = root.currentImage
                Qt.openUrlExternally(imageUrl.substring(0, imageUrl.lastIndexOf("/") + 1))
            }
        }

    function setupNativeContextMenu() {
        // The native module is optional; retain the original actions if unavailable.
        var component = Qt.createComponent("NativeContextMenu.qml");
        if (component.status !== Component.Ready) {
            console.info("Arcane native context menu unavailable: " + component.errorString());
            return;
        }
        var bridge = component.createObject(root);
        if (!bridge) return;
        if (!bridge.attach(arcaneMenuAction)) {
            bridge.destroy();
            return;
        }
        for (var i = 0; i < groupedWallpaperActions.length; ++i) {
            if (!bridge.addAction(groupedWallpaperActions[i])) {
                bridge.destroy();
                return;
            }
        }
        bridge.setParentIcon(Qt.resolvedUrl("icons/arcane-wallpaper.svg"));
        nativeMenuBridge = bridge;
        nativeMenuReady = true;
    }
    property string monitorTag: (wallpaper.configuration.MonitorTag || "").trim()
    onMonitorTagChanged: { if (initialized && sourceMode === 0) refresh.restart() }
    property string configuredCompanionTag: (wallpaper.configuration.CompanionTag || "").trim()
    readonly property string companionTag: configuredCompanionTag || (monitorTag.toLowerCase() === "21x9" ? "16x9" : monitorTag.toLowerCase() === "16x9" ? "21x9" : "")
    property var pairIndex: ({pairs: [], byUrl: {}})
    onCompanionTagChanged: if (initialized && sourceMode === 0) { refresh.restart(); refreshLibrary(); }
    function updatePairIndex() {
        pairIndex = sourceMode === 0 && sourceReady && monitorTag && companionTag
            ? Pairs.detect(localEntries().map(function(row) { return row.url; }), monitorTag, companionTag)
            : {pairs: [], byUrl: {}};
    }
    function companionFor(url) { return pairIndex.byUrl[url] || ""; }
    function relativeDirectory(url) { return sourceMode === 0 ? Pairs.relativeDirectory(url, localFolderUrl) : ""; }
    function filenameFor(url) { return Pairs.filename(url); }
    readonly property bool linkedRequested: sourceMode === 0 && !!wallpaper.configuration.LinkedPlayback
    property QtObject linkBridge: null
    property var linkedState: ({ready:false, status:"waiting", urls:[], remaining:[]})
    property bool applyingLinked: false
    property bool localPaused: wallpaper.configuration.Paused
    onLocalPausedChanged: {
        if (initialized && linkedRequested && linkBridge && linkedState.ready && !applyingLinked)
            linkBridge.setPaused(localPaused)
        else if(initialized&&!restoringIndependent&&!groupActive&&!linkedRequested&&sourceMode===0)
            persistIndependent()
    }
    onLinkedRequestedChanged: {
        if (!initialized) return;
        if(linkedRequested)suspendIndependent()
        manualOverride="";
        if (!linkedRequested && linkBridge) linkBridge.leave();
        refresh.restart();
    }
    onSourceReadyChanged: {
        if (initialized && linkedRequested && !sourceReady && linkBridge) linkBridge.leave();
    }
    function applyLinkedState() {
        if (!linkBridge) return;
        linkedState = linkBridge.state;
        if (!linkedRequested || !linkedState.ready) { refreshLibrary(); return; }
        applyingLinked = true;
        if (wallpaper.configuration.Paused !== linkedState.paused) {
            account();
            wallpaper.configuration.Paused = linkedState.paused;
            wasPaused = linkedState.paused;
            requestConfigurationWrite();
        }
        applyingLinked = false;
        display(linkedState.url || "", linkedState.reason === "return");
        refreshLibrary();
    }
    function updateLinked() {
        if (!linkedRequested || !sourceReady || !monitorTag || !companionTag ||
            monitorTag.toLowerCase() === companionTag.toLowerCase()) {
            if (linkBridge) linkBridge.leave();
            linkedState = {ready:false, status:"waiting", urls:[], remaining:[]};
            refreshLibrary();
            return;
        }
        if (!linkBridge) {
            var component = Qt.createComponent("LinkedPlayback.qml");
            if (component.status !== Component.Ready) {
                linkedState = {ready:false, status:"unavailable", urls:[], remaining:[]};
                console.warn("Arcane linked playback: " + component.errorString());
                refreshLibrary();
                return;
            }
            linkBridge = component.createObject(root);
            if (!linkBridge) {
                linkedState = {ready:false, status:"unavailable", urls:[], remaining:[]};
                refreshLibrary();
                return;
            }
            linkBridge.stateChanged.connect(root.applyLinkedState);
        }
        updatePairIndex();
        var allowed = localEligible();
        var pairs = {};
        pairIndex.pairs.forEach(function(pair) {
            if (allowed.indexOf(pair.first) < 0) return;
            // Both monitors produce the same key, regardless of tag order.
            var key = JSON.stringify([pair.first, pair.second].sort());
            pairs[key] = pair.first;
        });
        linkBridge.configure(localFolderUrl, monitorTag, companionTag, pairs,
            rotationSeconds*1000, localPaused,
            currentImage || restoredDisplay);
    }
    function togglePause() {
        if(groupActive){groupCommand("pause");return}
        if (linkedRequested) {
            if (linkBridge && linkedState.ready) linkBridge.setPaused(!linkedState.paused);
            return;
        }
        account();
        wallpaper.configuration.Paused = !wallpaper.configuration.Paused;
        wasPaused = wallpaper.configuration.Paused;
        requestConfigurationWrite();
        updatePlaybackSnapshot();
    }
    function reshufflePlayback() {
        if(groupActive){groupCommand("reshuffle");return}
        if (linkedRequested) { if (linkBridge && linkedState.ready) linkBridge.reshuffle(); return; }
        if(sequentialCollection)return
        if(sourceMode===0&&(!playbackReady||independentKey!==playbackKey))return
        var before=QueueEditing.snapshot(state,forward)
        Rotation.shuffle(state.queue)
        if(sourceMode===0&&JSON.stringify(before.queue)!==JSON.stringify(state.queue))rememberQueueEdit(before,eligible())
        save(); persistPlayback();
    }
    function isUnseen(url) {
        return groupActive ? (groupState.remaining || []).indexOf(url)>=0 : linkedRequested ? (linkedState.remaining || []).indexOf(url) >= 0 : state.queue.indexOf(url) >= 0;
    }
    readonly property int rotationSeconds:Math.max(5,Math.min(86400,wallpaper.configuration.RotationSeconds>0?wallpaper.configuration.RotationSeconds:Math.max(1,wallpaper.configuration.Minutes)*60))
    readonly property int rotationMinutes:Math.ceil(rotationSeconds/60)
    function setRotationSeconds(seconds){
        if(seconds<5||seconds>86400)return
        wallpaper.configuration.RotationSeconds=seconds
        wallpaper.configuration.Minutes=Math.ceil(seconds/60)
        requestConfigurationWrite()
        updatePlaybackSnapshot()
    }
    onRotationSecondsChanged:if(initialized){
        if(linkedRequested)refresh.restart()
        else if(rotationRunning)restartRotationTimer()
        updatePlaybackSnapshot()
    }
    property bool includeSubfolders: wallpaper.configuration.IncludeSubfolders || false
    property QtObject recursiveScanner: null
    property var recursiveEntries: []
    property string recursiveSignature: ""
    property string recursiveFolder: ""
    property bool recursiveReady: false
    property string recursiveError: ""
    onIncludeSubfoldersChanged: if (initialized && sourceMode === 0) prepareLocalScan()

    function prepareLocalScan() {
        recursiveReady = false;
        recursiveFolder = "";
        recursiveEntries = [];
        recursiveSignature = "";
        recursiveError = "";
        scanKick.stop();
        if (missingLocalFolder) {
            if(!groupActive && !collectionActive)display("", false);
            refreshLibrary();
            return;
        }
        if (includeSubfolders && localFolderUrl) scanKick.restart();
        else refresh.restart();
    }

    function scanRecursive() {
        if (!initialized || sourceMode !== 0 || !includeSubfolders || !localFolderUrl) return;
        if (!recursiveScanner) {
            var component = Qt.createComponent("RecursiveScanner.qml");
            if (component.status !== Component.Ready) {
                recursiveError = qsTr("Recursive scanner unavailable. Install the updated Arcane native module.");
                console.warn("Arcane recursive scanner: " + component.errorString());
                refreshLibrary();
                return;
            }
            recursiveScanner = component.createObject(root);
            if (!recursiveScanner) {
                recursiveError = qsTr("Could not initialise recursive scanner.");
                refreshLibrary();
                return;
            }
        }
        var result = recursiveScanner.scan(localFolderUrl);
        if (!result.ok) {
            recursiveReady = false;
            recursiveError = result.error;
            refreshLibrary();
            return;
        }
        var rows = [];
        for (var i = 0; i < result.entries.length; ++i) {
            var entry = result.entries[i];
            rows.push({url: entry.url.toString(), size: entry.size, modified: entry.modified});
        }
        var signature = JSON.stringify(rows.map(function(row) {
            return [row.url, row.size, String(row.modified)];
        }));
        var changed = !recursiveReady || recursiveFolder !== localFolderUrl || recursiveSignature !== signature;
        recursiveError = "";
        if (changed) {
            recursiveEntries = rows;
            recursiveSignature = signature;
            recursiveFolder = localFolderUrl;
            recursiveReady = true;
            refresh.restart();
        }
    }

    Timer { id: scanKick; interval: 400; onTriggered: root.scanRecursive() }
    Timer {
        interval: 30000
        repeat: true
        running: root.initialized && root.sourceMode === 0 && root.includeSubfolders && root.localFolderUrl !== ""
        onTriggered: root.scanRecursive()
    }

    property string folderPath: wallpaper.configuration.Folder || ""
    readonly property bool missingLocalFolder: sourceMode === 0 && folderPath.trim() === ""
    property string localFolderUrl: folderPath.trim() === "" ? "" : (folderPath.indexOf("file:")===0 ? folderPath : "file://" + folderPath.split("/").map(encodeURIComponent).join("/"))
    property int sourceMode: wallpaper.configuration.SourceMode || 0
    property string query: wallpaper.configuration.WallhavenQuery || "space"
    property bool nightshade: wallpaper.configuration.InterfaceTheme === 1
    property string categoryMask: ["110","100","010","001","111"][wallpaper.configuration.WallhavenCategory || 0] || "110"
    property string purityMask: ["100","110","010"][wallpaper.configuration.WallhavenPurity || 0] || "100"
    property string remoteKey: "wallhaven:" + query + ":" + wallpaper.configuration.WallhavenResolution + (categoryMask === "110" && purityMask === "100" ? "" : ":" + categoryMask + ":" + purityMask)
    property string folderUrl: sourceMode === 0 ? localFolderUrl : remoteKey
    property bool sourceReady: sourceMode === 0 ? (!missingLocalFolder && (includeSubfolders ? recursiveReady && recursiveFolder === localFolderUrl : catalog.status === FolderListModel.Ready)) : remoteImages.length > 0
    property var remoteImages: []
    property int requestGeneration: 0
    property bool fetching: false
    function loadRemote() {
        requestGeneration++;
        fetching=false;
        if(sourceMode!==1)return;
        var generation=requestGeneration, key=remoteKey;
        remoteImages=[];
        try { var saved=JSON.parse(wallpaper.configuration.RemoteCatalog); if(saved.key===key && Array.isArray(saved.urls))remoteImages=saved.urls; } catch(e) {}
        if(remoteImages.length)refresh.restart();
        fetching=true;
        var xhr=new XMLHttpRequest();
        var endpoint="https://wallhaven.cc/api/v1/search?q="+encodeURIComponent(query)+"&categories="+categoryMask+"&purity="+purityMask+"&sorting=random&atleast="+encodeURIComponent(wallpaper.configuration.WallhavenResolution || "1920x1080");
        xhr.onreadystatechange=function(){
            if(xhr.readyState!==XMLHttpRequest.DONE || generation!==requestGeneration)return;
            fetching=false;
            if(xhr.status!==200){console.warn("Arcane Wallhaven HTTP "+xhr.status);return;}
            try {
                var data=JSON.parse(xhr.responseText).data;
                var urls=data.map(function(item){return item.path;}).filter(function(u){return typeof u==="string" && /^https:\/\/w\.wallhaven\.cc\//.test(u);});
                if(!urls.length)return;
                var merged=remoteImages.slice(); urls.forEach(function(u){if(merged.indexOf(u)<0)merged.push(u);});
                remoteImages=merged;
                wallpaper.configuration.RemoteCatalog=JSON.stringify({key:key,urls:merged}); requestConfigurationWrite();
                refresh.restart();
            } catch(e){console.warn("Arcane Wallhaven: "+e);}
        };
        xhr.open("GET",endpoint); xhr.send();
    }
    Timer { interval: 1800000; repeat: true; running: root.initialized && root.sourceMode===1; onTriggered: if(!root.fetching)root.loadRemote() }
    property var state: ({folder:"",current:"",seen:[],queue:[]})
    property bool initialized: false
    property var identities: ({})
    function reconcileNames() {
        var fresh={}, old=identities, removed={}, added={};
        localEntries().forEach(function(row) {
            if(row.size>0 && row.modified) fresh[row.url]=String(row.size)+":"+String(row.modified);
        });
        Object.keys(old).forEach(function(u){if(!(u in fresh)){var k=old[u];(removed[k]||(removed[k]=[])).push(u);}});
        Object.keys(fresh).forEach(function(u){if(!(u in old)){var k=fresh[u];(added[k]||(added[k]=[])).push(u);}});
        if(state.folder===folderUrl) Object.keys(removed).forEach(function(k){
            if(removed[k].length!==1 || !added[k] || added[k].length!==1)return;
            var a=removed[k][0], b=added[k][0];
            if(Object.keys(old).filter(function(u){return old[u]===k;}).length!==1 || Object.keys(fresh).filter(function(u){return fresh[u]===k;}).length!==1)return;
            function replace(u){return u===a?b:u;}
            state.seen=state.seen.map(replace); state.queue=state.queue.map(replace); state.current=replace(state.current);
            back=back.map(replace); forward=forward.map(replace); favourites=favourites.map(replace); excluded=excluded.map(replace); wallpaper.configuration.Excluded=JSON.stringify(excluded); requestConfigurationWrite();
            Object.keys(statistics).forEach(function(m){var bucket=statistics[m];if(bucket && bucket[a] && !bucket[b]){bucket[b]=bucket[a];delete bucket[a];}});
            if(currentImage===a)currentImage=b;
        });
        identities=fresh; wallpaper.configuration.Identities=JSON.stringify(fresh); requestConfigurationWrite();
    }
    property string currentImage: ""
    property var statistics: ({})
    property var back: []
    property var forward: []
    property var favourites: []
    property var excluded: []
    property int libraryRevision: 0
    property string restoredDisplay: ""
    // KConfig already belongs to the individual Plasma wallpaper instance.
    // Keep sessions by source key in that configuration, separate from group state.
    property var independentSessions: ({})
    property var knownIndependentCollections:null
    property var legacyIndependent: null
    property string independentKey: ""
    property bool restoringIndependent: false
    property bool independentWritable: true
    property var independentQueueUndo: null
    function clearIndependentQueueUndo(){independentQueueUndo=null}
    function canUndoIndependentQueue(available){
        return !!independentQueueUndo&&sourceMode===0&&!groupActive&&!linkedRequested&&
            independentKey===playbackKey&&independentQueueUndo.after===QueueEditing.fingerprint(state,forward,currentImage,available)
    }
    function rememberQueueEdit(before,available){
        independentQueueUndo={before:before,after:QueueEditing.fingerprint(state,forward,currentImage,available)}
    }
    function editIndependentQueue(action,item,relative,expected,current){
        if(!initialized||sourceMode!==0||groupActive||linkedRequested||!playbackReady||
            !independentKey||independentKey!==playbackKey)return qsTr("Independent local playback is unavailable.")
        var available=eligible()
        // A catalogue update can arrive before the debounced refresh. Never
        // apply a queue action to a remainder from a different saved order.
        if(sequentialCollection?state.sequenceKey!==Sequence.rotationKey(sequenceOrder(available),collectionOrderMode):typeof state.sequenceKey==="string"){
            sync(false);return qsTr("Playback order changed. Try the queue action again.")
        }
        var order=QueueEditing.order(state,forward,currentImage,available)
        var expectedOrder=Array.prototype.slice.call(expected||[])
        if(current!==currentImage||JSON.stringify(expectedOrder)!==JSON.stringify(order))
            return qsTr("Playback changed. Try the queue action again.")
        if(action==="undo"){
            if(!canUndoIndependentQueue(available))return qsTr("No queue edit to undo.")
            var old=independentQueueUndo.before
            state={folder:state.folder,current:old.current,queue:old.queue.slice(),seen:old.seen.slice()}
            if(typeof old.sequenceKey==="string")state.sequenceKey=old.sequenceKey
            forward=old.forward.slice()
            clearIndependentQueueUndo()
        }else{
            var result=QueueEditing.edit(state,forward,currentImage,available,action,item,relative,expectedOrder,current)
            if(result.error)return qsTr("The queue changed or the selected item is no longer available.")
            if(result.unchanged)return ""
            var before=QueueEditing.snapshot(state,forward)
            state=result.rotation;forward=result.forward
            rememberQueueEdit(before,available)
            if(result.playNow){advance(true);return ""}
        }
        save();persistPlayback();libraryRevision++;refreshLibrary()
        return ""
    }
    function pruneIndependentSessions(collections){
        // Invoked only after a valid catalogue read, including on startup.
        // Retain histories when the catalogue is unreadable; never rewrite a
        // malformed saved document that we deliberately could not decode.
        knownIndependentCollections=collections
        if(legacyIndependent&&Independent.isDeletedCollection(legacyIndependent.rotation.folder,collections))legacyIndependent=null
        if(!independentWritable)return
        var next=Independent.pruneDeletedCollections(independentSessions,collections)
        if(next===independentSessions)return
        independentSessions=next
        wallpaper.configuration.IndependentPlayback=JSON.stringify({schemaVersion:1,sessions:next})
        requestConfigurationWrite()
    }
    function rememberIndependent(){
        if(!independentKey||restoringIndependent||state.folder!==independentKey||Independent.isDeletedCollection(independentKey,knownIndependentCollections))return
        // An out-of-pool one-off override is not a persistent rotation member.
        var shown=manualOverride?(back[back.length-1]||state.current):currentImage
        var record=Independent.snapshot(state,back,forward,shown,wallpaper.configuration.Paused)
        if(JSON.stringify(independentSessions[independentKey])===JSON.stringify(record))return
        var next=Object.assign({},independentSessions)
        next[independentKey]=record
        independentSessions=next
        if(independentWritable){
            wallpaper.configuration.IndependentPlayback=JSON.stringify({schemaVersion:1,sessions:next})
            requestConfigurationWrite()
        }
    }
    function persistIndependent(){
        if(sourceMode===0&&!groupActive&&!linkedRequested&&independentKey===playbackKey)
            rememberIndependent()
    }
    function suspendIndependent(){
        clearIndependentQueueUndo()
        if(!independentKey)return
        rememberIndependent()
        independentKey=""
    }
    function restoreIndependent(key){
        var record=Independent.get(independentSessions,key,legacyIndependent,wallpaper.configuration.Paused)
        if(legacyIndependent&&legacyIndependent.rotation.folder===key)legacyIndependent=null
        state=record.rotation
        back=record.back;forward=record.forward
        restoredDisplay=record.display
        independentKey=key
        if(wallpaper.configuration.Paused!==record.paused){
            account()
            wallpaper.configuration.Paused=record.paused
            wasPaused=record.paused
        }
    }
    function localEligible() { return files().filter(function(u){return excluded.indexOf(u)<0;}); }
    function eligible() { return groupActive ? (groupState.urls || []) : linkedRequested ? (linkedState.urls || []) : localEligible(); }
    function toggleExcluded(url) {
        clearIndependentQueueUndo()
        var a=excluded.slice(), i=a.indexOf(url);
        if(i>=0)a.splice(i,1); else a.push(url);
        excluded=a; wallpaper.configuration.Excluded=JSON.stringify(a); requestConfigurationWrite();
        back=back.filter(function(u){return excluded.indexOf(u)<0;});
        forward=forward.filter(function(u){return excluded.indexOf(u)<0;});
        sync(false); refreshLibrary();
    }
    function selectWallpaper(url) {
        if(!initialized || groupActive || !playbackReady || eligible().indexOf(url)<0)return;
        if (linkedRequested) { if (linkBridge) linkBridge.select(url); return; }
        if(sourceMode===0&&independentKey!==playbackKey){sync(false);if(independentKey!==playbackKey)return}
        manualOverride="";
        if(url===currentImage)return;
        clearIndependentQueueUndo()
        var available=eligible()
        reconcileRotation(available)
        if(sequentialCollection){
            state.current=url
            Sequence.resetRemainder(state,sequenceOrder(available),collectionOrderMode)
        }else{
            state.queue=state.queue.filter(function(u){return u!==url;});
            if(state.seen.indexOf(url)<0)state.seen.push(url);
            state.current=url;
        }
        if(currentImage)back=back.concat([currentImage]).slice(-200);
        forward=[]; display(url,false); save(); persistPlayback();
        if(rotationRunning)restartRotationTimer();
        refreshLibrary();
    }
    function toggleLibraryFavourite(url) {
        var a=favourites.slice(), i=a.indexOf(url);
        if(i>=0)a.splice(i,1); else {a.push(url);Stats.record(statistics,Date.now(),url).favourites++;}
        favourites=a; account(); persistPlayback(); refreshLibrary();
    }
    property double lastTick: 0
    property bool wasPaused: false
    function persistPlayback() { wallpaper.configuration.Playback=JSON.stringify({back:back,forward:forward,favourites:favourites,display:currentImage}); requestConfigurationWrite(); persistIndependent(); updatePlaybackSnapshot(); }
    function account() {
        var now=Date.now();
        if(lastTick && now-lastTick <= 65000) Stats.elapsed(statistics,lastTick,now,currentImage,wasPaused);
        lastTick=now; wasPaused=effectivePaused;
        wallpaper.configuration.Statistics=JSON.stringify(statistics); requestConfigurationWrite();
    }
    function display(url,returned) {
        if(url===currentImage)return;
        var started=playbackDiagnosticsEnabled()?Date.now():0
        account(); currentImage=url;
        traceDesktop("desktop-source-dispatched",started)
        if(url) { var r=Stats.record(statistics,Date.now(),url); r.views++; if(returned)r.returns++; }
        wallpaper.configuration.Statistics=JSON.stringify(statistics); requestConfigurationWrite(); persistPlayback();
        traceDesktop(playbackBatch.depth?"desktop-state-staged":"desktop-state-persisted",started)
    }
    function advance(manual) {
        if(sourceMode===0&&!groupActive&&!linkedRequested)
            return runPlaybackBatch(function(){return advanceImpl(manual)})
        return advanceImpl(manual)
    }
    function advanceImpl(manual) {
        if(!initialized)return;
        if(groupActive){if(manual)groupCommand("next");return}
        if(!playbackReady)return;
        if(sourceMode===0&&!linkedRequested&&independentKey!==playbackKey){sync(false);return}
        if (linkedRequested) {
            if (linkBridge && linkedState.canNext) {
                if (manual && currentImage) { account(); Stats.record(statistics,Date.now(),currentImage).skips++; }
                linkBridge.next();
            }
            return;
        }
        clearIndependentQueueUndo()
        manualOverride="";
        account(); var old=currentImage;
        if(manual && old) Stats.record(statistics,Date.now(),old).skips++;
        if(forward.length) { var f=forward.slice(); var target=f.pop(); forward=f; if(eligible().indexOf(target)>=0) { if(old)back=back.concat([old]).slice(-200); display(target,true); } else sync(true); }
        else sync(true);
        account(); persistPlayback(); if(rotationRunning)restartRotationTimer();
    }
    function previous() {
        if(sourceMode===0&&!groupActive&&!linkedRequested)
            return runPlaybackBatch(function(){return previousImpl()})
        return previousImpl()
    }
    function previousImpl() {
        if(groupActive){groupCommand("previous");return}
        manualOverride="";
        if (linkedRequested) { if (linkBridge) linkBridge.previous(); return; }
        if(sourceMode===0&&(!playbackReady||independentKey!==playbackKey)){sync(false);return}
        clearIndependentQueueUndo()
        var b=back.slice(); var available=eligible();
        while(b.length) { var target=b.pop(); if(available.indexOf(target)>=0 && target!==currentImage) { if(currentImage)forward=forward.concat([currentImage]); back=b; display(target,true); if(rotationRunning)restartRotationTimer(); return; } }
        back=b; persistPlayback();
    }
    function toggleFavourite() {
        var a=favourites.slice();var i=a.indexOf(currentImage);if(i>=0)a.splice(i,1);else {a.push(currentImage);Stats.record(statistics,Date.now(),currentImage).favourites++;} favourites=a;account();persistPlayback(); refreshLibrary();
    }
    Timer { interval: 15000; running: root.initialized; repeat: true; onTriggered: root.account() }
    Component.onDestruction: { if (linkBridge) linkBridge.leave(); if(initialized)account() }

    function localEntries() {
        if (missingLocalFolder) return [];
        if (includeSubfolders)
            return recursiveReady && recursiveFolder === localFolderUrl ? recursiveEntries : [];
        var rows = [];
        for (var i=0; i<catalog.count; ++i)
            rows.push({url: catalog.get(i,"fileUrl").toString(), size: catalog.get(i,"fileSize"), modified: catalog.get(i,"fileModified")});
        return rows;
    }
    function allLocalFiles() {
        return localEntries().map(function(row) {return row.url;});
    }
    function files() {
        if(sourceMode===1)return remoteImages.slice();
        if(collectionActive)return collectionWaiting?[]:Array.prototype.slice.call(collectionState.urls||[]);
        var urls=allLocalFiles();
        // Existing tag-paired groups are deliberately unchanged in this stage.
        if (linkedRequested || !displayEndpoint)
            return MonitorTags.filter(urls,monitorTag);
        return Assignments.eligible(urls,assignmentDisplayId,
            function(url){return root.assignmentIds(url);},
            function(url){return MonitorTags.matches(url,root.monitorTag);});
    }
    function save() { wallpaper.configuration.Rotation=JSON.stringify(state); requestConfigurationWrite(); }
    function sync(advance) {
        if(!initialized) return;
        if(groupActive){refreshLibrary();return}
        if (linkedRequested) {
            if (sourceReady && folderUrl) reconcileNames();
            updateLinked();
            return;
        }
        if(!playbackReady || !playbackKey) {
            if(collectionSourceUnavailable){
                manualOverride=""
                suspendIndependent()
                display("",false)
            }else if(!groupActive&&!collectionActive&&missingLocalFolder)display("",false);
            return;
        }
        var a=eligible()
        // Do not replace a saved session with an empty transient scan or pool.
        if(sourceMode===0&&!a.length){
            if(collectionActive){
                manualOverride=""
                // Suspend before clearing the visible image, preserving the saved session.
                suspendIndependent()
                display("",false)
            }
            refreshLibrary()
            return
        }
        var switching=sourceMode===0&&independentKey!==playbackKey
        if(switching){
            clearIndependentQueueUndo()
            restoringIndependent=true
            restoreIndependent(playbackKey)
        }
        if(sourceMode===0&&!collectionActive)reconcileNames();
        if(state.folder!==playbackKey) { state={folder:playbackKey,current:"",seen:[],queue:[]}; back=[]; forward=[]; }
        if(switching){
            var restored=Independent.reconcile(Independent.snapshot(state,back,forward,restoredDisplay,wallpaper.configuration.Paused),a)
            state=restored.rotation;back=restored.back;forward=restored.forward;restoredDisplay=restored.display
        }
        reconcileRotation(a);
        if (sourceMode === 0) {
            back = back.filter(function(u) { return a.indexOf(u) >= 0; });
            forward = forward.filter(function(u) { return a.indexOf(u) >= 0; });
        }
        if(advance || !state.current) advanceRotation(a);
        if(switching||advance || !currentImage || (!manualOverride && a.indexOf(currentImage)<0)) {
            if(!switching&&currentImage && currentImage!==state.current && a.indexOf(currentImage)>=0) back=back.concat([currentImage]).slice(-200);
            var target=(!advance && (switching||!currentImage) && a.indexOf(restoredDisplay)>=0)?restoredDisplay:state.current;
            restoredDisplay=""; display(target,false);
        }
        if(switching){
            restoringIndependent=false
            if(rotationRunning)restartRotationTimer()
        }
        if(independentQueueUndo&&!canUndoIndependentQueue(a))clearIndependentQueueUndo()
        save(); persistPlayback(); libraryRevision++; refreshLibrary();
    }
    Component.onCompleted: {
        try { var s=JSON.parse(wallpaper.configuration.Rotation); if(s && Array.isArray(s.queue) && Array.isArray(s.seen)) state=s; } catch(e) {}
        try { statistics=JSON.parse(wallpaper.configuration.Statistics)||{}; } catch(e) {}
        try { var p=JSON.parse(wallpaper.configuration.Playback); back=p.back||[]; forward=p.forward||[]; favourites=p.favourites||[]; restoredDisplay=p.display||""; } catch(e) {}
        try { identities=JSON.parse(wallpaper.configuration.Identities)||{}; } catch(e) {}
        try { excluded=JSON.parse(wallpaper.configuration.Excluded)||[]; if(!Array.isArray(excluded))excluded=[]; } catch(e) {}
        var savedIndependent=Independent.read(wallpaper.configuration.IndependentPlayback)
        if(savedIndependent)independentSessions=savedIndependent.sessions
        else {independentWritable=false;console.warn("Arcane: invalid independent playback sessions; preserving saved configuration")}
        if(state.folder&&typeof state.folder==="string"&&state.folder.indexOf("wallhaven:")!==0&&
            Independent.strings(state.queue)&&Independent.strings(state.seen)&&Independent.strings(back)&&Independent.strings(forward))
            legacyIndependent=Independent.snapshot(state,back,forward,restoredDisplay,wallpaper.configuration.Paused)
        lastTick=Date.now(); wasPaused=wallpaper.configuration.Paused;
        initialized=true; if(sourceMode===1)loadRemote(); else prepareLocalScan();
        setupNativeContextMenu();
        setupDisplayEndpoint();
    }
    onFolderUrlChanged: { manualOverride=""; if(initialized) { if(sourceMode===1) { scanKick.stop(); loadRemote(); } else { requestGeneration++; fetching=false; prepareLocalScan(); } } }
    FolderListModel {
        id: catalog
        folder: root.localFolderUrl
        nameFilters: ["*.jpg","*.jpeg","*.png","*.webp","*.bmp","*.avif","*.JPG","*.JPEG","*.PNG","*.WEBP"]
        showDirs: false
        onStatusChanged: if (!root.includeSubfolders) refresh.restart()
        onCountChanged: if (!root.includeSubfolders) refresh.restart()
        onDataChanged: if (!root.includeSubfolders) refresh.restart()
    }
    Timer { id: refresh; interval: 400; onTriggered: root.sync(false) }
    readonly property bool rotationWanted: initialized && !groupActive && !linkedRequested && playbackReady && !wallpaper.configuration.Paused && playbackKey!=="" && (sourceMode!==0 || (!restoringIndependent && independentKey===playbackKey && libraryEligibleSnapshot.length>1))
    readonly property bool usesNativeRotation: sourceMode===0 && !!displayEndpoint
    readonly property bool rotationRunning: usesNativeRotation ? displayEndpoint.independentRunning : fallbackRotationTimer.running
    onRotationRunningChanged:if(initialized)updatePlaybackSnapshot()
    function restartRotationTimer(){
        if(usesNativeRotation)displayEndpoint.restartIndependentTimer()
        else if(fallbackRotationTimer.running)fallbackRotationTimer.restart()
    }
    Timer {
        id:fallbackRotationTimer
        interval:root.rotationSeconds*1000
        running:root.rotationWanted&&!root.usesNativeRotation
        repeat:true
        onTriggered:root.advance(false)
    }
    Window {
        id: dashboard; title: qsTr("Arcane Wallpaper Statistics"); width: 760; height: 650; minimumWidth: 480; minimumHeight: 400; color: root.nightshade ? "#210e15" : "#19151f"
        property var entries: []
        function refresh() { rotationSummary.text = "Rotation: " + root.state.seen.length + " seen / " + root.state.queue.length + " remaining"; entries=Stats.rows(root.statistics,period.currentIndex===0?Stats.month(Date.now()):"all"); }
        SystemPalette { id: systemPalette }
        ColumnLayout { anchors.fill: parent; anchors.margins: 18; spacing: 12
            QQC.Label { color: root.nightshade ? "#f5e0e6" : "#e8e0ef"; text: "Arcane Wallpaper Statistics"; font.pixelSize: 24 }
            QQC.Label { color: root.nightshade ? "#f5e0e6" : "#e8e0ef"; id: rotationSummary; text: "" }
            RowLayout {
                QQC.ComboBox { id: period; model: ["This month", "All time"]; onActivated: dashboard.refresh() }
                QQC.ComboBox { id: sort; model: ["Display time", "Most skipped", "Most viewed", "Most paused"]; onActivated: dashboard.refresh() }
                QQC.Button { text: "Refresh"; onClicked: { root.account(); dashboard.refresh() } }
            }
            QQC.Label { color: root.nightshade ? "#f5e0e6" : "#e8e0ef"; text: dashboard.entries.length ? "Longest displayed: " + decodeURIComponent(dashboard.entries[0].url.split('/').pop()) : "No statistics yet"; Layout.fillWidth: true; elide: Text.ElideRight }
            ListView { Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 8
                model: dashboard.entries.slice().sort(function(a,b){var k=["seconds","skips","views","paused"][sort.currentIndex];return b[k]-a[k]})
                delegate: RowLayout { width: ListView.view.width; height: 86; required property var modelData
                    Image { source: modelData.url; Layout.preferredWidth: 130; Layout.preferredHeight: 80; fillMode: Image.PreserveAspectFit; sourceSize.width: 260; asynchronous: true }
                    ColumnLayout { Layout.fillWidth: true
                        QQC.Label { color: root.nightshade ? "#f5e0e6" : "#e8e0ef"; text: decodeURIComponent(modelData.url.split('/').pop()); elide: Text.ElideRight; Layout.fillWidth: true; font.bold: true }
                        QQC.Label { color: root.nightshade ? "#f5e0e6" : "#e8e0ef"; text: Math.floor(modelData.seconds/3600)+"h "+Math.floor(modelData.seconds%3600/60)+"m displayed · "+modelData.views+" views · "+modelData.skips+" skips"; wrapMode: Text.Wrap; Layout.fillWidth: true }
                        QQC.Label { color: root.nightshade ? "#f5e0e6" : "#e8e0ef"; text: Math.floor(modelData.paused/60)+"m paused · "+modelData.returns+" returns"+(root.favourites.indexOf(modelData.url)>=0?" · ★ Favourite":"") }
                    }
                }
            }
            QQC.Label { color: root.nightshade ? "#f5e0e6" : "#e8e0ef"; text: "Local statistics only. Display time is not a measure of attention."; wrapMode: Text.Wrap; Layout.fillWidth: true }
        }
    }
    property var library: null
    function openLibrary(page) {
        if(displayEndpoint&&displayEndpoint.workspaceLauncher)displayEndpoint.workspaceLauncher.prefer()
        if (!library) {
            var component = Qt.createComponent("LibraryWindow.qml");
            if (component.status !== Component.Ready) { console.warn("Arcane library: " + component.errorString()); return; }
            library = component.createObject(root, {engine: root, dashboard: dashboard});
            if (!library) { console.warn("Arcane library creation failed: " + component.errorString()); return; }
        }
        library.refresh(); library.show(); library.raise(); library.requestActivate();
        library.navigate(page===undefined?0:page)
    }
    function playbackDiagnosticsEnabled(){
        return !!displayEndpoint&&typeof displayEndpoint.playbackDiagnostics==="function"&&displayEndpoint.playbackDiagnostics()
    }
    function traceDesktop(stage,started){
        if(started>0)console.log("ARCANE_TRANSITION "+JSON.stringify({stage:stage,at:Date.now(),elapsedMs:Date.now()-started,display:assignmentDisplayId}))
    }
    function refreshLibrary() {
        if(PlaybackBatch.defer(playbackBatch,"library"))return
        var started=playbackDiagnosticsEnabled()?Date.now():0
        updateLibrarySnapshot()
        traceDesktop("library-snapshot",started)
        if(library&&library.visible){
            var uiStart=started?Date.now():0
            library.requestBackgroundRefresh()
            traceDesktop(library.deferredLibraryRefresh?"library-deferred":"library-refresh",uiStart)
        }
    }
    Rectangle { anchors.fill: parent; color: "black" }
    Rectangle {
        anchors.centerIn:parent
        width:Math.min(440,Math.max(0,root.width-48))
        height:emptyCollectionText.implicitHeight+32
        radius:10;color:root.nightshade?"#210e15":"#19151f";z:3
        visible:root.initialized&&(root.sourceSuspended?!desktopArtwork.hasArtwork:
            root.collectionActive&&root.libraryEligibleSnapshot.length===0)
        Text {
            id:emptyCollectionText
            anchors.left:parent.left;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;anchors.margins:16
            wrapMode:Text.WordWrap;horizontalAlignment:Text.AlignHCenter;color:"#f5e8ef"
            text:root.sourceSuspended?qsTr("Wallpaper source unavailable. Playback will resume when artwork is accessible."):
                qsTr("No eligible wallpapers in %1. Check collection membership, file availability and solo exclusions.").arg(root.collectionState.name||"")
        }
    }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(440, Math.max(0, root.width - 48))
        height: missingFolderText.implicitHeight + 40
        radius: 10
        color: root.nightshade ? "#210e15" : "#19151f"
        border.color: root.nightshade ? "#a85b72" : "#9665c9"
        visible: root.initialized && !root.groupActive && !root.collectionActive && root.missingLocalFolder
        z: 3
        Column {
            id: missingFolderText
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: 20
            spacing: 8
            Text {
                width: parent.width
                text: qsTr("Arcane Wallpaper")
                color: root.nightshade ? "#e5bdca" : "#d8c2f0"
                font.pixelSize: 20
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
            Text {
                width: parent.width
                text: qsTr("No wallpaper folder selected")
                color: "#f5e8ef"
                font.pixelSize: 16
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
            Text {
                width: parent.width
                text: qsTr("Right-click the desktop, open Wallpaper Library and select Setup Wizard to choose your wallpaper folders.")
                color: "#cfc4d5"
                font.pixelSize: 14
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
        }
    }
    property double desktopDecodeStarted:0
    onCurrentImageChanged:desktopDecodeStarted=currentImage&&playbackDiagnosticsEnabled()?Date.now():0
    DesktopArtwork {
        id:desktopArtwork
        anchors.fill:parent
        source:root.currentImage
        contextKey:root.artworkContext
        suspended:root.sourceSuspended
        transitionMs:wallpaper.configuration.TransitionMs
        onImageReady:{
            root.traceDesktop("desktop-image-ready",root.desktopDecodeStarted)
            root.desktopDecodeStarted=0
        }
    }
}
