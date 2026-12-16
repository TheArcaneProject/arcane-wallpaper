import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Arcane.Wallpaper.Native 1.0 as Native

// A single choice owned by the editor draft; never write playback state here.
Item {
    id:root
    property string mode:"shuffle"
    signal modeRequested(string mode)
    implicitWidth:shuffleButton.width+customButton.width+filenameButton.width+2*orderFlow.spacing
    implicitHeight:orderFlow.implicitHeight
    function buttonFor(value){
        return value==="custom"?customButton:value==="filename"?filenameButton:shuffleButton
    }
    component OrderButton: ArcaneButton {
        id:orderButton
        required property string value
        required property string symbol
        required property string explanation
        readonly property bool selected:root.mode===value
        highlighted:selected
        width:implicitWidth
        height:Math.max(36,implicitHeight)
        Accessible.role:Accessible.RadioButton
        Accessible.name:text
        Accessible.checkable:true
        Accessible.checked:selected
        Accessible.description:explanation
        contentItem:RowLayout {
            spacing:6
            ArcaneGlyph {
                glyph:orderButton.symbol
                color:!orderButton.enabled?Native.Appearance.colors.disabled:orderButton.selected?Native.Appearance.colors.onPrimary:Native.Appearance.colors.accentText
                Layout.preferredWidth:18;Layout.preferredHeight:18
            }
            QQC.Label {
                text:orderButton.text
                color:!orderButton.enabled?Native.Appearance.colors.disabled:orderButton.selected?Native.Appearance.colors.onPrimary:Native.Appearance.colors.text
                font:orderButton.font
            }
        }
        onClicked:if(!selected)root.modeRequested(value)
        QQC.ToolTip.visible:hovered
        QQC.ToolTip.text:explanation
    }
    Flow {
        id:orderFlow
        width:root.width
        spacing:6
        OrderButton {
            id:shuffleButton;objectName:"orderShuffle"
            value:"shuffle";symbol:"shuffle";text:qsTr("Shuffle")
            explanation:qsTr("Play wallpapers in a random order.")
        }
        OrderButton {
            id:customButton;objectName:"orderCustom"
            value:"custom";symbol:"custom-order";text:qsTr("Custom Order")
            explanation:qsTr("Play sequentially in the order you arrange.")
        }
        OrderButton {
            id:filenameButton;objectName:"orderFilename"
            value:"filename";symbol:"name-order";text:qsTr("Filename Order")
            explanation:qsTr("Play sequentially by filename, or by scene name in a multi-monitor set, in natural alphabetical and numerical order.")
        }
    }
}
