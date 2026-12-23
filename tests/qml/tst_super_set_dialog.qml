import QtQuick
import QtTest
import Arcane.Wallpaper.Native 1.0 as Native
import "../../contents/ui" as UI

Item {
    id:host;width:1000;height:800
    Native.WallpaperCatalogue {id:resolver}
    QtObject {
        id:store
        property string error:""
        property var data:({displays:{wide:{label:"Wide"},normal:{label:"Standard"}},
            collections:{solo:{name:"Warcraft",images:["file:///test.png"],sets:[]},
                         story:{name:"Story",images:[],sets:["scene"],orderMode:"filename"}},
            sets:{scene:{members:{wide:"file:///wide.png",normal:"file:///normal.png"}}},superSets:{}})
        function reload(){return true}
        function collectionMembership(record,scanned,files,status){return resolver.collectionMembership(record,scanned,files,status)}
        function saveSuperSet(id,expected,draft){
            var snapshot=JSON.parse(JSON.stringify(data))
            snapshot.superSets[id||"profile"]=JSON.parse(JSON.stringify(draft))
            data=snapshot;return id||"profile"
        }
    }
    QtObject {
        id:control
        property int starts:0
        property string played:""
        property int seconds:0
        function startSuperSetPlayback(id,expected,interval){starts++;played=id;seconds=interval;return ""}
    }
    UI.SuperSetDialog {
        id:editor;catalogueStore:store;playbackControl:control;width:800;height:700;anchors.centerIn:parent
        visible:opened
        liveDisplays:[{id:"normal",available:true,local:true,intervalSeconds:90},{id:"wide",available:true,local:true,intervalSeconds:90}]
    }
    TestCase {
        name:"CatalogueWorkspace";when:windowShown
        function click(name){
            var item=findChild(editor,name);verify(item,name)
            tryVerify(function(){return item.visible&&item.enabled&&item.width>0&&item.height>0},2000,name)
            wait(80);mouseClick(item)
        }
        function test_folderMembership(){
            editor.close()
            var before=store.data
            var snapshot=JSON.parse(JSON.stringify(before))
            var path=testFixture.folder+"/StarWars"
            snapshot.collections.folder={name:"Folder",images:[testFixture.urls.starWide],sets:[],folders:{},
                excludedImages:[testFixture.urls.starRegular]}
            snapshot.collections.folder.folders[path]={enabled:true,recursive:false}
            snapshot.superSets.folderProfile={name:"Folder Catalogue",orderMode:"custom",members:["wide","normal"],
                children:[{collectionId:"folder",kind:"single",displayId:"normal"}],fallbacks:{wide:{policy:"keep"}}}
            store.data=snapshot;editor.show("folderProfile")
            var label=findChild(editor,"catalogueSummary_folder_single")
            verify(label)
            tryCompare(label,"text","1 wallpapers · Single Monitor · Linked folders",5000)
            snapshot=JSON.parse(JSON.stringify(store.data))
            snapshot.collections.folder.excludedImages=[]
            store.data=snapshot
            tryVerify(function(){
                var item=findChild(editor,"catalogueSummary_folder_single")
                return item&&item.text==="2 wallpapers · Single Monitor · Linked folders"
            },5000)
            editor.close();store.data=before
        }
        function test_createAndPlay(){
            editor.show("")
            tryCompare(editor,"visible",true)
            verify(!editor.valid)
            var name=findChild(editor,"superSetName")
            verify(name);name.forceActiveFocus();keyClick(Qt.Key_M);keyClick(Qt.Key_I);keyClick(Qt.Key_X);keyClick(Qt.Key_E);keyClick(Qt.Key_D)
            compare(editor.draft.name,"mixed")
            click("addSuperSetChild")
            tryCompare(editor,"choosing",true)
            click("pickCatalogueSet_story_multi")
            tryVerify(function(){return editor.picked.length===1},2000,"first set selected")
            click("pickCatalogueSet_solo_single")
            tryVerify(function(){return editor.picked.length===2},2000,"second set selected")
            click("confirmCataloguePicks")
            tryVerify(function(){return editor.draft.children.length===2})
            compare(editor.draft.members.join(","),"normal,wide")
            verify(!editor.valid)
            var display=findChild(editor,"catalogueDisplay_solo")
            verify(display);wait(80);mouseClick(display)
            tryCompare(display.popup,"visible",true)
            // Real popup delegate click, not a direct assignment to the draft.
            tryVerify(function(){return display.popup.contentItem.itemAtIndex(0)!==null})
            mouseClick(display.popup.contentItem.itemAtIndex(0))
            tryVerify(function(){return editor.draft.children[1].displayId==="normal"})
            compare(editor.uncovered.join(","),"wide")
            var handle=findChild(editor,"catalogueDrag_solo"),target=findChild(editor,"catalogueRow_story_multi")
            verify(handle&&target);wait(80)
            var position=target.mapToItem(handle,target.width*0.5,5)
            mouseDrag(handle,Math.round(handle.width/2),Math.round(handle.height/2),
                      Math.round(position.x-handle.width/2),Math.round(position.y-handle.height/2),Qt.LeftButton,Qt.NoModifier)
            tryVerify(function(){return editor.draft.children[0].collectionId==="solo"})
            var fallback=findChild(editor,"catalogueFallback_wide")
            verify(fallback);wait(80);mouseClick(fallback)
            tryCompare(fallback.popup,"visible",true)
            tryVerify(function(){return fallback.popup.contentItem.itemAtIndex(2)!==null})
            fallback.popup.contentItem.positionViewAtIndex(2,ListView.Contain)
            wait(150)
            mouseClick(fallback.popup.contentItem.itemAtIndex(2))
            tryCompare(fallback,"currentIndex",2)
            tryVerify(function(){return editor.draft.fallbacks.wide&&editor.draft.fallbacks.wide.policy==="compatible"},2000,"fallback policy committed")
            verify(editor.valid)
            click("saveSuperSet")
            tryCompare(editor,"profileId","profile")
            compare(store.data.superSets.profile.orderMode,"custom")
            compare(store.data.superSets.profile.children[0].collectionId,"solo")
            compare(store.data.superSets.profile.children[0].displayId,"normal")
            compare(store.data.superSets.profile.fallbacks.wide.policy,"compatible")
            compare(editor.modeLabel("story"),"Name Order")
            compare(editor.editing,false)
            click("playSuperSet")
            tryCompare(control,"starts",1)
            compare(control.played,"profile")
            compare(control.seconds,90)
            verify(editor.visible)
        }
    }
}
