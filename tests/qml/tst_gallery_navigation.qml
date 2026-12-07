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
    UI.CollectionsPage {id:collectionPage;anchors.fill:parent;engine:fakeEngine;visible:false}
    TestCase {
        name:"GalleryNavigation"
        when:windowShown
        function test_collectionsBrowseAndEdit(){
            verify(catalogue.filePath.indexOf(testFixture.config+"/")===0)
            var id=catalogue.saveCollection("",{},"Gallery test collection",[testFixture.urls.parkWide],[])
            verify(id!=="",catalogue.error)
            setPage.visible=false
            collectionPage.visible=true
            collectionPage.reload()
            collectionPage.requestLoad(id)
            compare(collectionPage.editing,false)
            compare(collectionPage.editId,id)
            compare(findChild(collectionPage,"collectionName").visible,false)
            mouseClick(findChild(collectionPage,"editCollection"))
            compare(collectionPage.editing,true)
            verify(findChild(collectionPage,"collectionName").visible)
            findChild(collectionPage,"collectionName").text="Unsaved name"
            verify(collectionPage.dirty)
            mouseClick(findChild(collectionPage,"discardCollection"))
            compare(collectionPage.editing,false)
            compare(collectionPage.dirty,false)
            compare(findChild(collectionPage,"collectionName").text,"Gallery test collection")
            mouseClick(findChild(collectionPage,"newCollection"))
            compare(collectionPage.editing,true)
            compare(collectionPage.editId,"")
            compare(findChild(collectionPage,"saveCollection").enabled,false)
            mouseClick(findChild(collectionPage,"discardCollection"))
            compare(collectionPage.editing,false)
            verify(catalogue.reload())
            verify(catalogue.removeCollection(id,catalogue.data.collections[id]),catalogue.error)
            collectionPage.visible=false
            setPage.visible=true
        }
        function test_setsBrowseAndEdit(){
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
            mouseClick(findChild(setPage,"backToSets"))
            compare(setPage.editing,false)
            mouseClick(findChild(setPage,"newSet"))
            compare(setPage.editing,true)
            compare(setPage.memberCount,0)
            compare(findChild(setPage,"saveSet").enabled,false)
            mouseClick(findChild(setPage,"backToSets"))
            compare(setPage.editing,false)
            setPage.requestDraft([testFixture.urls.starWide,testFixture.urls.starRegular],"Draft",true)
            compare(setPage.editing,true)
            compare(setPage.memberCount,2)
            compare(setPage.unplacedImages.length,0)
        }
    }
}
