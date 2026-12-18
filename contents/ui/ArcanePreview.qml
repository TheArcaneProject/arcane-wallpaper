import QtQuick
import QtQuick.Controls as QQC
import Arcane.Wallpaper.Native 1.0 as Native

// Original identity remains available for catalogue actions and readiness tests.
// The provider returns a prepared tier; never route actual desktop playback here.
Image {
    id:preview
    property url originalSource:""
    property int previewEdge:512
    // Saved artwork must remain identifiable even when its file is absent.
    // Opt in only for retained membership views, not the scrolling library.
    property bool showUnavailable:false
    readonly property bool artworkUnavailable:showUnavailable&&String(originalSource)!==""&&status===Image.Error
    source: {
        var revision=Native.PreviewCache.revision
        return Native.PreviewCache.sourceFor(originalSource,previewEdge)
    }
    asynchronous:true
    cache:true
    retainWhileLoading:true
    fillMode:Image.PreserveAspectFit
    Loader {
        objectName:"unavailableArtworkPlaceholder"
        anchors.fill:parent
        active:preview.artworkUnavailable
        visible:active
        sourceComponent:Rectangle {
            radius:4
            color:Native.Appearance.colors.panel
            border.color:Native.Appearance.colors.border
            QQC.Label {
                objectName:"unavailableArtworkLabel"
                anchors.fill:parent;anchors.margins:4
                text:qsTr("Artwork Unavailable")
                color:Native.Appearance.colors.warning
                horizontalAlignment:Text.AlignHCenter
                verticalAlignment:Text.AlignVCenter
                wrapMode:Text.WordWrap
                font.pixelSize:11
                elide:Text.ElideRight
                clip:true
            }
        }
    }
}

