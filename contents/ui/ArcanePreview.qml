import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native

// Original identity remains available for catalogue actions and readiness tests.
// The provider returns a prepared tier; never route actual desktop playback here.
Image {
    id:preview
    property url originalSource:""
    property int previewEdge:512
    source: {
        var revision=Native.PreviewCache.revision
        return Native.PreviewCache.sourceFor(originalSource,previewEdge)
    }
    asynchronous:true
    cache:true
    retainWhileLoading:true
    fillMode:Image.PreserveAspectFit
}
