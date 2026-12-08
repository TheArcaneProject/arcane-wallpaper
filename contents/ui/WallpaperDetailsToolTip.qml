import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts

// Explicit plain-text labels avoid the style-dependent rich text handling of
// attached ToolTip controls. Filenames and folder names are data, not markup.
QQC.ToolTip {
    id:root
    property var details:({heading:"",rows:[]})
    property color accent:"#b486e6"
    width:360
    padding:10
    text:[details.heading].concat(details.rows.map(function(row){return row.label+": "+row.value})).join("\n")
    background:Rectangle {
        radius:6;color:"#292430";border.color:"#52465e";border.width:1
    }
    contentItem:ColumnLayout {
        spacing:5
        QQC.Label {
            objectName:"detailsHeading"
            Layout.fillWidth:true
            text:root.details.heading;textFormat:Text.PlainText
            wrapMode:Text.Wrap;font.bold:true;color:"#f5e8ef"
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
                    color:"#c9bfd2";wrapMode:Text.Wrap
                }
                QQC.Label {
                    objectName:"detailsValue"
                    Layout.fillWidth:true;Layout.minimumWidth:0;Layout.alignment:Qt.AlignTop
                    text:modelData.value;textFormat:Text.PlainText
                    color:"#f5e8ef";wrapMode:Text.Wrap
                }
            }
        }
    }
    function rowAt(index){return detailRows.itemAt(index)}
}
