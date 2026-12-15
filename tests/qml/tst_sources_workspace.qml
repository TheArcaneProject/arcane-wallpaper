import QtQuick
import QtQuick.Controls as QQC
import QtTest
import "../../contents/ui" as UI

Item {
    id:host
    width:1150;height:620
    property string folder:"/wallpapers/Duo"
    property var saved:({})
    property string saveError:""
    property int rescans:0
    function reset(){
        var next={};next[folder]={enabled:true,recursive:true};saved=next
        saveError="";rescans=0
        page.reload()
    }
    QtObject {
        id:fakeScanner
        property var status:({"/wallpapers/Duo":"ready"})
        property var details:({"/wallpapers/Duo":{count:2,subfolders:1,bytes:1024,scannedAt:100000,files:[]}})
        property var files:[]
        property int uniqueBytes:1024
        property bool scanning:false
        signal changed()
        function rescan(){host.rescans++}
    }
    QtObject {
        id:fakeEngine
        property var displayEndpoint:({sourceScanner:fakeScanner})
        function reloadAssignments(){}
        function libraryFolderSettings(){return {managed:true,folders:JSON.parse(JSON.stringify(host.saved))}}
        function libraryFolderPath(url){return String(url)}
        function saveLibraryFolders(managed,expected,folders){
            if(host.saveError)return host.saveError
            host.saved=JSON.parse(JSON.stringify(folders));return ""
        }
        function rescanLibraryFolders(){host.rescans++}
    }
    UI.LibraryFoldersPage {
        id:page;anchors.fill:parent;engine:fakeEngine;embedded:true
        successNoticeDuration:120
    }
    SignalSpy {id:browseSpy;target:page;signalName:"browseSource"}
    TestCase {
        name:"SourcesWorkspace";when:windowShown
        function init(){host.reset();browseSpy.clear()}
        function cleanup(){host.width=1150;host.reset()}
        function folderItem(name){return findChild(page,name+"_"+host.folder)}
        function test_layoutAndBrowse(){
            var workspace=findChild(page,"sourcesWorkspace")
            var add=findChild(page,"addLibraryFolder")
            var refresh=findChild(page,"rescanLibraryFolders")
            verify(workspace&&add&&refresh)
            compare(workspace.width,920)
            verify(Math.abs(workspace.mapToItem(page,workspace.width/2,0).x-page.width/2)<2)
            compare(add.display,QQC.AbstractButton.IconOnly)
            compare(refresh.display,QQC.AbstractButton.IconOnly)
            verify(add.text.length>0&&refresh.text.length>0)
            tryVerify(function(){return !!folderItem("browseFolder")})
            compare(folderItem("folderStatus").text,"Ready")
            var browse=folderItem("browseFolder")
            verify(browse.enabled)
            mouseClick(browse,Math.round(browse.width/2),15)
            compare(browseSpy.count,1)
            compare(browseSpy.signalArguments[0][0],host.folder)
            mouseClick(refresh)
            compare(host.rescans,1)
            host.width=600
            tryCompare(workspace,"width",568)
        }
        function test_draftAndNotice(){
            var apply=findChild(page,"applySourceChanges")
            var discard=findChild(page,"discardFolderChanges")
            verify(apply&&discard)
            verify(!apply.visible)
            page.remove(host.folder)
            verify(page.dirty)
            verify(!!host.saved[host.folder])
            tryCompare(apply,"visible",true)
            mouseClick(discard)
            verify(!page.dirty)
            verify(!!page.folders[host.folder])
            var recursive=folderItem("folderRecursive")
            verify(recursive&&recursive.checked)
            mouseClick(recursive)
            compare(browseSpy.count,0)
            verify(page.dirty)
            host.saveError="Cannot save folders"
            page.save()
            compare(page.notice,"Cannot save folders")
            verify(page.problem)
            wait(250)
            compare(page.notice,"Cannot save folders")
            verify(host.saved[host.folder].recursive)
            host.saveError=""
            page.save()
            verify(!page.dirty)
            verify(!host.saved[host.folder].recursive)
            verify(!page.problem)
            compare(page.notice,"Library folders saved.")
            tryCompare(page,"notice","",1500)
        }
    }
}
