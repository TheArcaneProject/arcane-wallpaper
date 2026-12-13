import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Arcane.Wallpaper.Native 1.0 as Native

ArcaneToolButton {
    id:button
    icon.name:"preferences-desktop-color"
    text:qsTr("Appearance")
    property string draftAccent:Native.Appearance.customAccent
    function setDraft(value) {
        draftAccent=value.toString().toLowerCase()
        hex.text=draftAccent
        wheel.setColour(draftAccent)
    }
    onClicked: {
        modes.currentIndex=["core","system","custom"].indexOf(Native.Appearance.mode)
        setDraft(Native.Appearance.customAccent)
        problem.text=""
        options.open()
    }
    QQC.Popup {
        id:options
        objectName:"appearancePopup"
        y:button.height+6
        x:button.width-width
        width:380
        padding:14
        focus:true
        background:Rectangle {radius:9;color:Native.Appearance.colors.panel;border.color:Native.Appearance.colors.border}
        contentItem:ColumnLayout {
            spacing:8
            QQC.Label {text:qsTr("Appearance");font.pixelSize:18;font.bold:true;color:Native.Appearance.colors.text}
            ArcaneComboBox {id:modes;objectName:"appearanceMode";Layout.fillWidth:true;model:[qsTr("Follow Arcane Core"),qsTr("Follow system"),qsTr("Custom")]}
            QQC.Label {
                visible:modes.currentIndex===0
                text:Native.Appearance.coreStatus==="connected"?qsTr("Arcane Core connected"):Native.Appearance.coreStatus==="connecting"?qsTr("Connecting to Arcane Core…"):qsTr("Uses your custom accent if Core is unavailable.")
                color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap
            }
            QQC.Label {visible:modes.currentIndex===2;text:qsTr("Accent colour");color:Native.Appearance.colors.text}
            ArcaneColourWheel {
                id:wheel;objectName:"appearanceWheel";visible:modes.currentIndex===2;Layout.fillWidth:true
                onEdited:function(value){button.draftAccent=value.toString().toLowerCase();hex.text=button.draftAccent}
            }
            RowLayout {
                visible:modes.currentIndex===2;Layout.fillWidth:true;spacing:5
                Repeater {
                    model:["#b486e6","#d45b73","#649fe8","#68c99a","#e6a36b","#bdbdbd"]
                    delegate:Rectangle {
                        required property string modelData
                        Layout.fillWidth:true;Layout.preferredHeight:32
                        radius:6;color:modelData
                        border.width:button.draftAccent===modelData?3:1
                        border.color:Native.Appearance.colors.text
                        QQC.ToolButton {anchors.fill:parent;opacity:0.01;Accessible.name:parent.modelData;onClicked:button.setDraft(parent.modelData)}
                    }
                }
            }
            RowLayout {
                visible:modes.currentIndex===2;Layout.fillWidth:true
                QQC.Label {text:qsTr("Hex (optional)");color:Native.Appearance.colors.muted}
                ArcaneTextField {
                    id:hex;objectName:"appearanceHex";Layout.fillWidth:true;placeholderText:"#RRGGBB"
                    validator:RegularExpressionValidator {regularExpression:/^#[0-9a-fA-F]{6}$/}
                    onTextEdited:if(acceptableInput){button.draftAccent=text.toLowerCase();wheel.setColour(button.draftAccent)}
                }
            }
            Rectangle {
                id:preview;objectName:"appearancePreview"
                visible:modes.currentIndex===2;Layout.fillWidth:true;implicitHeight:94;radius:8
                property var sample:Native.Appearance.previewCustom(button.draftAccent)
                color:sample.background;border.color:sample.border
                ColumnLayout {
                    anchors.fill:parent;anchors.margins:9;spacing:5
                    RowLayout {
                        Layout.fillWidth:true
                        QQC.Label {text:qsTr("Palette preview");color:preview.sample.text;font.bold:true;Layout.fillWidth:true}
                        Rectangle {width:24;height:20;radius:4;color:preview.sample.accent}
                    }
                    RowLayout {
                        Layout.fillWidth:true;spacing:7
                        Rectangle {
                            Layout.fillWidth:true;implicitHeight:34;radius:5;color:preview.sample.selection
                            border.color:preview.sample.accent
                            QQC.Label {anchors.centerIn:parent;text:qsTr("Selected");color:preview.sample.text}
                        }
                        Rectangle {
                            Layout.fillWidth:true;implicitHeight:34;radius:5;color:preview.sample.primary
                            QQC.Label {anchors.centerIn:parent;text:qsTr("Primary action");color:preview.sample.onPrimary}
                        }
                    }
                    QQC.Label {text:qsTr("Changes are not saved until Apply.");color:preview.sample.muted;font.pixelSize:11}
                }
            }
            QQC.Label {id:problem;visible:text!=="";color:Native.Appearance.colors.danger;Layout.fillWidth:true;wrapMode:Text.WordWrap}
            RowLayout {
                Layout.fillWidth:true
                Item {Layout.fillWidth:true}
                ArcaneButton {objectName:"appearanceCancel";text:qsTr("Cancel");onClicked:options.close()}
                ArcaneButton {
                    objectName:"appearanceApply";text:qsTr("Apply");highlighted:true;enabled:modes.currentIndex!==2||hex.acceptableInput
                    onClicked:if(Native.Appearance.configure(["core","system","custom"][modes.currentIndex],button.draftAccent))options.close();else problem.text=qsTr("Could not save appearance settings.")
                }
            }
        }
    }
}
