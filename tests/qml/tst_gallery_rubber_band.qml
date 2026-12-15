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
    property int updates:0
    property int cleared:0
    property string contextUrl:""
    ListView {
        id:gallery
        anchors.fill:parent
        model:20
        acceptedButtons:Qt.NoButton
        function artworkAt(x,y){return x<200?"artwork":""}
        delegate:Rectangle {
            width:gallery.width;height:50
            MouseArea {anchors.fill:parent;onClicked:clicks++}
        }
        UI.GalleryRubberBand {
            id:band
            onSelectionStarted:function(add){host.drags++;host.additive=add}
            onSelectionChanged:function(rect,add){lastRect=rect;host.updates++}
        }
        UI.GalleryRubberBand {
            id:addBand
            acceptedModifiers:Qt.ControlModifier
            onSelectionStarted:function(add){host.drags++;host.additive=add}
            onSelectionChanged:function(rect,add){lastRect=rect;host.updates++}
        }
    }
    UI.GalleryContextClick {
        id:contextClick;anchors.fill:gallery;gallery:gallery;bands:[band,addBand]
        onClearRequested:host.cleared++
        onArtworkRequested:function(url){host.contextUrl=url}
    }
    TestCase {
        name:"GalleryRubberBand";when:windowShown
        function init(){host.clicks=0;host.drags=0;host.updates=0;host.cleared=0;host.contextUrl="";gallery.contentY=0}
        function test_contextClick(){
            mouseClick(gallery,300,20,Qt.RightButton)
            compare(cleared,1)
            compare(contextUrl,"")
            mouseClick(gallery,100,20,Qt.RightButton)
            compare(cleared,1)
            compare(contextUrl,"artwork")
            compare(clicks,0)
            mouseClick(gallery,100,20)
            compare(clicks,1)
        }
        function test_cancelDrag(){
            mousePress(gallery,20,20,Qt.LeftButton)
            mouseMove(gallery,160,100,20,Qt.LeftButton)
            tryVerify(function(){return band.selecting})
            verify(contextClick.cancelDrag())
            verify(!band.selecting)
            var count=updates
            mouseMove(gallery,200,140,20,Qt.LeftButton)
            compare(updates,count)
            mouseRelease(gallery,200,140,Qt.LeftButton)
            tryVerify(function(){return !band.active&&!band.cancelled})
            mouseDrag(gallery,20,20,140,100,Qt.LeftButton,Qt.NoModifier)
            verify(updates>count)
        }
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
