import QtQuick
import QtQuick.Window
import QtTest
import Arcane.Wallpaper.Native 1.0 as Native
import "../../contents/ui" as UI

Item {
    width:800;height:600
    UI.ImagePreviewCanvas {id:preview;width:640;height:360;onZoomRequested:function(value){zoom=value}}
    Native.WindowIdentity {id:identity}
    Window {id:iconWindow;width:100;height:100;visible:false}
    TestCase {
        name:"ImagePreview"
        when:windowShown
        function test_realImageFitAndCrop(){
            preview.imageUrl=testFixture.urls.starWide
            tryCompare(preview,"imageStatus",Image.Ready,10000)
            tryVerify(function(){return preview.imagePaintedWidth>100&&preview.imagePaintedHeight>100})
            compare(preview.frameWidth,preview.imagePaintedWidth)
            verify(Math.abs(preview.frameHeight-preview.imagePaintedHeight)<1)
            var fitWidth=preview.frameWidth
            preview.zoom=2
            tryCompare(preview,"frameWidth",fitWidth*2)
            preview.cropMode=true;preview.targetWidth=2560;preview.targetHeight=1440
            tryVerify(function(){return Math.abs(preview.frameWidth/preview.frameHeight-16/9)<0.001})
            verify(preview.imagePaintedWidth>=preview.frameWidth-1)
            verify(preview.imagePaintedHeight>=preview.frameHeight-1)
            preview.cropMode=false;preview.zoom=1
            preview.imageUrl=testFixture.urls.starRegular
            tryCompare(preview,"imageStatus",Image.Ready,10000)
            tryVerify(function(){return preview.imagePaintedWidth>100&&preview.imagePaintedHeight>100})
            preview.imageUrl=""
            tryCompare(preview,"imageStatus",Image.Null)
        }
        function test_pointerZoomAndPan(){
            preview.cropMode=false;preview.zoom=1;preview.resetPan()
            preview.imageUrl=testFixture.urls.starWide
            tryCompare(preview,"imageStatus",Image.Ready,10000)
            var pointer=findChild(preview,"previewPointer")
            verify(pointer)
            var originalWidth=preview.frameWidth
            mouseWheel(pointer,320,180,0,120,Qt.NoButton,Qt.NoModifier)
            compare(preview.zoom,1)
            mouseWheel(pointer,320,180,0,120,Qt.NoButton,Qt.ControlModifier)
            tryVerify(function(){return preview.zoom>1})
            verify(Math.abs(preview.frameWidth-originalWidth*1.2)<1)
            // A centre zoom should preserve the centre of the artwork.
            verify(Math.abs(preview.panX-(preview.frameWidth-preview.width)/2)<1)
            preview.zoomAt(3,320,180)
            var oldPan=preview.panX
            mousePress(pointer,320,180,Qt.LeftButton)
            mouseMove(pointer,240,180)
            mouseRelease(pointer,240,180,Qt.LeftButton)
            tryVerify(function(){return preview.panX>oldPan})
            preview.zoomAt(20,320,180)
            compare(preview.zoom,4)
            preview.zoomAt(0,320,180)
            compare(preview.zoom,1)
            compare(preview.panX,0)
            compare(preview.panY,0)
            preview.cropMode=true
            mouseWheel(pointer,320,180,0,120,Qt.NoButton,Qt.ControlModifier)
            compare(preview.zoom,1)
            preview.cropMode=false;preview.imageUrl=""
        }
        function test_perWindowIcon(){
            verify(!identity.apply(preview,testFixture.urls.starWide))
            verify(identity.apply(iconWindow,testFixture.urls.starWide))
        }
    }
}
