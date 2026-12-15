import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Arcane.Wallpaper.Native 1.0 as Native

ArcaneToolButton {
    id:button
    icon.name:"preferences-desktop-color"
    text:qsTr("Appearance")
    property string draftAccent:Native.Appearance.customAccent
    property int draftBrightness:Native.Appearance.surfaceBrightness
    property int draftIntensity:Native.Appearance.accentIntensity
    readonly property string draftMode:["core","system","custom"][Math.max(0,modes.currentIndex)]
    function updateLivePreview(){
        if(options&&options.visible)Native.Appearance.setLivePreview(button,draftMode,draftAccent,draftBrightness,draftIntensity)
    }
    onDraftModeChanged:updateLivePreview()
    onDraftAccentChanged:updateLivePreview()
    onDraftBrightnessChanged:updateLivePreview()
    onDraftIntensityChanged:updateLivePreview()
    function setDraft(value) {
        draftAccent=value.toString().toLowerCase()
        hex.text=draftAccent
        wheel.setColour(draftAccent)
    }
    onClicked: {
        modes.currentIndex=["core","system","custom"].indexOf(Native.Appearance.mode)
        setDraft(Native.Appearance.customAccent)
        draftBrightness=Native.Appearance.surfaceBrightness
        draftIntensity=Native.Appearance.accentIntensity
        problem.text=""
        options.open()
    }
    QQC.Popup {
        id:options
        objectName:"appearancePopup"
        y:button.height+6
        x:button.width-width
        width:410
        padding:14
        focus:true
        onOpened:button.updateLivePreview()
        onAboutToHide:Native.Appearance.clearLivePreview(button)
        background:Rectangle {radius:9;color:Native.Appearance.colors.raised;border.color:Native.Appearance.colors.border}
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
            Rectangle {Layout.fillWidth:true;Layout.preferredHeight:1;color:Native.Appearance.colors.border}
            RowLayout {
                Layout.fillWidth:true
                QQC.Label {text:qsTr("Surface brightness");color:Native.Appearance.colors.text;Layout.preferredWidth:132}
                ArcaneSlider {
                    objectName:"surfaceBrightness";Layout.fillWidth:true
                    from:0;to:100;stepSize:5;value:button.draftBrightness
                    onMoved:button.draftBrightness=Math.round(value)
                    Accessible.name:qsTr("Surface brightness")
                }
                QQC.Label {text:button.draftBrightness+"%";color:Native.Appearance.colors.muted;Layout.preferredWidth:36;horizontalAlignment:Text.AlignRight}
            }
            RowLayout {
                Layout.fillWidth:true
                QQC.Label {text:qsTr("Accent intensity");color:Native.Appearance.colors.text;Layout.preferredWidth:132}
                ArcaneSlider {
                    objectName:"accentIntensity";Layout.fillWidth:true
                    from:0;to:100;stepSize:5;value:button.draftIntensity
                    onMoved:button.draftIntensity=Math.round(value)
                    Accessible.name:qsTr("Accent intensity")
                }
                QQC.Label {text:button.draftIntensity+"%";color:Native.Appearance.colors.muted;Layout.preferredWidth:36;horizontalAlignment:Text.AlignRight}
            }
            Rectangle {
                id:preview;objectName:"appearancePreview"
                Layout.fillWidth:true;implicitHeight:94;radius:8
                property var sample:Native.Appearance.previewStyle(button.draftMode,button.draftAccent,button.draftBrightness,button.draftIntensity)
                color:sample.background;border.color:sample.border
                gradient:Gradient {
                    GradientStop {position:0;color:preview.sample.header}
                    GradientStop {position:1;color:preview.sample.background}
                }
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
                            gradient:Gradient {GradientStop {position:0;color:preview.sample.selectionGlow} GradientStop {position:1;color:preview.sample.selection}}
                            QQC.Label {anchors.centerIn:parent;text:qsTr("Selected");color:preview.sample.text}
                        }
                        Rectangle {
                            Layout.fillWidth:true;implicitHeight:34;radius:5;color:preview.sample.primary
                            gradient:Gradient {GradientStop {position:0;color:preview.sample.primaryGlow} GradientStop {position:1;color:preview.sample.primary}}
                            QQC.Label {anchors.centerIn:parent;text:qsTr("Primary action");color:preview.sample.onPrimary}
                        }
                    }
                    QQC.Label {text:qsTr("Changes are not saved until Apply.");color:preview.sample.muted;font.pixelSize:11}
                }
            }
            QQC.Label {id:problem;visible:text!=="";color:Native.Appearance.colors.danger;Layout.fillWidth:true;wrapMode:Text.WordWrap}
            RowLayout {
                Layout.fillWidth:true
                ArcaneToolButton {text:qsTr("Reset lighting");onClicked:{button.draftBrightness=55;button.draftIntensity=50}}
                Item {Layout.fillWidth:true}
                ArcaneButton {objectName:"appearanceCancel";text:qsTr("Cancel");onClicked:options.close()}
                ArcaneButton {
                    objectName:"appearanceApply";text:qsTr("Apply");highlighted:true;enabled:modes.currentIndex!==2||hex.acceptableInput
                    onClicked:if(Native.Appearance.configureStyle(button.draftMode,button.draftAccent,button.draftBrightness,button.draftIntensity))options.close();else problem.text=qsTr("Could not save appearance settings.")
                }
            }
        }
    }
}
