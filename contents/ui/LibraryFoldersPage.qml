import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Dialogs as Dialogs
import Arcane.Wallpaper.Native 1.0 as Native
import "libraryLayout.js" as LibraryLayout

Item {
    id:win
    required property var engine
    signal returnToLibrary()
    signal browseSource(string path,var urls)
    property bool embedded:false
    property var folders:({})
    property var expected:({})
    property bool managed:false
    property var committed:({})
    readonly property bool dirty:JSON.stringify(folders)!==JSON.stringify(committed)
    readonly property int removedCount:Object.keys(committed).filter(function(k){return !folders[k]}).length
    readonly property int addedCount:Object.keys(folders).filter(function(k){return !committed[k]}).length
    readonly property var scanner:managed&&engine.displayEndpoint?engine.displayEndpoint.sourceScanner:legacyScanner
    readonly property var statuses:scanner?scanner.status:({})
    readonly property var details:scanner?scanner.details:({})
    readonly property bool scanning:scanner&&scanner.scanning
    Native.LibrarySourceScanner {id:legacyScanner;folders:win.visible&&!win.managed?win.committed:({})}
    Native.LibraryImageIndex {id:metadata}
    function requestMetadata(){if(visible&&scanner)metadata.request(scanner.files)}
    Connections {target:win.scanner;function onChanged(){win.requestMetadata()}}
    function sizeText(bytes){
        if(bytes>=1073741824)return (bytes/1073741824).toFixed(2)+" GiB"
        if(bytes>=1048576)return (bytes/1048576).toFixed(1)+" MiB"
        if(bytes>=1024)return (bytes/1024).toFixed(1)+" KiB"
        return bytes+" B"
    }
    function scanTime(ms){return ms?Qt.formatDateTime(new Date(Number(ms)),"dd MMM yyyy · HH:mm:ss"):qsTr("Not scanned")}
    function unchanged(path){return !!committed[path]&&JSON.stringify(committed[path])===JSON.stringify(folders[path])}
    function ratioCounts(row){
        var counts=Object.create(null)
        Array.prototype.forEach.call(row.files||[],function(u){
            var m=metadata.details[u]||{},key=LibraryLayout.ratioCategory(m.width,m.height)
            counts[key]=(counts[key]||0)+1
        })
        return Object.keys(counts).sort().map(function(k){return {label:k,count:counts[k]}})
    }
    function ratioColour(label){
        var colours={"16:9":Native.Appearance.colors.accent,"21:9":"#557ca6","32:9":"#b96d91","16:10":"#76a78a","4:3":"#ceab70","3:2":"#8a86c1","1:1":"#b2b778","9:16":"#5eaca9","Other ultrawide":"#a9668b","Other landscape":"#7f93a4","Other portrait":"#b48a6f","Unknown":"#696571"}
        return colours[label]||"#696571"
    }
    property string notice:""
    property bool problem:false
    function reload() {
        engine.reloadAssignments()
        var config=engine.libraryFolderSettings()
        managed=config.managed
        expected=managed?config.folders:({})
        folders=Object.assign({},config.folders)
        committed=JSON.parse(JSON.stringify(config.folders))
        requestMetadata()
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
        reload();notice=qsTr("Library folders saved. Scanning…")
        engine.rescanLibraryFolders()
    }
    property bool started:false
    onVisibleChanged:if(visible){if(!started){started=true;reload()}else requestMetadata()}
    Component.onCompleted:if(visible&&!started){started=true;reload()}
    Dialogs.FolderDialog {
        id:chooser;title:qsTr("Add wallpaper folder")
        onAccepted:win.add(selectedFolder)
    }
    ColumnLayout {
        anchors.fill:parent;anchors.margins:16;spacing:10
        RowLayout {
            Layout.fillWidth:true
            QQC.Label {text:qsTr("Library folders");font.pixelSize:22;font.bold:true;color:Native.Appearance.colors.text}
            Item {Layout.fillWidth:true}
            ArcaneButton {text:qsTr("Add folder…");icon.name:"folder-new";highlighted:true;onClicked:chooser.open()}
            ArcaneToolButton {
                icon.name:"view-refresh";enabled:!win.scanning
                onClicked:{if(!win.dirty)win.reload();if(win.scanner)win.scanner.rescan();metadata.refresh()}
                QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("Rescan saved sources")
            }
            QQC.BusyIndicator {running:win.scanning;visible:running;Layout.preferredWidth:28;Layout.preferredHeight:28}
        }
        RowLayout {
            Layout.fillWidth:true;spacing:8
            Repeater {
                model:[{label:qsTr("Saved folders"),value:String(Object.keys(win.committed).length)},
                    {label:qsTr("Unique wallpapers"),value:String(win.scanner?win.scanner.files.length:0)},
                    {label:qsTr("Total size"),value:win.sizeText(win.scanner?win.scanner.uniqueBytes:0)}]
                delegate:Rectangle {
                    required property var modelData
                    Layout.fillWidth:true;Layout.preferredWidth:1;implicitHeight:68;radius:6;color:"transparent"
                    ColumnLayout {
                        anchors.fill:parent;anchors.margins:10;spacing:2
                        QQC.Label {text:modelData.label;color:Native.Appearance.colors.muted;Layout.fillWidth:true;elide:Text.ElideRight}
                        QQC.Label {text:modelData.value;color:Native.Appearance.colors.text;font.pixelSize:20;font.bold:true;Layout.fillWidth:true;elide:Text.ElideRight}
                    }
                }
            }
        }
        QQC.Label {
            text:win.managed?qsTr("Choose which folders appear in the central library."):qsTr("Existing folders from active local displays are listed below. Apply to adopt them as central sources; add any missing offline display folders first.")
            color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap
        }
        ListView {
            id:list;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:6
            model:Object.keys(win.folders).sort()
            QQC.ScrollBar.vertical:QQC.ScrollBar {}
            delegate:Rectangle {
                id:folderRow
                required property string modelData
                readonly property var info:win.unchanged(modelData)?win.details[modelData]||({}):({})
                readonly property var ratioRows:win.ratioCounts(info)
                readonly property int ratioTotal:ratioRows.reduce(function(n,r){return n+r.count},0)
                width:Math.max(1,list.width-12);height:sourceColumn.implicitHeight+20;radius:5;color:"transparent"
                ColumnLayout {
                    id:sourceColumn;anchors.fill:parent;anchors.margins:10;spacing:5
                    RowLayout {
                        ArcaneGlyph {glyph:"sources";color:Native.Appearance.colors.accent;Layout.preferredWidth:24;Layout.preferredHeight:24;Accessible.ignored:true}
                        ColumnLayout {
                            Layout.fillWidth:true;spacing:2
                            QQC.Label {text:folderRow.modelData.split("/").filter(function(v){return !!v}).pop()||"/";color:Native.Appearance.colors.text;font.bold:true;Layout.fillWidth:true;elide:Text.ElideRight}
                            QQC.Label {text:folderRow.modelData;color:Native.Appearance.colors.muted;Layout.fillWidth:true;elide:Text.ElideMiddle;QQC.ToolTip.visible:sourceHover.hovered;QQC.ToolTip.text:folderRow.modelData;HoverHandler{id:sourceHover}}
                        }
                        ArcaneToolButton {
                            text:"⋮";Accessible.name:qsTr("Source actions")
                            onClicked:sourceMenu.open()
                            QQC.Menu {id:sourceMenu;QQC.MenuItem {text:qsTr("Remove source");onTriggered:win.remove(folderRow.modelData)}}
                        }
                    }
                    RowLayout {
                        Layout.fillWidth:true
                        ArcaneButton {
                            flat:true;text:folderRow.info.count!==undefined?qsTr("%1 wallpapers").arg(folderRow.info.count):qsTr("Not scanned")
                            enabled:!!folderRow.info.count&&win.managed
                            onClicked:win.browseSource(folderRow.modelData,folderRow.info.files)
                            QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("Browse wallpapers from this source in Library")
                        }
                        QQC.Label {visible:folderRow.info.count!==undefined;text:qsTr("%1 subfolders · %2").arg(folderRow.info.subfolders||0).arg(win.sizeText(folderRow.info.bytes||0));color:Native.Appearance.colors.muted}
                        Item {Layout.fillWidth:true}
                        QQC.Label {visible:folderRow.info.count!==undefined;text:win.scanTime(folderRow.info.scannedAt);color:Native.Appearance.colors.muted}
                    }
                    Rectangle {
                        visible:folderRow.ratioTotal>0;Layout.fillWidth:true;Layout.preferredHeight:8;radius:3;color:Native.Appearance.colors.border;clip:true
                        Row {
                            anchors.fill:parent
                            Repeater {
                                model:folderRow.ratioRows
                                delegate:Rectangle {
                                    required property var modelData
                                    width:parent.width*modelData.count/Math.max(1,folderRow.ratioTotal);height:parent.height
                                    color:win.ratioColour(modelData.label)
                                }
                            }
                        }
                    }
                    Flow {
                        visible:folderRow.ratioTotal>0;Layout.fillWidth:true;Layout.preferredHeight:childrenRect.height;spacing:9
                        Repeater {
                            model:folderRow.ratioRows
                            delegate:Row {
                                required property var modelData
                                spacing:4
                                Rectangle {width:8;height:8;radius:2;color:win.ratioColour(modelData.label);anchors.verticalCenter:parent.verticalCenter}
                                QQC.Label {text:(modelData.label==="Unknown"?qsTr("Unknown"):modelData.label)+" · "+modelData.count;color:Native.Appearance.colors.muted;font.pixelSize:11}
                            }
                        }
                    }
                    RowLayout {
                        QQC.CheckBox {text:qsTr("Enabled");checked:!!win.folders[folderRow.modelData].enabled;onToggled:win.edit(folderRow.modelData,"enabled",checked)}
                        QQC.CheckBox {text:qsTr("Include subfolders");checked:!!win.folders[folderRow.modelData].recursive;onToggled:win.edit(folderRow.modelData,"recursive",checked)}
                        Item {Layout.fillWidth:true}
                        QQC.Label {
                            text:!win.unchanged(folderRow.modelData)?qsTr("Unsaved"):!win.folders[folderRow.modelData].enabled?qsTr("Disabled"):win.scanning?qsTr("Scanning"):win.statuses[folderRow.modelData]==="unavailable"?qsTr("Unavailable"):win.statuses[folderRow.modelData]==="ready"?qsTr("Ready"):qsTr("Pending")
                            color:win.statuses[folderRow.modelData]==="unavailable"?Native.Appearance.colors.warning:Native.Appearance.colors.muted
                        }
                    }
                }
            }
        }
        QQC.Label {visible:!list.count;text:qsTr("No folders selected. Applying will create an empty central library.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
        Rectangle {
            objectName:"pendingSourceChanges"
            visible:win.dirty||!win.managed
            Layout.fillWidth:true;implicitHeight:pendingRow.implicitHeight+20
            radius:8;color:"#342b29";border.color:"#927449"
            RowLayout {
                id:pendingRow;anchors.fill:parent;anchors.margins:10;spacing:10
                QQC.Label {text:"!";font.pixelSize:22;font.bold:true;color:Native.Appearance.colors.warning}
                ColumnLayout {
                    Layout.fillWidth:true;spacing:3
                    QQC.Label {text:qsTr("Unsaved source changes");font.bold:true;color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {
                        text:(win.addedCount||win.removedCount?qsTr("%1 to add · %2 to remove. ").arg(win.addedCount).arg(win.removedCount):"")+qsTr("Apply changes to save them. Closing or restarting without applying will discard the draft.")
                        color:"#e0d5c3";Layout.fillWidth:true;wrapMode:Text.WordWrap
                    }
                }
            }
        }
        QQC.Label {text:qsTr("Removing a library source never deletes artwork, saved sets or assignments. Collection folders and display rotation folders are managed separately.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
        QQC.Label {visible:win.notice!=="";text:win.notice;color:win.problem?Native.Appearance.colors.danger:Native.Appearance.colors.success;Layout.fillWidth:true;wrapMode:Text.WordWrap}
        RowLayout {
            Item {Layout.fillWidth:true}
            ArcaneButton {text:qsTr("Discard changes");visible:win.dirty;onClicked:win.reload()}
            ArcaneButton {
                id:applySources
                objectName:"applySourceChanges"
                text:qsTr("Apply changes")
                visible:win.dirty||!win.managed
                onClicked:win.save()
                highlighted:true
                implicitWidth:150
                implicitHeight:36
                background:Rectangle {
                    radius:8
                    color:applySources.down?Native.Appearance.colors.primary:applySources.hovered?Native.Appearance.colors.primary:Native.Appearance.colors.primary
                    border.color:Native.Appearance.colors.accent
                }
                contentItem:Text {
                    text:applySources.text
                    color:Native.Appearance.colors.text
                    font.bold:true
                    horizontalAlignment:Text.AlignHCenter
                    verticalAlignment:Text.AlignVCenter
                }
            }
            ArcaneButton {text:qsTr("Close");visible:!win.embedded;onClicked:win.returnToLibrary()}
        }
    }
}
