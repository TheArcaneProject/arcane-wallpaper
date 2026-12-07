import QtQuick
import QtTest
import "../../contents/ui" as UI

Item {
    width:600;height:360
    UI.PlaybackTransport {id:transport;width:500;y:20}
    UI.LibraryTileIndicators {id:indicators;width:180;height:100;y:100}
    SignalSpy {id:spy;target:transport;signalName:"command"}
    TestCase {
        name:"InterfacePresentation"
        when:windowShown
        function test_transport() {
            var previous=findChild(transport,"previousWallpaper")
            var toggle=findChild(transport,"togglePlayback")
            var next=findChild(transport,"nextWallpaper")
            var play=findChild(toggle,"playGlyph")
            var pause=findChild(toggle,"pauseGlyph")
            verify(previous&&toggle&&next&&play&&pause)
            compare(play.visible,false)
            compare(pause.visible,true)
            compare(toggle.enabled,false)
            spy.clear()
            mouseClick(toggle)
            compare(spy.count,0)
            transport.canPrevious=true;transport.canPause=true;transport.canNext=true
            compare(toggle.text,"Pause playback")
            mouseClick(previous);mouseClick(toggle);mouseClick(next)
            compare(spy.count,3)
            compare(spy.signalArguments[0][0],"previous")
            compare(spy.signalArguments[1][0],"pause")
            compare(spy.signalArguments[2][0],"next")
            compare(transport.paused,false) // State remains owned by the caller.
            transport.paused=true
            compare(toggle.text,"Resume playback")
            compare(play.visible,true)
            compare(pause.visible,false)
            compare(play.width,24)
            compare(play.height,24)
            transport.paused=false
            compare(play.visible,false)
            compare(pause.visible,true)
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
