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
    property var folders:({})
    property var expected:({})
    property bool managed:false
    property var statuses:({})
    property string notice:""
    property bool problem:false
    function reload() {
        engine.reloadAssignments()
        var config=engine.libraryFolderSettings()
        managed=config.managed
        expected=managed?config.folders:({})
        folders=Object.assign({},config.folders)
        statuses=engine.libraryFolderStatus()
        notice="";problem=false
    }
    function edit(path,key,value) {
        var next=Object.assign({},folders),row=Object.assign({},next[path])
        row[key]=value;next[path]=row;folders=next
    }
    function remove(path) {
        var next=Object.assign({},folders);delete next[path];folders=next
    }
    function add(url) {
        var path=engine.libraryFolderPath(url)
        if(!path){notice=qsTr("Choose a local folder.");problem=true;return}
        if(folders[path]){notice=qsTr("That folder is already listed.");problem=true;return}
        var next=Object.assign({},folders);next[path]={enabled:true,recursive:true};folders=next
        notice="";problem=false
    }
    function save() {
        var error=engine.saveLibraryFolders(managed,expected,folders)
        if(error){notice=error;problem=true;return}
        reload();notice=qsTr("Library folders saved. Scanning runs in the background.")
        engine.rescanLibraryFolders()
    }
    onVisibleChanged:if(visible)reload()
    Timer {interval:1000;repeat:true;running:win.visible;onTriggered:win.statuses=engine.libraryFolderStatus()}
    Dialogs.FolderDialog {
        id:chooser;title:qsTr("Add wallpaper folder")
        onAccepted:win.add(selectedFolder)
    }
    ColumnLayout {
        anchors.fill:parent;anchors.margins:16;spacing:10
        QQC.Label {text:qsTr("Library folders");font.pixelSize:24;color:"#f5e8ef"}
        QQC.Label {
            text:win.managed?qsTr("Choose which folders appear in the central library."):qsTr("Existing folders from active local displays are listed below. Apply to adopt them as central sources; add any missing offline display folders first.")
            color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap
        }
        ListView {
            id:list;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:6
            model:Object.keys(win.folders).sort()
            QQC.ScrollBar.vertical:QQC.ScrollBar {}
            delegate:Rectangle {
                id:folderRow
                required property string modelData
                width:Math.max(1,list.width-12);height:92;radius:5;color:"#25202e"
                ColumnLayout {
                    anchors.fill:parent;anchors.margins:8;spacing:3
                    RowLayout {
                        QQC.Label {text:folderRow.modelData;color:"#f5e8ef";elide:Text.ElideMiddle;Layout.fillWidth:true}
                        QQC.Button {text:qsTr("Remove");onClicked:win.remove(folderRow.modelData)}
                    }
                    RowLayout {
                        QQC.CheckBox {text:qsTr("Enabled");checked:!!win.folders[folderRow.modelData].enabled;onToggled:win.edit(folderRow.modelData,"enabled",checked)}
                        QQC.CheckBox {text:qsTr("Include subfolders");checked:!!win.folders[folderRow.modelData].recursive;onToggled:win.edit(folderRow.modelData,"recursive",checked)}
                        Item {Layout.fillWidth:true}
                        QQC.Label {
                            text:!win.folders[folderRow.modelData].enabled?qsTr("Disabled"):win.statuses[folderRow.modelData]==="unavailable"?qsTr("Unavailable"):win.statuses[folderRow.modelData]==="ready"?qsTr("Scanned"):qsTr("Pending")
                            color:win.statuses[folderRow.modelData]==="unavailable"?"#f0cc83":"#c9bfd2"
                        }
                    }
                }
            }
        }
        QQC.Label {visible:!list.count;text:qsTr("No folders selected. Applying will create an empty central library.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
        QQC.Label {text:qsTr("Removing or disabling a source never deletes artwork, saved sets or assignments. Individual display rotation folders are unchanged in this release.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
        QQC.Label {visible:win.notice!=="";text:win.notice;color:win.problem?"#ffaaaa":"#a4d8aa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
        RowLayout {
            QQC.Button {text:qsTr("Add folder…");onClicked:chooser.open()}
            QQC.Button {text:qsTr("Reload");onClicked:win.reload()}
            Item {Layout.fillWidth:true}
            QQC.Button {text:qsTr("Apply");onClicked:win.save()}
            QQC.Button {text:qsTr("Close");onClicked:win.close()}
        }
    }
}
