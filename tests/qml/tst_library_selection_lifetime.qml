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
        function test_unavailableLibrarySources(){
            var window=createTemporaryObject(workspace,host)
            verify(window);window.show();tryCompare(window,"visible",true)
            var notice=findChild(window,"libraryUnavailableSources")
            verify(notice)
            compare(notice.visible,false)
            fake.displayEndpoint={managedLibrary:true,sourceScanner:{status:{"/offline":"unavailable","/local":"ready"}}}
            tryCompare(window,"unavailableSourceCount",1)
            tryCompare(notice,"visible",true)
            verify(notice.text.indexOf("One source")>=0)
            fake.displayEndpoint={managedLibrary:true,sourceScanner:{status:{"/offline":"ready","/local":"ready"}}}
            tryCompare(notice,"visible",false)
            fake.displayEndpoint=null
            window.close()
        }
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
            var handover=findChild(editor,"newSetHandover")
            tryCompare(handover,"opened",true)
            mouseClick(findChild(editor,"cancelNewSet"))
            tryCompare(handover,"visible",false)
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
        function test_editSetFromWhitespace(){
            verify(quickCatalogue.reload())
            var image=quickCatalogue.canonicalImage(fake.urls[0])
            var id=quickCatalogue.saveCollectionOrdered("",{},"Whitespace fixture",[image],[],{},[],"shuffle",[],[])
            verify(id,quickCatalogue.error)
            var window=createTemporaryObject(workspace,host)
            verify(window);window.show();tryCompare(window,"visible",true)
            window.navigate(1)
            var editor=findChild(window,"monitorReviewLoader").parent
            verify(editor)
            editor.load(id)
            var gallery=findChild(editor,"setsPreviewGallery"),menu=findChild(editor,"setWhitespaceMenu")
            verify(gallery&&menu)
            tryVerify(function(){return gallery.visible&&gallery.count===1&&gallery.width>100&&gallery.height>100})
            waitForRendering(window.contentItem)
            var point=null
            for(var y=gallery.height-20;y>10&&!point;y-=20)for(var x=gallery.width-20;x>10&&!point;x-=20)
                if(gallery.indexAt(x+gallery.contentX,y+gallery.contentY)<0)point=Qt.point(x,y)
            verify(!!point,"A one-wallpaper set must leave usable whitespace")
            mouseClick(gallery,point.x,point.y,Qt.RightButton)
            tryCompare(menu,"visible",true)
            mouseClick(findChild(menu,"editSetFromWhitespace"))
            tryCompare(editor,"editing",true)
            editor.load("");window.close()
            verify(quickCatalogue.reload())
            verify(quickCatalogue.removeCollection(id,quickCatalogue.data.collections[id]),quickCatalogue.error)
        }
        function test_realGalleryDrag(){
            var window=createTemporaryObject(workspace,host)
            verify(window);window.show();tryCompare(window,"visible",true)
            tryVerify(function(){return window.entries.length===2})
            var gallery=findChild(window,"libraryPreviewGallery")
            var input=findChild(window,"librarySelectionInput")
            tryVerify(function(){return input.enabled&&input.width>300&&input.height>150&&gallery.visibleArtwork().length===2})
            // Captions are rendered in actual gallery delegates; the full URL
            // and filename remain the identity for selection and dragging.
            function checkCaption(url,title,tag){
                var artworkTile,titleLabel,formatLabel
                tryVerify(function(){
                    artworkTile=gallery.tileForUrl(url)
                    titleLabel=artworkTile?findChild(artworkTile,"libraryArtworkTitle"):null
                    formatLabel=artworkTile?findChild(artworkTile,"libraryArtworkFormatTag"):null
                    return titleLabel&&formatLabel&&titleLabel.visible&&formatLabel.visible
                },5000,"Missing visible caption for "+url)
                compare(titleLabel.text,title)
                compare(formatLabel.text,tag)
            }
            checkCaption(fake.urls[0],"Blossom","21:9")
            checkCaption(fake.urls[1],"Bella","16:9")
            var a=gallery.visibleArtwork()[0],b=gallery.visibleArtwork()[1]
            var x0=Math.round(a.itemX-gallery.contentX+10),y0=Math.round(a.itemY-gallery.contentY+10)
            var x1=Math.round(b.itemX-gallery.contentX+b.itemWidth-10),y1=Math.round(b.itemY-gallery.contentY+b.itemHeight-10)
            mouseClick(gallery,x0,y0);tryCompare(window,"selected",a.artworkUrl)
            mouseDrag(gallery,x0,y0,x1-x0,y1-y0,Qt.LeftButton,Qt.NoModifier)
            tryVerify(function(){return window.marked.length===2&&window.marked.indexOf(a.artworkUrl)>=0&&window.marked.indexOf(b.artworkUrl)>=0})
            // Start in empty gallery space, not on a tile delegate.
            var bottom=Math.min(gallery.height-5,Math.max(y0,y1)+40)
            if(bottom>Math.max(a.itemY+a.itemHeight,b.itemY+b.itemHeight)-gallery.contentY){
                window.setSelection([],"")
                mouseDrag(gallery,Math.round(gallery.width-5),bottom,x0-Math.round(gallery.width-5),y0-bottom,Qt.LeftButton,Qt.NoModifier)
                tryVerify(function(){return window.marked.length===2})
            }
            mouseClick(gallery,x0,y0);tryVerify(function(){return window.marked.length===1})
            mouseClick(gallery,Math.round(b.itemX-gallery.contentX+10),Math.round(b.itemY-gallery.contentY+10),Qt.LeftButton,Qt.ControlModifier)
            tryVerify(function(){return window.marked.length===2})
            window.close()
        }
        function test_unsavedWindowClose(){
            var window=createTemporaryObject(workspace,host)
            verify(window);window.show();tryCompare(window,"visible",true)
            tryVerify(function(){return window.entries.length===2})
            window.openCollections(fake.urls.slice())
            var editor=findChild(window,"monitorReviewLoader").parent
            tryVerify(function(){return editor.editing&&editor.hasUnsavedSet})
            var name=findChild(editor,"collectionName")
            name.text="Window close fixture"
            window.navigate(0)
            window.setSelection(fake.urls.slice(),fake.urls[0])
            var prompt=findChild(window,"closeUnsavedSetPrompt")
            window.close()
            tryCompare(prompt,"opened",true)
            verify(window.visible)
            mouseClick(findChild(window,"cancelWindowClose"))
            tryCompare(prompt,"visible",false)
            verify(window.visible&&editor.hasUnsavedSet)
            compare(window.marked.length,2)
            compare(name.text,"Window close fixture")
            window.close();tryCompare(prompt,"opened",true)
            mouseClick(findChild(window,"saveWindowClose"))
            tryCompare(window,"visible",false)
            verify(quickCatalogue.reload())
            var id=Object.keys(quickCatalogue.data.collections).find(function(k){return quickCatalogue.data.collections[k].name==="Window close fixture"})
            verify(!!id)
            compare(quickCatalogue.data.collections[id].images.length,2)
            window.show();tryCompare(window,"visible",true)
            editor.load(id);editor.beginEdit();name.text="Discard this rename"
            window.close();tryCompare(prompt,"opened",true)
            mouseClick(findChild(window,"discardWindowClose"))
            tryCompare(window,"visible",false)
            verify(quickCatalogue.reload())
            compare(quickCatalogue.data.collections[id].name,"Window close fixture")
            verify(!editor.hasUnsavedSet)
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
