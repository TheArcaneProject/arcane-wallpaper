import QtQuick
import QtTest
import "../../contents/ui" as UI

Item {
    width:1000;height:740
    UI.CollectionSequenceView {
        id:editor;anchors.fill:parent
        editing:true;forSets:true;orderMode:"custom"
        entries:["a","b","c"]
        setRecords:({a:{name:"A",members:{}},b:{name:"B",members:{}},c:{name:"C",members:{}}})
        labelFor:function(id){return (setRecords[id]||{}).name||id}
    }
    SignalSpy {id:modeSpy;target:editor;signalName:"modeRequested"}
    Connections {target:editor;function onModeRequested(mode){editor.orderMode=mode}}
    SignalSpy {id:moveSpy;target:editor;signalName:"moveRequested"}
    SignalSpy {id:dropSpy;target:editor;signalName:"dropRequested"}
    TestCase {
        name:"CollectionSequenceView"
        when:windowShown
        function init(){editor.editing=true;editor.forSets=true;editor.setRecords={a:{name:"A",members:{}},b:{name:"B",members:{}},c:{name:"C",members:{}}};editor.orderMode="custom";editor.entries=["a","b","c"];editor.thumbnailWidth=300;editor.selectFirst();moveSpy.clear();dropSpy.clear()}
        function test_unavailableArtworkPreservesSavedScene(){
            editor.setRecords={
                a:{name:"Missing scene",members:{wide:"file:///nonexistent-arcane-saved-scene.png"}},
                b:{name:"Available scene",members:{wide:String(testFixture.urls.starWide)}},
                c:{name:"Empty slot",members:{wide:""}}
            }
            var grid=findChild(editor,"collectionSequenceGrid")
            tryVerify(function(){return !!grid.itemAtIndex(0)&&!!grid.itemAtIndex(1)&&!!grid.itemAtIndex(2)})
            var missing=findChild(grid.itemAtIndex(0),"sequenceArtworkPreview")
            var available=findChild(grid.itemAtIndex(1),"sequenceArtworkPreview")
            var empty=findChild(grid.itemAtIndex(2),"sequenceArtworkPreview")
            verify(missing&&available&&empty)
            tryCompare(missing,"status",Image.Error,4000)
            tryCompare(missing,"artworkUnavailable",true)
            verify(findChild(missing,"unavailableArtworkPlaceholder").active)
            tryVerify(function(){return !!findChild(missing,"unavailableArtworkLabel")})
            compare(findChild(missing,"unavailableArtworkLabel").text,"Artwork Unavailable")
            tryCompare(available,"status",Image.Ready,4000)
            verify(!available.artworkUnavailable)
            verify(!empty.artworkUnavailable)
            compare(editor.entries,["a","b","c"])
            compare(editor.setRecords.a.name,"Missing scene")
            editor.setRecords={a:{name:"Missing scene",members:{wide:String(testFixture.urls.starWide)}},b:editor.setRecords.b,c:editor.setRecords.c}
            tryCompare(missing,"status",Image.Ready,4000)
            verify(!missing.artworkUnavailable)
            compare(editor.entries,["a","b","c"])
        }
        function test_inlineGridAndMove(){
            var grid=findChild(editor,"collectionSequenceGrid")
            verify(!!grid);tryCompare(grid,"count",3)
            verify(editor.parent!==null)
            verify(grid.cellWidth>180)
            verify(grid.cellHeight>150)
            editor.select("b")
            compare(editor.position,1)
            var first=findChild(editor,"sequenceFirst")
            verify(first.enabled)
            mouseClick(first)
            compare(moveSpy.count,1)
            compare(moveSpy.signalArguments[0][0],"b")
            compare(moveSpy.signalArguments[0][1],"first")
            editor.entries=["b","a","c"]
            compare(editor.chosen,"b")
            compare(editor.position,0)
            verify(!first.enabled)
            editor.entries=["a","c"]
            compare(editor.chosen,"a")
        }
        function test_dropValidation(){
            editor.requestDrop("a","c",true,["a","b","c"],true)
            compare(dropSpy.count,1)
            compare(dropSpy.signalArguments[0][0],"a")
            compare(dropSpy.signalArguments[0][1],"c")
            compare(dropSpy.signalArguments[0][2],true)
            editor.requestDrop("a","b",false,["b","a","c"],true)
            editor.requestDrop("a","a",false,["a","b","c"],true)
            editor.requestDrop("a","b",false,["a","b","c"],false)
            editor.orderMode="filename"
            editor.requestDrop("a","b",false,["a","b","c"],true)
            compare(dropSpy.count,1)
        }
        function test_orderButtons(){
            var order=findChild(editor,"collectionOrderMode")
            verify(order)
            modeSpy.clear()
            for(var mode of ["filename","shuffle","custom"]){
                var button=order.buttonFor(mode)
                tryVerify(function(){return button.visible&&button.enabled&&button.width>0})
                mouseClick(button)
                tryCompare(editor,"orderMode",mode)
                for(var other of ["filename","shuffle","custom"])
                    compare(order.buttonFor(other).selected,other===mode)
            }
            compare(modeSpy.count,3)
            mouseClick(order.buttonFor("custom"))
            compare(modeSpy.count,3)
            editor.editing=false
            mouseClick(order.buttonFor("shuffle"))
            compare(modeSpy.count,3)
            compare(editor.orderMode,"custom")
        }
        function test_modesAndSizing(){
            var grid=findChild(editor,"collectionSequenceGrid")
            var down=findChild(editor,"sequenceDown")
            verify(down.enabled)
            editor.orderMode="filename"
            verify(!down.enabled)
            editor.requestMove("down")
            compare(moveSpy.count,0)
            editor.orderMode="shuffle"
            verify(!down.enabled)
            editor.orderMode="custom";editor.editing=false
            verify(!down.enabled)
            var before=grid.cellWidth
            editor.thumbnailWidth=500
            tryVerify(function(){return grid.cellWidth>before})
        }
    }
}
