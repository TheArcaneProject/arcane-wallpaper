import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts
import Arcane.Wallpaper.Native 1.0 as Native

GridLayout {
    id:editor
    property bool compact:false
    columns:!compact&&width>=470?2:1
    readonly property real presetMinimumWidth:presets.fullWidth
    columnSpacing:12;rowSpacing:3
    property int seconds:300
    readonly property int draftSeconds:hours.value*3600+minutes.value*60+secs.value
    signal edited(int value)
    signal presetSelected(int value)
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
    function preset(value){load(value);edited(seconds);presetSelected(seconds)}
    Component.onCompleted:load(seconds)
    component TimeField: Basic.SpinBox {
        id:field
        property string unitLabel:""
        implicitWidth:editor.compact?34:62;implicitHeight:editor.compact?43:60
        leftPadding:3;rightPadding:3;topPadding:editor.compact?12:15;bottomPadding:editor.compact?12:15
        editable:true
        wheelEnabled:false // Wheel adjustment is confined to the number box below.
        Accessible.name:unitLabel
        textFromValue:function(v,locale){return v<10?"0"+v:String(v)}
        valueFromText:function(t,locale){return Number.fromLocaleString(locale,t)}
        validator:IntValidator {bottom:field.from;top:field.to}
        contentItem:TextInput {
            text:field.textFromValue(field.value,field.locale)
            font.pixelSize:editor.compact?16:21;font.bold:true
            color:field.enabled?Native.Appearance.colors.text:Native.Appearance.colors.disabled
            selectionColor:Native.Appearance.colors.selection
            selectedTextColor:Native.Appearance.colors.text
            horizontalAlignment:Qt.AlignHCenter;verticalAlignment:Qt.AlignVCenter
            readOnly:!field.editable;validator:field.validator
            inputMethodHints:Qt.ImhDigitsOnly
            selectByMouse:true
            MouseArea {
                anchors.fill:parent
                acceptedButtons:Qt.NoButton
                scrollGestureEnabled:false
                property int wheelRemainder:0
                onWheel:function(event){
                    if(!field.enabled||!event.angleDelta.y){
                        event.accepted=false
                        return
                    }
                    event.accepted=true
                    wheelRemainder+=event.angleDelta.y
                    var steps=wheelRemainder>=0?Math.floor(wheelRemainder/120):Math.ceil(wheelRemainder/120)
                    if(!steps)return
                    wheelRemainder-=steps*120
                    var next=Math.max(field.from,Math.min(field.to,field.value+steps*field.stepSize))
                    if(next!==field.value){
                        field.value=next
                        editor.commit()
                    }
                }
            }
        }
        background:Rectangle {
            x:0;y:field.topPadding;width:field.width;height:field.height-field.topPadding-field.bottomPadding
            radius:5;color:editor.compact?"transparent":Native.Appearance.colors.input
            border.color:field.activeFocus?Native.Appearance.colors.accent:editor.compact?"transparent":Native.Appearance.colors.border
        }
        up.indicator:Rectangle {
            x:0;y:0;width:field.width;height:editor.compact?12:15;radius:4
            color:field.up.pressed?Native.Appearance.colors.selection:field.up.hovered?Native.Appearance.colors.hover:"transparent"
            QQC.Label {anchors.centerIn:parent;text:"⌃";font.pixelSize:editor.compact?14:17;color:field.enabled&&field.value<field.to?Native.Appearance.colors.accentText:Native.Appearance.colors.disabled}
        }
        down.indicator:Rectangle {
            x:0;y:field.height-height;width:field.width;height:editor.compact?12:15;radius:4
            color:field.down.pressed?Native.Appearance.colors.selection:field.down.hovered?Native.Appearance.colors.hover:"transparent"
            QQC.Label {anchors.centerIn:parent;text:"⌄";font.pixelSize:editor.compact?14:17;color:field.enabled&&field.value>field.from?Native.Appearance.colors.accentText:Native.Appearance.colors.disabled}
        }
        onValueModified:editor.commit()
    }
    Item {
        objectName:"clockEnclosure"
        Layout.alignment:Qt.AlignHCenter
        Layout.columnSpan:1
        implicitWidth:segments.implicitWidth+(editor.compact?8:0)
        implicitHeight:segments.implicitHeight+(editor.compact?4:0)
        Rectangle {anchors.fill:parent;visible:editor.compact;radius:9;color:Native.Appearance.colors.input;border.color:Native.Appearance.colors.border}
        RowLayout {
        id:segments;anchors.centerIn:parent
        spacing:editor.compact?1:5
        ColumnLayout {
            spacing:1
            TimeField {id:hours;objectName:"clockHours";from:0;to:24;unitLabel:qsTr("Hours")}
            QQC.Label {visible:!editor.compact;text:qsTr("Hours");color:Native.Appearance.colors.muted;Layout.alignment:Qt.AlignHCenter}
        }
        QQC.Label {text:":";font.pixelSize:editor.compact?16:23;color:Native.Appearance.colors.muted;Layout.alignment:Qt.AlignTop;Layout.topMargin:editor.compact?12:17}
        ColumnLayout {
            spacing:1
            TimeField {id:minutes;objectName:"clockMinutes";from:0;to:59;unitLabel:qsTr("Minutes")}
            QQC.Label {visible:!editor.compact;text:qsTr("Minutes");color:Native.Appearance.colors.muted;Layout.alignment:Qt.AlignHCenter}
        }
        QQC.Label {text:":";font.pixelSize:editor.compact?16:23;color:Native.Appearance.colors.muted;Layout.alignment:Qt.AlignTop;Layout.topMargin:editor.compact?12:17}
        ColumnLayout {
            spacing:1
            TimeField {id:secs;objectName:"clockSeconds";from:0;to:59;unitLabel:qsTr("Seconds")}
            QQC.Label {visible:!editor.compact;text:qsTr("Seconds");color:Native.Appearance.colors.muted;Layout.alignment:Qt.AlignHCenter}
        }
        }
    }
    Flow {
        id:presets;objectName:"intervalPresets"
        readonly property real fullWidth:{
            var total=0
            for(var i=0;i<presetRepeater.count;i++){
                var button=presetRepeater.itemAt(i)
                if(button)total+=button.implicitWidth
            }
            return total+Math.max(0,presetRepeater.count-1)*spacing
        }
        Layout.fillWidth:!editor.compact;Layout.minimumWidth:editor.compact?fullWidth:0
        Layout.preferredWidth:editor.compact?fullWidth:implicitWidth;Layout.preferredHeight:childrenRect.height;Layout.alignment:Qt.AlignHCenter
        layoutDirection:Qt.LeftToRight
        spacing:4
        Repeater {
            id:presetRepeater
            model:[{seconds:30,label:qsTr("30s")},{seconds:60,label:qsTr("1m")},{seconds:300,label:qsTr("5m")},{seconds:900,label:qsTr("15m")},{seconds:1800,label:qsTr("30m")}]
            delegate:ArcaneButton {
                required property var modelData
                objectName:"intervalPreset"+modelData.seconds
                text:modelData.label;highlighted:editor.draftSeconds===modelData.seconds
                implicitWidth:Math.max(editor.compact?34:38,contentItem.implicitWidth+leftPadding+rightPadding+2);implicitHeight:editor.compact?26:30
                width:implicitWidth;height:implicitHeight
                leftPadding:6;rightPadding:6;topPadding:3;bottomPadding:3
                onClicked:editor.preset(modelData.seconds)
                Accessible.name:qsTr("Set draft interval to %1").arg(text)
            }
        }
    }
    QQC.Label {
        visible:editor.draftSeconds<5||editor.draftSeconds>86400
        text:editor.draftSeconds<5?qsTr("Minimum 5 s"):qsTr("Maximum 24 h")
        color:Native.Appearance.colors.warning;font.pixelSize:11;Layout.alignment:Qt.AlignHCenter;Layout.columnSpan:editor.columns
    }
}
