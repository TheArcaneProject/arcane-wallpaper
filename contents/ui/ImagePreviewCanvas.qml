import QtQuick
import QtQuick.Controls as QQC

Item {
    id:root
    property url imageUrl:""
    property real zoom:1
    property bool cropMode:false
    property real targetWidth:16
    property real targetHeight:9
    readonly property int imageStatus:art.status
    readonly property real imagePaintedWidth:art.paintedWidth
    readonly property real imagePaintedHeight:art.paintedHeight
    readonly property real frameWidth:frame.width
    readonly property real frameHeight:frame.height
    function resetPan(){viewport.contentX=0;viewport.contentY=0}
    onImageUrlChanged:resetPan()
    onCropModeChanged:resetPan()
    Flickable {
        id:viewport
        anchors.fill:parent;clip:true
        contentWidth:Math.max(width,frame.width)
        contentHeight:Math.max(height,frame.height)
        boundsBehavior:Flickable.StopAtBounds
        Rectangle {
            id:frame
            objectName:"imagePreviewFrame"
            readonly property real aspect:root.cropMode?
                Math.max(0.01,root.targetWidth/Math.max(1,root.targetHeight)):
                (art.status===Image.Ready&&art.sourceSize.width>0&&art.sourceSize.height>0?art.sourceSize.width/art.sourceSize.height:1)
            readonly property real fittedWidth:Math.min(viewport.width,viewport.height*aspect)
            width:Math.max(1,fittedWidth*(root.cropMode?1:Math.max(1,root.zoom)))
            height:Math.max(1,width/aspect)
            x:Math.max(0,(viewport.width-width)/2)
            y:Math.max(0,(viewport.height-height)/2)
            color:"transparent";clip:true
            Image {
                id:art
                objectName:"previewArtwork"
                anchors.fill:parent
                source:root.imageUrl
                asynchronous:true
                cache:false
                fillMode:root.cropMode?Image.PreserveAspectCrop:Image.PreserveAspectFit
                visible:status===Image.Ready
            }
        }
    }
    QQC.Label {
        anchors.centerIn:parent
        visible:art.status===Image.Loading
        text:qsTr("Loading wallpaper…")
        color:"#c9bfd2"
    }
    QQC.Label {
        anchors.centerIn:parent
        visible:art.status===Image.Error
        text:qsTr("Image could not be loaded")
        color:"#f0cc83"
    }
}
