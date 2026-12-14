import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import Arcane.Wallpaper.Native 1.0 as Native
import "companionDiscovery.js" as Companions

Window {
    id:win
    required property var engine
    title:qsTr("Arcane Collections")
    width:840;height:640;minimumWidth:520;minimumHeight:440
    color:engine.nightshade?Native.Appearance.colors.background:Native.Appearance.colors.background
    function requestDraft(urls){page.requestDraft(urls)}
    ArcaneAmbient {anchors.fill:parent;z:-1}
    CollectionsPage {id:page;anchors.fill:parent;engine:win.engine;onReturnToLibrary:win.close()}
}
