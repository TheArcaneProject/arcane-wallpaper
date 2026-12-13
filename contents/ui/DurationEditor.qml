import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import QtQuick.Controls as QQC
import QtQuick.Layouts

RowLayout {
    id:editor
    property int seconds:300
    readonly property int draftSeconds:hours.value*3600+minutes.value*60+secs.value
    signal edited(int value)
    spacing:5
    function bounded(value) {
        var raw=Number(value)
        return Math.max(5,Math.min(86400,isFinite(raw)?Math.round(raw):300))
    }
    function load(value) {
        var n=bounded(value)
        seconds=n
        hours.value=Math.floor(n/3600)
        minutes.value=Math.floor((n%3600)/60)
        secs.value=n%60
    }
    function commit(){
        // Editing one field must never rewrite the other fields or the active
        // SpinBox's text. Clamp the submitted duration, not the intermediate draft.
        seconds=bounded(draftSeconds)
        edited(seconds)
    }
    Component.onCompleted:load(seconds)
    QQC.SpinBox {id:hours;from:0;to:24;editable:true;onValueModified:editor.commit()}
    QQC.Label {text:qsTr("h")}
    QQC.SpinBox {id:minutes;from:0;to:59;editable:true;onValueModified:editor.commit()}
    QQC.Label {text:qsTr("m")}
    QQC.SpinBox {id:secs;from:0;to:59;editable:true;onValueModified:editor.commit()}
    QQC.Label {text:qsTr("s")}
    QQC.Label {
        visible:editor.draftSeconds<5||editor.draftSeconds>86400
        text:editor.draftSeconds<5?qsTr("Minimum 5 s"):qsTr("Maximum 24 h")
        color:Native.Appearance.colors.warning;font.pixelSize:11
    }
}
