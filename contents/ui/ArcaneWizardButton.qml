import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import QtQuick.Controls as QQC
import QtQuick.Layouts

QQC.AbstractButton {
    id:root
    property color accent:Native.Appearance.colors.accent
    text:qsTr("Setup Wizard")
    objectName:"arcaneWizardButton"
    hoverEnabled:true;focusPolicy:Qt.StrongFocus
    implicitWidth:194;implicitHeight:48
    Accessible.name:text
    background:Rectangle {
        radius:12
        color:!root.enabled?Native.Appearance.colors.panel:root.down?Native.Appearance.colors.pressed:root.hovered?Native.Appearance.colors.hover:Native.Appearance.colors.selection
        border.color:root.enabled?(root.hovered||root.activeFocus?root.accent:Native.Appearance.colors.accent):Native.Appearance.colors.border
        border.width:root.hovered||root.activeFocus?2:1
        Rectangle {
            anchors.fill:parent;anchors.margins:1;radius:11
            visible:root.enabled&&!root.down&&!root.hovered
            gradient:Gradient {
                GradientStop {position:0;color:Native.Appearance.colors.selectionGlow}
                GradientStop {position:1;color:Native.Appearance.colors.selection}
            }
        }
        Behavior on color {ColorAnimation {duration:130}}
        Rectangle {
            anchors.fill:parent;anchors.margins:3;radius:9;color:"transparent"
            border.color:root.hovered&&root.enabled?Native.Appearance.colors.accent:"transparent"
        }
    }
    contentItem:RowLayout {
        spacing:8
        Item {Layout.fillWidth:true}
        ArcaneGlyph {objectName:"wizardIcon";glyph:"wizard";color:root.accent;Layout.preferredWidth:28;Layout.preferredHeight:28;opacity:root.enabled?1:0.4}
        Text {objectName:"wizardLabel";text:root.text;color:root.enabled?Native.Appearance.colors.text:Native.Appearance.colors.disabled;font.pixelSize:14;font.weight:Font.DemiBold}
        Item {Layout.fillWidth:true}
    }
}
