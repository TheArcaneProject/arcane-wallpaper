import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Arcane.Wallpaper.Native 1.0 as Native

ArcaneToolButton {
    id:button
    icon.name:"preferences-desktop-color"
    text:qsTr("Appearance")
    onClicked: {
        modes.currentIndex=["core","system","custom"].indexOf(Native.Appearance.mode)
        hex.text=Native.Appearance.customAccent
        problem.text=""
        options.open()
    }
    QQC.Popup {
        id:options
        y:button.height+6
        x:button.width-width
        width:340
        padding:14
        focus:true
        background:Rectangle {radius:9;color:Native.Appearance.colors.panel;border.color:Native.Appearance.colors.border}
        contentItem:ColumnLayout {
            spacing:10
            QQC.Label {text:qsTr("Appearance");font.pixelSize:18;font.bold:true;color:Native.Appearance.colors.text}
            ArcaneComboBox {id:modes;Layout.fillWidth:true;model:[qsTr("Follow Arcane Core"),qsTr("Follow system"),qsTr("Custom")]}
            QQC.Label {
                visible:modes.currentIndex===0
                text:Native.Appearance.coreStatus==="connected"?qsTr("Arcane Core connected"):Native.Appearance.coreStatus==="connecting"?qsTr("Connecting to Arcane Core…"):qsTr("Uses your custom accent if Core is unavailable.")
                color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap
            }
            QQC.Label {visible:modes.currentIndex===2;text:qsTr("Accent colour");color:Native.Appearance.colors.text}
            RowLayout {
                visible:modes.currentIndex===2;Layout.fillWidth:true;spacing:5
                Repeater {
                    model:["#b486e6","#d45b73","#649fe8","#68c99a","#e6a36b","#bdbdbd"]
                    delegate:Rectangle {
                        required property string modelData
                        Layout.fillWidth:true;Layout.preferredHeight:32
                        radius:6;color:modelData
                        border.width:hex.text.toLowerCase()===modelData?3:1
                        border.color:Native.Appearance.colors.text
                        QQC.ToolButton {anchors.fill:parent;opacity:0.01;Accessible.name:parent.modelData;onClicked:hex.text=parent.modelData}
                    }
                }
            }
            ArcaneTextField {id:hex;visible:modes.currentIndex===2;Layout.fillWidth:true;placeholderText:"#RRGGBB";validator:RegularExpressionValidator {regularExpression:/^#[0-9a-fA-F]{6}$/}}
            QQC.Label {id:problem;visible:text!=="";color:Native.Appearance.colors.danger;Layout.fillWidth:true;wrapMode:Text.WordWrap}
            RowLayout {
                Layout.fillWidth:true
                Item {Layout.fillWidth:true}
                ArcaneButton {text:qsTr("Cancel");onClicked:options.close()}
                ArcaneButton {
                    text:qsTr("Apply");highlighted:true;enabled:hex.acceptableInput
                    onClicked:if(Native.Appearance.configure(["core","system","custom"][modes.currentIndex],hex.text))options.close();else problem.text=qsTr("Could not save appearance settings.")
                }
            }
        }
    }
}
