import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Dialogs as Dialogs
import Qt.labs.folderlistmodel
import Arcane.Wallpaper.Native 1.0 as Native
import "libraryLayout.js" as LibraryLayout

Item {
    id:win
    required property var engine
    signal returnToLibrary()
    signal browseSource(string path,var urls)
    signal rescanRequested()
    property bool embedded:false
    property bool backupAllowed:true
    property bool expertControls:false
    readonly property bool canBackup:!draftMode&&!dirty&&backupAllowed
    property var backupReview:({})
    property url selectedBackup:""
    property bool importing:false
    Native.ConfigurationBackup {id:backup}
    function reviewBackup(url){
        var result=backup.inspect(url)
        if(!result.ok){setNotice(result.error,true);return}
        selectedBackup=url;backupReview=result;importConfirm.open()
    }
    function importBackup(){
        if(!canBackup||!backupReview.ok)return
        importConfirm.close()
        var result=backup.startImport(selectedBackup,backupReview.digest)
        if(!result.ok){setNotice(result.error,true);return}
        importing=true
        setNotice(qsTr("Configuration restore started. Plasma will restart."),false)
    }
    function resetConfiguration(){
        if(!expertControls||!canBackup||importing)return
        resetConfirm.close()
        var result=backup.startReset()
        if(!result.ok){setNotice(result.error,true);return}
        importing=true
        setNotice(qsTr("Configuration reset started. Plasma will restart."),false)
    }
    property var restoreResult:({})
    property var dismissedRestoreResult:({})
    function dismissRestoreResult(){
        restoreExpiry.stop()
        var result=restoreResult
        // Dismiss the visible notice even if the report cannot be removed.
        // Acknowledgement never removes the recovery archive.
        dismissedRestoreResult=result
        restoreResult=({})
        if(result.created){
            try {
                if(!backup.acknowledgeResult(String(result.created),String(result.recovery||"")))
                    console.warn("Arcane: configuration result could not be acknowledged")
            } catch(error) {
                console.warn("Arcane: configuration result acknowledgement failed: "+error)
            }
        }
    }
    Timer {id:restoreExpiry;interval:15000;repeat:false;onTriggered:win.dismissRestoreResult()}
    function showRestoreResult(){
        if(draftMode||restoreResult.created)return
        var result=backup.lastResult()
        if(result.created&&!(result.created===dismissedRestoreResult.created&&
                (result.recovery||"")===(dismissedRestoreResult.recovery||""))){
            var message=result.reset?(result.ok?qsTr("Configuration reset successfully."):qsTr("Configuration reset failed: %1").arg(result.error)):(result.ok?qsTr("Configuration restored successfully."):qsTr("Configuration restore failed: %1").arg(result.error))
            if(result.recovery)message+=" "+qsTr("Recovery backup: %1").arg(result.recovery)
            restoreResult=Object.assign({},result,{message:message})
            if(result.ok)restoreExpiry.restart()
        }
    }
    readonly property Item settingsHost:draftMode?null:sourceFooter
    // Wizard owns its draft and scanner; this page never persists it.
    property bool draftMode:false
    property var draftScanner:null
    property var draftIndex:null
    signal draftAdd(var url)
    signal draftEdit(string path,string key,bool value)
    signal draftRemove(string path)
    property var folders:({})
    property var expected:({})
    property bool managed:false
    property var committed:({})
    readonly property bool dirty:JSON.stringify(folders)!==JSON.stringify(committed)
    // Legacy sources can be adopted explicitly without pretending that the
    // user has edited anything. An empty fresh installation needs no migration.
    readonly property bool canAdoptLegacy:!draftMode&&!managed&&Object.keys(committed).length>0
    readonly property bool canApply:!draftMode&&(dirty||canAdoptLegacy)
    readonly property int removedCount:Object.keys(committed).filter(function(k){return !folders[k]}).length
    readonly property int addedCount:Object.keys(folders).filter(function(k){return !committed[k]}).length
    readonly property var scanner:draftMode?draftScanner:managed&&engine.displayEndpoint?engine.displayEndpoint.sourceScanner:legacyScanner
    readonly property var statuses:scanner?scanner.status:({})
    readonly property var details:scanner?scanner.details:({})
    readonly property bool scanning:!!scanner&&!!scanner.scanning
    property bool showScanProgress:false
    onScanningChanged:if(scanning)scanProgressDelay.restart();else {scanProgressDelay.stop();showScanProgress=false}
    Timer {id:scanProgressDelay;interval:300;onTriggered:win.showScanProgress=win.scanning}
    Native.LibrarySourceScanner {id:legacyScanner;folders:win.visible&&!win.managed&&!win.draftMode?win.committed:({})}
    Native.LibraryImageIndex {id:metadata}
    function requestMetadata(){if(!draftMode&&visible&&scanner)metadata.request(scanner.files)}
    Connections {target:win.scanner;function onChanged(){win.requestMetadata()}}
    function sizeText(bytes){
        if(bytes>=1073741824)return (bytes/1073741824).toFixed(2)+" GiB"
        if(bytes>=1048576)return (bytes/1048576).toFixed(1)+" MiB"
        if(bytes>=1024)return (bytes/1024).toFixed(1)+" KiB"
        return bytes+" B"
    }
    function scanTime(ms){return ms?Qt.formatDateTime(new Date(Number(ms)),"dd MMM yyyy · HH:mm"):qsTr("Not Scanned")}
    function unchanged(path){return !!committed[path]&&JSON.stringify(committed[path])===JSON.stringify(folders[path])}
    function ratioCounts(row){
        var counts=Object.create(null)
        Array.prototype.forEach.call(row.files||[],function(u){
            var m=(draftMode&&draftIndex?draftIndex.details:metadata.details)[u]||{},key=LibraryLayout.ratioCategory(m.width,m.height)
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
    property int successNoticeDuration:4500
    function setNotice(message,isError){
        noticeExpiry.stop();problem=isError;notice=message
        if(message&&!isError)noticeExpiry.restart()
    }
    Timer {id:noticeExpiry;interval:win.successNoticeDuration;repeat:false;onTriggered:if(!win.problem)win.notice=""}
    function adoptSavedSources(config) {
        managed=config.managed
        expected=managed?config.folders:({})
        folders=JSON.parse(JSON.stringify(config.folders||{}))
        committed=JSON.parse(JSON.stringify(config.folders||{}))
    }
    // The workspace is retained while other tabs and the wizard are open.
    // Refresh its saved snapshot when returning, but never replace a draft.
    function refreshSavedSources(){
        if(draftMode||dirty)return
        var config=engine.libraryFolderSettings()
        if(managed!==config.managed||JSON.stringify(committed)!==JSON.stringify(config.folders||{}))
            adoptSavedSources(config)
    }
    function reload() {
        if(draftMode)return
        engine.reloadAssignments()
        adoptSavedSources(engine.libraryFolderSettings())
        requestMetadata()
        setNotice("",false)
    }
    function edit(path,key,value) {
        if(draftMode){draftEdit(path,key,value);return}
        if(!folders[path])return
        var next=Object.assign({},folders),row=Object.assign({},next[path])
        row[key]=value;next[path]=row;folders=next
    }
    function remove(path) {
        if(draftMode){draftRemove(path);return}
        var next=Object.assign({},folders);delete next[path];folders=next
    }
    function add(url) {
        if(draftMode){draftAdd(url);return}
        var path=engine.libraryFolderPath(url)
        if(!path){setNotice(qsTr("Choose a local folder."),true);return}
        if(folders[path]){setNotice(qsTr("That folder is already listed."),true);return}
        var next=Object.assign({},folders);next[path]={enabled:true,recursive:true};folders=next
        setNotice("",false)
    }
    function save() {
        if(!canApply)return
        var error=engine.saveLibraryFolders(managed,expected,folders)
        if(error){setNotice(error,true);return}
        reload();setNotice(qsTr("Library folders saved."),false)
        engine.rescanLibraryFolders()
    }
    property bool started:false
    onVisibleChanged:if(visible){
        if(!started){started=true;reload()}
        else {refreshSavedSources();requestMetadata()}
        showRestoreResult()
    }else if(restoreResult.created&&restoreResult.ok)dismissRestoreResult()
    Component.onCompleted:if(visible&&!started){started=true;reload();showRestoreResult()}
    Dialogs.FileDialog {
        id:exportDialog;objectName:"configurationExportDialog"
        title:qsTr("Export Configuration");fileMode:Dialogs.FileDialog.SaveFile
        nameFilters:[qsTr("Arcane configuration backup (*.arcane-backup.json)")]
        defaultSuffix:"arcane-backup.json"
        onAccepted:{
            if(!win.canBackup)return
            var result=backup.exportTo(selectedFile)
            win.setNotice(result.ok?qsTr("Configuration exported to %1").arg(result.path):result.error,!result.ok)
        }
    }
    Dialogs.FileDialog {
        id:importDialog;objectName:"configurationImportDialog"
        title:qsTr("Import Configuration");fileMode:Dialogs.FileDialog.OpenFile
        nameFilters:[qsTr("Arcane configuration backup (*.arcane-backup.json)")]
        onAccepted:if(win.canBackup)win.reviewBackup(selectedFile)
    }
    QQC.Dialog {
        id:importConfirm;objectName:"configurationImportConfirm"
        title:qsTr("Restore Configuration?");modal:true;anchors.centerIn:parent
        width:Math.min(win.width-24,520)
        contentItem:ColumnLayout {
            spacing:12
            QQC.Label {Layout.fillWidth:true;wrapMode:Text.WordWrap;text:qsTr("This replaces the saved Arcane configuration, including sources, display registrations, sets, preferences and playback state. Your wallpaper files and other Plasma settings are not changed.")}
            QQC.Label {Layout.fillWidth:true;wrapMode:Text.WordWrap;text:qsTr("Backup: %1\n%2 displays · %3 sets · %4 scenes · %5 source folders").arg(win.backupReview.created||"").arg(win.backupReview.displays||0).arg(win.backupReview.sets||0).arg(win.backupReview.scenes||0).arg(win.backupReview.folders||0)}
            QQC.Label {Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.warning;text:qsTr("A recovery backup will be created automatically. Plasma will briefly close and restart to restore the settings safely.")}
            RowLayout {
                Layout.fillWidth:true
                Item {Layout.fillWidth:true}
                ArcaneButton {text:qsTr("Cancel");onClicked:importConfirm.close()}
                ArcaneButton {objectName:"confirmConfigurationImport";text:qsTr("Restore and Restart Plasma");highlighted:true;enabled:win.canBackup&&!win.importing;onClicked:win.importBackup()}
            }
        }
    }
    QQC.Dialog {
        id:resetConfirm;objectName:"configurationResetConfirm"
        title:qsTr("Reset Arcane Configuration?");modal:true;anchors.centerIn:parent
        width:Math.min(win.width-24,520)
        contentItem:ColumnLayout {
            spacing:12
            QQC.Label {Layout.fillWidth:true;wrapMode:Text.WordWrap;text:qsTr("Reset Arcane to its first-run state? All saved sources, scenes, sets, display registrations, preferences and playback history will be cleared. Artwork, preview cache, existing backups and other Plasma settings will be kept.")}
            QQC.Label {Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.warning;text:qsTr("A recovery backup will be created automatically before resetting. Plasma will close and restart.")}
            RowLayout {
                Layout.fillWidth:true
                Item {Layout.fillWidth:true}
                ArcaneButton {objectName:"cancelConfigurationReset";text:qsTr("Cancel");onClicked:resetConfirm.close()}
                ArcaneButton {objectName:"confirmConfigurationReset";text:qsTr("Reset and Restart Plasma");enabled:win.expertControls&&win.canBackup&&!win.importing;onClicked:win.resetConfiguration()}
            }
        }
    }
    property bool browsing:false
    function openSourceBrowser(){
        var remembered=legacyScanner.sourceBrowserFolder()
        if(!sourceBrowser.navigate(remembered))sourceBrowser.navigate(legacyScanner.sourceBrowserHome())
        browsing=true
    }
    function closeSourceBrowser(){browsing=false}
    onBrowsingChanged:if(!browsing)browserModel.folder=""
    // The browser is inline, including in Setup, so no extra modal overlay is needed.
    // The native picker remains available for KDE Places, mounts and bookmarks.
    Dialogs.FolderDialog {
        id:chooser;objectName:"libraryFolderChooser";title:qsTr("Add Wallpaper Folder")
        onAccepted:{legacyScanner.rememberSourceBrowserFolder(selectedFolder);win.add(selectedFolder);win.closeSourceBrowser()}
    }
    ColumnLayout {
        id:sourceBrowser;objectName:"sourceBrowser"
        visible:win.browsing;anchors.fill:parent;anchors.margins:win.draftMode?0:12;spacing:8
        property string problem:""
        property bool previews:true
        function navigate(value){
            var url=legacyScanner.sourceBrowserDirectory(String(value))
            if(!String(url)){problem=qsTr("Choose a readable local folder.");return false}
            problem="";browserModel.folder=url;legacyScanner.rememberSourceBrowserFolder(url)
            return true
        }
        function currentPath(){return legacyScanner.localPath(browserModel.folder)}
        function entry(index){return browserModel.get(index,"fileUrl")}
        function isDirectory(index){return browserModel.isFolder(index)}
        function entryItem(index){return browserGrid.itemAtIndex(index)}
        function confirm(){
            var url=legacyScanner.sourceBrowserDirectory(String(browserModel.folder))
            if(!String(url)){problem=qsTr("Choose a readable local folder.");return}
            win.add(url);win.closeSourceBrowser()
        }
        FolderListModel {
            id:browserModel
            showDirs:true;showFiles:true;showDirsFirst:true;showDotAndDotDot:false;showOnlyReadable:true
            caseSensitive:false
            nameFilters:["*.png","*.jpg","*.jpeg","*.webp","*.bmp","*.avif"]
            folder:""
        }
        QQC.Label {text:qsTr("Choose a Wallpaper Source Folder");font.bold:true;font.pixelSize:18;color:Native.Appearance.colors.text;Layout.fillWidth:true;wrapMode:Text.WordWrap}
        RowLayout {
            Layout.fillWidth:true
            ArcaneButton {text:qsTr("Up");enabled:String(browserModel.parentFolder)!==""&&String(browserModel.parentFolder)!==String(browserModel.folder);onClicked:sourceBrowser.navigate(browserModel.parentFolder)}
            ArcaneButton {text:qsTr("Home");onClicked:sourceBrowser.navigate(legacyScanner.sourceBrowserHome())}
            ArcaneTextField {id:locationField;objectName:"sourceBrowserLocation";Layout.fillWidth:true;text:sourceBrowser.currentPath();onAccepted:sourceBrowser.navigate(text)}
            ArcaneButton {text:qsTr("Go");onClicked:sourceBrowser.navigate(locationField.text)}
        }
        RowLayout {
            Layout.fillWidth:true
            QQC.Label {text:qsTr("Open folders to browse. Only folders can be added as sources.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
            ArcaneCheckBox {objectName:"sourceBrowserPreviews";text:qsTr("Previews");checked:sourceBrowser.previews;onToggled:sourceBrowser.previews=checked}
        }
        GridView {
            id:browserGrid;objectName:"sourceBrowserGrid"
            Layout.fillWidth:true;Layout.fillHeight:true;clip:true
            cellWidth:Math.min(150,Math.max(100,width/3));cellHeight:112
            model:win.browsing?browserModel:null
            QQC.ScrollBar.vertical:QQC.ScrollBar {}
            delegate:ArcaneButton {
                id:browserTile
                required property string fileName
                required property url fileUrl
                required property bool fileIsDir
                width:browserGrid.cellWidth-6;height:browserGrid.cellHeight-6
                text:fileName;Accessible.description:fileIsDir?qsTr("Open folder"):qsTr("Wallpaper preview")
                onClicked:if(fileIsDir)sourceBrowser.navigate(fileUrl)
                contentItem:ColumnLayout {
                    spacing:3
                    Item {
                        Layout.fillWidth:true;Layout.fillHeight:true
                        ArcaneGlyph {visible:browserTile.fileIsDir;glyph:"sources";color:Native.Appearance.colors.accent;anchors.centerIn:parent;width:42;height:42}
                        ArcanePreview {visible:!browserTile.fileIsDir&&sourceBrowser.previews;anchors.fill:parent;originalSource:visible?browserTile.fileUrl:"";previewEdge:256}
                        QQC.Label {visible:!browserTile.fileIsDir&&!sourceBrowser.previews;anchors.centerIn:parent;text:qsTr("Image");color:Native.Appearance.colors.muted}
                    }
                    QQC.Label {text:browserTile.fileName;Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideMiddle;color:Native.Appearance.colors.text}
                }
            }
            QQC.Label {anchors.centerIn:parent;visible:browserGrid.count===0&&browserModel.status===FolderListModel.Ready;text:qsTr("No folders or supported images here.");color:Native.Appearance.colors.muted}
        }
        QQC.Label {visible:!!sourceBrowser.problem;text:sourceBrowser.problem;color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
        RowLayout {
            Layout.fillWidth:true
            ArcaneButton {text:qsTr("System Folder Picker…");onClicked:{chooser.currentFolder=browserModel.folder;chooser.open()}}
            Item {Layout.fillWidth:true}
            ArcaneButton {objectName:"cancelSourceBrowser";text:qsTr("Cancel");onClicked:win.closeSourceBrowser()}
            ArcaneButton {objectName:"confirmSourceBrowser";text:qsTr("Add This Folder");highlighted:true;enabled:browserModel.status===FolderListModel.Ready;onClicked:sourceBrowser.confirm()}
        }
    }
    readonly property real sourceScale:draftMode?1:Math.max(1,Math.min(1.4,1+(workspace.width-920)/2200))
    ColumnLayout {
        id:workspace
        visible:!win.browsing
        objectName:"sourcesWorkspace"
        anchors.top:parent.top;anchors.bottom:parent.bottom;anchors.topMargin:win.draftMode?0:12;anchors.bottomMargin:win.draftMode?0:12
        anchors.horizontalCenter:parent.horizontalCenter
        width:Math.min(win.draftMode?920:Math.max(920,parent.width*0.60),Math.max(1,parent.width-(win.draftMode?0:32)));spacing:Math.round(12*win.sourceScale)
        RowLayout {
            Layout.fillWidth:true
            QQC.Label {text:qsTr("Source Folders");visible:!win.draftMode;font.pixelSize:Math.round(22*win.sourceScale);font.bold:true;color:Native.Appearance.colors.text}
            Item {Layout.fillWidth:true}
            ArcaneButton {
                id:addFolderButton
                objectName:"addLibraryFolder"
                text:qsTr("Add Source Folder…");display:QQC.AbstractButton.IconOnly;highlighted:true
                Layout.preferredWidth:38;Layout.preferredHeight:36;Accessible.name:text
                contentItem:ArcaneGlyph {glyph:"folder-add";color:Native.Appearance.colors.onPrimary}
                QQC.ToolTip {parent:addFolderButton;z:10000;visible:addFolderButton.hovered;delay:500;text:addFolderButton.text}
                onClicked:win.openSourceBrowser()
            }
            ArcaneToolButton {
                id:rescanButton
                objectName:"rescanLibraryFolders"
                text:win.draftMode?qsTr("Rescan Folders"):qsTr("Rescan Saved Folders");display:QQC.AbstractButton.IconOnly;enabled:!!win.scanner
                Layout.preferredWidth:36;Layout.preferredHeight:36;Accessible.name:text
                contentItem:ArcaneGlyph {glyph:"refresh";color:rescanButton.enabled?Native.Appearance.colors.accentText:Native.Appearance.colors.disabled}
                // An existing scan already satisfies a refresh request. Do not disable
                // or recolour this button during routine background scans.
                onClicked:{
                    if(win.scanning)return
                    if(!win.draftMode&&!win.dirty)win.reload()
                    if(win.scanner)win.scanner.rescan()
                    if(win.draftMode&&win.draftIndex)win.draftIndex.refresh();else {metadata.refresh();win.rescanRequested()}
                }
                QQC.ToolTip {parent:rescanButton;z:10000;visible:rescanButton.hovered;delay:500;text:rescanButton.text}
            }
            // Reserve a fixed slot and avoid flashing a spinner for quick background scans.
            QQC.BusyIndicator {objectName:"sourceScanProgress";running:win.showScanProgress;opacity:running?1:0;Layout.preferredWidth:28;Layout.preferredHeight:28}
        }
        RowLayout {
            Layout.fillWidth:true;spacing:8
            Repeater {
                // Stable delegates: scanner notifications update labels, not the entire row.
                model:3
                delegate:Rectangle {
                    id:summaryCard
                    required property int index
                    objectName:"sourceSummary_"+index
                    readonly property string summaryLabel:index===0?(win.draftMode?qsTr("Selected Sources"):qsTr("Saved Sources")):index===1?qsTr("Unique Wallpapers"):qsTr("Total Size")
                    readonly property string summaryValue:index===0?String(Object.keys(win.draftMode?win.folders:win.committed).length):index===1?String(win.scanner?win.scanner.files.length:0):win.sizeText(win.scanner?win.scanner.uniqueBytes:0)
                    Layout.fillWidth:true;Layout.preferredWidth:1;Layout.minimumWidth:0;implicitHeight:58*win.sourceScale;radius:6;color:"transparent"
                    ColumnLayout {
                        anchors.fill:parent;anchors.margins:6;spacing:3
                        QQC.Label {text:summaryCard.summaryLabel;font.pixelSize:Math.round(13*win.sourceScale);color:Native.Appearance.colors.muted;Layout.fillWidth:true;elide:Text.ElideRight}
                        QQC.Label {text:summaryCard.summaryValue;color:Native.Appearance.colors.accentText;font.pixelSize:Math.round(22*win.sourceScale);font.bold:true;Layout.fillWidth:true;elide:Text.ElideRight}
                    }
                }
            }
        }
        Rectangle {Layout.fillWidth:true;Layout.preferredHeight:1;color:Native.Appearance.colors.border}
        QQC.Label {
            objectName:"legacySourceInvitation"
            visible:win.canAdoptLegacy
            text:qsTr("Existing folders from active local displays are listed below. Adopt them as central library folders; add any missing offline display folders first.")
            color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap
        }
        ListView {
            id:list;objectName:"libraryFolderList";Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:4
            model:Object.keys(win.folders).sort()
            ScrollTooltipGuard {id:sourceTipGuard;viewport:list}
            QQC.ScrollBar.vertical:QQC.ScrollBar {}
            ColumnLayout {
                objectName:"emptySources"
                anchors.centerIn:parent
                width:Math.min(parent.width-24,480)
                visible:list.count===0
                spacing:12
                ArcaneGlyph {glyph:"sources";color:Native.Appearance.colors.muted;Layout.preferredWidth:40;Layout.preferredHeight:40;Layout.alignment:Qt.AlignHCenter}
                QQC.Label {
                    text:qsTr("No wallpaper folders")
                    font.bold:true;font.pixelSize:Math.round(18*win.sourceScale)
                    color:Native.Appearance.colors.text;Layout.fillWidth:true
                    horizontalAlignment:Text.AlignHCenter;wrapMode:Text.WordWrap
                }
                QQC.Label {
                    text:!win.draftMode&&win.dirty?qsTr("Apply changes to remove these sources from the library. Your wallpaper files will not be deleted."):qsTr("Add a folder containing your wallpapers to get started.")
                    color:Native.Appearance.colors.muted;Layout.fillWidth:true
                    horizontalAlignment:Text.AlignHCenter;wrapMode:Text.WordWrap
                }
                ArcaneButton {
                    objectName:"addFirstLibraryFolder"
                    text:qsTr("Add Source Folder…");icon.name:"folder-new"
                    Layout.alignment:Qt.AlignHCenter;highlighted:true
                    onClicked:win.openSourceBrowser()
                }
            }
            delegate:Rectangle {
                id:folderRow
                required property string modelData
                required property int index
                readonly property var info:(win.draftMode||win.unchanged(modelData))?win.details[modelData]||({}):({})
                readonly property var computedRatios:win.ratioCounts(info)
                property var ratioRows:[]
                function updateRatioRows(){if(JSON.stringify(ratioRows)!==JSON.stringify(computedRatios))ratioRows=computedRatios}
                onComputedRatiosChanged:updateRatioRows()
                Component.onCompleted:updateRatioRows()
                readonly property int ratioTotal:ratioRows.reduce(function(n,r){return n+r.count},0)
                readonly property var draft:win.folders[modelData]||({})
                readonly property string folderStatus:!win.draftMode&&!win.unchanged(modelData)?"unsaved":!draft.enabled?"disabled":win.statuses[modelData]==="unavailable"?"unavailable":win.statuses[modelData]==="ready"?"ready":win.scanning?"scanning":"pending"
                readonly property string statusLabel:folderStatus==="unsaved"?qsTr("Unsaved"):folderStatus==="disabled"?qsTr("Disabled"):folderStatus==="unavailable"?qsTr("Unavailable"):folderStatus==="scanning"?qsTr("Scanning"):folderStatus==="ready"?qsTr("Ready"):qsTr("Pending")
                readonly property color statusColour:folderStatus==="ready"?Native.Appearance.colors.success:folderStatus==="unavailable"||folderStatus==="unsaved"?Native.Appearance.colors.warning:Native.Appearance.colors.muted
                objectName:"libraryFolder_"+modelData
                width:Math.max(1,list.width-12);height:sourceColumn.implicitHeight+18*win.sourceScale;radius:5
                readonly property bool canBrowse:!!info.count&&(win.managed||win.draftMode)
                color:canBrowse&&(rowHover.hovered||activeFocus)?Native.Appearance.colors.hover:"transparent"
                activeFocusOnTab:canBrowse
                Accessible.name:qsTr("Browse Wallpapers from %1").arg(modelData)
                Keys.onReturnPressed:if(canBrowse)win.browseSource(modelData,info.files)
                Keys.onSpacePressed:if(canBrowse)win.browseSource(modelData,info.files)
                HoverHandler {id:rowHover;enabled:folderRow.canBrowse}
                MouseArea {
                    objectName:"browseFolder_"+folderRow.modelData
                    anchors.fill:parent;enabled:folderRow.canBrowse;cursorShape:Qt.PointingHandCursor
                    onClicked:win.browseSource(folderRow.modelData,folderRow.info.files)
                }
                ColumnLayout {
                    id:sourceColumn;anchors.fill:parent;anchors.margins:9*win.sourceScale;spacing:7*win.sourceScale
                    RowLayout {
                        ArcaneGlyph {glyph:"sources";color:Native.Appearance.colors.accent;Layout.preferredWidth:24*win.sourceScale;Layout.preferredHeight:24*win.sourceScale;Accessible.ignored:true}
                        ColumnLayout {
                            Layout.fillWidth:true;spacing:2
                            QQC.Label {text:folderRow.modelData.split("/").filter(function(v){return !!v}).pop()||"/";color:Native.Appearance.colors.text;font.pixelSize:Math.round(14*win.sourceScale);font.bold:true;Layout.fillWidth:true;elide:Text.ElideRight}
                            QQC.Label {id:folderPathLabel;text:folderRow.modelData;font.pixelSize:Math.round(13*win.sourceScale);color:Native.Appearance.colors.muted;Layout.fillWidth:true;elide:Text.ElideMiddle;QQC.ToolTip {parent:folderPathLabel;z:10000;visible:sourceHover.hovered&&sourceTipGuard.allows(folderPathLabel,sourceHover.point.position);delay:600;text:folderRow.modelData} HoverHandler{id:sourceHover}}
                        }
                        Rectangle {Layout.preferredWidth:7;Layout.preferredHeight:7;radius:4;color:folderRow.statusColour}
                        QQC.Label {
                            id:folderStatusText
                            objectName:"folderStatus_"+folderRow.modelData;text:folderRow.statusLabel;font.pixelSize:Math.round(13*win.sourceScale);color:folderRow.statusColour
                            readonly property string scanTooltip:folderRow.folderStatus==="unavailable"?qsTr("This folder is inaccessible. Scanning will retry automatically."):folderRow.info.scannedAt?qsTr("Last scanned: %1").arg(win.scanTime(folderRow.info.scannedAt)):""
                            HoverHandler {id:statusHover}
                            QQC.ToolTip {parent:folderStatusText;z:10000;visible:statusHover.hovered&&!!folderStatusText.scanTooltip&&sourceTipGuard.allows(folderStatusText,statusHover.point.position);delay:500;text:folderStatusText.scanTooltip}
                        }
                        ArcaneToolButton {
                            id:folderActions
                            objectName:"folderActions_"+folderRow.modelData
                            text:qsTr("Folder Actions");display:QQC.AbstractButton.IconOnly;Accessible.name:text
                            contentItem:ArcaneGlyph {glyph:"more";color:Native.Appearance.colors.accentText}
                            QQC.ToolTip {parent:folderActions;z:10000;visible:folderActions.hovered&&!sourceMenu.visible&&sourceTipGuard.allows(folderActions);delay:500;text:folderActions.text}
                            onClicked:sourceMenu.open()
                            QQC.Menu {
                                id:sourceMenu
                                objectName:"folderMenu_"+folderRow.modelData
                                QQC.MenuItem {
                                    text:qsTr("Remove Folder from Library")
                                    onTriggered:win.remove(folderRow.modelData)
                                    QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("Keep the files, saved sets and assignments. Apply changes to remove the folder from the library.")
                                }
                            }
                        }
                    }
                    QQC.Label {
                        Layout.fillWidth:true;color:Native.Appearance.colors.muted;font.pixelSize:Math.round(13*win.sourceScale)
                        objectName:"folderSummary_"+folderRow.modelData
                        text:folderRow.folderStatus==="unavailable"?qsTr("Reconnect this folder to restore its wallpapers."):folderRow.info.count!==undefined?qsTr("%1 · %2 · %3").arg((folderRow.info.count===1?qsTr("%1 wallpaper"):qsTr("%1 wallpapers")).arg(folderRow.info.count)).arg((folderRow.info.subfolders===1?qsTr("%1 subfolder"):qsTr("%1 subfolders")).arg(folderRow.info.subfolders||0)).arg(win.sizeText(folderRow.info.bytes||0)):qsTr("Not Scanned")
                        elide:Text.ElideRight
                    }
                    Rectangle {
                        visible:folderRow.ratioTotal>0;Layout.fillWidth:true;Layout.preferredHeight:8*win.sourceScale;radius:3;color:Native.Appearance.colors.border;clip:true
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
                                Rectangle {width:8*win.sourceScale;height:8*win.sourceScale;radius:2;color:win.ratioColour(modelData.label);anchors.verticalCenter:parent.verticalCenter}
                                QQC.Label {text:(modelData.label==="Unknown"?qsTr("Unknown"):modelData.label)+" · "+modelData.count;color:Native.Appearance.colors.muted;font.pixelSize:Math.round(11*win.sourceScale)}
                            }
                        }
                    }
                    GridLayout {
                        Layout.fillWidth:true;columns:folderRow.width>=690?3:2;columnSpacing:12;rowSpacing:3
                        ArcaneCheckBox {objectName:"folderEnabled_"+folderRow.modelData;text:qsTr("Enabled");font.pixelSize:Math.round(13*win.sourceScale);checked:!!folderRow.draft.enabled;onToggled:win.edit(folderRow.modelData,"enabled",checked)}
                        ArcaneCheckBox {objectName:"folderRecursive_"+folderRow.modelData;text:qsTr("Include Subfolders");font.pixelSize:Math.round(13*win.sourceScale);checked:!!folderRow.draft.recursive;onToggled:win.edit(folderRow.modelData,"recursive",checked)}
                        Item {Layout.fillWidth:true;visible:folderRow.width>=690}
                    }
                    Rectangle {visible:folderRow.index<list.count-1;Layout.fillWidth:true;Layout.preferredHeight:1;color:Native.Appearance.colors.border}
                }
            }
        }
         Rectangle {
            objectName:"pendingSourceChanges"
            visible:!win.draftMode&&win.dirty
            Layout.fillWidth:true;implicitHeight:pendingRow.implicitHeight+20
            radius:8;color:Native.Appearance.colors.panel;border.color:Native.Appearance.colors.warning
            RowLayout {
                id:pendingRow;anchors.fill:parent;anchors.margins:10;spacing:10
                QQC.Label {text:"!";font.pixelSize:22;font.bold:true;color:Native.Appearance.colors.warning}
                ColumnLayout {
                    Layout.fillWidth:true;spacing:3
                    QQC.Label {text:qsTr("Unsaved Folder Changes");font.bold:true;color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {
                        text:(win.addedCount||win.removedCount?qsTr("%1 to add · %2 to remove. ").arg(win.addedCount).arg(win.removedCount):"")+qsTr("Apply changes to save them. Closing or restarting without applying will discard the draft.")
                        color:Native.Appearance.colors.text;Layout.fillWidth:true;wrapMode:Text.WordWrap
                    }
                }
            }
        }
        RowLayout {
            objectName:"configurationResultNotice";visible:!!win.restoreResult.created;Layout.fillWidth:true
            QQC.Label {text:win.restoreResult.message||"";color:win.restoreResult.ok?Native.Appearance.colors.success:Native.Appearance.colors.danger;Layout.fillWidth:true;wrapMode:Text.WordWrap}
            ArcaneButton {visible:!!win.restoreResult.recoveryFolder;text:qsTr("Open Backup Folder");onClicked:Qt.openUrlExternally(win.restoreResult.recoveryFolder)}
            ArcaneToolButton {
                objectName:"dismissConfigurationResult";text:qsTr("Dismiss");display:QQC.AbstractButton.IconOnly
                Layout.minimumWidth:34;Layout.preferredWidth:34;Layout.minimumHeight:34;Layout.preferredHeight:34
                Accessible.name:text;QQC.ToolTip.visible:hovered;QQC.ToolTip.text:text
                contentItem:Item {ArcaneGlyph {anchors.centerIn:parent;width:18;height:18;glyph:"cancel";color:Native.Appearance.colors.text}}
                onClicked:win.dismissRestoreResult()
            }
        }
        QQC.Label {objectName:"folderNotice";visible:win.notice!=="";text:win.notice;color:win.problem?Native.Appearance.colors.danger:Native.Appearance.colors.success;Layout.fillWidth:true;wrapMode:Text.WordWrap}
        RowLayout {
            id:sourceFooter
            Layout.fillWidth:true
            visible:!win.draftMode
            ArcaneToolButton {
                objectName:"exportConfiguration";text:qsTr("Export Configuration")
                display:QQC.AbstractButton.IconOnly;Accessible.name:text
                enabled:win.canBackup&&!win.importing
                contentItem:Item {ArcaneGlyph {anchors.centerIn:parent;width:22;height:22;glyph:"config-export";color:parent.parent.enabled?Native.Appearance.colors.text:Native.Appearance.colors.disabled}}
                QQC.ToolTip.visible:hovered;QQC.ToolTip.text:text
                onClicked:exportDialog.open()
            }
            ArcaneToolButton {
                objectName:"importConfiguration";text:qsTr("Import Configuration")
                display:QQC.AbstractButton.IconOnly;Accessible.name:text
                enabled:win.canBackup&&!win.importing
                contentItem:Item {ArcaneGlyph {anchors.centerIn:parent;width:22;height:22;glyph:"config-import";color:parent.parent.enabled?Native.Appearance.colors.text:Native.Appearance.colors.disabled}}
                QQC.ToolTip.visible:hovered;QQC.ToolTip.text:text
                onClicked:importDialog.open()
            }
            ArcaneToolButton {
                objectName:"resetConfiguration";visible:win.expertControls;text:qsTr("Reset Arcane Configuration")
                display:QQC.AbstractButton.IconOnly;Accessible.name:text
                contentItem:Item {ArcaneGlyph {anchors.centerIn:parent;width:22;height:22;glyph:"config-reset";color:parent.parent.enabled?Native.Appearance.colors.text:Native.Appearance.colors.disabled}}
                enabled:win.canBackup&&!win.importing
                QQC.ToolTip.visible:hovered;QQC.ToolTip.delay:600;QQC.ToolTip.text:text
                onClicked:resetConfirm.open()
            }
            QQC.Label {visible:!win.canBackup;text:qsTr("Save or discard drafts to back up or restore.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;elide:Text.ElideRight}
            Item {Layout.fillWidth:true}
            ArcaneButton {objectName:"discardFolderChanges";text:qsTr("Discard Changes");visible:win.dirty;onClicked:win.reload()}
            ArcaneButton {
                id:applySources
                objectName:"applySourceChanges"
                text:win.canAdoptLegacy&&!win.dirty?qsTr("Adopt Folders"):qsTr("Apply Changes")
                visible:win.canApply
                onClicked:win.save()
                highlighted:true
                implicitWidth:150
                implicitHeight:36
            }
            ArcaneButton {text:qsTr("Close");visible:!win.embedded;onClicked:win.returnToLibrary()}
        }
    }
}
