import QtQuick
import QtQuick.Layouts
import QtTest
import "../../contents/ui" as UI

Item {
    id:host
    width:700;height:400
    property int activations:0
    UI.ArcaneLibraryFilter {id:filter;x:300;y:8;onActivated:function(index){host.activations++}}
    RowLayout {
        x:8;y:55;width:680;height:330;spacing:0
        UI.ArcaneSidebarPanel {
            id:panel;expandedWidth:240;heading:"Library folders";onToggleRequested:expanded=!expanded
            Rectangle {anchors.fill:parent;color:"red"}
        }
        Rectangle {id:gallery;Layout.fillWidth:true;Layout.fillHeight:true;color:"green"}
    }
    TestCase {
        name:"LibraryControls";when:windowShown
        function cleanup(){
            findChild(filter,"libraryFilterMenu").close()
            filter.currentIndex=0;host.activations=0
            panel.expanded=true;panel.expandedWidth=240
            tryCompare(panel,"reveal",1)
        }
        function test_filterChoices(){
            var menu=findChild(filter,"libraryFilterMenu")
            verify(menu)
            tryCompare(menu,"count",5)
            compare(filter.filtering,false)
            for(var i=1;i<5;i++){
                mouseClick(filter)
                tryCompare(menu,"opened",true)
                compare(menu.itemAt(filter.currentIndex).checked,true)
                mouseClick(menu.itemAt(i))
                tryCompare(menu,"opened",false)
                compare(filter.currentIndex,i)
                compare(filter.filtering,true)
                compare(host.activations,i)
            }
            mouseClick(filter)
            tryCompare(menu,"opened",true)
            mouseClick(menu.itemAt(0))
            tryCompare(menu,"opened",false)
            compare(filter.currentIndex,0)
            compare(filter.filtering,false)
            compare(host.activations,5)
            // Programmatic reset must not emit a second user activation.
            filter.currentIndex=3
            filter.currentIndex=0
            compare(host.activations,5)
            filter.enabled=false
            mouseClick(filter)
            compare(menu.opened,false)
            filter.enabled=true
        }
        function test_sidebar(){
            var toggle=findChild(panel,"sidebarToggle")
            verify(toggle)
            compare(toggle.parent.objectName,"sidebarHeading")
            tryCompare(panel,"reveal",1)
            tryCompare(panel,"width",240)
            compare(gallery.width,440)
            mouseClick(toggle)
            tryCompare(panel,"reveal",0)
            tryCompare(panel,"reveal",0)
            tryCompare(panel,"width",40)
            verify(toggle.visible&&toggle.enabled)
            tryCompare(gallery,"width",640)
            mouseClick(toggle)
            tryCompare(panel,"reveal",1)
            tryCompare(panel,"width",240)
            tryCompare(gallery,"width",440)
            panel.expandedWidth=310
            tryCompare(panel,"width",310)
            mouseClick(toggle)
            tryCompare(panel,"reveal",0)
            tryCompare(panel,"width",40)
            verify(toggle.visible&&toggle.enabled)
            mouseClick(toggle)
            tryCompare(panel,"reveal",1)
            tryCompare(panel,"width",310)
            tryCompare(gallery,"width",370)
            panel.available=false
            tryCompare(panel,"visible",false)
            tryCompare(gallery,"width",680)
            panel.available=true
            tryCompare(panel,"width",310)
        }
    }
}
