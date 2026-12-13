import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import QtQuick.Controls as QQC

Item {
    id:root
    property url imageUrl:""
    property real zoom:1
    signal zoomRequested(real value)
    property bool cropMode:false
    property real targetWidth:16
    property real targetHeight:9
    readonly property int imageStatus:art.status
    readonly property real imagePaintedWidth:art.paintedWidth
    readonly property real imagePaintedHeight:art.paintedHeight
    readonly property real frameWidth:frame.width
    readonly property real frameHeight:frame.height
    readonly property real panX:viewport.contentX
    readonly property real panY:viewport.contentY
    function clamp(value,minimum,maximum){return Math.max(minimum,Math.min(maximum,value))}
    function panTo(x,y){
        viewport.contentX=clamp(x,0,Math.max(0,viewport.contentWidth-viewport.width))
        viewport.contentY=clamp(y,0,Math.max(0,viewport.contentHeight-viewport.height))
    }
    function resetPan(){viewport.cancelFlick();panTo(0,0)}
    function zoomAt(value,x,y){
        if(cropMode||art.status!==Image.Ready)return
        var next=clamp(value,1,4)
        if(Math.abs(next-zoom)<0.0001)return
        viewport.cancelFlick()
        // Store the point in artwork coordinates before changing the fit scale.
        var u=clamp((viewport.contentX+x-frame.x)/frame.width,0,1)
        var v=clamp((viewport.contentY+y-frame.y)/frame.height,0,1)
        zoomRequested(next)
        var w=Math.max(1,frame.fittedWidth*next),h=Math.max(1,w/frame.aspect)
        var left=Math.max(0,(viewport.width-w)/2),top=Math.max(0,(viewport.height-h)/2)
        viewport.contentX=clamp(left+u*w-x,0,Math.max(0,w-viewport.width))
        viewport.contentY=clamp(top+v*h-y,0,Math.max(0,h-viewport.height))
    }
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
    MouseArea {
        id:previewMouse
        objectName:"previewPointer"
        anchors.fill:parent
        acceptedButtons:root.cropMode?Qt.NoButton:Qt.LeftButton
        preventStealing:true
        hoverEnabled:true
        cursorShape:!root.cropMode&&root.zoom>1?(pressed?Qt.ClosedHandCursor:Qt.OpenHandCursor):Qt.ArrowCursor
        property real startX:0
        property real startY:0
        property real initialPanX:0
        property real initialPanY:0
        onPressed:function(mouse){
            viewport.cancelFlick()
            startX=mouse.x;startY=mouse.y
            initialPanX=viewport.contentX;initialPanY=viewport.contentY
        }
        onPositionChanged:function(mouse){
            if(pressed)root.panTo(initialPanX+startX-mouse.x,initialPanY+startY-mouse.y)
        }
        onWheel:function(wheel){
            if(root.cropMode||!(wheel.modifiers&Qt.ControlModifier)){
                wheel.accepted=false
                return
            }
            var steps=wheel.angleDelta.y?wheel.angleDelta.y/120:wheel.pixelDelta.y/60
            if(steps)root.zoomAt(root.zoom*Math.pow(1.2,steps),wheel.x,wheel.y)
            wheel.accepted=true
        }
    }
    QQC.Label {
        anchors.centerIn:parent
        visible:art.status===Image.Loading
        text:qsTr("Loading wallpaper…")
        color:Native.Appearance.colors.muted
    }
    QQC.Label {
        anchors.centerIn:parent
        visible:art.status===Image.Error
        text:qsTr("Image could not be loaded")
        color:Native.Appearance.colors.warning
    }
}
