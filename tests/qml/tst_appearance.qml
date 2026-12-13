import QtQuick
import QtTest
import Arcane.Wallpaper.Native 1.0 as Native
import "../../contents/ui" as UI

Item {
    width:480;height:200
    UI.ArcaneSelectionSurface {id:surface;width:100;height:40;selected:true}
    UI.WorkspaceNavigation {id:nav;y:50;width:480}
    TestCase {
        name:"Appearance";when:windowShown
        function cleanup(){verify(Native.Appearance.configure("custom","#b486e6"))}
        function test_customAndSystem(){
            verify(Native.Appearance.configure("custom","#649fe8"))
            compare(Native.Appearance.mode,"custom")
            compare(Native.Appearance.customAccent,"#649fe8")
            compare(Native.Appearance.colors.accent,Qt.color("#649fe8"))
            tryCompare(surface,"color",Native.Appearance.colors.selection)
            compare(nav.accent,Native.Appearance.colors.accent)
            var old=Native.Appearance.colors.accent
            verify(!Native.Appearance.configure("invalid","#68c99a"))
            verify(!Native.Appearance.configure("custom","banana"))
            compare(Native.Appearance.colors.accent,old)
            verify(Native.Appearance.configure("system","#649fe8"))
            compare(Native.Appearance.mode,"system")
            verify(Native.Appearance.colors.background!==Native.Appearance.colors.text)
            verify(Native.Appearance.configure("custom","#68c99a"))
            compare(Native.Appearance.colors.accent,Qt.color("#68c99a"))
        }
        function test_coreFallback(){
            verify(Native.Appearance.configure("core","#649fe8"))
            tryVerify(function(){return Native.Appearance.coreStatus==="connected"||Native.Appearance.coreStatus==="unavailable"},8000)
            if(Native.Appearance.coreStatus==="unavailable")compare(Native.Appearance.colors.accent,Qt.color("#649fe8"))
            verify(Native.Appearance.configure("custom","#b486e6"))
            compare(Native.Appearance.coreStatus,"inactive")
        }
    }
}
