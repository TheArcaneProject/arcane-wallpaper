import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import "wallpaperAssignments.js" as Assignments
import "libraryLayout.js" as LibraryLayout
Window {
        id: library; title: qsTr("Arcane Wallpaper Library"); width: 1000; height: 720; minimumWidth: 480; minimumHeight: 400; color: (engine && engine.nightshade ? "#210e15" : "#19151f")
        SystemPalette { id: systemPalette }
        property var engine
        property var dashboard
        onVisibleChanged: if (visible) {engine.reloadAssignments();loadPreferences();refresh()}
        property var entries: []
        property var usage: ({})
        property var collapsed: []
        property bool loadingPreferences: false
        readonly property var thumbnailMetrics: LibraryLayout.thumbnailMetrics(Math.max(1,grid.width-12),thumbnail.value)
        property int columns: thumbnailMetrics.columns
        property real tileWidth: thumbnailMetrics.width
        property real tileHeight: thumbnailMetrics.height
        readonly property bool compactTiles: tileWidth<150
        readonly property bool mediumTiles: tileWidth>=150 && tileWidth<220
        property var layoutRows: []
        onColumnsChanged: rebuildRows()
        function groupLabel(key) {
            if (grouping.currentIndex===2) return key==="fav"?qsTr("Favourites"):qsTr("Other wallpapers")
            if (grouping.currentIndex===3) return key || qsTr("Automatic filename rules")
            return key || qsTr("Root folder")
        }
        function rebuildRows() {
            if(!engine || !grouping || !sorting) return
            var rows=LibraryLayout.rows(entries,engine.sourceMode===0?grouping.currentIndex:0,columns,
                collapsed,usage,function(u){return engine.assignmentLabel(u)},function(u){return engine.filenameFor(u)},sorting.currentIndex)
            if(JSON.stringify(rows)!==JSON.stringify(layoutRows)) layoutRows=rows
        }
        function toggleGroup(key) {
            collapsed=collapsed.indexOf(key)>=0?collapsed.filter(function(k){return k!==key}):collapsed.concat([key])
            rebuildRows()
        }
        function loadPreferences() {
            loadingPreferences=true
            var p=engine.libraryPreferences()
            grouping.currentIndex=p.grouping===undefined?1:p.grouping
            sorting.currentIndex=p.sorting===undefined?0:p.sorting
            thumbnail.value=LibraryLayout.thumbnailWidth(p.thumbnail)
            loadingPreferences=false
        }
        function preferencesChanged() {
            if(loadingPreferences)return
            var error=engine.saveLibraryPreferences(grouping.currentIndex,sorting.currentIndex,Math.round(thumbnail.value))
            if(error){actionNotice=error;actionError=true}
            refresh()
        }
        property QtObject foldersWindow: null
        function openFolders() {
            if(!foldersWindow) {
                var component=Qt.createComponent("LibraryFoldersWindow.qml")
                if(component.status!==Component.Ready){actionError=true;actionNotice=component.errorString();return}
                foldersWindow=component.createObject(library,{engine:engine})
                if(!foldersWindow){actionError=true;actionNotice=qsTr("Could not open folder manager.");return}
            }
            foldersWindow.show();foldersWindow.raise();foldersWindow.requestActivate()
        }
        property QtObject setsWindow: null
        function openSets() {
            if (!setsWindow) {
                var component=Qt.createComponent("WallpaperSetsWindow.qml")
                if(component.status!==Component.Ready) {actionError=true;actionNotice=component.errorString();return}
                setsWindow=component.createObject(library,{engine:engine})
                if(!setsWindow) {actionError=true;actionNotice=qsTr("Could not open wallpaper sets.");return}
            }
            setsWindow.show();setsWindow.raise();setsWindow.requestActivate()
        }
        property string selected: ""
        property var marked: []
        property bool assignmentMode: engine && engine.sourceMode===0 && bulkSelection.checked
        property var displayRows: []
        property string menuUrl: ""
        property string actionNotice: ""
        property bool actionError: false
        function displayNames(url) {
            return Array.prototype.slice.call(displayRows).filter(function(r){return r.current===url}).map(function(r){return r.label}).join(", ")
        }
        function canDisplay(row,url) {
            return row.available && row.local && row.ready && (!row.linked || Array.prototype.indexOf.call(row.eligible || [],url)>=0)
        }
        function displayOn(row,url) {
            var error=engine.requestLibraryWallpaper(row.id,url)
            actionError=!!error
            actionNotice=error || qsTr("Wallpaper requested on %1.").arg(row.label)
        }
        function openDisplayMenu(url) {
            if (!url) return
            engine.reloadAssignments()
            displayRows=engine.centralDisplays()
            menuUrl=url
            imageMenu.popup()
        }
        QQC.Menu {
            id:imageMenu
            QQC.MenuItem {text:qsTr("Display on this desktop");visible:engine.sourceMode!==0 || displayRows.length===0;enabled:visible && engine.eligible().indexOf(library.menuUrl)>=0;onTriggered:engine.selectWallpaper(library.menuUrl)}
            Instantiator {
                model:engine.sourceMode===0?library.displayRows:[]
                delegate:QQC.MenuItem {
                    required property var modelData
                    text:qsTr("Display on %1").arg(modelData.label)+(modelData.available ? modelData.local ? modelData.linked && !library.canDisplay(modelData,library.menuUrl) ? qsTr(" (not an eligible duo)") : "" : qsTr(" (Wallhaven)") : qsTr(" (offline or unavailable)"))
                    enabled:library.canDisplay(modelData,library.menuUrl)
                    onTriggered:library.displayOn(modelData,library.menuUrl)
                }
                onObjectAdded:function(index,object){imageMenu.insertItem(index,object)}
                onObjectRemoved:function(index,object){imageMenu.removeItem(object)}
            }
            QQC.MenuSeparator {visible:engine.sourceMode===0}
            QQC.MenuItem {
                text:qsTr("Assign to displays…");visible:engine.sourceMode===0
                enabled:visible && Object.keys(engine.assignmentDisplays).length>0 && !engine.assignmentError
                onTriggered:library.openAssignments([library.menuUrl])
            }
            QQC.MenuItem {text:qsTr("Open image");onTriggered:Qt.openUrlExternally(library.menuUrl)}
        }
        onAssignmentModeChanged: {marked=[];selected="";if (visible) refresh()}
        function markedImages() {
            return assignmentMode ? marked.slice() : selected ? [selected] : []
        }
        function toggleMarked(url,checked) {
            if (checked && marked.indexOf(url)<0) marked=marked.concat([url])
            else if (!checked) marked=marked.filter(function(u){return u!==url})
        }
        function openAssignments(explicitImages) {
            engine.reloadAssignments()
            var images=explicitImages || markedImages()
            if (!images.length) return
            var common=Assignments.commonIds(images,function(u){return engine.assignmentIds(u)})
            assignmentDialog.images=images
            assignmentDialog.chosen=common.ids
            assignmentDialog.mixed=common.mixed
            assignmentDialog.problem=""
            assignmentDialog.original=JSON.stringify(images.map(function(u){return Array.prototype.slice.call(engine.assignmentIds(u)).sort()}))
            assignmentDialog.open()
        }
        QQC.Dialog {
            id: assignmentDialog
            title: qsTr("Assign wallpapers to displays")
            anchors.centerIn: parent
            width: Math.min(library.width-32,580)
            modal: true
            property var images: []
            property var chosen: []
            property bool mixed: false
            property string problem: ""
            property string original: ""
            function save(ids) {
                engine.reloadAssignments()
                if (engine.assignmentError) {problem=engine.assignmentError;return}
                var current=JSON.stringify(images.map(function(u){return Array.prototype.slice.call(engine.assignmentIds(u)).sort()}))
                if (current!==original) {problem=qsTr("Assignments changed. Close this dialog and reopen it.");return}
                problem=engine.saveAssignments(images,ids)
                if (!problem) {library.marked=[];close();library.refresh()}
            }
            contentItem: ColumnLayout {
                spacing: 8
                QQC.Label {
                    text:qsTr("%1 image(s) selected. Apply the same display assignment to every selected image.").arg(assignmentDialog.images.length)
                    Layout.fillWidth:true;wrapMode:Text.WordWrap
                }
                QQC.Label {
                    visible:assignmentDialog.mixed
                    text:qsTr("These images have different assignments. Saving will replace them with the selected displays.")
                    Layout.fillWidth:true;wrapMode:Text.WordWrap
                }
                QQC.ScrollView {
                    Layout.fillWidth:true
                    Layout.preferredHeight:Math.min(240,displayChoices.implicitHeight+8)
                    contentWidth:availableWidth
                    ColumnLayout {
                        id:displayChoices
                        width:parent.width
                        Repeater {
                            model:Object.keys(engine.assignmentDisplays).sort(function(a,b){
                                return engine.assignmentDisplays[a].label.localeCompare(engine.assignmentDisplays[b].label)
                            })
                            delegate:QQC.CheckBox {
                                required property string modelData
                                text:engine.assignmentDisplays[modelData].label
                                checked:assignmentDialog.chosen.indexOf(modelData)>=0
                                onToggled:{
                                    var ids=assignmentDialog.chosen
                                    assignmentDialog.chosen=checked
                                        ? ids.indexOf(modelData)<0?ids.concat([modelData]):ids
                                        : ids.filter(function(id){return id!==modelData})
                                }
                            }
                        }
                    }
                }
                QQC.Label {
                    text:qsTr("Explicit assignments override filename tags in independent playback. Existing duo mode still uses tags. Offline registered displays can also be selected.")
                    Layout.fillWidth:true;wrapMode:Text.WordWrap
                }
                QQC.Label {visible:assignmentDialog.problem!=="";text:assignmentDialog.problem;color:"#d54b60";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                QQC.Button {
                    text:qsTr("Clear assignments — use filename rules")
                    Layout.fillWidth:true
                    enabled:!engine.assignmentError
                    onClicked:assignmentDialog.save([])
                }
                RowLayout {
                    Item {Layout.fillWidth:true}
                    QQC.Button {text:qsTr("Cancel");onClicked:assignmentDialog.close()}
                    QQC.Button {
                        text:qsTr("Save assignments")
                        enabled:assignmentDialog.chosen.length>0 && !engine.assignmentError
                        onClicked:assignmentDialog.save(assignmentDialog.chosen)
                    }
                }
            }
        }
        function refresh() {
            if (!engine || !search || !filter) return;
            engine.updatePairIndex();
            var query=search.text.toLowerCase(); var mode=filter.currentIndex;
            var pool=engine.sourceMode===0 && !thisDisplay.checked?engine.centralFiles():engine.files();
            // Do not recreate menu delegates while a context menu is open.
            if (!imageMenu.visible) displayRows=engine.centralDisplays();
            var nextUsage=engine.centralUsage()
            if(JSON.stringify(nextUsage)!==JSON.stringify(usage)) usage=nextUsage
            var nextEntries=pool.filter(function(u){
                var name=(engine.filenameFor(u) + ' ' + engine.relativeDirectory(u)).toLowerCase();
                var ex=engine.excluded.indexOf(u)>=0;
                return name.indexOf(query)>=0 && (assignmentMode || mode===0 || (mode===1 && usage[u] && usage[u].favourite) || (mode===2 && !ex && engine.isUnseen(u)) || (mode===3 && ex) || (mode===4 && engine.companionFor(u)!==""));
            });
            if (JSON.stringify(entries)!==JSON.stringify(nextEntries)) entries=nextEntries;
            rebuildRows();
            if(pool.indexOf(selected)<0)selected="";
            marked=marked.filter(function(u){return pool.indexOf(u)>=0;});
        }
        ColumnLayout { anchors.fill: parent; anchors.margins: 16; spacing: 10
            QQC.Label { color: "#f5e8ef"; text: qsTr("Wallpaper Library"); font.pixelSize: 24 }
            QQC.Label { color: "#f5e8ef"; visible: engine.sourceMode === 0 && engine.monitorTag !== ""; text: qsTr("This desktop’s monitor tag: %1").arg(engine.monitorTag) }
            QQC.Label {
                color: "#f5e8ef"
                visible: engine.sourceMode === 0 && engine.includeSubfolders
                text: engine.recursiveError || (engine.recursiveReady ? qsTr("Including subfolders") : qsTr("Scanning subfolders…"))
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
            QQC.Label {
                color: "#f5e8ef"
                visible: engine.sourceMode === 0 && engine.monitorTag !== "" && engine.companionTag !== ""
                text: qsTr("%1 duo sets detected · companion tag: %2").arg(engine.pairIndex.pairs.length).arg(engine.companionTag)
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
            QQC.Label {
                visible: engine.linkedRequested
                color: "#d8c2f0"
                text: engine.linkedState.status === "linked" ? qsTr("Duo playback active · %1 complete pairs").arg(engine.linkedState.count)
                    : engine.linkedState.status === "empty" ? qsTr("Duo playback: no complete eligible pairs")
                    : engine.linkedState.status === "unavailable" ? qsTr("Duo playback unavailable: update the native module")
                    : qsTr("Duo playback: waiting for the companion monitor")
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }
            QQC.Label {
                visible:engine.sourceMode===0 && engine.assignmentError!==""
                color:"#ffaaaa";text:engine.assignmentError;Layout.fillWidth:true;wrapMode:Text.WordWrap
            }
            QQC.Label {
                visible:engine.sourceMode===0 && engine.assignmentDisplayId===""
                color:"#f0cc83";text:qsTr("This display is not recognised. Register it in Display Manager to use explicit wallpaper assignments.")
                Layout.fillWidth:true;wrapMode:Text.WordWrap
            }
            RowLayout {
                QQC.CheckBox {id:thisDisplay;visible:engine.sourceMode===0;text:qsTr("This display only");onToggled:library.refresh()}
                QQC.CheckBox {id:bulkSelection;visible:engine.sourceMode===0;text:qsTr("Bulk selection")}
                Item {Layout.fillWidth:true}
                QQC.Button {visible:library.assignmentMode;text:qsTr("Select all shown");onClicked:library.marked=library.entries.slice()}
                QQC.Button {visible:library.assignmentMode;text:qsTr("Clear selection");onClicked:{library.marked=[];library.selected=""}}
            }
            RowLayout {
                QQC.TextField { id: search; placeholderText: qsTr("Search filenames…"); Layout.fillWidth: true; onTextChanged: if (library.visible) library.refresh() }
                QQC.ComboBox { id: filter; enabled:!library.assignmentMode; model: ["All wallpapers", "Favourites (active displays)", "Unseen (this desktop)", "Excluded (this desktop)", "Paired (this desktop)"]; onActivated: library.refresh() }
                QQC.Button { text: qsTr("Manage folders…");visible:engine.sourceMode===0;onClicked:library.openFolders() }
                QQC.Button { text: qsTr("Refresh"); onClicked: {engine.reloadAssignments();engine.rescanLibraryFolders();library.refresh()} }
            }
            Flow {
                Layout.fillWidth:true;Layout.preferredHeight:childrenRect.height;spacing:6
                Row {
                    spacing:5
                    QQC.Label {text:qsTr("Group by");anchors.verticalCenter:parent.verticalCenter}
                    QQC.ComboBox {id:grouping;enabled:engine.sourceMode===0;model:[qsTr("None"),qsTr("Folder"),qsTr("Favourites"),qsTr("Assigned displays")];currentIndex:1;onActivated:{library.collapsed=[];library.preferencesChanged()}}
                }
                Row {
                    spacing:5
                    QQC.Label {text:qsTr("Sort by");anchors.verticalCenter:parent.verticalCenter}
                    QQC.ComboBox {id:sorting;model:[qsTr("Filename"),qsTr("Most used (views)"),qsTr("Least used (views)"),qsTr("Display time")];onActivated:library.preferencesChanged()}
                }
                Row {
                    spacing:5
                    QQC.Label {text:qsTr("Thumbnails");anchors.verticalCenter:parent.verticalCenter}
                    QQC.ToolButton {
                        text:"−";enabled:thumbnail.value>thumbnail.from
                        onClicked:{thumbnail.value=Math.max(thumbnail.from,thumbnail.value-16);library.preferencesChanged()}
                        QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("Smaller thumbnails")
                    }
                    QQC.Slider {
                        id:thumbnail
                        from:80;to:400;stepSize:1;value:240
                        width:145;live:true
                        onMoved:thumbnailSave.restart()
                        onPressedChanged:if(!pressed && thumbnailSave.running) {thumbnailSave.stop();library.preferencesChanged()}
                    }
                    QQC.ToolButton {
                        text:"+";enabled:thumbnail.value<thumbnail.to
                        onClicked:{thumbnail.value=Math.min(thumbnail.to,thumbnail.value+16);library.preferencesChanged()}
                        QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("Larger thumbnails")
                    }
                    QQC.Label {text:Math.round(thumbnail.value)+" px";anchors.verticalCenter:parent.verticalCenter}
                    Timer {
                        id:thumbnailSave;interval:250
                        onTriggered:{if(thumbnail.pressed) restart();else library.preferencesChanged()}
                    }
                }
            }
            QQC.Label { color: "#f5e8ef"; text: qsTr("%1 shown · %2 in rotation on this desktop").arg(library.entries.length).arg(engine.eligible().length); Layout.fillWidth: true }
            QQC.Label {visible:library.actionNotice!=="";text:library.actionNotice;color:library.actionError?"#ffaaaa":"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
            QQC.Label {visible:engine.sourceMode===0;text:qsTr("Right-click an image to display it on a monitor. One-off choices do not change assignments or rotation rules.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
            ListView {
                id:grid;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:3
                model:library.layoutRows
                QQC.ScrollBar.vertical: QQC.ScrollBar {}
                delegate: Item {
                    id:line
                    required property var modelData
                    width:Math.max(1,grid.width-12)
                    height:modelData.header?38:library.tileHeight
                    QQC.Button {
                        visible:line.modelData.header
                        anchors.fill:parent
                        text:(library.collapsed.indexOf(line.modelData.key)>=0?"▸ ":"▾ ")+library.groupLabel(line.modelData.key)+" ("+line.modelData.count+")"
                        onClicked:library.toggleGroup(line.modelData.key)
                    }
                    Row {
                        anchors.fill:parent
                        visible:!line.modelData.header
                        Repeater {
                            model:line.modelData.urls
                            delegate:Item {
                                id:tile
                                required property string modelData
                                width:library.tileWidth;height:library.tileHeight
                    Rectangle { anchors.fill: parent; anchors.margins: 4; radius: 5; color: (library.selected===tile.modelData || library.marked.indexOf(tile.modelData)>=0) ? (engine && engine.nightshade ? "#681b2e" : "#503366") : (engine && engine.nightshade ? "#32141e" : "#25202e"); border.color: engine.currentImage===tile.modelData ? (engine && engine.nightshade ? "#d42b46" : "#a76ad8") : (engine && engine.nightshade ? "#76505b" : "#51435e"); border.width: engine.currentImage===tile.modelData ? 2 : 1 }
                    ColumnLayout { anchors.fill: parent; anchors.margins: library.compactTiles?6:8; spacing: library.compactTiles?1:3
                        Image { source: tile.modelData; Layout.fillWidth: true; Layout.fillHeight: true; fillMode: Image.PreserveAspectFit; sourceSize.width: Math.ceil(library.tileWidth*1.5); sourceSize.height: Math.ceil(library.tileWidth*0.9); asynchronous: true }
                        QQC.Label { text: engine.filenameFor(tile.modelData); font.pixelSize:library.compactTiles?10:12; Layout.fillWidth: true; elide: Text.ElideMiddle; color: library.selected===tile.modelData ? "#ffffff" : (engine && engine.nightshade ? "#f5e0e6" : "#e8e0ef") }
                        QQC.Label { visible: engine.sourceMode === 0 && !library.compactTiles && !library.mediumTiles; text: LibraryLayout.folder(tile.modelData); Layout.fillWidth: true; elide: Text.ElideMiddle; color: "#c9bfd2"; font.pixelSize: 11 }
                        QQC.Label { visible: !library.compactTiles && !library.mediumTiles && engine.companionFor(tile.modelData)!==""; text: qsTr("Companion: %1").arg(engine.filenameFor(engine.companionFor(tile.modelData))); Layout.fillWidth: true; elide: Text.ElideMiddle; color: engine.nightshade ? "#e5bdca" : "#d8c2f0"; font.pixelSize: 11 }
                        QQC.Label {
                            visible:engine.sourceMode===0 && !library.compactTiles && !library.mediumTiles
                            text:engine.assignmentLabel(tile.modelData) ? qsTr("Assigned: %1").arg(engine.assignmentLabel(tile.modelData)) : qsTr("Automatic filename rules")
                            color:"#d8c2f0";font.pixelSize:11;Layout.fillWidth:true;elide:Text.ElideRight
                        }
                        QQC.Label {visible:!library.compactTiles && library.displayNames(tile.modelData)!=="";text:qsTr("Showing on: %1").arg(library.displayNames(tile.modelData));color:"#a4d8aa";font.pixelSize:11;Layout.fillWidth:true;elide:Text.ElideRight}
                        QQC.Label { visible:!library.compactTiles; text: qsTr("%1 views · %2 min").arg(Math.floor((library.usage[tile.modelData]||{}).views||0)).arg(Math.floor(((library.usage[tile.modelData]||{}).seconds||0)/60));color:"#c9bfd2";font.pixelSize:11;Layout.fillWidth:true;elide:Text.ElideRight }
                        QQC.Label { visible:!library.compactTiles && !library.mediumTiles; Layout.fillWidth:true;elide:Text.ElideRight; text: (engine.currentImage===tile.modelData ? "Current · " : "")+(engine.favourites.indexOf(tile.modelData)>=0 ? "★ · " : "")+(engine.excluded.indexOf(tile.modelData)>=0 ? "Excluded" : engine.eligible().indexOf(tile.modelData)<0 ? qsTr("Not in this display’s rotation") : qsTr("In this display’s rotation")); color: library.selected===tile.modelData ? "#ffffff" : (engine && engine.nightshade ? "#f5e0e6" : "#e8e0ef") }
                    }
                    MouseArea {
                        anchors.fill:parent
                        hoverEnabled:true
                        QQC.ToolTip.visible:containsMouse && (library.compactTiles || library.mediumTiles)
                        QQC.ToolTip.delay:650
                        QQC.ToolTip.text:engine.filenameFor(tile.modelData)+"\n"+LibraryLayout.folder(tile.modelData)+(engine.assignmentLabel(tile.modelData)?"\n"+qsTr("Assigned: %1").arg(engine.assignmentLabel(tile.modelData)):"")+(engine.companionFor(tile.modelData)?"\n"+qsTr("Companion: %1").arg(engine.filenameFor(engine.companionFor(tile.modelData))):"")+(library.displayNames(tile.modelData)?"\n"+qsTr("Showing on: %1").arg(library.displayNames(tile.modelData)):"")
                        acceptedButtons:Qt.LeftButton | Qt.RightButton
                        onClicked:function(mouse){
                            library.selected=tile.modelData
                            if (mouse.button===Qt.RightButton) {library.openDisplayMenu(tile.modelData);return}
                            if (library.assignmentMode) library.toggleMarked(tile.modelData,library.marked.indexOf(tile.modelData)<0)
                        }
                        onDoubleClicked:function(mouse){if (mouse.button===Qt.LeftButton && !library.assignmentMode) {if(engine.sourceMode===0) library.openDisplayMenu(tile.modelData);else engine.selectWallpaper(tile.modelData)}}
                    }
                    QQC.CheckBox {
                        visible:library.assignmentMode
                        anchors.top:parent.top;anchors.right:parent.right;anchors.margins:5
                        checked:library.marked.indexOf(tile.modelData)>=0
                        onToggled:library.toggleMarked(tile.modelData,checked)
                    }

                            }
                        }
                    }
                }
            }
            QQC.Label { color: "#f5e8ef"; text: library.selected ? (engine.sourceMode === 0 ? engine.relativeDirectory(library.selected) + '/' : '') + engine.filenameFor(library.selected) : qsTr("Select a wallpaper"); Layout.fillWidth: true; elide: Text.ElideMiddle }
            Flow { Layout.fillWidth: true; Layout.preferredHeight: childrenRect.height; spacing: 6
                QQC.Button {text:qsTr("Wallpaper sets…");visible:engine.sourceMode===0;enabled:!engine.assignmentError;onClicked:library.openSets()}
                QQC.Button {text:qsTr("Assign to displays… (%1)").arg(library.markedImages().length);visible:engine.sourceMode===0;enabled:library.markedImages().length>0 && Object.keys(engine.assignmentDisplays).length>0 && !engine.assignmentError;onClicked:library.openAssignments()}
                QQC.Button { text: engine.sourceMode===0?qsTr("Display on…"):qsTr("Display now"); enabled: library.selected!=="" && (engine.sourceMode===0 || engine.eligible().indexOf(library.selected)>=0); onClicked: {if(engine.sourceMode===0) library.openDisplayMenu(library.selected);else engine.selectWallpaper(library.selected)} }
                QQC.Button { text: engine.favourites.indexOf(library.selected)>=0 ? qsTr("Remove favourite") : qsTr("Add favourite"); enabled: library.selected!=="" && engine.files().indexOf(library.selected)>=0; onClicked: engine.toggleLibraryFavourite(library.selected) }
                QQC.Button { text: engine.excluded.indexOf(library.selected)>=0 ? qsTr("Include in rotation") : qsTr("Exclude from rotation"); enabled: library.selected!=="" && engine.files().indexOf(library.selected)>=0; onClicked: engine.toggleExcluded(library.selected) }
                QQC.Button { text: qsTr("Open image"); enabled: library.selected!==""; onClicked: Qt.openUrlExternally(library.selected) }
                QQC.Button { text: qsTr("Statistics"); onClicked: { engine.account(); dashboard.refresh(); dashboard.show(); dashboard.raise(); dashboard.requestActivate() } }
            }
        }
    }
