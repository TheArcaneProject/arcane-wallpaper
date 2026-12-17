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
    property string headingDetail:""
    property bool showResolution:false
    property int labelPixelSize:11
    property int previewImageWidth:640
    property int previewImageHeight:400
    property bool interactive:false
    property string selectedId:""
    signal displaySelected(string id)
    signal displayContextRequested(string id)
    property bool contextActions:false
    property bool flat:false
    property bool showCropHint:true
    property bool identifyActions:false
    property bool tooltipsSuspended:false
    property Item tooltipViewport:null
    function tooltipAllowed(item,position){
        if(tooltipsSuspended||!root.visible||!item.visible)return false
        if(!tooltipViewport)return true
        var pos=item.mapToItem(tooltipViewport,position.x,position.y)
        return pos.x>=0&&pos.y>=0&&pos.x<tooltipViewport.width&&pos.y<tooltipViewport.height
    }
    signal identifyRequested(string id)
    readonly property var known: displays.filter(function(d){return d.positioned})
    readonly property var unknown: displays.filter(function(d){return !d.positioned})
    readonly property var bounds: Matrix.desktopBounds(displays)
    HoverHandler {id:cropHover}
    QQC.ToolTip.visible:!root.interactive&&!root.showCropHint&&cropHover.hovered&&root.tooltipAllowed(root,cropHover.point.position)
    QQC.ToolTip.delay:800
    QQC.ToolTip.text:qsTr("Preview follows the detected desktop layout; actual crop depends on display settings.")
    color: flat?"transparent":Native.Appearance.colors.panel
    radius: 6
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 4
        RowLayout {
            visible:root.heading!==""||root.headingDetail!==""
            Layout.fillWidth:true
            QQC.Label {
                visible:root.heading!==""
                text:root.heading;font.bold:true;color:Native.Appearance.colors.text
                Layout.fillWidth:true;elide:Text.ElideRight
            }
            QQC.Label {
                visible:root.headingDetail!==""
                text:root.headingDetail;color:Native.Appearance.colors.muted
                elide:Text.ElideRight;Layout.maximumWidth:root.width*0.6
            }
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
                    objectName:"desktopScreen_"+modelData.id
                    x: canvas.offsetX+(modelData.x-root.bounds.x)*canvas.factor
                    y: canvas.offsetY+(modelData.y-root.bounds.y)*canvas.factor
                    width: modelData.width*canvas.factor
                    height: modelData.height*canvas.factor
                    color: Native.Appearance.colors.background
                    border.color: root.selectedId===modelData.id?Native.Appearance.colors.accentText:modelData.primary?Native.Appearance.colors.accent:Native.Appearance.colors.border
                    border.width: root.selectedId===modelData.id?3:2
                    clip: true
                    ArcanePreview {
                        anchors.fill: parent
                        anchors.margins: screenCard.border.width
                        originalSource: root.members[screenCard.modelData.id] || ""
                        fillMode: Image.PreserveAspectCrop
                        previewEdge:Math.max(root.previewImageWidth,root.previewImageHeight)
                        asynchronous: true
                    }
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: screenCard.border.width
                        anchors.rightMargin: screenCard.border.width
                        anchors.bottomMargin: screenCard.border.width
                        objectName: "desktopScreenLabel_"+screenCard.modelData.id
                        height: Math.min(Math.max(0,parent.height-2*screenCard.border.width), title.implicitHeight+4)
                        color: "#d919151f"
                        QQC.Label {
                            id: title
                            anchors.fill: parent
                            anchors.margins: 2
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            font.pixelSize: root.labelPixelSize
                            color: "#f5f5f5"
                            text: screenCard.modelData.label+(screenCard.modelData.primary?qsTr(" · Primary"):"")+(root.showResolution?qsTr(" · %1 × %2").arg(screenCard.modelData.width).arg(screenCard.modelData.height):"")
                        }
                    }
                    MouseArea {
                        anchors.fill:parent;enabled:root.interactive;cursorShape:Qt.PointingHandCursor
                        acceptedButtons:root.contextActions?Qt.LeftButton|Qt.RightButton:Qt.LeftButton
                        onClicked:function(mouse){
                            root.displaySelected(screenCard.modelData.id)
                            if(mouse.button===Qt.RightButton&&root.contextActions)
                                root.displayContextRequested(screenCard.modelData.id)
                        }
                    }
                    ArcaneButton {
                        id:identifyButton
                        objectName:"identifyScreen_"+screenCard.modelData.id
                        anchors.centerIn:parent
                        visible:root.identifyActions&&!!screenCard.modelData.uniqueConnector
                        text:qsTr("Identify");display:screenCard.width<100?QQC.AbstractButton.IconOnly:QQC.AbstractButton.TextOnly
                        icon.name:display===QQC.AbstractButton.IconOnly?"video-display":""
                        implicitHeight:28
                        onClicked:{root.displaySelected(screenCard.modelData.id);root.identifyRequested(screenCard.modelData.id)}
                        QQC.ToolTip {parent:identifyButton;z:10000;visible:identifyButton.hovered&&root.tooltipAllowed(identifyButton,Qt.point(identifyButton.width/2,identifyButton.height/2));delay:500;text:identifyButton.text}
                    }
                    QQC.ToolTip {objectName:"desktopScreenTooltip_"+screenCard.modelData.id;parent:screenCard;z:10000;visible:hover.hovered&&!identifyButton.hovered&&root.tooltipAllowed(screenCard,hover.point.position);delay:600;text:screenCard.modelData.label+" · "+screenCard.modelData.width+" × "+screenCard.modelData.height}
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
            visible: root.unknown.length>0&&!root.interactive
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: qsTr("Position unavailable: %1").arg(root.unknown.map(function(d){return d.label}).join(", "))
            color: Native.Appearance.colors.warning
        }
        Flow {
            visible:root.interactive&&root.unknown.length>0
            Layout.fillWidth:true;Layout.preferredHeight:visible?childrenRect.height:0
            spacing:5
            Repeater {
                model:root.interactive?root.unknown:[]
                delegate:ArcaneButton {
                    id:unknownDisplay
                    required property var modelData
                    objectName:"unpositionedScreen_"+modelData.id
                    text:modelData.label;icon.name:"video-display"
                    highlighted:root.selectedId===modelData.id
                    Accessible.name:qsTr("%1 — desktop position unavailable").arg(modelData.label)
                    QQC.ToolTip.visible:hovered&&root.tooltipAllowed(unknownDisplay,Qt.point(width/2,height/2))
                    QQC.ToolTip.text:Accessible.name
                    onClicked:root.displaySelected(modelData.id)
                    TapHandler {
                        acceptedButtons:Qt.RightButton
                        enabled:root.contextActions
                        onTapped:{
                            root.displaySelected(unknownDisplay.modelData.id)
                            root.displayContextRequested(unknownDisplay.modelData.id)
                        }
                    }
                }
            }
        }
        QQC.Label {
            Layout.fillWidth: true
            visible:root.showCropHint
            text: qsTr("Preview follows the detected desktop layout; actual crop depends on display settings.")
            color: Native.Appearance.colors.muted
            elide: Text.ElideRight
            font.pixelSize: 11
        }
    }
}
