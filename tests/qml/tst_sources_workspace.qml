import QtQuick
import QtQuick.Controls as QQC
import QtTest
import "../../contents/ui" as UI

Item {
    id:host
    width:1150;height:620
    property string folder:"/wallpapers/Duo"
    property var saved:({})
    property bool managed:true
    property int saves:0
    property string saveError:""
    property int rescans:0
    function reset(){
        var next={};next[folder]={enabled:true,recursive:true};saved=next
        saveError="";rescans=0;managed=true;saves=0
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
        function libraryFolderSettings(){return {managed:host.managed,folders:JSON.parse(JSON.stringify(host.saved))}}
        function libraryFolderPath(url){return String(url)}
        function saveLibraryFolders(managed,expected,folders){
            if(host.saveError)return host.saveError
            host.saved=JSON.parse(JSON.stringify(folders));host.managed=true;host.saves++;return ""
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
        function cleanup(){fakeScanner.scanning=false;fakeScanner.changed();host.width=1150;host.reset()}
        function folderItem(name){return findChild(page,name+"_"+host.folder)}
        function test_configurationResultDismissal_data(){
            return [{tag:"successful reset",ok:true,reset:true},{tag:"failed restore",ok:false,reset:false}]
        }
        function test_configurationResultDismissal(data){
            verify(testCatalogueIsolation.seedConfigurationResult(data.ok,data.reset))
            page.showRestoreResult()
            var notice=findChild(page,"configurationResultNotice")
            var dismiss=findChild(page,"dismissConfigurationResult")
            verify(notice&&dismiss)
            tryVerify(function(){return notice.visible&&dismiss.visible&&dismiss.enabled&&dismiss.width>=34&&dismiss.height>=34})
            verify(page.restoreResult.message.indexOf("Recovery backup:")>=0)
            wait(80)
            mouseClick(dismiss)
            tryCompare(notice,"visible",false)
            verify(!page.restoreResult.created)
            verify(!testCatalogueIsolation.configurationResultExists())
            verify(testCatalogueIsolation.configurationRecoveryExists())
            page.showRestoreResult()
            compare(notice.visible,false)
        }
        function test_sourceBrowser(){
            var add=findChild(page,"addLibraryFolder")
            var browser=findChild(page,"sourceBrowser")
            var grid=findChild(page,"sourceBrowserGrid")
            verify(add&&browser&&grid)
            mouseClick(add)
            tryCompare(browser,"visible",true)
            verify(browser.navigate(testFixture.folder))
            tryVerify(function(){return grid.count>=3})
            var folderIndex=-1
            for(var i=0;i<grid.count;i++)if(browser.isDirectory(i)&&String(browser.entry(i)).endsWith("/StarWars"))folderIndex=i
            verify(folderIndex>=0)
            grid.positionViewAtIndex(folderIndex,GridView.Contain)
            tryVerify(function(){return !!browser.entryItem(folderIndex)})
            mouseClick(browser.entryItem(folderIndex))
            tryVerify(function(){return browser.currentPath().endsWith("/StarWars")&&grid.count===2})
            verify(!browser.isDirectory(0))
            var before=JSON.stringify(page.folders)
            mouseClick(browser.entryItem(0))
            compare(JSON.stringify(page.folders),before)
            mouseClick(findChild(page,"cancelSourceBrowser"))
            tryCompare(browser,"visible",false)
            mouseClick(add)
            tryCompare(browser,"visible",true)
            tryVerify(function(){return browser.currentPath().endsWith("/StarWars")&&grid.count===2})
            mouseClick(findChild(page,"confirmSourceBrowser"))
            tryCompare(browser,"visible",false)
            verify(page.dirty)
            compare(host.saves,0)
        }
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
            var exportButton=findChild(page,"exportConfiguration"),importButton=findChild(page,"importConfiguration")
            verify(exportButton&&importButton&&exportButton.visible&&importButton.visible)
            compare(exportButton.display,QQC.AbstractButton.IconOnly)
            compare(importButton.display,QQC.AbstractButton.IconOnly)
            compare(exportButton.text,"Export Configuration")
            compare(importButton.text,"Import Configuration")
            verify(exportButton.enabled&&importButton.enabled)
            verify(exportButton.x<importButton.x)
            var resetButton=findChild(page,"resetConfiguration"),resetDialog=findChild(page,"configurationResetConfirm")
            verify(resetButton&&resetDialog&&!resetButton.visible)
            page.expertControls=true
            tryVerify(function(){return resetButton.visible&&resetButton.enabled})
            mouseClick(resetButton)
            tryCompare(resetDialog,"visible",true)
            mouseClick(findChild(page,"cancelConfigurationReset"))
            tryCompare(resetDialog,"visible",false)
            compare(host.saves,0)
            page.edit(host.folder,"recursive",false)
            verify(!exportButton.enabled&&!importButton.enabled&&!resetButton.enabled)
            page.reload()
            page.backupAllowed=false
            verify(!exportButton.enabled&&!importButton.enabled)
            page.backupAllowed=true
            verify(exportButton.enabled&&importButton.enabled&&resetButton.enabled)
            page.expertControls=false
            verify(!resetButton.visible)
            tryVerify(function(){return !!folderItem("browseFolder")})
            compare(folderItem("folderStatus").text,"Ready")
            var browse=folderItem("browseFolder")
            verify(browse.enabled)
            mouseClick(browse,Math.round(browse.width/2),15)
            compare(browseSpy.count,1)
            compare(browseSpy.signalArguments[0][0],host.folder)
            mouseClick(refresh)
            compare(host.rescans,1)
            var normalScale=page.sourceScale
            host.width=3200
            tryCompare(workspace,"width",1920)
            verify(page.sourceScale>normalScale)
            verify(Math.abs(workspace.mapToItem(page,workspace.width/2,0).x-page.width/2)<2)
            host.width=600
            tryCompare(workspace,"width",568)
        }
        function test_backgroundScanKeepsLayoutStable(){
            var add=findChild(page,"addLibraryFolder")
            var refresh=findChild(page,"rescanLibraryFolders")
            var progress=findChild(page,"sourceScanProgress")
            var summary=findChild(page,"sourceSummary_1")
            var list=findChild(page,"libraryFolderList")
            var status=folderItem("folderStatus")
            verify(add&&refresh&&progress&&summary&&list&&status)
            wait(50)
            var x=add.mapToItem(page,0,0).x
            var refreshX=refresh.mapToItem(page,0,0).x
            var listY=list.mapToItem(page,0,0).y
            var height=folderItem("libraryFolder").height
            var refreshColour=String(refresh.contentItem.color)
            verify(refresh.enabled)
            fakeScanner.scanning=true
            fakeScanner.changed()
            wait(50)
            compare(status.text,"Ready")
            compare(progress.running,false)
            verify(refresh.enabled)
            compare(String(refresh.contentItem.color),refreshColour)
            compare(add.mapToItem(page,0,0).x,x)
            compare(refresh.mapToItem(page,0,0).x,refreshX)
            compare(list.mapToItem(page,0,0).y,listY)
            compare(findChild(page,"sourceSummary_1"),summary)
            tryCompare(progress,"running",true,1000)
            verify(refresh.enabled)
            compare(String(refresh.contentItem.color),refreshColour)
            mouseClick(refresh)
            compare(host.rescans,0) // Existing scan satisfies the refresh request.
            compare(add.mapToItem(page,0,0).x,x)
            compare(status.text,"Ready")
            fakeScanner.details=({"/wallpapers/Duo":{count:2,subfolders:1,bytes:1024,scannedAt:130000,files:[]}})
            fakeScanner.scanning=false
            fakeScanner.changed()
            tryCompare(progress,"running",false)
            verify(refresh.enabled)
            compare(String(refresh.contentItem.color),refreshColour)
            compare(findChild(page,"sourceSummary_1"),summary)
            compare(folderItem("libraryFolder").height,height)
            compare(list.mapToItem(page,0,0).y,listY)
            compare(status.text,"Ready")
        }
        function test_unavailableSourceDistinguishedFromUnscanned(){
            var details=fakeScanner.details,statuses=fakeScanner.status
            var offline={};offline[host.folder]="unavailable"
            fakeScanner.status=offline;fakeScanner.details=({});fakeScanner.changed()
            tryCompare(folderItem("folderStatus"),"text","Unavailable")
            tryCompare(folderItem("folderSummary"),"text","Reconnect this folder to restore its wallpapers.")
            fakeScanner.status=statuses;fakeScanner.details=details;fakeScanner.changed()
            tryCompare(folderItem("folderStatus"),"text","Ready")
            verify(folderItem("folderSummary").text.indexOf("2 wallpapers")>=0)
        }
        function test_scanTimeTooltipUsesMinutes(){
            var original=fakeScanner.details
            var status=folderItem("folderStatus")
            verify(status)
            var next={}
            next[host.folder]={count:2,subfolders:1,bytes:1024,scannedAt:new Date(2026,11,15,5,30,23).getTime(),files:[]}
            fakeScanner.details=next
            fakeScanner.changed()
            tryCompare(status,"scanTooltip","Last scanned: 15 Dec 2026 · 05:30")
            next={};next[host.folder]={count:2,subfolders:1,bytes:1024,scannedAt:new Date(2026,11,15,5,30,53).getTime(),files:[]}
            fakeScanner.details=next
            fakeScanner.changed()
            compare(status.scanTooltip,"Last scanned: 15 Dec 2026 · 05:30")
            fakeScanner.details=original
            fakeScanner.changed()
        }
        function test_returnFromWizardRefreshesSavedSourcesWithoutDiscardingDraft(){
            // Open Sources before the first-run wizard commits its configuration.
            host.managed=false;host.saved=({});page.reload()
            compare(Object.keys(page.committed).length,0)
            compare(findChild(page,"emptySources").visible,true)
            page.visible=false
            host.managed=true
            var next={};next[host.folder]={enabled:true,recursive:true};host.saved=next
            page.visible=true
            tryVerify(function(){return page.managed&&!!page.committed[host.folder]})
            compare(Object.keys(page.folders).length,1)
            compare(findChild(page,"emptySources").visible,false)
            compare(page.scanner,fakeScanner)
            compare(page.dirty,false)
            compare(host.saves,0)
            // A hidden workspace may also contain an unsaved draft.
            page.edit(host.folder,"recursive",false)
            verify(page.dirty)
            page.visible=false
            next={};next[host.folder]={enabled:false,recursive:true};host.saved=next
            page.visible=true
            verify(page.dirty)
            compare(page.folders[host.folder].recursive,false)
            compare(page.folders[host.folder].enabled,true)
            compare(page.expected[host.folder].enabled,true)
            compare(host.saves,0)
            page.reload()
            compare(page.folders[host.folder].enabled,false)
            compare(page.dirty,false)
        }
        function test_freshInstallation(){
            host.managed=false;host.saved=({});page.reload()
            var warning=findChild(page,"pendingSourceChanges")
            var adoption=findChild(page,"legacySourceInvitation")
            var apply=findChild(page,"applySourceChanges")
            var empty=findChild(page,"emptySources")
            verify(warning&&adoption&&apply&&empty)
            compare(page.dirty,false)
            compare(page.canApply,false)
            compare(warning.visible,false)
            compare(adoption.visible,false)
            compare(apply.visible,false)
            compare(empty.visible,true)
            page.save()
            compare(host.saves,0)
            page.add(host.folder)
            tryCompare(empty,"visible",false)
            compare(warning.visible,true)
            compare(apply.visible,true)
            compare(adoption.visible,false)
            page.reload()
            compare(warning.visible,false)
            compare(apply.visible,false)
            page.add(host.folder)
            page.save()
            compare(host.saves,1)
            compare(page.managed,true)
            compare(warning.visible,false)
            compare(apply.visible,false)
            page.remove(host.folder)
            compare(warning.visible,true)
            compare(apply.visible,true)
            tryCompare(empty,"visible",true)
            page.save()
            compare(host.saves,2)
            compare(warning.visible,false)
            compare(apply.visible,false)
        }
        function test_adoptExistingFolders(){
            host.managed=false;page.reload()
            var warning=findChild(page,"pendingSourceChanges")
            var adoption=findChild(page,"legacySourceInvitation")
            var apply=findChild(page,"applySourceChanges")
            compare(page.dirty,false)
            compare(adoption.visible,true)
            compare(warning.visible,false)
            compare(apply.visible,true)
            compare(apply.text,"Adopt Folders")
            page.edit(host.folder,"recursive",false)
            compare(warning.visible,true)
            compare(apply.text,"Apply Changes")
            page.reload()
            compare(warning.visible,false)
            page.save()
            compare(host.saves,1)
            compare(page.managed,true)
            compare(adoption.visible,false)
            compare(apply.visible,false)
            verify(!!host.saved[host.folder])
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
            tryVerify(function(){return discard.visible&&discard.enabled&&discard.width>0&&discard.height>0})
            // Revealing both footer actions and the empty-state warning changes
            // the RowLayout geometry. Click only after the next layout pass.
            wait(80)
            verify(discard.mapToItem(page,discard.width,0).x<=apply.mapToItem(page,0,0).x)
            mouseClick(discard)
            tryCompare(page,"dirty",false)
            compare(host.saves,0)
            verify(!!host.saved[host.folder])
            verify(!!page.folders[host.folder])
            tryVerify(function(){var row=folderItem("folderRecursive");return row&&row.visible&&row.checked})
            var recursive=folderItem("folderRecursive")
            wait(80)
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
