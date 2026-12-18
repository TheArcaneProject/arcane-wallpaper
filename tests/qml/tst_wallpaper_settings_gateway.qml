import QtQuick
import QtTest
import "../../contents/ui" as UI

Item {
    width: 620
    height: 600
    UI.WallpaperSettingsGateway { id: gateway; width: 600 }
    SignalSpy { id: launchSpy; target: gateway; signalName: "launchRequested" }
    TestCase {
        name: "WallpaperSettingsGateway"
        when: windowShown

        function test_launchActionsAndRecovery() {
            var library = findChild(gateway, "openWallpaperLibrary")
            var wizard = findChild(gateway, "openWallpaperSetup")
            var notice = findChild(gateway, "wallpaperLaunchNotice")
            verify(library && wizard && notice)
            tryVerify(function(){ return library.width > 0 && wizard.width > 0 })
            launchSpy.clear()
            mouseClick(library)
            compare(launchSpy.count, 1)
            compare(launchSpy.signalArguments[0][0], false)
            compare(wizard.enabled, false)
            compare(library.enabled, false)
            gateway.completeLaunch(false, false)
            compare(notice.visible, true)
            verify(notice.text.indexOf("Apply") >= 0)
            mouseClick(wizard)
            compare(launchSpy.count, 2)
            compare(launchSpy.signalArguments[1][0], true)
            compare(notice.visible, false)
            gateway.completeLaunch(true, false)
            verify(notice.text.indexOf("local folder source") >= 0)
            mouseClick(wizard)
            compare(launchSpy.count, 3)
            gateway.completeLaunch(true, true)
            compare(notice.visible, false)
            compare(library.enabled, true)
        }

        function test_advancedDisclosure() {
            var advanced = findChild(gateway, "advancedWallpaperSettings")
            verify(advanced)
            compare(gateway.advancedExpanded, false)
            mouseClick(advanced)
            compare(gateway.advancedExpanded, true)
            mouseClick(advanced)
            compare(gateway.advancedExpanded, false)
        }
    }
}
