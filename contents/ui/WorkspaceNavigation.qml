import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import QtQuick.Controls as QQC
import QtQuick.Layouts

Item {
    id:root
    implicitWidth:900;implicitHeight:80
    property int currentIndex:0
    property bool localMode:true
    property color accent:Native.Appearance.colors.accent
    property color muted:Native.Appearance.colors.muted
    signal requested(int index)
    function tabAt(index){return buttons.itemAt(index)}
    Rectangle {anchors.bottom:parent.bottom;width:parent.width;height:1;color:Native.Appearance.colors.border}
    RowLayout {
        id:navRow;objectName:"centredNavigation"
        anchors.horizontalCenter:parent.horizontalCenter
        anchors.top:parent.top;anchors.bottom:parent.bottom
        width:Math.min(parent.width,root.implicitWidth);spacing:8
        Repeater {
            id:buttons
            model:[{label:qsTr("Library"),glyph:"library"},{label:qsTr("Sets"),glyph:"sets"},
                {label:qsTr("Now Displaying"),glyph:"playing"},{label:qsTr("Displays"),glyph:"displays"},
                {label:qsTr("Sources"),glyph:"sources"}]
            delegate:QQC.AbstractButton {
                id:tab
                required property var modelData
                required property int index
                readonly property bool active:root.currentIndex===index
                objectName:"workspaceTab_"+index
                text:modelData.label;Accessible.name:text
                Accessible.role:Accessible.PageTab
                enabled:index===0||root.localMode
                Layout.fillWidth:true;Layout.preferredWidth:1;Layout.fillHeight:true
                hoverEnabled:true;focusPolicy:Qt.StrongFocus
                onClicked:root.requested(index)
                background:Rectangle {
                    radius:8
                    color:tab.active?Native.Appearance.colors.selection:tab.hovered||tab.activeFocus?Native.Appearance.colors.hover:"transparent"
                    border.color:tab.activeFocus&&tab.focusReason!==Qt.MouseFocusReason?root.accent:tab.active?Native.Appearance.colors.border:"transparent"
                    Rectangle {
                        objectName:"activeTabLighting"
                        anchors.fill:parent;anchors.margins:1;radius:7
                        visible:tab.active
                        gradient:Gradient {
                            GradientStop {position:0;color:Native.Appearance.colors.selectionGlow}
                            GradientStop {position:1;color:Native.Appearance.colors.selection}
                        }
                    }
                    Rectangle {
                        objectName:"activeUnderline"
                        anchors.bottom:parent.bottom;anchors.horizontalCenter:parent.horizontalCenter
                        height:3;radius:1.5;color:root.accent
                        width:tab.active?Math.max(0,parent.width-16):0
                        Behavior on width {NumberAnimation {duration:150}}
                    }
                }
                contentItem:ColumnLayout {
                    spacing:4
                    Item {Layout.fillHeight:true}
                    ArcaneGlyph {
                        objectName:"navigationIcon"
                        glyph:tab.modelData.glyph;color:tab.active?root.accent:root.muted
                        Layout.preferredWidth:30;Layout.preferredHeight:30
                        Layout.alignment:Qt.AlignHCenter
                        opacity:tab.enabled?1:0.4
                    }
                    Text {
                        objectName:"navigationLabel"
                        text:tab.text;color:tab.active?Native.Appearance.colors.text:root.muted
                        opacity:tab.enabled?1:0.4
                        font.pixelSize:14;font.weight:tab.active?Font.DemiBold:Font.Normal
                        horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight
                        Layout.fillWidth:true;Layout.alignment:Qt.AlignHCenter
                    }
                    Item {Layout.fillHeight:true}
                }
            }
        }
    }
}
