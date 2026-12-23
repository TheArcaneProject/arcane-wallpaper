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
                         story:{name:"Story",images:[],sets:["scene"]}},superSets:{}})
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
        function startSuperSetPlayback(id,expected,seconds){starts++;played=id;return ""}
    }
    UI.SuperSetDialog {
        id:editor;catalogueStore:store;playbackControl:control;width:800;height:700;anchors.centerIn:parent
    }
    TestCase {
        name:"SuperSetDialog";when:windowShown
        function test_createAndPlay(){
            editor.show()
            tryCompare(editor,"visible",true)
            verify(!editor.valid)
            var name=findChild(editor,"superSetName")
            verify(name);name.forceActiveFocus();keyClick(Qt.Key_M,Qt.ShiftModifier);keyClick(Qt.Key_I);keyClick(Qt.Key_X);keyClick(Qt.Key_E);keyClick(Qt.Key_D)
            compare(editor.draft.name,"Mixed")
            var add=findChild(editor,"addSuperSetChild");verify(add);mouseClick(add)
            tryVerify(function(){return editor.draft.children.length===1})
            // Select the matching complete scene, then a single-monitor child
            // with a deliberately explicit destination.
            editor.replaceChild(0,{collectionId:"story",kind:"multi"})
            editor.addChild()
            editor.replaceChild(1,{collectionId:"solo",kind:"single",displayId:"normal"})
            editor.moveChild(1,-1)
            editor.setFallback("wide","compatible","")
            verify(editor.valid)
            var save=findChild(editor,"saveSuperSet");verify(save);mouseClick(save)
            tryCompare(editor,"profileId","profile")
            compare(store.data.superSets.profile.children[0].collectionId,"solo")
            compare(store.data.superSets.profile.children[0].displayId,"normal")
            compare(store.data.superSets.profile.fallbacks.wide.policy,"compatible")
            var play=findChild(editor,"playSuperSet");verify(play);mouseClick(play)
            tryCompare(control,"starts",1)
            compare(control.played,"profile")
            tryCompare(editor,"visible",false)
        }
    }
}
