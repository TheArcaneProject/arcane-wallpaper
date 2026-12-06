import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import "wallpaperAssignments.js" as Assignments
Window {
        id: library; title: qsTr("Arcane Wallpaper Library"); width: 1000; height: 720; minimumWidth: 480; minimumHeight: 400; color: (engine && engine.nightshade ? "#210e15" : "#19151f")
        SystemPalette { id: systemPalette }
        property var engine
        property var dashboard
        onVisibleChanged: if (visible) {engine.reloadAssignments();refresh()}
        property var entries: []
        property string selected: ""
        property var marked: []
        property bool assignmentMode: engine && engine.sourceMode===0 && allImages.checked
        onAssignmentModeChanged: {marked=[];selected="";if (visible) refresh()}
        function markedImages() {
            return assignmentMode ? marked.slice() : selected ? [selected] : []
        }
        function toggleMarked(url,checked) {
            if (checked && marked.indexOf(url)<0) marked=marked.concat([url])
            else if (!checked) marked=marked.filter(function(u){return u!==url})
        }
        function openAssignments() {
            engine.reloadAssignments()
            var images=markedImages()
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
            var pool=assignmentMode?engine.allLocalFiles():engine.files();
            entries=pool.filter(function(u){
                var name=(engine.filenameFor(u) + ' ' + engine.relativeDirectory(u)).toLowerCase();
                var ex=engine.excluded.indexOf(u)>=0;
                return name.indexOf(query)>=0 && (assignmentMode || mode===0 || (mode===1 && engine.favourites.indexOf(u)>=0) || (mode===2 && !ex && engine.isUnseen(u)) || (mode===3 && ex) || (mode===4 && engine.companionFor(u)!==""));
            });
            if(pool.indexOf(selected)<0)selected="";
            marked=marked.filter(function(u){return pool.indexOf(u)>=0;});
        }
        ColumnLayout { anchors.fill: parent; anchors.margins: 16; spacing: 10
            QQC.Label { color: "#f5e8ef"; text: qsTr("Wallpaper Library"); font.pixelSize: 24 }
            QQC.Label { color: "#f5e8ef"; visible: engine.sourceMode === 0 && engine.monitorTag !== ""; text: qsTr("Monitor tag: %1").arg(engine.monitorTag) }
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
                QQC.CheckBox {id:allImages;visible:engine.sourceMode===0;text:qsTr("All local images (assign to displays)")}
                Item {Layout.fillWidth:true}
                QQC.Button {visible:library.assignmentMode;text:qsTr("Select all shown");onClicked:library.marked=library.entries.slice()}
                QQC.Button {visible:library.assignmentMode;text:qsTr("Clear selection");onClicked:{library.marked=[];library.selected=""}}
            }
            RowLayout {
                QQC.TextField { id: search; placeholderText: qsTr("Search filenames…"); Layout.fillWidth: true; onTextChanged: if (library.visible) library.refresh() }
                QQC.ComboBox { id: filter; enabled:!library.assignmentMode; model: ["All wallpapers", "Favourites", "Unseen", "Excluded", "Paired wallpapers"]; onActivated: library.refresh() }
                QQC.Button { text: qsTr("Refresh"); onClicked: {engine.reloadAssignments();library.refresh()} }
            }
            QQC.Label { color: "#f5e8ef"; text: library.entries.length + " shown · " + engine.files().length + " total · " + engine.eligible().length + " in rotation"; Layout.fillWidth: true }
            GridView { id: grid; Layout.fillWidth: true; Layout.fillHeight: true; clip: true; cellWidth: width/Math.max(1,Math.floor(width/220)); cellHeight: 230; model: library.entries
                QQC.ScrollBar.vertical: QQC.ScrollBar {}
                delegate: Item { id: tile; required property string modelData; width: grid.cellWidth; height: grid.cellHeight
                    Rectangle { anchors.fill: parent; anchors.margins: 4; radius: 5; color: (library.selected===tile.modelData || library.marked.indexOf(tile.modelData)>=0) ? (engine && engine.nightshade ? "#681b2e" : "#503366") : (engine && engine.nightshade ? "#32141e" : "#25202e"); border.color: engine.currentImage===tile.modelData ? (engine && engine.nightshade ? "#d42b46" : "#a76ad8") : (engine && engine.nightshade ? "#76505b" : "#51435e"); border.width: engine.currentImage===tile.modelData ? 2 : 1 }
                    ColumnLayout { anchors.fill: parent; anchors.margins: 10; spacing: 3
                        Image { source: tile.modelData; Layout.fillWidth: true; Layout.fillHeight: true; fillMode: Image.PreserveAspectFit; sourceSize.width: 320; sourceSize.height: 200; asynchronous: true }
                        QQC.Label { text: engine.filenameFor(tile.modelData); Layout.fillWidth: true; elide: Text.ElideMiddle; color: library.selected===tile.modelData ? "#ffffff" : (engine && engine.nightshade ? "#f5e0e6" : "#e8e0ef") }
                        QQC.Label { visible: engine.sourceMode === 0; text: engine.relativeDirectory(tile.modelData); Layout.fillWidth: true; elide: Text.ElideMiddle; color: "#c9bfd2"; font.pixelSize: 11 }
                        QQC.Label { visible: engine.companionFor(tile.modelData)!==""; text: qsTr("Duo · %1").arg(engine.filenameFor(engine.companionFor(tile.modelData))); Layout.fillWidth: true; elide: Text.ElideMiddle; color: engine.nightshade ? "#e5bdca" : "#d8c2f0"; font.pixelSize: 11 }
                        QQC.Label {
                            visible:engine.sourceMode===0
                            text:engine.assignmentLabel(tile.modelData) ? qsTr("Assigned: %1").arg(engine.assignmentLabel(tile.modelData)) : qsTr("Automatic filename rules")
                            color:"#d8c2f0";font.pixelSize:11;Layout.fillWidth:true;elide:Text.ElideRight
                        }
                        QQC.Label { text: (engine.currentImage===tile.modelData ? "Current · " : "")+(engine.favourites.indexOf(tile.modelData)>=0 ? "★ · " : "")+(engine.excluded.indexOf(tile.modelData)>=0 ? "Excluded" : engine.eligible().indexOf(tile.modelData)<0 ? "Not in rotation" : "In rotation"); color: library.selected===tile.modelData ? "#ffffff" : (engine && engine.nightshade ? "#f5e0e6" : "#e8e0ef") }
                    }
                    MouseArea {
                        anchors.fill:parent
                        onClicked:{
                            library.selected=tile.modelData
                            if (library.assignmentMode) library.toggleMarked(tile.modelData,library.marked.indexOf(tile.modelData)<0)
                        }
                        onDoubleClicked:if (!library.assignmentMode) engine.selectWallpaper(tile.modelData)
                    }
                    QQC.CheckBox {
                        visible:library.assignmentMode
                        anchors.top:parent.top;anchors.right:parent.right;anchors.margins:5
                        checked:library.marked.indexOf(tile.modelData)>=0
                        onToggled:library.toggleMarked(tile.modelData,checked)
                    }
                }
            }
            QQC.Label { color: "#f5e8ef"; text: library.selected ? (engine.sourceMode === 0 ? engine.relativeDirectory(library.selected) + '/' : '') + engine.filenameFor(library.selected) : qsTr("Select a wallpaper"); Layout.fillWidth: true; elide: Text.ElideMiddle }
            Flow { Layout.fillWidth: true; Layout.preferredHeight: childrenRect.height; spacing: 6
                QQC.Button {text:qsTr("Assign to displays… (%1)").arg(library.markedImages().length);visible:engine.sourceMode===0;enabled:library.markedImages().length>0 && Object.keys(engine.assignmentDisplays).length>0 && !engine.assignmentError;onClicked:library.openAssignments()}
                QQC.Button { text: qsTr("Display now"); enabled: library.selected!=="" && engine.eligible().indexOf(library.selected)>=0; onClicked: engine.selectWallpaper(library.selected) }
                QQC.Button { text: engine.favourites.indexOf(library.selected)>=0 ? qsTr("Remove favourite") : qsTr("Add favourite"); enabled: library.selected!=="" && engine.files().indexOf(library.selected)>=0; onClicked: engine.toggleLibraryFavourite(library.selected) }
                QQC.Button { text: engine.excluded.indexOf(library.selected)>=0 ? qsTr("Include in rotation") : qsTr("Exclude from rotation"); enabled: library.selected!=="" && engine.files().indexOf(library.selected)>=0; onClicked: engine.toggleExcluded(library.selected) }
                QQC.Button { text: qsTr("Open image"); enabled: library.selected!==""; onClicked: Qt.openUrlExternally(library.selected) }
                QQC.Button { text: qsTr("Statistics"); onClicked: { engine.account(); dashboard.refresh(); dashboard.show(); dashboard.raise(); dashboard.requestActivate() } }
            }
        }
    }
