import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts

Item {
    id:page
    required property var engine
    signal returnToLibrary()
    ColumnLayout {
        anchors.fill:parent;anchors.margins:16
        QQC.Label {text:qsTr("Playback");font.pixelSize:22;font.bold:true}
        QQC.Label {text:qsTr("Playback overview will be connected to live display state in the next commit.");wrapMode:Text.WordWrap;Layout.fillWidth:true}
        Item {Layout.fillHeight:true}
        QQC.Button {text:qsTr("Back to library");onClicked:page.returnToLibrary()}
    }
}
