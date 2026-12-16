import QtQuick
import QtTest
import Arcane.Wallpaper.Native 1.0 as Native
import "../../contents/ui" as UI

Item {
    id:host
    width:1200;height:850
    Native.WallpaperCatalogue {id:catalogue}
    QtObject {
        id:fakeEngine
        property string assignmentError:""
        property var libraryImageMetadata:({})
        property var savedSets:({
            sample:{name:"Test paired artwork",members:{wide:testFixture.urls.starWide,normal:testFixture.urls.starRegular}}
        })
        property string activated:""
        function reloadAssignments(){}
        function centralFiles(){return [testFixture.urls.starWide,testFixture.urls.starRegular]}
        function savedWallpaperSets(){return savedSets}
        function centralDisplays(){return [
            {id:"wide",label:"Wide",monitorTag:"21x9",width:3440,height:1440,available:true,local:true,ready:true},
            {id:"normal",label:"Normal",monitorTag:"16x9",width:2560,height:1440,available:true,local:true,ready:true}
        ]}
        function assignmentIds(url){return []}
        function filenameFor(url){return String(url).split("/").pop()}
        function activateWallpaperSet(id){activated=id;return ""}
    }
    UI.WallpaperSetsPage {id:setPage;anchors.fill:parent;engine:fakeEngine;embedded:true;visible:true}
    UI.CollectionsPage {id:collectionPage;anchors.fill:parent;engine:fakeEngine;embeddedWorkspace:true;visible:false;onManageSavedGroups:host.manageCount++}
    property int manageCount:0
    SignalSpy {id:sharedRequest;target:collectionPage;signalName:"sharedLibraryRequested"}
    SignalSpy {id:createdSpy;target:collectionPage;signalName:"setCreated"}
    TestCase {
        name:"GalleryNavigation"
        when:windowShown
        property string temporaryCollection:""
        function cleanup(){
            if(collectionPage.editing)collectionPage.load(collectionPage.editId)
            collectionPage.useSharedLibrary=false
            sharedRequest.clear()
            findChild(collectionPage,"setSourceMenu").close()
            if(!collectionPage.setsSidebarOpen)collectionPage.toggleSetsSidebar()
            collectionPage.setSidebarWidth=0;collectionPage.saveSidebarPreferences()
            collectionPage.visible=false
            setPage.visible=true
            if(temporaryCollection){
                catalogue.reload()
                var record=catalogue.data.collections[temporaryCollection]
                if(record)verify(catalogue.removeCollection(temporaryCollection,record),catalogue.error)
                temporaryCollection=""
            }
            setPage.load("")
            setPage.galleryQuery=""
        }
        function clickControl(page,name){
            var control=findChild(page,name)
            verify(!!control,name)
            tryVerify(function(){return control.visible&&control.enabled&&control.width>0&&control.height>0},2000,name)
            // Layout and hit-test geometry are updated on the next frame after switching modes.
            wait(80)
            mouseClick(control)
        }
        function test_newSetSignalOnlyAfterSuccessfulSave(){
            setPage.visible=false
            collectionPage.visible=true
            collectionPage.reload()
            collectionPage.requestDraft([testFixture.urls.parkWide])
            createdSpy.clear()
            findChild(collectionPage,"collectionName").text=""
            collectionPage.save(false)
            compare(createdSpy.count,0)
            findChild(collectionPage,"collectionName").text="Manual VM test"
            collectionPage.save(false)
            compare(createdSpy.count,1)
            temporaryCollection=collectionPage.editId
            verify(temporaryCollection!=="")
            compare(createdSpy.signalArguments[0][0],temporaryCollection)
            collectionPage.beginEdit()
            findChild(collectionPage,"collectionName").text="Manual VM test renamed"
            collectionPage.save(false)
            compare(createdSpy.count,1)
        }
        function test_collectionsBrowseAndEdit(){
            verify(catalogue.filePath.indexOf(testFixture.config+"/")===0)
            var id=catalogue.saveCollection("",{},"Gallery test collection",[testFixture.urls.parkWide],[])
            verify(id!=="",catalogue.error)
            temporaryCollection=id
            setPage.visible=false
            collectionPage.visible=true
            collectionPage.reload()
            collectionPage.requestLoad(id)
            compare(collectionPage.editing,false)
            compare(collectionPage.editId,id)
            var actions=findChild(collectionPage,"setHeaderActions")
            verify(actions)
            verify(findChild(collectionPage,"newCollection").parent!==actions)
            var newButton=findChild(collectionPage,"newCollection")
            var sidebar=findChild(collectionPage,"setsSidebar")
            verify(newButton.mapToItem(sidebar,0,0).x>=0)
            verify(newButton.mapToItem(sidebar,newButton.width,0).x<=sidebar.width+1)
            var gallery=findChild(collectionPage,"setsPreviewGallery")
            verify(gallery)
            tryVerify(function(){return gallery.count===1&&gallery.cellWidth>0})
            verify(!findChild(collectionPage,"setsThumbnailSize").visible)
            verify(gallery.contentHeight<=gallery.height+1)
            compare(findChild(collectionPage,"playSavedSet").parent,actions)
            compare(findChild(collectionPage,"editCollection").parent,actions)
            compare(findChild(collectionPage,"collectionName").visible,false)
            clickControl(collectionPage,"editCollection")
            compare(collectionPage.editing,true)
            verify(findChild(collectionPage,"collectionName").visible)
            findChild(collectionPage,"collectionName").text="Unsaved name"
            verify(collectionPage.dirty)
            clickControl(collectionPage,"discardCollection")
            compare(collectionPage.editing,false)
            compare(collectionPage.dirty,false)
            compare(findChild(collectionPage,"collectionName").text,"Gallery test collection")
            clickControl(collectionPage,"newCollection")
            var sources=findChild(collectionPage,"setSourceMenu")
            tryCompare(sources,"opened",true)
            compare(collectionPage.editing,false)
            compare(collectionPage.editId,id)
            var single=findChild(collectionPage,"singleSetSourceMenu")
            verify(single)
            // Open the Single monitor submenu and exercise the real blank-set action.
            single.open()
            tryCompare(single,"opened",true)
            var blank=single.itemAt(single.count-1)
            compare(blank.objectName,"blankSingleSetAction")
            mouseClick(blank)
            tryCompare(single,"visible",false)
            sources.close()
            tryCompare(sources,"visible",false)
            compare(collectionPage.editing,true)
            compare(collectionPage.editId,"")
            compare(findChild(collectionPage,"saveCollection").enabled,false)
            clickControl(collectionPage,"discardCollection")
            compare(collectionPage.editing,false)
        }
        function test_sharedLibraryCreation(){
            setPage.visible=false
            collectionPage.visible=true
            collectionPage.reload()
            collectionPage.useSharedLibrary=true
            collectionPage.startCreation("single","images")
            compare(sharedRequest.count,1)
            compare(sharedRequest.signalArguments[0][0],"single")
            compare(findChild(collectionPage,"addWallpapersPicker").visible,false)
            collectionPage.completeSharedLibrarySelection("single",[testFixture.urls.parkWide],"")
            compare(collectionPage.editing,true)
            compare(collectionPage.images.length,1)
            sharedRequest.clear()
            collectionPage.requestSharedAdditions(false)
            compare(sharedRequest.count,1)
            compare(sharedRequest.signalArguments[0][0],"single-add")
            verify(collectionPage.editing)
            collectionPage.completeSharedLibrarySelection("single-add",[testFixture.urls.starWide],"")
            compare(collectionPage.images.length,2)
            clickControl(collectionPage,"discardCollection")
            compare(collectionPage.editing,false)
        }
        function test_libraryFolderCreation(){
            setPage.visible=false
            collectionPage.visible=true
            collectionPage.reload()
            collectionPage.startCreation("single","images")
            var picker=findChild(collectionPage,"addWallpapersPicker")
            verify(picker)
            tryCompare(picker,"opened",true)
            verify(picker.libraryFolders.length>1)
            var folder=picker.libraryFolders[1].path
            picker.folderFilter=folder
            verify(picker.candidates.length>0)
            verify(picker.candidates.every(function(u){
                var p=picker.folderUrl(u)
                return p===folder||p.indexOf(folder+"/")===0
            }))
            clickControl(collectionPage,"useLibraryFolder")
            tryCompare(picker,"opened",false)
            compare(collectionPage.editing,true)
            compare(collectionPage.editId,"")
            verify(collectionPage.hasFolders)
            var keys=Object.keys(collectionPage.folders)
            compare(keys.length,1)
            compare(collectionPage.folders[keys[0]].recursive,true)
            clickControl(collectionPage,"discardCollection")
            compare(collectionPage.editing,false)
        }
        function test_setsPreviewZoom(){
            setPage.visible=false
            collectionPage.visible=true
            collectionPage.reload()
            collectionPage.monitorMode="multi"
            collectionPage.draft([])
            collectionPage.setGalleryZoom(240)
            compare(collectionPage.setsMode,true)
            var slider=findChild(collectionPage,"setsThumbnailSize")
            var gallery=findChild(collectionPage,"setsPreviewGallery")
            verify(slider&&gallery)
            tryVerify(function(){return slider.visible&&gallery.visible&&gallery.width>600},2000)
            wait(80)
            compare(gallery.cellWidth,360)
            mouseClick(slider,Math.round(slider.width*0.35),Math.round(slider.height/2))
            tryVerify(function(){return gallery.cellWidth<360})
            var smaller=gallery.cellWidth
            mouseClick(slider,Math.round(slider.width*0.65),Math.round(slider.height/2))
            tryVerify(function(){return gallery.cellWidth>smaller})
            // Exercise continuous wheel zoom below the single-column transition.
            collectionPage.setGalleryZoom(180)
            var before=collectionPage.thumbnailWidth
            var tileBefore=gallery.cellWidth
            mouseWheel(gallery,Math.round(gallery.width/2),Math.round(gallery.height/2),0,120,Qt.NoButton,Qt.ControlModifier)
            tryCompare(collectionPage,"thumbnailWidth",before+20)
            verify(gallery.cellWidth>tileBefore)
            tryCompare(slider,"value",before+20)
            mouseWheel(gallery,Math.round(gallery.width/2),Math.round(gallery.height/2),0,-120,Qt.NoButton,Qt.ControlModifier)
            tryCompare(collectionPage,"thumbnailWidth",before)
            compare(gallery.cellWidth,tileBefore)
            mouseWheel(gallery,Math.round(gallery.width/2),Math.round(gallery.height/2),0,120,Qt.NoButton,Qt.NoModifier)
            compare(collectionPage.thumbnailWidth,before)
            // Editing zoom is continuous; it no longer jumps to full gallery width.
            var lastWidth=0
            for(var zoom=120;zoom<=400;zoom+=10){
                collectionPage.setGalleryZoom(zoom)
                compare(gallery.cellWidth,Math.min(gallery.availableWidth,zoom*1.5))
                verify(gallery.cellWidth>=lastWidth)
                lastWidth=gallery.cellWidth
            }
            collectionPage.setGalleryZoom(1000)
            compare(collectionPage.thumbnailWidth,400)
            compare(gallery.cellWidth,Math.min(gallery.availableWidth,600))
            // Populate the actual multi-monitor gallery until it overflows.
            // Draft-only IDs exercise delegate hit testing without writing test scenes to disk.
            collectionPage.setIds=Array.from({length:48},function(_,i){return "zoom-test-"+i})
            collectionPage.setGalleryZoom(240)
            tryVerify(function(){return gallery.contentHeight>gallery.height+gallery.cellHeight*2})
            gallery.positionViewAtBeginning()
            tryVerify(function(){return !!gallery.itemAtIndex(0)})
            verify(gallery.cacheBuffer>=gallery.cellHeight)
            verify(gallery.cacheBuffer<=720)
            var firstTile=gallery.itemAtIndex(0)
            collectionPage.setIds=collectionPage.setIds.slice()
            wait(100)
            compare(gallery.itemAtIndex(0),firstTile)
            var columnsAtMidZoom=Math.floor(gallery.width/gallery.cellWidth)
            gallery.positionViewAtIndex(columnsAtMidZoom,GridView.Beginning)
            wait(100)
            // One row of reverse scrolling must not require rebuilding the first row.
            compare(gallery.itemAtIndex(0),firstTile)
            gallery.positionViewAtBeginning()
            wait(100)
            compare(gallery.itemAtIndex(0),firstTile)
            collectionPage.setGalleryZoom(400)
            tryVerify(function(){return gallery.contentHeight>gallery.height+gallery.cellHeight*2})
            gallery.positionViewAtBeginning()
            wait(100)
            var top=gallery.contentY
            var px=Math.round(gallery.cellWidth/2),py=Math.round(gallery.cellHeight/2)
            // At maximum zoom, Ctrl-wheel up must not scroll or exceed the limit.
            mouseWheel(gallery,px,py,0,120,Qt.NoButton,Qt.ControlModifier)
            wait(250)
            compare(collectionPage.thumbnailWidth,400)
            compare(gallery.contentY,top)
            // Ctrl-wheel down over a real delegate must zoom out, not scroll down.
            mouseWheel(gallery,px,py,0,-120,Qt.NoButton,Qt.ControlModifier)
            tryCompare(collectionPage,"thumbnailWidth",380)
            wait(250)
            verify(gallery.atYBeginning)
            tryCompare(slider,"value",380)
            // Unmodified wheel input still scrolls the overflowing gallery.
            mouseWheel(gallery,px,py,0,-120,Qt.NoButton,Qt.NoModifier)
            tryVerify(function(){return gallery.contentY>top+1},2000)
            tryVerify(function(){return !gallery.moving},2000)
            compare(collectionPage.thumbnailWidth,380)
            collectionPage.setGalleryZoom(400)
            wait(100)
            gallery.positionViewAtIndex(12,GridView.Beginning)
            wait(100)
            var offset=gallery.contentY
            verify(offset>gallery.originY)
            mouseWheel(gallery,px,py,0,120,Qt.NoButton,Qt.ControlModifier)
            wait(300)
            compare(collectionPage.thumbnailWidth,400)
            compare(gallery.contentY,offset)
            collectionPage.setIds=[]
            collectionPage.setGalleryZoom(-100)
            compare(collectionPage.thumbnailWidth,120)
            collectionPage.setGalleryZoom(240)
            collectionPage.monitorMode="single"
            collectionPage.load("")
        }
        function test_setsSidebarAndManagement(){
            setPage.visible=false
            collectionPage.visible=true
            collectionPage.reload()
            if(!collectionPage.setsSidebarOpen)collectionPage.toggleSetsSidebar()
            collectionPage.setSidebarWidth=280
            var sidebar=findChild(collectionPage,"setsSidebar")
            verify(sidebar)
            tryCompare(sidebar,"reveal",1)
            tryCompare(sidebar,"width",280)
            clickControl(collectionPage,"setsSidebarToggle")
            tryCompare(sidebar,"reveal",0)
            tryCompare(sidebar,"width",40)
            verify(findChild(collectionPage,"setsSidebarToggle").visible)
            compare(findChild(collectionPage,"setsSidebarToggle").parent.objectName,"sidebarHeading")
            verify(catalogue.reload(),catalogue.error)
            compare(catalogue.data.libraryPreferences.setsSidebarOpen,false)
            compare(catalogue.data.libraryPreferences.setsSidebarWidth,280)
            // Standard mode hides standalone scene administration; expert mode retains it.
            compare(collectionPage.expertControls,false)
            var hiddenManage=findChild(collectionPage,"manageScenesAction")
            verify(hiddenManage)
            compare(hiddenManage.visible,false)
            collectionPage.expertControls=true
            var before=host.manageCount
            clickControl(collectionPage,"setActionsMenuButton")
            var menu=findChild(collectionPage,"setActionsMenu")
            tryCompare(menu,"opened",true)
            var manage=findChild(collectionPage,"manageScenesAction")
            compare(manage.text,"Manage Scenes…")
            mouseClick(manage)
            tryCompare(menu,"opened",false)
            compare(host.manageCount,before+1)
            collectionPage.expertControls=false
            compare(manage.visible,false)
            clickControl(collectionPage,"setsSidebarToggle")
            tryCompare(sidebar,"reveal",1)
            tryCompare(sidebar,"width",280)
            verify(catalogue.reload(),catalogue.error)
            compare(catalogue.data.libraryPreferences.setsSidebarOpen,true)
        }
        function test_setsBrowseAndEdit(){
            collectionPage.visible=false
            setPage.visible=true
            setPage.load("")
            compare(setPage.editing,false)
            compare(findChild(setPage,"setGallery").count,1)
            setPage.galleryQuery="missing"
            tryCompare(findChild(setPage,"setGallery"),"count",0)
            setPage.galleryQuery=""
            tryCompare(findChild(setPage,"setGallery"),"count",1)
            setPage.activateFromGallery("sample")
            compare(fakeEngine.activated,"sample")
            compare(setPage.editing,false)
            setPage.requestLoad("sample")
            compare(setPage.editing,true)
            compare(setPage.memberCount,2)
            compare(setPage.dirty,false)
            clickControl(setPage,"backToSets")
            compare(setPage.editing,false)
            clickControl(setPage,"newSet")
            compare(setPage.editing,true)
            compare(setPage.memberCount,0)
            compare(findChild(setPage,"saveSet").enabled,false)
            clickControl(setPage,"backToSets")
            compare(setPage.editing,false)
            setPage.requestDraft([testFixture.urls.starWide,testFixture.urls.starRegular],"Draft",true)
            compare(setPage.editing,true)
            compare(setPage.memberCount,2)
            compare(setPage.unplacedImages.length,0)
        }
    }
}
