import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native

Native.DisplayControl {
    required property Item engine
    target: engine
    settings: engine.initialized ? ({
        sourceMode:engine.sourceMode, folder:engine.folderPath,
        monitorTag:engine.monitorTag, companionTag:engine.configuredCompanionTag,
        recursive:engine.includeSubfolders, minutes:engine.rotationMinutes,
        linked:engine.linkedRequested, linkedStatus:engine.linkedState.status
    }) : ({})
    onSettingsRequested: function(patch) {engine.applyDisplaySettings(patch)}
}
