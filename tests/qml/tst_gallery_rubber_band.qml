import QtQuick
import QtTest
import "../../contents/ui" as UI

Item {
    id:host
    width:400;height:300
    property int clicks:0
    property int drags:0
    property bool additive:false
    property rect lastRect:Qt.rect(0,0,0,0)
    ListView {
        id:gallery
        anchors.fill:parent
        model:20
        acceptedButtons:Qt.NoButton
        delegate:Rectangle {
            width:gallery.width;height:50
            MouseArea {anchors.fill:parent;onClicked:clicks++}
        }
        UI.GalleryRubberBand {
            id:band
            onSelectionStarted:function(add){host.drags++;host.additive=add}
            onSelectionChanged:function(rect,add){lastRect=rect}
        }
        UI.GalleryRubberBand {
            acceptedModifiers:Qt.ControlModifier
            onSelectionStarted:function(add){host.drags++;host.additive=add}
            onSelectionChanged:function(rect,add){lastRect=rect}
        }
    }
    TestCase {
        name:"GalleryRubberBand";when:windowShown
        function test_mouseSelection(){
            mouseClick(gallery,20,20)
            compare(clicks,1)
            mouseDrag(gallery,20,20,140,100,Qt.LeftButton,Qt.NoModifier)
            compare(clicks,1)
            compare(drags,1)
            verify(lastRect.width>100&&lastRect.height>70)
            compare(additive,false)
            compare(gallery.contentY,0)
            mouseDrag(gallery,160,120,-140,-100,Qt.LeftButton,Qt.ControlModifier)
            compare(drags,2)
            compare(additive,true)
            verify(lastRect.width>100&&lastRect.height>70)
            mouseWheel(gallery,100,100,0,-120)
            tryVerify(function(){return gallery.contentY>0})
        }
    }
}
