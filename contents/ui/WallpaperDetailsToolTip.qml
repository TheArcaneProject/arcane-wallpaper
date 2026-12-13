import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import QtQuick.Controls as QQC
import QtQuick.Layouts

// Explicit plain-text labels avoid the style-dependent rich text handling of
// attached ToolTip controls. Filenames and folder names are data, not markup.
QQC.ToolTip {
    id:root
    property var details:({heading:"",rows:[]})
    property color accent:Native.Appearance.colors.accent
    width:360
    padding:10
    text:[details.heading].concat(details.rows.map(function(row){return row.label+": "+row.value})).join("\n")
    background:Rectangle {
        radius:6;color:Native.Appearance.colors.panel;border.color:Native.Appearance.colors.border;border.width:1
    }
    contentItem:ColumnLayout {
        spacing:5
        QQC.Label {
            objectName:"detailsHeading"
            Layout.fillWidth:true
            text:root.details.heading;textFormat:Text.PlainText
            wrapMode:Text.Wrap;font.bold:true;color:Native.Appearance.colors.text
        }
        Rectangle {Layout.fillWidth:true;implicitHeight:1;color:root.accent;opacity:0.5;visible:root.details.rows.length>0}
        Repeater {
            id:detailRows
            model:root.details.rows
            delegate:RowLayout {
                required property var modelData
                Layout.fillWidth:true;spacing:10
                QQC.Label {
                    objectName:"detailsLabel"
                    Layout.preferredWidth:116;Layout.minimumWidth:116;Layout.maximumWidth:116
                    Layout.alignment:Qt.AlignTop
                    text:modelData.label;textFormat:Text.PlainText
                    color:Native.Appearance.colors.muted;wrapMode:Text.Wrap
                }
                QQC.Label {
                    objectName:"detailsValue"
                    Layout.fillWidth:true;Layout.minimumWidth:0;Layout.alignment:Qt.AlignTop
                    text:modelData.value;textFormat:Text.PlainText
                    color:Native.Appearance.colors.text;wrapMode:Text.Wrap
                }
            }
        }
    }
    function rowAt(index){return detailRows.itemAt(index)}
}
