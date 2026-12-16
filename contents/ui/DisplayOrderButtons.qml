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
        display:QQC.AbstractButton.IconOnly
        implicitWidth:44
        implicitHeight:40
        width:implicitWidth
        height:implicitHeight
        Accessible.role:Accessible.RadioButton
        Accessible.name:text
        Accessible.checkable:true
        Accessible.checked:selected
        Accessible.description:explanation
        contentItem:Item {
            implicitWidth:24;implicitHeight:24
            ArcaneGlyph {
                objectName:"orderModeGlyph"
                anchors.centerIn:parent
                width:24;height:24
                glyph:orderButton.symbol
                color:!orderButton.enabled?Native.Appearance.colors.disabled:orderButton.selected?Native.Appearance.colors.onPrimary:Native.Appearance.colors.accentText
                Accessible.ignored:true
            }
        }
        onClicked:if(!selected)root.modeRequested(value)
        QQC.ToolTip.visible:hovered
        QQC.ToolTip.text:text+" — "+explanation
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
