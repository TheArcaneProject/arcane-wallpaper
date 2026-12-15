import QtQuick
import QtTest
import Arcane.Wallpaper.Native 1.0 as Native
import "../../contents/ui" as UI

Item {
    width:640;height:640
    UI.ArcaneSelectionSurface {id:surface;width:100;height:40;selected:true}
    UI.WorkspaceNavigation {id:nav;y:50;width:480}
    UI.ArcaneAppearanceButton {id:appearanceButton;x:480;y:5}
    TestCase {
        name:"Appearance";when:windowShown
        function cleanup(){var popup=findChild(appearanceButton,"appearancePopup");if(popup)popup.close();verify(Native.Appearance.configureStyle("custom","#b486e6",55,50))}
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
        function test_wheelDraftCancelApply(){
            verify(Native.Appearance.configure("custom","#649fe8"))
            var popup=findChild(appearanceButton,"appearancePopup")
            var picker=findChild(appearanceButton,"appearanceWheel")
            var hex=findChild(appearanceButton,"appearanceHex")
            var wheel=findChild(picker,"colourWheel")
            var preview=findChild(appearanceButton,"appearancePreview")
            verify(popup&&picker&&hex&&wheel&&preview)
            mouseClick(appearanceButton)
            tryCompare(popup,"opened",true)
            compare(hex.text,"#649fe8")
            // A click near the right edge selects a highly saturated red.
            mouseClick(wheel,wheel.width-9,wheel.height/2)
            verify(picker.saturation>0.9)
            verify(picker.hue<0.03||picker.hue>0.97)
            verify(appearanceButton.draftAccent!=="#649fe8")
            compare(hex.text,appearanceButton.draftAccent)
            compare(preview.sample.accent,Native.Appearance.previewCustom(appearanceButton.draftAccent).accent)
            compare(Native.Appearance.customAccent,"#649fe8")
            compare(Native.Appearance.colors.accent,preview.sample.accent)
            mouseClick(findChild(appearanceButton,"appearanceCancel"))
            tryCompare(popup,"opened",false)
            compare(Native.Appearance.customAccent,"#649fe8")
            compare(Native.Appearance.colors.accent,Qt.color("#649fe8"))
            mouseClick(appearanceButton)
            tryCompare(popup,"opened",true)
            compare(hex.text,"#649fe8")
            // Exercise keyboard operation and the brightness slider.
            mouseClick(wheel,wheel.width/2,wheel.height/2)
            keyClick(Qt.Key_Up)
            verify(picker.saturation>0)
            var brightness=findChild(picker,"colourBrightness")
            brightness.forceActiveFocus()
            var old=picker.brightness
            keyClick(Qt.Key_Left)
            verify(picker.brightness<old)
            var draft=appearanceButton.draftAccent
            var expected=Native.Appearance.previewCustom(draft)
            mouseClick(findChild(appearanceButton,"appearanceApply"))
            tryCompare(popup,"opened",false)
            compare(Native.Appearance.customAccent,draft)
            compare(Native.Appearance.colors.accent,expected.accent)
            compare(Native.Appearance.colors.background,expected.background)
        }
        function test_lightingDraft(){
            verify(Native.Appearance.configureStyle("custom","#649fe8",55,50))
            var popup=findChild(appearanceButton,"appearancePopup")
            var brightness=findChild(appearanceButton,"surfaceBrightness")
            var intensity=findChild(appearanceButton,"accentIntensity")
            var preview=findChild(appearanceButton,"appearancePreview")
            verify(popup&&brightness&&intensity&&preview)
            // Snapshot the colour, not a live QML value-type reference.
            var original=String(Native.Appearance.colors.background)
            mouseClick(appearanceButton)
            tryCompare(popup,"opened",true)
            brightness.forceActiveFocus()
            keyClick(Qt.Key_Right)
            compare(appearanceButton.draftBrightness,60)
            intensity.forceActiveFocus()
            keyClick(Qt.Key_Right)
            compare(appearanceButton.draftIntensity,55)
            tryVerify(function(){return String(preview.sample.background)!==original})
            compare(Native.Appearance.colors.background,preview.sample.background)
            compare(Native.Appearance.surfaceBrightness,55)
            compare(Native.Appearance.accentIntensity,50)
            mouseClick(findChild(appearanceButton,"appearanceCancel"))
            tryCompare(popup,"opened",false)
            compare(String(Native.Appearance.colors.background),original)
            mouseClick(appearanceButton)
            tryCompare(popup,"opened",true)
            compare(appearanceButton.draftBrightness,55)
            brightness.forceActiveFocus()
            keyClick(Qt.Key_Right)
            intensity.forceActiveFocus()
            keyClick(Qt.Key_Right)
            var expectedBackground=String(preview.sample.background)
            var expectedHeader=String(preview.sample.header)
            mouseClick(findChild(appearanceButton,"appearanceApply"))
            tryCompare(popup,"opened",false)
            compare(Native.Appearance.surfaceBrightness,60)
            compare(Native.Appearance.accentIntensity,55)
            compare(String(Native.Appearance.colors.background),expectedBackground)
            compare(String(Native.Appearance.colors.header),expectedHeader)
            // Dismissing the popup without Apply also restores the saved palette.
            mouseClick(appearanceButton)
            tryCompare(popup,"opened",true)
            brightness.forceActiveFocus();keyClick(Qt.Key_Left)
            tryVerify(function(){return String(Native.Appearance.colors.background)!==expectedBackground})
            popup.close()
            tryCompare(popup,"opened",false)
            compare(String(Native.Appearance.colors.background),expectedBackground)
            compare(Native.Appearance.surfaceBrightness,60)
        }
        function test_previewPure(){
            verify(Native.Appearance.configure("custom","#b486e6"))
            var draft=Native.Appearance.previewCustom("#68c99a")
            compare(draft.accent,Qt.color("#68c99a"))
            compare(Native.Appearance.customAccent,"#b486e6")
            compare(Native.Appearance.colors.accent,Qt.color("#b486e6"))
            verify(Native.Appearance.previewCustom("invalid").accent===undefined)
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
