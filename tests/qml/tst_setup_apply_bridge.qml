import QtQuick
import QtTest
import Arcane.Wallpaper.Native 1.0 as Native

Item {
    Native.SetupApplyController {id:controller}
    Native.WallpaperCatalogue {id:catalogue}
    SignalSpy {id:preparedSpy;target:controller;signalName:"prepared"}
    SignalSpy {id:finishedSpy;target:controller;signalName:"finished"}
    TestCase {
        name:"SetupApplyBridge"
        function test_declinedReviewDoesNotWrite(){
            verify(catalogue.reload())
            var before=JSON.stringify(catalogue.data)
            var folders={}
            // An empty explicit source map is valid, but must never be saved
            // without the final synchronous approval.
            var plan={expected:JSON.parse(before),names:{},folders:folders,changeFolders:true,
                registrations:[],companions:[],reviewedFiles:[]}
            verify(!controller.approvePrepared())
            verify(controller.prepareReview(plan))
            verify(!controller.prepareReview(plan))
            verify(!controller.approvePrepared())
            finishedSpy.wait(10000)
            compare(preparedSpy.count,1)
            compare(finishedSpy.count,1)
            verify(!finishedSpy.signalArguments[0][0].ok)
            verify(!controller.busy)
            verify(!controller.approvePrepared())
            verify(catalogue.reload())
            compare(JSON.stringify(catalogue.data),before)
        }
    }
}
