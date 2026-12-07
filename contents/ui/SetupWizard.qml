import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Dialogs as Dialogs
import Arcane.Wallpaper.Native 1.0 as Native
import "libraryLayout.js" as LibraryLayout
import "setupDraft.js" as Draft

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
    property var registered:({})
    property var displayNames:({})
    property var registrations:[]
    readonly property var staleRegistrations:registrations.filter(function(row){return !Draft.current(row,displays)})
    readonly property var sourceIssues:Draft.issues(folders,scanner.status)
    readonly property bool sourceReady:!scanner.scanning&&sourceIssues.length===0&&!index.indexing
    property string displayNotice:""
    readonly property bool displayDirty:Object.keys(displayNames).some(function(id){return registered[id]&&displayNames[id]!==registered[id].label})
    property int savedSetCount:0
    property bool existingManaged:false
    property string inventoryError:""
    readonly property color accent:engine&&engine.nightshade?"#d45b73":"#b486e6"
    readonly property var stages:[qsTr("Welcome"),qsTr("Displays"),qsTr("Sources"),qsTr("Companion sets"),qsTr("Playback"),qsTr("Review"),qsTr("Complete")]
    readonly property bool dirty:displayDirty||registrations.length>0||JSON.stringify(folders)!==JSON.stringify(originalFolders)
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
    Connections {target:discovery;function onChanged(){if(root.visible)root.refreshDisplays()}}
    function refreshDisplays(){
        displays=Array.prototype.slice.call(discovery.resolve(registered).screens||[])
    }
    function renameDraft(id,label){
        if(!registered[id]||!displays.some(function(row){return row.status==="matched"&&row.displayId===id}))return false
        var next=copy(displayNames);next[id]=String(label).trim();displayNames=next;return true
    }
    function stageRegistration(row,label,consent){
        var draft=Draft.registration(row,label,consent)
        if(!draft||!Draft.current(draft,displays))return false
        registrations=registrations.filter(function(r){return r.connector!==draft.connector}).concat([draft])
        return true
    }
    function removeRegistration(connector){registrations=registrations.filter(function(r){return r.connector!==connector})}
    function requestRegistration(row){
        registrationDialog.targetRow=copy(row)
        var prior=registrations.find(function(r){return r.connector===row.connector})
        registrationName.text=prior?prior.label:(row.model||row.connector)
        portConsent.checked=!!prior&&prior.bindToPort
        registrationDialog.open()
    }
    function identifyDisplay(row){
        if(!row.uniqueConnector||!discovery.identify(row.connector,displayNames[row.displayId]||row.label||row.connector))displayNotice=qsTr("This display could not be identified safely.")
        else displayNotice=""
    }
    function openDraft(){
        step=0;inventoryError=""
        if(!catalogue.reload())inventoryError=catalogue.error
        registered=copy(catalogue.data.displays)
        var names={}
        Object.keys(registered).forEach(function(id){names[id]=registered[id].label})
        displayNames=names
        registrations=[]
        displayNotice=""
        discovery.refresh()
        refreshDisplays()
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
    onClosed:{folders=({});originalFolders=({});displays=[];registered=({});displayNames=({});registrations=[];displayNotice="";step=0;inventoryError=""}
    QQC.Dialog {
        id:registrationDialog
        parent:root.contentItem
        anchors.centerIn:parent
        modal:true
        width:Math.min(root.width-48,470)
        title:qsTr("Draft a display registration")
        property var targetRow:({})
        readonly property bool serial:!!targetRow.uniqueHardware&&!!targetRow.hardwareKey
        contentItem:ColumnLayout {
            QQC.Label {text:registrationDialog.targetRow.connector||"";font.bold:true}
            QQC.TextField {id:registrationName;Layout.fillWidth:true;placeholderText:qsTr("Display name")}
            QQC.Label {text:registrationDialog.serial?qsTr("Use the unique hardware identity for this display."):qsTr("A unique hardware identity is unavailable. A port binding identifies the connection, not necessarily the physical monitor.");Layout.fillWidth:true;wrapMode:Text.WordWrap}
            QQC.CheckBox {id:portConsent;visible:!registrationDialog.serial;text:qsTr("I explicitly approve this port binding")}
            RowLayout {
                Item {Layout.fillWidth:true}
                QQC.Button {text:qsTr("Cancel");onClicked:registrationDialog.close()}
                QQC.Button {
                    text:qsTr("Add to draft")
                    enabled:!!Draft.registration(registrationDialog.targetRow,registrationName.text,portConsent.checked)
                    onClicked:{
                        if(root.stageRegistration(registrationDialog.targetRow,registrationName.text,portConsent.checked))registrationDialog.close()
                        else {root.displayNotice=qsTr("The display changed. Refresh and review its identity.");registrationDialog.close()}
                    }
                }
            }
        }
    }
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
                    RowLayout {
                        Layout.fillWidth:true
                        QQC.Label {text:qsTr("Detected displays · %1").arg(root.displays.length);color:"#c9bfd2";Layout.fillWidth:true}
                        QQC.ToolButton {text:qsTr("Refresh");icon.name:"view-refresh";onClicked:{discovery.refresh();root.refreshDisplays()}}
                    }
                    ListView {
                        id:displayList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:6;model:root.displays
                        QQC.ScrollBar.vertical:QQC.ScrollBar {}
                        delegate:Rectangle {
                            required property var modelData
                            id:displayCard
                            width:Math.max(1,displayList.width-12);height:displayFields.implicitHeight+20;radius:6;color:"#25202e"
                            ColumnLayout {
                                id:displayFields
                                anchors.fill:parent;anchors.margins:10;spacing:4
                                RowLayout {
                                    Layout.fillWidth:true
                                    QQC.Label {text:modelData.connector||qsTr("Unknown display");font.bold:true;color:"#f5e8ef";Layout.fillWidth:true;elide:Text.ElideRight}
                                    QQC.Button {text:qsTr("Identify");enabled:!!modelData.uniqueConnector;onClicked:root.identifyDisplay(displayCard.modelData)}
                                }
                                QQC.Label {text:modelData.width+" × "+modelData.height+" · "+LibraryLayout.exactRatio(modelData.width,modelData.height);color:"#c9bfd2"}
                                QQC.Label {text:modelData.status==="matched"?qsTr("Registered"):qsTr("Needs registration or confirmation");color:modelData.status==="matched"?"#a4d8aa":"#f0cc83"}
                                RowLayout {
                                    visible:displayCard.modelData.status!=="matched"
                                    Layout.fillWidth:true
                                    QQC.Button {
                                        text:qsTr("Register in draft…")
                                        enabled:!!Draft.registration(displayCard.modelData,"preview",true)
                                        onClicked:root.requestRegistration(displayCard.modelData)
                                    }
                                    QQC.ToolButton {
                                        text:qsTr("Remove draft")
                                        visible:root.registrations.some(function(r){return r.connector===displayCard.modelData.connector})
                                        onClicked:root.removeRegistration(displayCard.modelData.connector)
                                    }
                                }
                                QQC.TextField {
                                    visible:displayCard.modelData.status==="matched"
                                    Layout.fillWidth:true
                                    placeholderText:qsTr("Display name")
                                    text:root.displayNames[displayCard.modelData.displayId]||""
                                    onEditingFinished:root.renameDraft(displayCard.modelData.displayId,text)
                                }
                            }
                        }
                    }
                    QQC.Label {visible:root.registrations.length>0;text:qsTr("Draft registrations: %1").arg(root.registrations.map(function(r){return r.label+" ("+r.connector+")"}).join(", "));color:root.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:root.staleRegistrations.length>0;text:qsTr("Some proposed registrations no longer match connected displays. Refresh and review them.");color:"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:!!root.displayNotice;text:root.displayNotice;color:"#ffaaaa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:qsTr("Identify screens, rename existing registrations or draft new ones. Ambiguous existing identities must be resolved in Displays; no existing registration is replaced here.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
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
                            width:Math.max(1,sourceList.width-12);height:sourceFields.implicitHeight+16;radius:6;color:"#25202e"
                            ColumnLayout {
                                id:sourceFields
                                anchors.fill:parent;anchors.margins:8;spacing:3
                                QQC.Label {text:modelData;color:"#f5e8ef";Layout.fillWidth:true;elide:Text.ElideMiddle}
                                QQC.Label {
                                    readonly property string state:scanner.status[modelData]||"pending"
                                    text:state==="ready"?qsTr("%1 images").arg((scanner.details[modelData]||{}).count||0):state==="unavailable"?qsTr("Unavailable or unreadable"):state==="disabled"?qsTr("Disabled"):qsTr("Awaiting scan")
                                    color:state==="unavailable"?"#f0cc83":"#c9bfd2"
                                    Layout.fillWidth:true
                                }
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
                    QQC.Label {visible:root.sourceIssues.length>0;text:qsTr("%1 enabled source(s) not ready. Missing folders are retained unless you explicitly remove or disable them.").arg(root.sourceIssues.length);color:"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:index.indexing;text:qsTr("Reading image dimensions…");color:"#c9bfd2";Layout.fillWidth:true}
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
                    QQC.Label {text:JSON.stringify(root.folders)!==JSON.stringify(root.originalFolders)?qsTr("Source draft differs from your current settings."):qsTr("No source changes proposed.");color:root.dirty?"#f0cc83":"#a4d8aa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:root.displayDirty?qsTr("Draft display names: %1").arg(Object.keys(root.displayNames).filter(function(id){return root.displayNames[id]!==root.registered[id].label}).map(function(id){return root.registered[id].label+" → "+(root.displayNames[id]||qsTr("(empty)"))}).join("; ")):qsTr("No display names changed.");color:root.displayDirty?"#f0cc83":"#a4d8aa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:qsTr("%1 new registrations in draft; %2 need renewed identity review.").arg(root.registrations.length).arg(root.staleRegistrations.length);color:root.staleRegistrations.length?"#f0cc83":"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:root.sourceReady?qsTr("Source scan complete."):qsTr("Sources are not fully ready; review the Sources page.");color:root.sourceReady?"#a4d8aa":"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap}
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
