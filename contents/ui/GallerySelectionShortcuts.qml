import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Window

Item {
    id:keys
    visible:false
    width:0;height:0
    property bool active:false
    property bool canSelectAll:true
    property bool hasSelection:false
    readonly property var focusItem:keys.Window.window?keys.Window.window.activeFocusItem:null
    readonly property bool textEntry:focusItem instanceof TextInput||focusItem instanceof TextEdit
    readonly property bool popupOpen:!!QQC.Overlay.overlay&&QQC.Overlay.overlay.visible
    signal selectAllRequested()
    signal clearRequested()
    Shortcut {
        sequence:"Ctrl+A";context:Qt.WindowShortcut
        enabled:keys.active&&keys.canSelectAll&&!keys.textEntry&&!keys.popupOpen
        onActivated:keys.selectAllRequested()
    }
    Shortcut {
        sequence:"Esc";context:Qt.WindowShortcut
        enabled:keys.active&&keys.hasSelection&&!keys.popupOpen
        onActivated:keys.clearRequested()
    }
}
