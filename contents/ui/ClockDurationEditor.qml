import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts
import Arcane.Wallpaper.Native 1.0 as Native

ColumnLayout {
    id:editor
    property int seconds:300
    readonly property int draftSeconds:hours.value*3600+minutes.value*60+secs.value
    signal edited(int value)
    spacing:4
    function bounded(value){
        var raw=Number(value)
        return Math.max(5,Math.min(86400,isFinite(raw)?Math.round(raw):300))
    }
    function load(value){
        seconds=bounded(value)
        hours.value=Math.floor(seconds/3600)
        minutes.value=Math.floor(seconds%3600/60)
        secs.value=seconds%60
    }
    function commit(){seconds=bounded(draftSeconds);edited(seconds)}
    function preset(value){load(value);edited(seconds)}
    Component.onCompleted:load(seconds)
    component TimeField: Basic.SpinBox {
        id:field
        property string unitLabel:""
        implicitWidth:68;implicitHeight:82
        leftPadding:3;rightPadding:3;topPadding:23;bottomPadding:23
        editable:true
        Accessible.name:unitLabel
        textFromValue:function(v,locale){return v<10?"0"+v:String(v)}
        valueFromText:function(t,locale){return Number.fromLocaleString(locale,t)}
        validator:IntValidator {bottom:field.from;top:field.to}
        contentItem:TextInput {
            text:field.textFromValue(field.value,field.locale)
            font.pixelSize:23;font.bold:true
            color:field.enabled?Native.Appearance.colors.text:Native.Appearance.colors.disabled
            selectionColor:Native.Appearance.colors.selection
            selectedTextColor:Native.Appearance.colors.text
            horizontalAlignment:Qt.AlignHCenter;verticalAlignment:Qt.AlignVCenter
            readOnly:!field.editable;validator:field.validator
            inputMethodHints:Qt.ImhDigitsOnly
            selectByMouse:true
        }
        background:Rectangle {
            x:0;y:23;width:field.width;height:field.height-46
            radius:5;color:Native.Appearance.colors.input
            border.color:field.activeFocus?Native.Appearance.colors.accent:Native.Appearance.colors.border
        }
        up.indicator:Rectangle {
            x:0;y:0;width:field.width;height:22;radius:4
            color:field.up.pressed?Native.Appearance.colors.selection:field.up.hovered?Native.Appearance.colors.hover:"transparent"
            QQC.Label {anchors.centerIn:parent;text:"⌃";font.pixelSize:22;color:field.enabled&&field.value<field.to?Native.Appearance.colors.accentText:Native.Appearance.colors.disabled}
        }
        down.indicator:Rectangle {
            x:0;y:field.height-height;width:field.width;height:22;radius:4
            color:field.down.pressed?Native.Appearance.colors.selection:field.down.hovered?Native.Appearance.colors.hover:"transparent"
            QQC.Label {anchors.centerIn:parent;text:"⌄";font.pixelSize:22;color:field.enabled&&field.value>field.from?Native.Appearance.colors.accentText:Native.Appearance.colors.disabled}
        }
        onValueModified:editor.commit()
    }
    RowLayout {
        Layout.alignment:Qt.AlignHCenter
        spacing:8
        ColumnLayout {
            spacing:1
            TimeField {id:hours;objectName:"clockHours";from:0;to:24;unitLabel:qsTr("Hours")}
            QQC.Label {text:qsTr("Hours");color:Native.Appearance.colors.muted;Layout.alignment:Qt.AlignHCenter}
        }
        QQC.Label {text:":";font.pixelSize:23;color:Native.Appearance.colors.muted;Layout.alignment:Qt.AlignTop;Layout.topMargin:28}
        ColumnLayout {
            spacing:1
            TimeField {id:minutes;objectName:"clockMinutes";from:0;to:59;unitLabel:qsTr("Minutes")}
            QQC.Label {text:qsTr("Minutes");color:Native.Appearance.colors.muted;Layout.alignment:Qt.AlignHCenter}
        }
        QQC.Label {text:":";font.pixelSize:23;color:Native.Appearance.colors.muted;Layout.alignment:Qt.AlignTop;Layout.topMargin:28}
        ColumnLayout {
            spacing:1
            TimeField {id:secs;objectName:"clockSeconds";from:0;to:59;unitLabel:qsTr("Seconds")}
            QQC.Label {text:qsTr("Seconds");color:Native.Appearance.colors.muted;Layout.alignment:Qt.AlignHCenter}
        }
    }
    QQC.Label {
        visible:editor.draftSeconds<5||editor.draftSeconds>86400
        text:editor.draftSeconds<5?qsTr("Minimum 5 s"):qsTr("Maximum 24 h")
        color:Native.Appearance.colors.warning;font.pixelSize:11;Layout.alignment:Qt.AlignHCenter
    }
    Flow {
        Layout.fillWidth:true;Layout.preferredHeight:childrenRect.height
        spacing:4
        Repeater {
            model:[{seconds:30,label:qsTr("30s")},{seconds:60,label:qsTr("1m")},{seconds:300,label:qsTr("5m")},{seconds:900,label:qsTr("15m")},{seconds:1800,label:qsTr("30m")}]
            delegate:ArcaneButton {
                required property var modelData
                objectName:"intervalPreset"+modelData.seconds
                text:modelData.label;highlighted:editor.draftSeconds===modelData.seconds
                onClicked:editor.preset(modelData.seconds)
                Accessible.name:qsTr("Set draft interval to %1").arg(text)
            }
        }
    }
}
