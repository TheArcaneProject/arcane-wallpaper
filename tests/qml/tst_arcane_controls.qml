import QtQuick
import QtQuick.Controls as QQC
import QtTest
import Arcane.Wallpaper.Native 1.0 as Native
import "../../contents/ui" as UI
Item {
    width:640;height:400
    UI.ArcaneButton {id:button;x:10;y:10;text:"Assign";highlighted:true}
    UI.ArcaneToolButton {id:tool;x:120;y:10;text:"More";checkable:true}
    UI.ArcaneToolButton {id:iconOnly;x:250;y:10;icon.source:testFixture.urls.starWide;display:QQC.AbstractButton.IconOnly}
    UI.ArcaneButton {id:actionButton;x:320;y:10;action:QQC.Action {text:"Refresh";icon.source:testFixture.urls.starWide}}
    UI.ArcaneComboBox {id:combo;x:10;y:70;model:["Folder","Aspect ratio"]}
    UI.ArcaneTextField {id:search;x:10;y:120;placeholderText:"Search wallpapers"}
    UI.ArcaneSlider {id:slider;x:10;y:170;from:1;to:4;value:1}
    UI.ArcaneSelectionSurface {id:surface;x:10;y:240;width:100;height:50}
    UI.DisplayOrderButtons {
        id:order;x:160;y:170;width:implicitWidth
        onModeRequested:function(value){mode=value}
    }
    SignalSpy {id:clickSpy;target:button;signalName:"clicked"}
    SignalSpy {id:orderSpy;target:order;signalName:"modeRequested"}
    TestCase {
        name:"ArcaneControls";when:windowShown
        function brightPixels(item){
            var img=grabImage(item)
            var count=0
            for(var y=3;y<img.height-3;y++)
                for(var x=3;x<img.width-3;x++)
                    if(img.red(x,y)>145&&img.green(x,y)>130&&img.blue(x,y)>145)count++
            return count
        }
        function test_visibleContent(){
            combo.currentIndex=0
            var label=button.contentItem
            verify(label&&label.visible&&label.width>0&&label.height>0)
            compare(label.text,"Assign")
            compare(tool.contentItem.text,"More")
            compare(actionButton.contentItem.text,"Refresh")
            compare(combo.contentItem.text,"Folder")
            verify(combo.indicator.visible&&combo.indicator.width>0&&combo.indicator.height>0)
            tryVerify(function(){return brightPixels(button)>15})
            tryVerify(function(){return brightPixels(tool)>15})
            tryVerify(function(){return brightPixels(actionButton)>15})
            tryVerify(function(){return brightPixels(iconOnly)>15})
            tryVerify(function(){return brightPixels(combo.contentItem)>15})
            tryVerify(function(){return brightPixels(combo.indicator)>2})
            combo.currentIndex=1
            compare(combo.contentItem.text,"Aspect ratio")
            mouseClick(combo)
            tryVerify(function(){return combo.popup.visible})
            keyClick(Qt.Key_Escape)
            tryVerify(function(){return !combo.popup.visible})
        }
        function test_orderGlyphs(){
            order.mode="shuffle";order.width=order.implicitWidth
            orderSpy.clear()
            var modes=["shuffle","custom","filename"]
            var names=["Shuffle","Custom Order","Filename Order"]
            var symbols=["shuffle","custom-order","name-order"]
            for(var i=0;i<modes.length;i++){
                var b=order.buttonFor(modes[i])
                compare(b.display,QQC.AbstractButton.IconOnly)
                compare(b.text,names[i])
                compare(b.width,44)
                compare(b.height,40)
                var glyph=findChild(b,"orderModeGlyph")
                verify(glyph&&glyph.visible&&glyph.width===24&&glyph.height===24)
                compare(glyph.glyph,symbols[i])
            }
            mouseClick(order.buttonFor("filename"))
            compare(order.mode,"filename")
            verify(order.buttonFor("filename").selected)
            verify(!order.buttonFor("shuffle").selected)
            compare(orderSpy.count,1)
            mouseClick(order.buttonFor("filename"))
            compare(orderSpy.count,1)
            order.buttonFor("custom").forceActiveFocus()
            keyClick(Qt.Key_Space)
            compare(order.mode,"custom")
            compare(orderSpy.count,2)
            order.width=94
            tryVerify(function(){return order.buttonFor("filename").y>order.buttonFor("shuffle").y})
            verify(order.implicitHeight>=80)
            order.width=order.implicitWidth
            order.mode="shuffle"
        }
        function test_controlInteraction(){
            verify(button.width>0&&button.height>=30)
            clickSpy.clear();mouseClick(button);compare(clickSpy.count,1)
            button.enabled=false;mouseClick(button);compare(clickSpy.count,1);button.enabled=true
            mouseClick(tool);compare(tool.checked,true);mouseClick(tool);compare(tool.checked,false)
            combo.currentIndex=1;compare(combo.currentText,"Aspect ratio")
            search.forceActiveFocus();keyClick(Qt.Key_F);keyClick(Qt.Key_O);keyClick(Qt.Key_R);keyClick(Qt.Key_E);keyClick(Qt.Key_S);keyClick(Qt.Key_T);compare(search.text,"forest")
            slider.forceActiveFocus();keyClick(Qt.Key_Right);verify(slider.value>1)
            surface.selected=true;tryCompare(surface,"color",Native.Appearance.colors.selection)
            surface.selected=false;surface.hovered=true;tryCompare(surface,"color",Native.Appearance.colors.hover)
            surface.hovered=false;tryCompare(surface,"color",Qt.color("transparent"))
        }
    }
}
