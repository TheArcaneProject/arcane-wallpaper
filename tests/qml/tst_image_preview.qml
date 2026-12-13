import QtQuick
import QtQuick.Window
import QtTest
import Arcane.Wallpaper.Native 1.0 as Native
import "../../contents/ui" as UI

Item {
    width:800;height:600
    UI.ImagePreviewCanvas {id:preview;width:640;height:360}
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
        function test_perWindowIcon(){
            verify(!identity.apply(preview,testFixture.urls.starWide))
            verify(identity.apply(iconWindow,testFixture.urls.starWide))
        }
    }
}
