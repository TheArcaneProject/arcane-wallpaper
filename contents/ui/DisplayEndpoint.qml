import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native

Native.DisplayControl {
    id: bridge
    required property Item engine
    property QtObject workspaceLauncher: Native.WorkspaceLauncher {
        setupSupported: !!bridge.engine && bridge.engine.initialized && bridge.engine.sourceMode===0
        onOpenRequested:if(bridge.engine)bridge.engine.openLibrary()
        onSetupRequested: {
            var engine=bridge.engine
            if(!engine||engine.sourceMode!==0)return
            engine.openLibrary()
            if(engine.library&&!(engine.library.setupWizard&&engine.library.setupWizard.visible))
                engine.library.openSetupWizard()
        }
    }
    property string snapshotKey: ""
    independentInterval: engine.rotationSeconds*1000
    independentRunning: engine.sourceMode===0 && engine.rotationWanted
    onIndependentTimeout: engine.advance(false)
    property QtObject imageIndex: Native.LibraryImageIndex {}
    readonly property bool managedLibrary: catalogue && catalogue.data.libraryFolders!==undefined
    property QtObject sourceScanner: Native.LibrarySourceScanner {
        folders: bridge.managedLibrary && bridge.engine.sourceMode===0 ? bridge.catalogue.data.libraryFolders : ({})
        onChanged: if(bridge.engine.initialized) {if(!scanning)Native.PreviewCache.prepare(files);bridge.engine.refreshLibrary()}
    }
    property QtObject catalogue: Native.WallpaperCatalogue {
        onChanged: bridge.publishCatalogue()
    }
    function publishCatalogue() {
        if (!catalogue || !engine || !engine.initialized) return
        var data=catalogue.data
        // Do this before the assignment-key early return: deleting an unused
        // collection may not change assignments, displays or saved scenes.
        if(!catalogue.error&&engine.pruneIndependentSessions)engine.pruneIndependentSessions(data.collections||{})
        var id=registeredDisplayId(data.displays || {})
        var key=JSON.stringify([id,data.displays || {},data.assignments || {},data.sets || {},catalogue.error])
        if (key===snapshotKey) return
        snapshotKey=key
        engine.updateAssignmentContext(id,data.displays || {},catalogue.error)
    }
    readonly property var collectionFolders: {
        if(!catalogue||!engine||!engine.initialized||engine.sourceMode!==0)return {}
        var data=catalogue.data
        var id=engine.assignmentDisplayId
        var collection=(data.displayCollections||{})[id]
        return ((data.collections||{})[collection]||{}).folders||({})
    }
    property QtObject collectionScanner: Native.LibrarySourceScanner {
        folders:bridge.collectionFolders
        onChanged:bridge.publishCollection()
    }
    function publishCollection(){
        if(!engine||!engine.initialized||!catalogue||catalogue.error)return
        var data=catalogue.data,registered=data.displays||({})
        var id=registeredDisplayId(registered)
        var collection=(data.displayCollections||{})[id]
        var wanted=((data.collections||{})[collection]||{}).folders||({})
        var matching=collectionScanner&&JSON.stringify(collectionScanner.folders)===JSON.stringify(wanted)
        var next=uniqueRegisteredEndpoint(id,registered)?catalogue.displayCollectionWithFolders(id,engine.centralFiles(),
            matching?collectionScanner.files:[],matching?collectionScanner.status:({})):({})
        engine.applyCollectionState(next)
        // A mount may disappear between scheduled scans. Invalidate the old
        // ready scan promptly without repeatedly scanning an unavailable root.
        if(matching&&!collectionScanner.scanning&&(next.unavailable||[]).some(function(path){
            return collectionScanner.status[path]==="ready"
        }))collectionScanner.rescan()
    }
    function reloadCatalogue() {
        if (catalogue) catalogue.reload()
        publishCatalogue()
        if(engine && engine.initialized){engine.applyGroupState(rotationState());publishCollection()}
    }
    property Timer cataloguePoll: Timer {
        interval: 2000
        repeat: true
        running: bridge.engine && bridge.engine.initialized && bridge.engine.sourceMode===0
        onTriggered: {bridge.reloadCatalogue();bridge.engine.updateLibraryUsage()}
    }
    Component.onCompleted: reloadCatalogue()
    onRegistryChanged: {
        publishCatalogue()
        if (engine) {engine.applyGroupState(rotationState());publishCollection();engine.refreshLibrary()}
    }
    // Only the active Super Set's compatible-fallback displays need the
    // extra library pool. Independent exclusions use their existing values.
    readonly property var activeSuperProfile: {
        var data=catalogue.data||({})
        var active=data.activeSuperSet||({})
        return (data.superSets||({}))[active.id]||({})
    }
    readonly property bool needsSuperCompatible: {
        var fallback=(activeSuperProfile.fallbacks||({}))[engine.assignmentDisplayId]||({})
        return fallback.policy==="compatible"&&engine.initialized&&engine.sourceMode===0
    }
    readonly property var superCompatible:needsSuperCompatible?engine.libraryFilesForDisplay():[]
    libraryState: engine.initialized ? ({
        files:engine.sourceMode===0 && engine.sourceReady ? engine.allLocalFiles() : [],
        eligible:engine.libraryEligibleSnapshot,
        current:engine.currentImage,ready:engine.playbackReady,usage:engine.libraryUsageSnapshot,
        managed:bridge.managedLibrary,managedFiles:bridge.sourceScanner.files,playback:engine.playbackSnapshot,
        superExcluded:engine.excluded,superCompatible:bridge.superCompatible
    }) : ({})
    onWallpaperRequested: function(url) {engine.displayFromLibrary(url)}
    onPlaybackRequested:function(action){engine.independentPlaybackCommand(action)}
    target: engine
    settings: engine.initialized ? ({
        sourceMode:engine.sourceMode, folder:engine.folderPath,
        monitorTag:engine.monitorTag, companionTag:engine.configuredCompanionTag,
        recursive:engine.includeSubfolders, minutes:engine.rotationMinutes, seconds:engine.rotationSeconds,
        linked:engine.linkedRequested, linkedStatus:engine.linkedState.status
    }) : ({})
    onSettingsRequested: function(patch) {engine.applyDisplaySettings(patch)}
}
