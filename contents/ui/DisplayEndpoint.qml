import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native

Native.DisplayControl {
    id: bridge
    required property Item engine
    property string snapshotKey: ""
    independentInterval: engine.rotationSeconds*1000
    independentRunning: engine.sourceMode===0 && engine.rotationWanted
    onIndependentTimeout: engine.advance(false)
    property QtObject imageIndex: Native.LibraryImageIndex {}
    readonly property bool managedLibrary: catalogue && catalogue.data.libraryFolders!==undefined
    property QtObject sourceScanner: Native.LibrarySourceScanner {
        folders: bridge.managedLibrary && bridge.engine.sourceMode===0 ? bridge.catalogue.data.libraryFolders : ({})
        onChanged: if(bridge.engine.initialized) bridge.engine.refreshLibrary()
    }
    property QtObject catalogue: Native.WallpaperCatalogue {
        onChanged: bridge.publishCatalogue()
    }
    function publishCatalogue() {
        if (!catalogue || !engine || !engine.initialized) return
        var data=catalogue.data
        var id=registeredDisplayId(data.displays || {})
        var key=JSON.stringify([id,data.displays || {},data.assignments || {},data.sets || {},catalogue.error])
        if (key===snapshotKey) return
        snapshotKey=key
        engine.updateAssignmentContext(id,data.displays || {},catalogue.error)
    }
    function publishCollection(){
        if(!engine||!engine.initialized||!catalogue||catalogue.error)return
        var data=catalogue.data,registered=data.displays||({})
        var id=registeredDisplayId(registered)
        var next=uniqueRegisteredEndpoint(id,registered)?catalogue.displayCollection(id,engine.centralFiles()):({})
        engine.applyCollectionState(next)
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
    libraryState: engine.initialized ? ({
        files:engine.sourceMode===0 && engine.sourceReady ? engine.allLocalFiles() : [],
        eligible:engine.libraryEligibleSnapshot,
        current:engine.currentImage,ready:engine.playbackReady,usage:engine.libraryUsageSnapshot,
        managed:bridge.managedLibrary,managedFiles:bridge.sourceScanner.files,playback:engine.playbackSnapshot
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
