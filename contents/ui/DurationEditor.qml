import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts

RowLayout {
    id:editor
    property int seconds:300
    signal edited(int value)
    spacing:5
    function load(value) {
        var raw=Number(value)
        var n=Math.max(5,Math.min(86400,isFinite(raw)?Math.round(raw):300))
        seconds=n
        hours.value=Math.floor(n/3600)
        minutes.value=Math.floor((n%3600)/60)
        secs.value=n%60
    }
    function commit(){
        load(hours.value*3600+minutes.value*60+secs.value)
        edited(seconds)
    }
    Component.onCompleted:load(seconds)
    QQC.SpinBox {id:hours;from:0;to:24;editable:true;onValueModified:editor.commit()}
    QQC.Label {text:qsTr("h")}
    QQC.SpinBox {id:minutes;from:0;to:59;editable:true;onValueModified:editor.commit()}
    QQC.Label {text:qsTr("m")}
    QQC.SpinBox {id:secs;from:0;to:59;editable:true;onValueModified:editor.commit()}
    QQC.Label {text:qsTr("s")}
}
