import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
Window {
        id: library; title: qsTr("Arcane Wallpaper Library"); width: 1000; height: 720; minimumWidth: 480; minimumHeight: 400; color: (engine && engine.nightshade ? "#210e15" : "#19151f")
        SystemPalette { id: systemPalette }
        property var engine
        property var dashboard
        onVisibleChanged: if (visible) refresh()
        property var entries: []
        property string selected: ""
        function refresh() {
            if (!engine || !search || !filter) return;
            engine.updatePairIndex();
            var query=search.text.toLowerCase(); var mode=filter.currentIndex;
            entries=engine.files().filter(function(u){
                var name=(engine.filenameFor(u) + ' ' + engine.relativeDirectory(u)).toLowerCase();
                var ex=engine.excluded.indexOf(u)>=0;
                return name.indexOf(query)>=0 && (mode===0 || (mode===1 && engine.favourites.indexOf(u)>=0) || (mode===2 && !ex && engine.isUnseen(u)) || (mode===3 && ex) || (mode===4 && engine.companionFor(u)!==""));
            });
            if(engine.files().indexOf(selected)<0)selected="";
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
            RowLayout {
                QQC.TextField { id: search; placeholderText: qsTr("Search filenames…"); Layout.fillWidth: true; onTextChanged: if (library.visible) library.refresh() }
                QQC.ComboBox { id: filter; model: ["All wallpapers", "Favourites", "Unseen", "Excluded", "Paired wallpapers"]; onActivated: library.refresh() }
                QQC.Button { text: qsTr("Refresh"); onClicked: library.refresh() }
            }
            QQC.Label { color: "#f5e8ef"; text: library.entries.length + " shown · " + engine.files().length + " total · " + engine.eligible().length + " in rotation"; Layout.fillWidth: true }
            GridView { id: grid; Layout.fillWidth: true; Layout.fillHeight: true; clip: true; cellWidth: width/Math.max(1,Math.floor(width/220)); cellHeight: 205; model: library.entries
                QQC.ScrollBar.vertical: QQC.ScrollBar {}
                delegate: Item { id: tile; required property string modelData; width: grid.cellWidth; height: grid.cellHeight
                    Rectangle { anchors.fill: parent; anchors.margins: 4; radius: 5; color: library.selected===tile.modelData ? (engine && engine.nightshade ? "#681b2e" : "#503366") : (engine && engine.nightshade ? "#32141e" : "#25202e"); border.color: engine.currentImage===tile.modelData ? (engine && engine.nightshade ? "#d42b46" : "#a76ad8") : (engine && engine.nightshade ? "#76505b" : "#51435e"); border.width: engine.currentImage===tile.modelData ? 2 : 1 }
                    ColumnLayout { anchors.fill: parent; anchors.margins: 10; spacing: 3
                        Image { source: tile.modelData; Layout.fillWidth: true; Layout.fillHeight: true; fillMode: Image.PreserveAspectFit; sourceSize.width: 320; sourceSize.height: 200; asynchronous: true }
                        QQC.Label { text: engine.filenameFor(tile.modelData); Layout.fillWidth: true; elide: Text.ElideMiddle; color: library.selected===tile.modelData ? "#ffffff" : (engine && engine.nightshade ? "#f5e0e6" : "#e8e0ef") }
                        QQC.Label { visible: engine.sourceMode === 0; text: engine.relativeDirectory(tile.modelData); Layout.fillWidth: true; elide: Text.ElideMiddle; color: "#c9bfd2"; font.pixelSize: 11 }
                        QQC.Label { visible: engine.companionFor(tile.modelData)!==""; text: qsTr("Duo · %1").arg(engine.filenameFor(engine.companionFor(tile.modelData))); Layout.fillWidth: true; elide: Text.ElideMiddle; color: engine.nightshade ? "#e5bdca" : "#d8c2f0"; font.pixelSize: 11 }
                        QQC.Label { text: (engine.currentImage===tile.modelData ? "Current · " : "")+(engine.favourites.indexOf(tile.modelData)>=0 ? "★ · " : "")+(engine.excluded.indexOf(tile.modelData)>=0 ? "Excluded" : engine.linkedRequested && engine.eligible().indexOf(tile.modelData)<0 ? "Not in linked rotation" : "In rotation"); color: library.selected===tile.modelData ? "#ffffff" : (engine && engine.nightshade ? "#f5e0e6" : "#e8e0ef") }
                    }
                    MouseArea { anchors.fill: parent; onClicked: library.selected=tile.modelData; onDoubleClicked: engine.selectWallpaper(tile.modelData) }
                }
            }
            QQC.Label { color: "#f5e8ef"; text: library.selected ? (engine.sourceMode === 0 ? engine.relativeDirectory(library.selected) + '/' : '') + engine.filenameFor(library.selected) : qsTr("Select a wallpaper"); Layout.fillWidth: true; elide: Text.ElideMiddle }
            Flow { Layout.fillWidth: true; Layout.preferredHeight: childrenRect.height; spacing: 6
                QQC.Button { text: qsTr("Display now"); enabled: library.selected!=="" && engine.eligible().indexOf(library.selected)>=0; onClicked: engine.selectWallpaper(library.selected) }
                QQC.Button { text: engine.favourites.indexOf(library.selected)>=0 ? qsTr("Remove favourite") : qsTr("Add favourite"); enabled: library.selected!==""; onClicked: engine.toggleLibraryFavourite(library.selected) }
                QQC.Button { text: engine.excluded.indexOf(library.selected)>=0 ? qsTr("Include in rotation") : qsTr("Exclude from rotation"); enabled: library.selected!==""; onClicked: engine.toggleExcluded(library.selected) }
                QQC.Button { text: qsTr("Open image"); enabled: library.selected!==""; onClicked: Qt.openUrlExternally(library.selected) }
                QQC.Button { text: qsTr("Statistics"); onClicked: { engine.account(); dashboard.refresh(); dashboard.show(); dashboard.raise(); dashboard.requestActivate() } }
            }
        }
    }
