import QtQuick
import QtTest
import "../../contents/ui" as UI

Item {
    id:host
    width:1100;height:800
    QtObject {
        id:engine
        property bool nightshade:false
        property var stored:({managed:true,folders:{}})
        property int writes:0
        function libraryFolderSettings(){return stored}
        function saveLibraryFolders(){writes++;return "unexpected write"}
    }
    UI.SetupWizard {id:wizard;engine:engine;anchors.centerIn:parent}
    TestCase {
        name:"SetupWizardDraft"
        when:windowShown
        function test_navigationAndCancel(){
            wizard.openDraft()
            tryCompare(wizard,"visible",true)
            compare(wizard.step,0)
            verify(!wizard.dirty)
            wizard.next();wizard.next()
            compare(wizard.step,2)
            verify(wizard.addFolder(testFixture.folder))
            verify(wizard.dirty)
            verify(!wizard.addFolder(testFixture.folder))
            var path=Object.keys(wizard.folders)[0]
            wizard.changeFolder(path,"recursive",false)
            compare(wizard.folders[path].recursive,false)
            wizard.back()
            wizard.next()
            compare(wizard.folders[path].recursive,false)
            while(wizard.step<6)wizard.next()
            compare(wizard.step,6)
            wizard.next()
            compare(wizard.step,6)
            wizard.close()
            tryCompare(wizard,"visible",false)
            compare(engine.writes,0)
            compare(Object.keys(engine.stored.folders).length,0)
            wizard.openDraft()
            tryCompare(wizard,"visible",true)
            compare(wizard.step,0)
            verify(!wizard.dirty)
            compare(Object.keys(wizard.folders).length,0)
            wizard.close()
        }
    }
}
