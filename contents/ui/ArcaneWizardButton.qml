import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts

QQC.AbstractButton {
    id:root
    property color accent:"#b486e6"
    text:qsTr("Setup Wizard")
    objectName:"arcaneWizardButton"
    hoverEnabled:true;focusPolicy:Qt.StrongFocus
    implicitWidth:194;implicitHeight:48
    Accessible.name:text
    background:Rectangle {
        radius:12
        color:!root.enabled?"#25212b":root.down?"#4a345d":root.hovered?"#49345e":"#352641"
        border.color:root.enabled?(root.hovered||root.activeFocus?root.accent:"#74538f"):"#493d50"
        border.width:root.hovered||root.activeFocus?2:1
        Behavior on color {ColorAnimation {duration:130}}
        Rectangle {
            anchors.fill:parent;anchors.margins:3;radius:9;color:"transparent"
            border.color:root.hovered&&root.enabled?"#80659d":"transparent"
        }
    }
    contentItem:RowLayout {
        spacing:8
        Item {Layout.fillWidth:true}
        ArcaneGlyph {objectName:"wizardIcon";glyph:"wizard";color:root.accent;Layout.preferredWidth:28;Layout.preferredHeight:28;opacity:root.enabled?1:0.4}
        Text {objectName:"wizardLabel";text:root.text;color:root.enabled?"#ead7ff":"#8c8097";font.pixelSize:14;font.weight:Font.DemiBold}
        Item {Layout.fillWidth:true}
    }
}
