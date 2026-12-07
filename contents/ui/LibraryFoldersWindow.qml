import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Dialogs as Dialogs

Window {
    id:win
    required property var engine
    title:qsTr("Arcane Library Folders")
    width:760;height:490;minimumWidth:470;minimumHeight:330
    color:engine.nightshade?"#210e15":"#19151f"
    LibraryFoldersPage {id:page;anchors.fill:parent;engine:win.engine;onReturnToLibrary:win.close()}
}
