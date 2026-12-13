import QtQuick
import QtQuick.Controls as QQC
import QtTest
import "../../contents/ui" as UI
Item {
    width:640;height:400
    UI.ArcaneButton {id:button;x:10;y:10;text:"Assign";highlighted:true}
    UI.ArcaneToolButton {id:tool;x:120;y:10;text:"More";checkable:true}
    UI.ArcaneComboBox {id:combo;x:10;y:70;model:["Folder","Aspect ratio"]}
    UI.ArcaneTextField {id:search;x:10;y:120;placeholderText:"Search wallpapers"}
    UI.ArcaneSlider {id:slider;x:10;y:170;from:1;to:4;value:1}
    UI.ArcaneSelectionSurface {id:surface;x:10;y:240;width:100;height:50}
    SignalSpy {id:clickSpy;target:button;signalName:"clicked"}
    TestCase {
        name:"ArcaneControls";when:windowShown
        function test_controlInteraction(){
            verify(button.width>0&&button.height>=30)
            clickSpy.clear();mouseClick(button);compare(clickSpy.count,1)
            button.enabled=false;mouseClick(button);compare(clickSpy.count,1);button.enabled=true
            mouseClick(tool);compare(tool.checked,true);mouseClick(tool);compare(tool.checked,false)
            combo.currentIndex=1;compare(combo.currentText,"Aspect ratio")
            search.forceActiveFocus();keyClick(Qt.Key_F);keyClick(Qt.Key_O);keyClick(Qt.Key_R);keyClick(Qt.Key_E);keyClick(Qt.Key_S);keyClick(Qt.Key_T);compare(search.text,"forest")
            slider.forceActiveFocus();keyClick(Qt.Key_Right);verify(slider.value>1)
            surface.selected=true;tryCompare(surface,"color",Qt.color("#30253b"))
            surface.selected=false;surface.hovered=true;tryCompare(surface,"color",Qt.color("#272130"))
            surface.hovered=false;tryCompare(surface,"color",Qt.color("transparent"))
        }
    }
}
