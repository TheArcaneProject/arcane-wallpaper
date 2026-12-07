import QtQuick
import QtQuick.Controls as QQC
import QtTest
import Arcane.Wallpaper.Native 1.0 as Native
import "../../contents/ui" as UI

Item {
    id: host
    width: 1280
    height: 900

    Native.WallpaperCatalogue { id: catalogue }
    QtObject {
        id: fakeEngine
        property string assignmentError: ""
        property var displays: []
        property int reloads: 0
        property string playbackMarker: "unchanged"
        function reloadAssignments() { reloads++ }
        function centralDisplays() { return displays }
        function filenameFor(u) { return String(u).split("/").pop() }
    }
    UI.BulkCompanionDialog {
        id: dialog
        parent: host
        engine: fakeEngine
        width: 1100
        height: 780
        x: 30
        y: 30
    }
    SignalSpy { id: savedSpy; target: dialog; signalName: "saved" }
    SignalSpy { id: reviewSpy; target: dialog; signalName: "reviewRequested" }

    TestCase {
        name: "BulkCompanionIntegration"
        when: windowShown

        function control(name) {
            var item = findChild(dialog,name)
            verify(item !== null && item !== undefined, "Missing control: " + name)
            return item
        }
        function ready() {
            var discover = control("discoverCompanions")
            tryCompare(discover,"enabled",true,10000)
            mouseClick(discover)
            tryCompare(dialog,"analysed",true,5000)
        }
        function start(folder) {
            dialog.openFor([testFixture.urls.starWide,testFixture.urls.starRegular])
            if (folder) dialog.folderPath = testFixture.folder
            tryCompare(dialog,"opened",true,5000)
            tryVerify(function(){return dialog.scope.length === (folder ? 14 : 2)},10000)
        }
        function countSets() {
            verify(catalogue.reload(),catalogue.error)
            return Object.keys(catalogue.data.sets || {}).length
        }

        function test_bulkWorkflow() {
            verify(catalogue.filePath.indexOf(testFixture.config + "/") === 0,
                   "Refusing to write outside the temporary catalogue")
            compare(countSets(),0)
            var a = catalogue.createDisplay("Ultrawide","TEST-A","test-main")
            var b = catalogue.createDisplay("Secondary","TEST-B","test-secondary")
            verify(a !== "" && b !== "",catalogue.error)
            fakeEngine.displays = [
                {id:a,label:"Ultrawide",monitorTag:"21x9",width:3440,height:1440,available:true,local:true},
                {id:b,label:"Secondary",monitorTag:"16x9",width:2560,height:1440,available:true,local:true}
            ]
            var collection = catalogue.saveCollection("",{},"Test collection",[],[])
            verify(collection !== "",catalogue.error)

            // Selection scope, cancellation and explicit approval.
            start(false)
            ready()
            compare(dialog.readyCount,1)
            compare(dialog.approved.length,0)
            compare(control("createCompanions").enabled,false)
            mouseClick(control("approveAllReady"))
            compare(dialog.approved.length,1)
            mouseClick(control("cancelCompanions"))
            tryCompare(dialog,"visible",false)
            compare(countSets(),0)

            // Recursive folder scan, actual native catalogue and metadata index.
            start(true)
            ready()
            compare(dialog.readyCount,2)
            compare(dialog.reviewCount,1)
            compare(dialog.existingCount,0)
            var star = dialog.proposals.find(function(p){return p.name==="StarWars"})
            verify(!!star)
            compare(star.members[a],catalogue.canonicalImage(testFixture.urls.starWide))
            compare(star.members[b],catalogue.canonicalImage(testFixture.urls.starRegular))
            var uncertain = dialog.proposals.find(function(p){return p.status==="review"})
            compare(uncertain.urls.length,10)
            compare(countSets(),0)

            mouseClick(control("approveAllReady"))
            compare(dialog.approved.length,2)
            verify(dialog.approved.indexOf(uncertain.id)<0)
            dialog.setName(star.id,"")
            tryCompare(control("createCompanions"),"enabled",false)
            dialog.setName(star.id,"Renamed Star Wars")
            tryCompare(control("createCompanions"),"enabled",true)
            var scanner = control("bulkScanner")
            scanner.rescan()
            tryCompare(scanner,"scanning",false,10000)
            // Re-run the scope handler with the same content in a different order.
            dialog.updateScope()
            compare(dialog.approved.length,2)
            compare(dialog.names[star.id],"Renamed Star Wars")
            mouseClick(control("clearApprovals"))
            compare(dialog.approved.length,0)
            mouseClick(control("approveAllReady"))
            compare(dialog.approved.length,2)

            var destination = control("collectionDestination")
            var index = dialog.destinations.findIndex(function(d){return d.id===collection})
            verify(index>0)
            destination.currentIndex=index
            savedSpy.clear()
            mouseClick(control("createCompanions"))
            tryCompare(savedSpy,"count",1,5000)
            compare(savedSpy.signalArguments[0][0],2)
            tryCompare(dialog,"visible",false)
            compare(countSets(),2)
            var sets = catalogue.data.sets
            verify(Object.keys(sets).some(function(k){return sets[k].name==="Renamed Star Wars"}))
            compare(catalogue.data.collections[collection].sets.length,2)
            compare(fakeEngine.playbackMarker,"unchanged")

            // A fresh discovery recognises both saved mappings and won't approve them.
            start(true)
            ready()
            compare(dialog.existingCount,2)
            compare(dialog.readyCount,0)
            compare(dialog.reviewCount,1)
            compare(control("approveAllReady").enabled,false)
            compare(control("createCompanions").enabled,false)
            mouseClick(control("cancelCompanions"))
            tryCompare(dialog,"visible",false)
            compare(countSets(),2)
        }
    }
}
