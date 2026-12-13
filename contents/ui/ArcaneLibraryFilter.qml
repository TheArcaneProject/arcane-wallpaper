import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQml.Models
import Arcane.Wallpaper.Native 1.0 as Native

ArcaneButton {
    id:control
    property int currentIndex:0
    readonly property var model:[qsTr("All wallpapers"),qsTr("Favourites"),qsTr("Unseen (this display)"),qsTr("Excluded (this display)"),qsTr("Paired (this display)")]
    readonly property bool filtering:currentIndex>0
    signal activated(int index)
    text:qsTr("Filter")
    highlighted:filtering
    Accessible.name:qsTr("Filter: %1").arg(model[currentIndex]||model[0])
    QQC.ToolTip.visible:hovered
    QQC.ToolTip.text:Accessible.name
    contentItem:RowLayout {
        spacing:6
        ArcaneGlyph {glyph:"filter";color:control.filtering?Native.Appearance.colors.onPrimary:Native.Appearance.colors.accent;Layout.preferredWidth:16;Layout.preferredHeight:16}
        QQC.Label {text:control.text;color:control.enabled?(control.filtering?Native.Appearance.colors.onPrimary:Native.Appearance.colors.text):Native.Appearance.colors.disabled}
        Rectangle {
            visible:control.filtering
            Layout.preferredWidth:7;Layout.preferredHeight:7;radius:4
            color:Native.Appearance.colors.onPrimary
        }
        QQC.Label {text:"▾";color:control.filtering?Native.Appearance.colors.onPrimary:Native.Appearance.colors.muted}
    }
    onClicked:options.open()
    QQC.Menu {
        id:options;objectName:"libraryFilterMenu"
        y:control.height+4;x:control.width-width
        QQC.ButtonGroup {id:group}
        Instantiator {
            model:control.model
            onObjectAdded:function(index,item){options.insertItem(index,item)}
            onObjectRemoved:function(index,item){options.removeItem(item)}
            delegate:QQC.MenuItem {
                required property int index
                required property string modelData
                text:modelData;checkable:true;checked:control.currentIndex===index
                QQC.ButtonGroup.group:group
                onTriggered:{control.currentIndex=index;control.activated(index)}
            }
        }
    }
}
