import QtQuick
import QtTest
import "../../contents/ui" as UI

Item {
    id:host;width:1000;height:800
    QtObject {
        id:store
        property string error:""
        property var data:({displays:{wide:{label:"Wide"},normal:{label:"Standard"}},
            collections:{solo:{name:"Warcraft",images:["file:///test.png"],sets:[]},
                         story:{name:"Story",images:[],sets:["scene"],orderMode:"filename"}},
            sets:{scene:{members:{wide:"file:///wide.png",normal:"file:///normal.png"}}},superSets:{}})
        function reload(){return true}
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
            mouseClick(item)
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
            click("pickCatalogueSet_solo_single")
            click("confirmCataloguePicks")
            tryVerify(function(){return editor.draft.children.length===2})
            compare(editor.draft.members.join(","),"normal,wide")
            verify(!editor.valid)
            var display=findChild(editor,"catalogueDisplay_solo")
            verify(display);mouseClick(display)
            tryCompare(display.popup,"visible",true)
            // Real popup delegate click, not a direct assignment to the draft.
            tryVerify(function(){return display.popup.contentItem.itemAtIndex(0)!==null})
            mouseClick(display.popup.contentItem.itemAtIndex(0))
            tryVerify(function(){return editor.draft.children[1].displayId==="normal"})
            compare(editor.uncovered.join(","),"wide")
            editor.moveChild(1,-1)
            var fallback=findChild(editor,"catalogueFallback_wide")
            verify(fallback);mouseClick(fallback)
            tryCompare(fallback.popup,"visible",true)
            tryVerify(function(){return fallback.popup.contentItem.itemAtIndex(2)!==null})
            mouseClick(fallback.popup.contentItem.itemAtIndex(2))
            tryVerify(function(){return editor.draft.fallbacks.wide&&editor.draft.fallbacks.wide.policy==="compatible"})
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
