import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Dialogs as Dialogs
import Arcane.Wallpaper.Native 1.0 as Native
import "libraryLayout.js" as LibraryLayout

// Development foundation: read-only inventory and a disposable source draft.
// No catalogue or playback mutation is permitted in this phase.
QQC.Dialog {
    id:root
    required property var engine
    title:qsTr("Arcane Setup Wizard — development preview")
    modal:true
    anchors.centerIn:parent
    width:Math.min(parent?parent.width-32:900,940)
    height:Math.min(parent?parent.height-32:680,700)
    closePolicy:QQC.Popup.CloseOnEscape
    property int step:0
    property var originalFolders:({})
    property var folders:({})
    property var displays:[]
    property int savedSetCount:0
    property bool existingManaged:false
    property string inventoryError:""
    readonly property color accent:engine&&engine.nightshade?"#d45b73":"#b486e6"
    readonly property var stages:[qsTr("Welcome"),qsTr("Displays"),qsTr("Sources"),qsTr("Companion sets"),qsTr("Playback"),qsTr("Review"),qsTr("Complete")]
    readonly property bool dirty:JSON.stringify(folders)!==JSON.stringify(originalFolders)
    readonly property var ratios: {
        var counts=Object.create(null),details=index.details
        Array.prototype.forEach.call(scanner.files,function(url){
            var m=details[url]||{},label=LibraryLayout.ratioCategory(m.width,m.height)
            counts[label]=(counts[label]||0)+1
        })
        return Object.keys(counts).sort().map(function(label){return {label:label,count:counts[label]}})
    }
    Native.WallpaperCatalogue {id:catalogue}
    Native.DisplayDiscovery {id:discovery}
    Native.LibrarySourceScanner {id:scanner;folders:root.visible&&root.step>=2&&root.step<6?root.folders:({})}
    Native.LibraryImageIndex {id:index}
    Connections {target:scanner;function onChanged(){if(root.visible&&root.step>=2&&root.step<6)index.request(scanner.files)}}
    function copy(value){return JSON.parse(JSON.stringify(value||{}))}
    function openDraft(){
        step=0;inventoryError=""
        if(!catalogue.reload())inventoryError=catalogue.error
        discovery.refresh()
        displays=Array.prototype.slice.call(discovery.resolve(catalogue.data.displays||{}).screens||[])
        var config=engine.libraryFolderSettings()
        existingManaged=!!config.managed
        originalFolders=copy(config.folders)
        folders=copy(originalFolders)
        savedSetCount=Object.keys(catalogue.data.sets||{}).length
        open()
    }
    function addFolder(url){
        var path=scanner.localPath(url)
        if(!path||folders[path])return false
        var next=copy(folders);next[path]={enabled:true,recursive:true};folders=next;return true
    }
    function changeFolder(path,key,value){
        if(!folders[path]||["enabled","recursive"].indexOf(key)<0)return
        var next=copy(folders);next[path][key]=!!value;folders=next
    }
    function removeFolder(path){var next=copy(folders);delete next[path];folders=next}
    function next(){if(step<stages.length-1)step++}
    function back(){if(step>0)step--}
    onClosed:{folders=({});originalFolders=({});displays=[];step=0;inventoryError=""}
    Dialogs.FolderDialog {id:folderPicker;title:qsTr("Choose a wallpaper source");onAccepted:root.addFolder(selectedFolder)}
    contentItem:RowLayout {
        spacing:16
        Rectangle {
            Layout.preferredWidth:180;Layout.fillHeight:true;color:"#211c29";radius:8
            ColumnLayout {
                anchors.fill:parent;anchors.margins:12;spacing:8
                QQC.Label {text:qsTr("ARCANE");color:root.accent;font.bold:true;font.pixelSize:20}
                QQC.Label {text:qsTr("Setup");color:"#c9bfd2"}
                Repeater {
                    model:root.stages
                    delegate:Rectangle {
                        required property int index
                        required property string modelData
                        Layout.fillWidth:true;implicitHeight:38;radius:5;color:root.step===index?"#49335d":"transparent"
                        RowLayout {
                            anchors.fill:parent;anchors.margins:6
                            QQC.Label {text:index<root.step?"✓":String(index+1);color:index<root.step?"#a4d8aa":root.accent;font.bold:true}
                            QQC.Label {text:modelData;color:root.step===index?"#f5e8ef":"#c9bfd2";Layout.fillWidth:true;elide:Text.ElideRight}
                        }
                    }
                }
                Item {Layout.fillHeight:true}
                QQC.Label {text:qsTr("Preview only");color:"#f0cc83";font.pixelSize:11}
            }
        }
        ColumnLayout {
            Layout.fillWidth:true;Layout.fillHeight:true;spacing:10
            QQC.Label {text:root.stages[root.step];font.pixelSize:25;font.bold:true;color:"#f5e8ef";Layout.fillWidth:true}
            QQC.ProgressBar {from:0;to:root.stages.length;value:root.step+1;Layout.fillWidth:true}
            QQC.Label {visible:!!root.inventoryError;text:root.inventoryError;color:"#ffaaaa";wrapMode:Text.WordWrap;Layout.fillWidth:true}
            StackLayout {
                currentIndex:root.step;Layout.fillWidth:true;Layout.fillHeight:true
                ColumnLayout {
                    spacing:10
                    QQC.Label {text:qsTr("Make your desktop yours.");font.pixelSize:20;color:root.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:qsTr("Arcane guides you through your displays, artwork and wallpaper rotation. Existing settings are kept unless you explicitly choose to change them.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:root.existingManaged?qsTr("Existing managed library detected. Your current sources have been copied into this temporary draft."):qsTr("Existing display folders, if present, have been copied into this temporary draft.");color:"#a4d8aa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:qsTr("This development preview does not save or apply any changes.");color:"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    Item {Layout.fillHeight:true}
                }
                ColumnLayout {
                    QQC.Label {text:qsTr("Detected displays · %1").arg(root.displays.length);color:"#c9bfd2";Layout.fillWidth:true}
                    ListView {
                        id:displayList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:6;model:root.displays
                        QQC.ScrollBar.vertical:QQC.ScrollBar {}
                        delegate:Rectangle {
                            required property var modelData
                            width:Math.max(1,displayList.width-12);height:84;radius:6;color:"#25202e"
                            ColumnLayout {
                                anchors.fill:parent;anchors.margins:10;spacing:4
                                QQC.Label {text:modelData.label||modelData.connector||qsTr("Unknown display");font.bold:true;color:"#f5e8ef";Layout.fillWidth:true;elide:Text.ElideRight}
                                QQC.Label {text:modelData.width+" × "+modelData.height+" · "+LibraryLayout.exactRatio(modelData.width,modelData.height);color:"#c9bfd2"}
                                QQC.Label {text:modelData.status==="matched"?qsTr("Registered"):qsTr("Needs registration or confirmation");color:modelData.status==="matched"?"#a4d8aa":"#f0cc83"}
                            }
                        }
                    }
                    QQC.Label {text:qsTr("Naming, identification and registration editing will be added in the next implementation phase.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                }
                ColumnLayout {
                    RowLayout {
                        Layout.fillWidth:true
                        QQC.Label {text:qsTr("%1 draft folders").arg(Object.keys(root.folders).length);color:"#c9bfd2";Layout.fillWidth:true}
                        QQC.Button {text:qsTr("Add folder…");icon.name:"folder-new";onClicked:folderPicker.open()}
                    }
                    ListView {
                        id:sourceList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:6;model:Object.keys(root.folders).sort()
                        QQC.ScrollBar.vertical:QQC.ScrollBar {}
                        delegate:Rectangle {
                            required property string modelData
                            width:Math.max(1,sourceList.width-12);height:90;radius:6;color:"#25202e"
                            ColumnLayout {
                                anchors.fill:parent;anchors.margins:8;spacing:3
                                QQC.Label {text:modelData;color:"#f5e8ef";Layout.fillWidth:true;elide:Text.ElideMiddle}
                                RowLayout {
                                    Layout.fillWidth:true
                                    QQC.CheckBox {text:qsTr("Enabled");checked:root.folders[modelData].enabled;onToggled:root.changeFolder(modelData,"enabled",checked)}
                                    QQC.CheckBox {text:qsTr("Subfolders");checked:root.folders[modelData].recursive;onToggled:root.changeFolder(modelData,"recursive",checked)}
                                    Item {Layout.fillWidth:true}
                                    QQC.ToolButton {text:qsTr("Remove");onClicked:root.removeFolder(modelData)}
                                }
                            }
                        }
                    }
                    QQC.Label {text:scanner.scanning?qsTr("Scanning draft folders…"):qsTr("%1 unique wallpapers found").arg(scanner.files.length);color:"#a4d8aa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:root.ratios.map(function(r){return r.label+" · "+r.count}).join("   |   ");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:qsTr("Draft sources do not change the live library or any display’s current rotation.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                }
                ColumnLayout {
                    QQC.Label {text:qsTr("%1 saved wallpaper sets").arg(root.savedSetCount);font.pixelSize:18;color:root.accent}
                    QQC.Label {text:qsTr("Companion discovery and explicit candidate approval will use the existing conservative pairing rules. Nothing is generated or saved in this preview.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    Item {Layout.fillHeight:true}
                }
                ColumnLayout {
                    QQC.Label {text:qsTr("Independent or synchronised");font.pixelSize:18;color:root.accent}
                    QQC.Label {text:qsTr("Independent displays rotate separately. Synchronised arrangements rotate through compatible saved sets together.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:qsTr("Playback settings remain unchanged in this preview.");color:"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    Item {Layout.fillHeight:true}
                }
                ColumnLayout {
                    QQC.Label {text:qsTr("Review your temporary draft");font.pixelSize:18;color:root.accent}
                    QQC.Label {text:qsTr("%1 detected displays · %2 draft sources · %3 existing sets").arg(root.displays.length).arg(Object.keys(root.folders).length).arg(root.savedSetCount);color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:root.dirty?qsTr("Source draft differs from your current settings."):qsTr("No source changes proposed.");color:root.dirty?"#f0cc83":"#a4d8aa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:qsTr("Apply is deliberately unavailable until catalogue conflict handling and live playback recovery are implemented and tested.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    Item {Layout.fillHeight:true}
                }
                ColumnLayout {
                    QQC.Label {text:qsTr("Preview complete");font.pixelSize:20;color:root.accent}
                    QQC.Label {text:qsTr("Your existing wallpaper configuration has not been changed. Close this preview to discard its draft.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    Item {Layout.fillHeight:true}
                }
            }
            RowLayout {
                Layout.fillWidth:true
                QQC.Button {objectName:"wizardCancel";text:root.step===0?qsTr("Skip"):qsTr("Cancel");onClicked:root.close()}
                Item {Layout.fillWidth:true}
                QQC.Button {objectName:"wizardBack";text:qsTr("Back");enabled:root.step>0;onClicked:root.back()}
                QQC.Button {objectName:"wizardNext";text:root.step===root.stages.length-1?qsTr("Close preview"):qsTr("Next");onClicked:if(root.step===root.stages.length-1)root.close();else root.next()}
            }
        }
    }
}
