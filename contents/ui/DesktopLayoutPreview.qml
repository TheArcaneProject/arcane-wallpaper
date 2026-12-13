import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import QtQuick.Controls as QQC
import QtQuick.Layouts
import "monitorMatrix.js" as Matrix

Rectangle {
    id: root
    property var displays: []
    property var members: ({})
    property string heading: qsTr("Desktop layout")
    property bool interactive:false
    property string selectedId:""
    signal displaySelected(string id)
    readonly property var known: displays.filter(function(d){return d.positioned})
    readonly property var unknown: displays.filter(function(d){return !d.positioned})
    readonly property var bounds: Matrix.desktopBounds(displays)
    color: Native.Appearance.colors.panel
    radius: 6
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 4
        QQC.Label {
            text: root.heading
            font.bold: true
            color: Native.Appearance.colors.text
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
        Item {
            id: canvas
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            readonly property real factor: Math.max(0,Math.min(width/root.bounds.width,height/root.bounds.height))
            readonly property real offsetX: (width-root.bounds.width*factor)/2
            readonly property real offsetY: (height-root.bounds.height*factor)/2
            Repeater {
                model: root.known
                delegate: Rectangle {
                    id: screenCard
                    required property var modelData
                    x: canvas.offsetX+(modelData.x-root.bounds.x)*canvas.factor
                    y: canvas.offsetY+(modelData.y-root.bounds.y)*canvas.factor
                    width: modelData.width*canvas.factor
                    height: modelData.height*canvas.factor
                    color: Native.Appearance.colors.background
                    border.color: root.selectedId===modelData.id?Native.Appearance.colors.accentText:modelData.primary?Native.Appearance.colors.accent:Native.Appearance.colors.border
                    border.width: root.selectedId===modelData.id?3:2
                    clip: true
                    Image {
                        anchors.fill: parent
                        anchors.margins: 2
                        source: root.members[screenCard.modelData.id] || ""
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 640
                        sourceSize.height: 400
                        asynchronous: true
                    }
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: Math.min(parent.height, title.implicitHeight+4)
                        color: "#d919151f"
                        QQC.Label {
                            id: title
                            anchors.fill: parent
                            anchors.margins: 2
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            font.pixelSize: 11
                            color: Native.Appearance.colors.text
                            text: screenCard.modelData.label+(screenCard.modelData.primary?qsTr(" · Primary"):"")
                        }
                    }
                    MouseArea {anchors.fill:parent;enabled:root.interactive;cursorShape:Qt.PointingHandCursor;onClicked:root.displaySelected(screenCard.modelData.id)}
                    QQC.ToolTip.visible: hover.hovered
                    QQC.ToolTip.text: modelData.label+" · "+modelData.width+" × "+modelData.height
                    HoverHandler { id: hover }
                }
            }
            QQC.Label {
                anchors.centerIn: parent
                visible: !root.known.length
                text: qsTr("No verified desktop positions available")
                color: Native.Appearance.colors.muted
            }
        }
        QQC.Label {
            visible: root.unknown.length>0
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: qsTr("Position unavailable: %1").arg(root.unknown.map(function(d){return d.label}).join(", "))
            color: Native.Appearance.colors.warning
        }
        QQC.Label {
            Layout.fillWidth: true
            text: qsTr("Preview follows the detected desktop layout; actual crop depends on display settings.")
            color: Native.Appearance.colors.muted
            elide: Text.ElideRight
            font.pixelSize: 11
        }
    }
}
