import QtQuick
import QtTest
import Arcane.Wallpaper.Native 1.0 as Native
import "../../contents/ui" as UI

Item {
    id:host
    width:1280;height:900
    Native.WallpaperCatalogue {id:catalogue}
    QtObject {
        id:fakeEngine
        property string assignmentError:""
        function centralDisplays(){return []}
        function centralFiles(){return []}
        function reloadAssignments(){}
        function filenameFor(u){return String(u).split("/").pop()}
    }
    Component {
        id:workspaceComponent
        UI.CollectionsPage {width:1200;height:850;engine:fakeEngine}
    }
    TestCase {
        name:"SequenceMembership"
        when:windowShown
        function test_sequenceReadableCanonicalIdentity() {
            var page=createTemporaryObject(workspaceComponent,host)
            verify(page)
            page.load("")
            page.chooseMonitorMode("single")
            var spaced=catalogue.canonicalImage(testFixture.urls.spaced)
            verify(spaced.indexOf("%20")>=0)
            var missing="file:///nonexistent-arcane-sequence%20missing.png"
            page.createFromImages([spaced,missing])
            var toggle=findChild(page,"toggleCollectionSequence")
            tryVerify(function(){return toggle.visible&&toggle.enabled&&toggle.width>0&&toggle.height>0})
            waitForRendering(page)
            wait(80)
            mouseClick(toggle)
            tryCompare(page,"sequenceActive",true)
            var editor=findChild(page,"collectionSequenceView")
            tryCompare(editor,"visible",true)
            compare(editor.entries.length,2)
            compare(editor.readableImages,[spaced])
            var grid=findChild(editor,"collectionSequenceGrid")
            tryVerify(function(){return !!grid.itemAtIndex(0)&&!!grid.itemAtIndex(1)})
            var readable=findChild(grid.itemAtIndex(editor.entries.indexOf(spaced)),"sequenceMembershipLabel")
            var unavailable=findChild(grid.itemAtIndex(editor.entries.indexOf(missing)),"sequenceMembershipLabel")
            verify(readable&&unavailable)
            verify(readable.text.indexOf("Unavailable")<0)
            compare(unavailable.text,"Unavailable or outside current folder membership")
        }
    }
}
