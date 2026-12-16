import QtQuick
import QtTest
import Arcane.Wallpaper.Native 1.0 as Native
import "../../contents/ui/libraryLayout.js" as Layout
import "../../contents/ui" as UI
Item {
    id:host
    width:1200;height:850
    QtObject {
        id:fake
        property int sourceMode:0
        property bool nightshade:false
        property string assignmentDisplayId:""
        property var assignmentDisplays:({})
        property string assignmentError:""
        property var libraryImageMetadata:({})
        property bool libraryImageIndexing:false
        property string recursiveError:""
        property string currentImage:""
        property bool groupActive:false
        property bool collectionActive:false
        property var favourites:[]
        property var excluded:[]
        property var displayEndpoint:null
        property var urls:[testFixture.urls.starWide,testFixture.urls.starRegular]
        function centralFiles(){return urls}
        function files(){return urls}
        function eligible(){return urls}
        function libraryFilesForDisplay(){return urls}
        function centralDisplays(){return []}
        function centralUsage(){return ({})}
        function savedWallpaperSets(){return ({})}
        function reloadAssignments(){}
        function updatePairIndex(){}
        function indexLibraryImages(urls){}
        function libraryFolderSettings(){return {managed:true,folders:{}}}
        function libraryPreferences(){return ({grouping:0,sorting:0,thumbnail:240})}
        function saveLibraryPreferences(){return ""}
        function saveLibrarySectionOptions(){return ""}
        function saveLibrarySidebarWidth(){return ""}
        function saveLibrarySidebarOpen(){return ""}
        function filenameFor(url){return String(url).split("/").pop()}
        function assignmentLabel(){return ""}
        function assignmentIds(){return []}
        function companionFor(){return ""}
        function isUnseen(){return false}
    }
    Native.WallpaperCatalogue {id:quickCatalogue}
    Component {id:workspace;UI.LibraryWindow {engine:fake}}
    TestCase {
        name:"LibrarySelectionLifetime";when:windowShown
        function test_folderContextCreation(){
            var window=createTemporaryObject(workspace,host)
            verify(window)
            window.show()
            tryCompare(window,"visible",true)
            tryVerify(function(){return window.entries.length===2})
            var path=Layout.folder(fake.urls[0])
            verify(window.folderHasArtwork(path))
            var browse=findChild(window,"libraryBrowseBy")
            browse.currentIndex=1
            window.refresh()
            tryCompare(window,"navigationMode",1)
            var list=findChild(window,"libraryFolderList")
            var sidebar=findChild(window,"librarySidebar")
            verify(list&&sidebar)
            // A delegate exists before its sidebar finishes expanding. A
            // right click must be sent after the actual hit area is exposed.
            tryVerify(function(){return sidebar.reveal>=0.999&&list.width>100&&list.height>32&&list.visible&&list.enabled})
            waitForRendering(window.contentItem)
            var index=window.sidebarGroups.findIndex(function(r){return r.key===path})
            verify(index>=0,JSON.stringify(window.sidebarGroups))
            list.positionViewAtIndex(index,ListView.Contain)
            tryVerify(function(){return !!list.itemAtIndex(index)&&list.itemAtIndex(index).visible&&list.itemAtIndex(index).width>0})
            var row=list.itemAtIndex(index)
            compare(row.objectName,"libraryFolderRow_"+path)
            verify(row.enabled)
            verify(findChild(row,"folderContextTap").enabled)
            mouseClick(row,Math.round(row.width/2),Math.round(row.height/2),Qt.RightButton)
            var menu=findChild(window,"libraryFolderContextMenu")
            tryCompare(menu,"visible",true)
            compare(window.folderMenuPath,path)
            verify(findChild(window,"folderCreateSingleSet").enabled)
            verify(!findChild(window,"folderCreateMultiSet").enabled)
            mouseClick(findChild(window,"folderCreateSingleSet"))
            tryCompare(window,"pageIndex",1)
            var editor=findChild(window,"monitorReviewLoader").parent
            verify(editor.editing)
            compare(editor.folders[path].recursive,true)
            compare(editor.folders[path].enabled,true)
            verify(!editor.requestFolderSet("single",window.folderUrlForPath(path)))
            compare(Object.keys(editor.folders),[path])
            editor.load("")
            window.close()
        }
        function test_addToExistingSet(){
            verify(quickCatalogue.reload(),quickCatalogue.error)
            var first=quickCatalogue.canonicalImage(fake.urls[0]),second=quickCatalogue.canonicalImage(fake.urls[1])
            var id=quickCatalogue.saveCollectionOrdered("",{},"Quick append fixture",[first],[],{},[],"custom",[first],[])
            verify(id,quickCatalogue.error)
            var window=createTemporaryObject(workspace,host)
            verify(window);window.show();tryCompare(window,"visible",true)
            tryVerify(function(){return window.entries.length===2})
            window.setSelection(fake.urls.slice(),fake.urls[0])
            window.openDisplayMenu(fake.urls[0])
            var context=findChild(window,"libraryImageContextMenu"),submenu=findChild(window,"quickAddSetMenu")
            verify(context&&submenu)
            tryCompare(context,"visible",true)
            submenu.open()
            var target=findChild(window,"quickAddSet_single_"+id)
            tryVerify(function(){return target&&target.visible&&target.enabled})
            mouseClick(target)
            tryVerify(function(){
                quickCatalogue.reload()
                var record=quickCatalogue.data.collections[id]
                return record&&record.images.length===2
            })
            compare(Array.prototype.slice.call(quickCatalogue.data.collections[id].imageOrder),[first,second])
            compare(window.pageIndex,0);compare(window.marked.length,2)
            // A second request is a no-op rather than another catalogue entry.
            window.addSelectionToSet(id,"single",fake.urls.slice())
            tryVerify(function(){return window.pendingQuickSetAdd===null})
            verify(quickCatalogue.reload())
            compare(Array.prototype.slice.call(quickCatalogue.data.collections[id].images),[first,second])
            compare(window.marked.length,2)
            window.close()
            verify(quickCatalogue.removeCollection(id,quickCatalogue.data.collections[id]),quickCatalogue.error)
        }
        function test_closeAndNavigation(){
            var window=createTemporaryObject(workspace,host)
            verify(window)
            window.show()
            tryCompare(window,"visible",true)
            tryVerify(function(){return window.entries.length===2})
            window.setSelection(fake.urls.slice(),fake.urls[0])
            compare(window.marked.length,2)
            verify(window.navigate(1))
            compare(window.marked.length,2)
            verify(window.navigate(0))
            compare(window.marked.length,2)
            window.beginSetLibrarySelection("single",[],{})
            compare(window.marked.length,0)
            verify(window.navigate(1))
            compare(window.libraryPickMode,"single")
            verify(window.navigate(0))
            window.setSelection(fake.urls.slice(),fake.urls[0])
            window.openPickerMenu(fake.urls[0])
            var menu=findChild(window,"sharedLibraryContextMenu")
            tryCompare(menu,"visible",true)
            compare(window.marked.length,2)
            compare(findChild(window,"contextSharedLibraryConfirm").text,"Create set")
            menu.close()
            window.finishSetLibrarySelection(false,"")
            compare(window.marked.length,2)
            verify(window.navigate(0))
            window.beginSetLibrarySelection("matrix-add",[],{})
            window.setSelection(fake.urls.slice(),fake.urls[0])
            compare(findChild(window,"sharedLibraryConfirm").text,"Add to set")
            verify(findChild(window,"workspaceTabs").enabled)
            window.openPickerMenu(fake.urls[1])
            tryCompare(menu,"visible",true)
            compare(findChild(window,"contextSharedLibraryConfirm").text,"Add to set")
            compare(window.marked.length,2)
            menu.close()
            window.invalidateSetLibrarySelection()
            compare(window.libraryPickMode,"")
            compare(window.marked.length,2)
            window.close()
            tryCompare(window,"visible",false)
            compare(window.marked.length,0)
            compare(window.selected,"")
            compare(window.selectionAnchor,"")
            window.show()
            tryCompare(window,"visible",true)
            compare(window.marked.length,0)
            window.close()
        }
    }
}
