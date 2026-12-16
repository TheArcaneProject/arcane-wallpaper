import QtQuick
import QtTest
import "../../contents/ui" as UI

Item {
    width:600;height:360
    UI.PlaybackTransport {id:transport;width:500;y:20}
    UI.LibraryTileIndicators {id:indicators;width:180;height:100;y:100}
    UI.WorkspaceNavigation {id:navigation;width:600;y:220}
    UI.ArcaneWizardButton {id:wizardButton;x:300;y:100}
    SignalSpy {id:navSpy;target:navigation;signalName:"requested"}
    SignalSpy {id:wizardSpy;target:wizardButton;signalName:"clicked"}
    SignalSpy {id:spy;target:transport;signalName:"command"}
    TestCase {
        name:"InterfacePresentation"
        when:windowShown
        function test_navigationAppearance() {
            navigation.width=600
            var row=findChild(navigation,"centredNavigation")
            verify(row)
            tryVerify(function(){return row.width>0&&Math.abs(row.x+row.width/2-navigation.width/2)<1})
            var expected=["Library","Sets","Now Displaying","Displays","Sources"]
            navSpy.clear()
            for(var i=0;i<5;i++){
                var tab=navigation.tabAt(i)
                verify(tab)
                var label=findChild(tab,"navigationLabel"),glyph=findChild(tab,"navigationIcon")
                verify(label&&glyph)
                compare(label.font.pixelSize,14)
                compare(label.text,expected[i])
                tryVerify(function(){return label.visible&&label.width>0&&label.height>0&&glyph.visible&&glyph.width>0&&glyph.height>0&&glyph.available})
                mouseClick(tab)
                compare(navSpy.signalArguments[i][0],i)
            }
            navigation.currentIndex=2
            compare(navigation.tabAt(2).active,true)
            compare(navigation.tabAt(0).active,false)
            navigation.localMode=false
            navSpy.clear()
            mouseClick(navigation.tabAt(3))
            compare(navSpy.count,0)
            navigation.localMode=true
            navigation.currentIndex=0
            navigation.width=1400
            tryCompare(row,"width",900)
            compare(row.x+row.width/2,navigation.width/2)
            navigation.width=600
            var icon=findChild(wizardButton,"wizardIcon"),text=findChild(wizardButton,"wizardLabel")
            verify(icon&&text)
            tryVerify(function(){return icon.available&&icon.visible&&text.visible&&text.width>0})
            wizardSpy.clear();mouseClick(wizardButton);compare(wizardSpy.count,1)
        }
        function test_transport() {
            var previous=findChild(transport,"previousWallpaper")
            var toggle=findChild(transport,"togglePlayback")
            var next=findChild(transport,"nextWallpaper")
            verify(previous&&toggle&&next)
            var glyph=findChild(toggle,"toggleTransportGlyph")
            var backGlyph=findChild(previous,"previousTransportGlyph"),nextGlyph=findChild(next,"nextTransportGlyph")
            verify(glyph&&backGlyph&&nextGlyph)
            tryVerify(function(){return glyph.available&&backGlyph.available&&nextGlyph.available})
            compare(backGlyph.glyph,"transport-previous")
            compare(nextGlyph.glyph,"transport-next")
            compare(glyph.glyph,"transport-pause")
            compare(glyph.width,24)
            compare(glyph.height,24)
            compare(toggle.enabled,false)
            spy.clear()
            mouseClick(toggle)
            compare(spy.count,0)
            transport.canPrevious=true;transport.canPause=true;transport.canNext=true
            compare(toggle.text,"Pause rotation")
            mouseClick(previous);mouseClick(toggle);mouseClick(next)
            compare(spy.count,3)
            compare(spy.signalArguments[0][0],"previous")
            compare(spy.signalArguments[1][0],"pause")
            compare(spy.signalArguments[2][0],"next")
            compare(transport.paused,false) // State remains owned by the caller.
            var activeColour=toggle.background.color.toString()
            transport.paused=true
            compare(toggle.text,"Resume rotation")
            compare(glyph.glyph,"transport-play")
            verify(toggle.background.color.toString()!==activeColour)
            transport.paused=false
            compare(glyph.glyph,"transport-pause")
            compare(toggle.background.color.toString(),activeColour)
            transport.paused=true
            mouseClick(toggle)
            compare(spy.signalArguments[3][0],"pause")
            compare(toggle.x+toggle.width/2+toggle.parent.x,transport.width/2)
        }
        function test_independentIndicators() {
            var selected=findChild(indicators,"selectionIndicator")
            var current=findChild(indicators,"currentIndicator")
            verify(selected&&current)
            compare(selected.visible,false);compare(current.visible,false)
            indicators.current=true;indicators.displays="Ultrawide"
            compare(selected.visible,false);compare(current.visible,true)
            indicators.selected=true
            compare(selected.visible,true);compare(current.visible,true)
            indicators.current=false
            compare(selected.visible,true);compare(current.visible,false)
        }
    }
}
