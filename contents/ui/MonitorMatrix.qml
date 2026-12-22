import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Dialogs as Dialogs
import Arcane.Wallpaper.Native 1.0 as Native
import "monitorMatrix.js" as Matrix
import "companionDiscovery.js" as Companions
import "libraryLayout.js" as LibraryLayout

Item {
    id: root
    required property var engine
    required property var playback
    property var artworkDetailsFor:null
    signal cancelled()
    signal libraryRequested()
    signal saved(string setId, bool play, string error)
    property string setId: ""
    property var original: ({})
    property var snapshots: ({})
    property var collectionSnapshots: ({})
    property var groups: ({})
    property var displays: []
    property var columns: []
    property var rows: []
    property var unmatched: []
    property bool showUnmatched: false
    onRemainingChanged: if(tray&&tray.readyForCandidates)tray.replaceCandidates(remaining)
    readonly property var remaining: {
        var placed = Object.create(null)
        rows.forEach(function(r) {
            if (r.included) Object.keys(r.members).forEach(function(k) { placed[r.members[k]] = true })
        })
        return unmatched.filter(function(u) { return !placed[u] })
    }
    property string folder: ""
    property string phase: ""
    property string error: ""
    property string mode: "shuffle"
    property bool advanced: false
    property bool expertControls:false
    property bool quickAddMode:false
    function retainedRow(row){return quickAddMode&&!!row.id&&(original.sets||[]).indexOf(row.id)>=0}
    readonly property Item settingsHost:matrixFooter
    property string initialSignature:""
    readonly property bool playing:!!setId&&Object.keys(groups).some(function(id){return groups[id].enabled&&groups[id].collectionId===setId})
    function draftSignature(){return JSON.stringify([titleField.text,columns,rows,mode,linkFolder])}
    readonly property bool dirty:!setId||initialSignature!==draftSignature()
    // Start at a useful review size on large desktops, but fit narrow windows.
    property int thumbnail: 280
    readonly property int rowControlsWidth: 148
    readonly property int scrollbarGutter: 16
    readonly property int cellSpacing: 6
    readonly property var reviewMetrics:Matrix.reviewGeometry(monitors,Math.max(1,root.width-24),thumbnail,rowControlsWidth,scrollbarGutter,cellSpacing)
    function columnWidth(display) {
        return Matrix.columnWidth(display,monitors,reviewMetrics.artworkWidth)
    }
    readonly property string groupId: Matrix.arrangement(groups, columns)
    readonly property var playable: rows.filter(function(r) { return r.included && Matrix.complete(r, columns) })
    // Preserve saved rows for other layouts on edits. A new folder import only
    // includes the selected layout, even if the folder contains several.
    readonly property var selected: rows.filter(function(r) {
        return r.included && ((!!setId && !!r.id && (!quickAddMode||retainedRow(r))) || Matrix.complete(r, columns))
    })
    // An incomplete replacement must never silently detach an existing row.
    readonly property bool incompleteEdit: !!setId && rows.some(function(r) {
        return r.included && !r.id && !Matrix.complete(r, columns)
    })
    readonly property bool ready: !incompleteEdit && phase === "review" && columns.length >= 2
        && !!titleField.text.trim() && selected.length > 0
    Native.DisplayDiscovery { id: discovery }
    readonly property var resolvedScreens: {
        var screens = discovery.screens
        var data = catalogue.data
        return discovery.resolve(data.displays || {}).screens
    }
    readonly property var monitors: Matrix.visualColumns(displays, columns, resolvedScreens)
    property bool showDesktopPreview: false
    property int previewRow: 0
    readonly property var previewMembers: rows[previewRow] ? rows[previewRow].members : ({})
    readonly property bool canLinkFolder: !!folder && columns.length>=2 && monitors.length===columns.length &&
        monitors.every(function(d,i){var t=String(d.monitorTag||"").trim().toLowerCase();return !!t&&monitors.findIndex(function(m){return String(m.monitorTag||"").trim().toLowerCase()===t})===i})
    property bool linkFolder: true
    Native.WallpaperCatalogue { id: catalogue }
    Native.LibrarySourceScanner {
        id: scanner
        folders: root.phase === "scan" ? ({[root.folder]:{enabled:true,recursive:true}}) : ({})
        onChanged: Qt.callLater(root.finishScan)
    }
    Native.LibraryImageIndex {
        id: metadata
        onChanged: Qt.callLater(root.finishIndex)
    }
    property var files: []
    property bool addingArtwork: false
    property var pendingFiles: []
    function addLibraryArtwork(urls) {
        if (phase !== "review" || !urls.length) return
        addingArtwork = true
        // New companions can complete previously unmatched selections.
        // Never re-propose artwork already assigned to an included row.
        var used=Object.create(null)
        rows.forEach(function(row){if(row.included)Object.keys(row.members).forEach(function(id){
            used[catalogue.canonicalImage(row.members[id])]=true
        })})
        var seen=Object.create(null)
        pendingFiles=remaining.concat(Array.prototype.slice.call(urls)).filter(function(u){
            var key=catalogue.canonicalImage(u)
            if(!key||used[key]||seen[key])return false
            seen[key]=true;return true
        })
        if(!pendingFiles.length){addingArtwork=false;if(quickAddMode)error=qsTr("The selected wallpapers are already in this set.");return}
        phase = "index"
        metadata.request(pendingFiles)
        Qt.callLater(finishIndex)
    }
    function begin(path, id, selection) {
        folder = path
        setId = id
        engine.reloadAssignments()
        if (!catalogue.reload() || engine.assignmentError) {
            error = catalogue.error || engine.assignmentError
            return
        }
        displays = engine.centralDisplays()
        if (displays.length < 2) {
            error = qsTr("Register at least two monitors first.")
            return
        }
        snapshots = JSON.parse(JSON.stringify(catalogue.data.sets || {}))
        collectionSnapshots = JSON.parse(JSON.stringify(catalogue.data.collections || {}))
        groups = JSON.parse(JSON.stringify(catalogue.data.rotationGroups || {}))
        if (id) {
            var record = (catalogue.data.collections || {})[id]
            if (!record) { error = qsTr("This set no longer exists."); return }
            original = JSON.parse(JSON.stringify(record))
            titleField.text = original.name
            mode = original.orderMode || "shuffle"
            var refs = original.sets || []
            var order = (original.setOrder || []).filter(function(k) { return refs.indexOf(k) >= 0 })
            order = order.concat(refs.filter(function(k) { return order.indexOf(k) < 0 }))
            if (order.some(function(k) { return !snapshots[k] })) {
                error = qsTr("Missing saved scene. Reload the set before editing.")
                return
            }
            review(order.map(function(k) { return Matrix.savedRow(k, snapshots[k]) }))
        } else if (selection && selection.length) {
            var directory = Companions.directory(selection[0])
            var sameFolder = selection.every(function(u) { return Companions.directory(u) === directory })
            titleField.text = (sameFolder && directory.split("/").pop()) || qsTr("New set")
            indexFiles(selection)
        } else {
            titleField.text = path.split("/").pop() || qsTr("New set")
            phase = "scan"
        }
    }
    function finishScan() {
        if (phase !== "scan" || scanner.scanning || !scanner.status[folder]) return
        if (scanner.status[folder] !== "ready") {
            phase = "failed"
            error = qsTr("Cannot read this folder.")
            return
        }
        indexFiles(scanner.files)
    }
    function indexFiles(urls) {
        files = Array.prototype.slice.call(urls)
        phase = "index"
        metadata.request(files)
        Qt.callLater(finishIndex)
    }
    function finishIndex() {
        if (phase !== "index" || metadata.indexing) return
        var result = Matrix.folderRows(addingArtwork ? pendingFiles : files, snapshots, function(u) { return catalogue.canonicalImage(u) },
            function(urls) {
                return Companions.bulkProposals(urls, displays, snapshots,
                    function(u) { return catalogue.assignmentIds(u) }, metadata.details,
                    LibraryLayout.bestFit, function(u) { return catalogue.canonicalImage(u) })
            }, collectionSnapshots)
        if (addingArtwork) {
            if(quickAddMode){
                // A saved mapping for a different monitor layout is not a
                // valid addition to this review. Offer its artwork for manual
                // assignment rather than adding an unrelated layout.
                var incompatible=result.rows.filter(function(r){return !Matrix.complete(r,columns)})
                incompatible.forEach(function(r){
                    Object.keys(r.members).forEach(function(id){result.unmatched.push(r.members[id])})
                })
                result.rows=result.rows.filter(function(r){return Matrix.complete(r,columns)})
            }
            rows = Matrix.appendRows(rows, result.rows, function(u){return catalogue.canonicalImage(u)}, true)
            unmatched = Array.from(new Set(unmatched.concat(result.unmatched)))
            files = Array.from(new Set(files.concat(pendingFiles)))
            pendingFiles = []; addingArtwork = false; phase = "review"
            if(remaining.length)showUnmatched=true
            return
        }
        unmatched = result.unmatched
        review(result.rows)
    }
    function review(items) {
        rows = items
        previewRow = 0
        var preferred=Object.keys(groups).map(function(id){return groups[id]}).find(function(g){return g.enabled&&g.collectionId===setId})
        var ids = Matrix.initialColumns(items,displays,preferred?preferred.members:[])
        choose(ids)
        phase = "review"
        showUnmatched=remaining.length>0
        advanced = !items.length || items.some(function(r) { return !Matrix.complete(r, ids) })
        initialSignature=draftSignature()
    }
    function choose(ids) {
        columns = ids
        interval.load(Matrix.intervalFor(groups, ids))
    }
    function update(i, changes) {
        if(!rows[i]||retainedRow(rows[i]))return
        var next = rows.slice()
        next[i] = Object.assign({}, next[i], changes)
        rows = next
    }
    function addEmptyScene() {
        if(phase!=="review"||columns.length<2)return
        rows=rows.concat([{id:"",name:qsTr("Scene %1").arg(rows.length+1),members:{},included:true}])
        Qt.callLater(function(){list.positionViewAtEnd()})
    }
    QQC.Menu {
        id:sceneMenu
        objectName:"matrixSceneContextMenu"
        QQC.MenuItem {
            objectName:"matrixAddManualScene"
            text:qsTr("Add Empty Scene")
            enabled:root.phase==="review"&&root.columns.length>=2
            onTriggered:root.addEmptyScene()
        }
    }
    function openSceneMenu(source,x,y){
        if(phase!=="review")return
        list.forceActiveFocus()
        var pos=source?source.mapToItem(root,x,y):list.mapToItem(root,12,12)
        sceneMenu.popup(root,pos.x,pos.y)
    }
    function assign(i, column, url) {
        if (!rows[i] || rows[i].id) return
        var map = Object.assign({}, rows[i].members)
        if (url) map[column] = String(url)
        else delete map[column]
        update(i, {members:map})
    }
    function move(i, j) {
        if (quickAddMode || i === j || j < 0 || j >= rows.length) return
        var next = rows.slice()
        next.splice(j, 0, next.splice(i, 1)[0])
        if (previewRow === i) previewRow = j
        else if (i < previewRow && j >= previewRow) previewRow--
        else if (i > previewRow && j <= previewRow) previewRow++
        mode = "custom"
        rows = next
    }
    function recoveryRows() {
        return selected.filter(function(r){
            var prior=snapshots[r.recoveryId]
            if(!prior)return false
            var keys=Object.keys(prior.members).sort()
            return JSON.stringify(keys)===JSON.stringify(Object.keys(r.members).sort())&&keys.every(function(k){
                return catalogue.canonicalImage(prior.members[k])===catalogue.canonicalImage(r.members[k])
            })
        })
    }
    function commit(play, recoveryConfirmed) {
        if (!ready || (quickAddMode&&selected.length<=(original.sets||[]).length) || (play && !playable.length)) return
        var recoverable=recoveryRows()
        if(recoverable.length&&!recoveryConfirmed){
            recoverScenes.playAfter=play
            recoverScenes.candidates=recoverable
            recoverScenes.open()
            return
        }
        var drafts=selected.map(function(row){
            var draft=Object.assign({},row)
            if(recoveryConfirmed&&recoverable.indexOf(row)>=0){
                draft.id=row.recoveryId
                draft.adopt=true
            }
            delete draft.recoveryId
            return draft
        })
        var expected = {}
        ;(original.sets || []).forEach(function(id) { expected[id] = snapshots[id] })
        drafts.forEach(function(r) { if (r.id) expected[r.id] = snapshots[r.id] })
        var tags = {}
        columns.forEach(function(id){var row=displays.find(function(d){return d.id===id});tags[id]=row?String(row.monitorTag||"").trim():""})
        var tagValues=Object.keys(tags).map(function(id){return tags[id].toLowerCase()})
        var live=linkFolder&&canLinkFolder&&tagValues.every(function(t,i){return !!t&&tagValues.indexOf(t)===i})
        var ignored = []
        rows.filter(function(r){return !r.included&&Matrix.complete(r,columns)}).forEach(function(r){
            Object.keys(r.members).forEach(function(id){ignored.push(r.members[id])})
        })
        var key = live ? catalogue.saveMonitorMatrixFromFolder(setId, original, expected, titleField.text, columns, drafts, mode, folder, tags, ignored)
                       : catalogue.saveMonitorMatrix(setId, original, expected, titleField.text, columns, drafts, mode)
        if (!key) { error = catalogue.error; return }
        var problem = play ? Matrix.playSet(playback, groups, columns, key, interval.seconds) : ""
        saved(key, play, problem)
    }
    QQC.Dialog {
        id:recoverScenes
        objectName:"matrixRecoverScenes"
        title:playAfter?qsTr("Save and Play"):root.quickAddMode?qsTr("Add to Set"):qsTr("Save Set")
        modal:true
        anchors.centerIn:parent
        width:Math.min(root.width-24,560)
        height:Math.min(root.height-24,recoveryLabel.implicitHeight+topPadding+bottomPadding+header.height+footer.height+24)
        property bool playAfter:false
        property var candidates:[]
        readonly property var renamed:candidates.filter(function(row){
            return root.snapshots[row.recoveryId].name!==row.name
        })
        contentItem:QQC.ScrollView {
            id:recoveryScroll
            contentWidth:availableWidth
            clip:true
            QQC.Label {
                id:recoveryLabel
                objectName:"matrixRecoverySummary"
                width:recoveryScroll.availableWidth
                wrapMode:Text.WordWrap
                textFormat:Text.PlainText
                text:(recoverScenes.candidates.length===1
                    ?qsTr("Arcane found one existing scene matching this set. It will be reused to avoid duplicates.")
                    :qsTr("Arcane found %1 existing scenes matching this set. They will be reused to avoid duplicates.").arg(recoverScenes.candidates.length))+
                    (recoverScenes.renamed.length?"\n\n"+
                        (recoverScenes.renamed.length===1?qsTr("Scene name to be updated:"):qsTr("Scene names to be updated:"))+"\n"+
                        recoverScenes.renamed.map(function(row){
                            return root.snapshots[row.recoveryId].name+" → "+row.name
                        }).join("\n"):"")+"\n\n"+
                    qsTr("Reused scenes will be managed with this set. Removing their last set removes only the scene records. Your original wallpaper files will remain unchanged.")
            }
        }
        onAccepted:root.commit(playAfter,true)
        footer:QQC.DialogButtonBox {
            ArcaneButton {objectName:"matrixCancelRecovery";text:qsTr("Cancel");QQC.DialogButtonBox.buttonRole:QQC.DialogButtonBox.RejectRole}
            ArcaneButton {objectName:"matrixAdoptScenes";text:recoverScenes.title;highlighted:true;QQC.DialogButtonBox.buttonRole:QQC.DialogButtonBox.AcceptRole}
        }
    }
    Dialogs.FileDialog {
        id: picker
        property int targetRow: -1
        property string column
        nameFilters: [qsTr("Wallpapers (*.png *.jpg *.jpeg *.webp *.bmp *.avif)"), qsTr("All files (*)")]
        onAccepted: root.assign(targetRow, column, selectedFile)
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8
        RowLayout {
            QQC.Label { text: qsTr("Multi-Monitor Set"); font.pixelSize: 21; font.bold: true }
            ArcaneTextField { id: titleField; Layout.fillWidth: true; readOnly:root.quickAddMode; placeholderText: qsTr("Set Name") }
            ArcaneButton { visible:root.expertControls; text: root.showDesktopPreview ? qsTr("Hide Preview") : qsTr("Desktop Preview"); checkable: true; checked: root.showDesktopPreview; enabled: root.phase === "review"; onClicked: root.showDesktopPreview = checked }
        }
        QQC.Label {
            Layout.fillWidth: true
            elide: Text.ElideMiddle
            text: root.phase === "scan" ? qsTr("Scanning folder and subfolders…")
                : root.phase === "index" ? qsTr("Checking %1 images…").arg(root.addingArtwork?root.pendingFiles.length:root.files.length)
                : root.folder ? qsTr("%1 images including subfolders • %2").arg(root.files.length).arg(root.folder)
                : !root.setId ? qsTr("%1 selected wallpapers").arg(root.files.length)
                : root.quickAddMode?qsTr("Review new scenes and assign unmatched wallpapers. Existing scenes are preserved."):qsTr("Drag the handles to reorder. Untick to remove from this set. Edit images to make a separate copy.")
        }
        RowLayout {
            Layout.fillWidth:true
            visible:root.phase==="review"
            QQC.Label {
                Layout.fillWidth:true;wrapMode:Text.WordWrap
                text:qsTr("%1 complete scenes · %2 unmatched wallpapers · %3 selected displays").arg(root.playable.length).arg(root.remaining.length).arg(root.columns.length)
                color:root.remaining.length?Native.Appearance.colors.warning:Native.Appearance.colors.muted
            }
            ArcaneButton {
                visible:root.remaining.length>0
                text:root.showUnmatched?qsTr("Hide unmatched"):qsTr("Review unmatched")
                onClicked:root.showUnmatched=!root.showUnmatched
            }
        }
        ArcaneCheckBox {
            visible: !!root.folder && root.phase === "review"
            enabled: root.canLinkFolder
            checked: root.linkFolder && root.canLinkFolder
            text: root.canLinkFolder ? qsTr("Keep folder linked — automatically add complete new scenes")
                : qsTr("Live linking requires a distinct tag for each selected monitor")
            onToggled: root.linkFolder=checked
        }
        DesktopLayoutPreview {
            objectName: "matrixDesktopPreview"
            visible: root.showDesktopPreview && root.phase === "review"
            Layout.fillWidth: true
            Layout.preferredHeight: 140
            displays: root.monitors
            members: root.previewMembers
            heading: root.rows[root.previewRow] ? qsTr("Preview · %1").arg(root.rows[root.previewRow].name) : qsTr("Desktop layout")
        }
        Flow {
            visible: !root.quickAddMode && root.phase==="review" && root.displays.some(function(d){return root.columns.indexOf(d.id)<0})
            Layout.fillWidth: true
            Layout.preferredHeight: childrenRect.height
            QQC.Label {text:qsTr("Add Display:");color:Native.Appearance.colors.muted}
            Repeater {
                model: root.displays.filter(function(d){return root.columns.indexOf(d.id)<0})
                ArcaneCheckBox {
                    required property var modelData
                    text: modelData.label + (modelData.available ? "" : qsTr(" (offline)"))
                    checked: root.columns.indexOf(modelData.id) >= 0
                    onToggled: root.choose(checked ? root.columns.concat([modelData.id])
                        : root.columns.filter(function(k) { return k !== modelData.id }))
                }
            }
        }
        RowLayout {
            objectName:"matrixArtworkToolbar"
            Layout.fillWidth:true
            visible:root.phase==="review"
            SetArtworkButton {
                objectName:"matrixAddLibraryArtwork"
                visible:!root.quickAddMode
                text:qsTr("Add Wallpapers from Library…")
                symbol:"artwork-add"
                explanation:qsTr("Choose artwork and discover matching scenes.")
                highlighted:true
                enabled:root.phase==="review"
                onClicked:root.libraryRequested()
            }
            Item {Layout.fillWidth:true}
            DurationEditor {id:interval;visible:false}
            GalleryZoomBar {sliderName:"matrixThumbnailSize";from:72;to:640;stepSize:4;value:root.thumbnail;onMoved:root.thumbnail=Math.round(value)}
        }
        RowLayout {
            Layout.alignment:Qt.AlignHCenter
            Layout.preferredWidth:root.reviewMetrics.width
            Layout.maximumWidth:root.reviewMetrics.width
            spacing:root.cellSpacing
            Item { Layout.preferredWidth: root.rowControlsWidth;Layout.minimumWidth:root.rowControlsWidth;Layout.maximumWidth:root.rowControlsWidth }
            Repeater {
                model: root.monitors
                Item {
                    required property var modelData
                    Layout.preferredWidth: root.columnWidth(modelData)
                    Layout.minimumWidth:0;Layout.maximumWidth:root.columnWidth(modelData)
                    Layout.preferredHeight:monitorCheck.implicitHeight
                    ArcaneCheckBox {
                        id:monitorCheck
                        anchors.horizontalCenter:parent.horizontalCenter
                        width:Math.min(parent.width,implicitWidth)
                        checked:true;font.bold:true;enabled:!root.quickAddMode
                        text:modelData.label+(modelData.monitorTag?" · "+modelData.monitorTag:"")+(modelData.available?"":qsTr(" (offline)"))
                        onToggled:if(!checked)root.choose(root.columns.filter(function(k){return k!==modelData.id}))
                        QQC.ToolTip.visible:hovered;QQC.ToolTip.text:text
                    }
                }
            }
            Item { Layout.preferredWidth: root.scrollbarGutter-root.cellSpacing }
        }
        Item {
            Layout.alignment:Qt.AlignHCenter
            Layout.preferredWidth:root.reviewMetrics.width
            Layout.maximumWidth:root.reviewMetrics.width
            Layout.fillHeight:true
        ListView {
            id: list
            objectName:"matrixPreviewGallery"
            Keys.onPressed:function(event){
                if(event.key===Qt.Key_Menu||(event.key===Qt.Key_F10&&(event.modifiers&Qt.ShiftModifier))){
                    root.openSceneMenu();event.accepted=true
                }
            }
            anchors.fill:parent
            clip: true
            spacing: 6
            // Keep delegates and the scroll position when a checkbox or cell changes.
            model: root.rows.length
            ScrollTooltipGuard {id:matrixTipGuard;viewport:list}
            QQC.ScrollBar.vertical: QQC.ScrollBar {}
            delegate: Rectangle {
                id: line
                required property int index
                readonly property var modelData: root.rows[index]
                readonly property bool complete: Matrix.complete(modelData, root.columns)
                width: list.width - root.scrollbarGutter
                height: Math.max(100, root.reviewMetrics.artworkHeight + 24)
                color: "#26202f"
                radius: 6
                RowLayout {
                    anchors.fill: parent
                    spacing:root.cellSpacing
                    ColumnLayout {
                        spacing:2
                        Layout.preferredWidth: root.rowControlsWidth
                        Layout.minimumWidth: root.rowControlsWidth
                        Layout.maximumWidth: root.rowControlsWidth
                        ArcaneCheckBox {
                            id:sceneCheck
                            objectName:"matrixSceneCheck"
                            text: line.modelData.name
                            Layout.fillWidth:true
                            QQC.ToolTip.visible:hovered&&matrixTipGuard.allows(sceneCheck)&&!sceneMenu.visible
                            QQC.ToolTip.delay:600
                            QQC.ToolTip.text:line.modelData.name
                            checked: line.modelData.included
                            enabled:!root.retainedRow(line.modelData)
                            onToggled: root.update(line.index, {included:checked})
                        }
                        QQC.Label {
                            color: line.complete ? Native.Appearance.colors.success : Native.Appearance.colors.warning
                            text: (line.index+1)+" · "+(!line.complete ? (line.modelData.id ? qsTr("Other layout") : qsTr("Incomplete")) : line.modelData.id ? qsTr("Saved") : qsTr("Editable"))
                        }
                        RowLayout {
                            ArcaneToolButton {
                                id:scenePreviewButton
                                icon.name:"view-preview"
                                Accessible.name:qsTr("Preview Scene")
                                QQC.ToolTip.visible:hovered&&matrixTipGuard.allows(scenePreviewButton)&&!sceneMenu.visible
                                QQC.ToolTip.delay:600
                                QQC.ToolTip.text:qsTr("Preview Scene")
                                checkable: true
                                checked: root.showDesktopPreview && root.previewRow === line.index
                                onClicked: { root.previewRow = line.index; root.showDesktopPreview = true }
                            }
                            ArcaneToolButton {
                                text: "↕";visible:!root.quickAddMode
                                Accessible.name: qsTr("Drag to Reorder")
                                MatrixDrag { rowNumber: line.index }
                            }
                            ArcaneToolButton {
                                id:sceneEditButton
                                visible: !!line.modelData.id&&!root.quickAddMode
                                icon.name:"document-edit"
                                Accessible.name:qsTr("Edit Images")
                                enabled: line.complete
                                onClicked: root.update(line.index, {id:"",included:true})
                                QQC.ToolTip.visible:hovered&&matrixTipGuard.allows(sceneEditButton)&&!sceneMenu.visible
                                QQC.ToolTip.delay:600
                                QQC.ToolTip.text: qsTr("Edit images — makes a separate copy so other sets keep the original.")
                            }
                        }
                    }
                    Repeater {
                        model: root.monitors
                        delegate: Rectangle {
                            id: cell
                            objectName:"matrixCell_"+line.index+"_"+modelData.id
                            required property var modelData
                            readonly property string url: line.modelData.members[modelData.id] || ""
                            Layout.preferredWidth: root.columnWidth(modelData)
                            Layout.minimumWidth: 0
                            Layout.maximumWidth: root.columnWidth(modelData)
                            Layout.fillHeight: true
                            color: drop.containsDrag ? "#604379" : Native.Appearance.colors.background
                            opacity: line.modelData.included ? 1 : 0.5
                            ArcanePreview {
                                anchors.fill: parent
                                anchors.bottomMargin: 24
                                originalSource: cell.url
                                showUnavailable:true
                                ArtworkHoverDetails {
                                    objectName:"assignedArtworkHover"
                                    anchors.fill:parent;artworkUrl:cell.url;engine:root.engine
                                    hoverSource:sceneContextArea;hoverSourceActive:sceneContextArea.hoverActive
                                    hoverPosition:sceneContextArea.hoverPosition;hoverRevision:list.contentY
                                    detailsFor:root.artworkDetailsFor
                                    extraMetadata:metadata.details[cell.url]||{}
                                    scrollGuard:matrixTipGuard;suspended:list.moving||cellDrag.pressed||drop.containsDrag||sceneMenu.visible
                                }
                                // Keep the existing decode bound at small zoom; increase it only for large review.
                                previewEdge:root.thumbnail<=280?1024:2048
                                asynchronous: true
                                fillMode: Image.PreserveAspectFit
                            }
                            QQC.Label {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideMiddle
                                text: cell.url ? root.engine.filenameFor(cell.url) : line.modelData.id ? "—" : qsTr("Choose image…")
                            }
                            // Saved artwork selects the entire scene. Editable cells
                            // retain their existing image picker and drag behaviour.
                            MouseArea {
                                anchors.fill:parent
                                enabled:!!line.modelData.id&&!root.retainedRow(line.modelData)
                                acceptedButtons:Qt.LeftButton
                                onClicked:function(mouse){
                                    if(mouse.button===Qt.LeftButton)
                                        root.update(line.index,{included:!line.modelData.included})
                                }
                            }
                            MatrixDrag {
                                id:cellDrag
                                enabled: !line.modelData.id
                                rowNumber: line.index
                                columnId: cell.modelData.id
                                onClicked: {
                                    picker.targetRow = line.index
                                    picker.column = cell.modelData.id
                                    picker.open()
                                }
                            }
                            DropArea {
                                id: drop
                                anchors.fill: parent
                                keys: ["matrixCell","unmatchedImage"]
                                enabled: !line.modelData.id
                                onDropped: function(event) {
                                    if (event.source.imageUrl) {
                                        Qt.callLater(root.assign, line.index, cell.modelData.id, event.source.imageUrl)
                                        return
                                    }
                                    var next = Matrix.swap(root.rows, event.source.rowNumber, event.source.columnId, line.index, cell.modelData.id)
                                    Qt.callLater(function() { root.rows = next })
                                }
                            }
                        }
                    }
                }
                DropArea {
                    anchors.fill: parent
                    keys: ["matrixRow"]
                    enabled:!root.quickAddMode
                    onDropped: function(event) { Qt.callLater(root.move, event.source.rowNumber, line.index) }
                }
            }
            QQC.Label {
                anchors.centerIn: parent
                width:Math.max(1,parent.width-24)
                horizontalAlignment:Text.AlignHCenter;wrapMode:Text.WordWrap
                visible: !list.count && root.phase === "review"
                text: qsTr("No complete automatic matches. Right-click here and choose Add Empty Scene, then assign images to the displays.")
            }
        }
        SceneContextArea {
            id:sceneContextArea;objectName:"matrixSceneContextArea";anchors.fill:parent
            readonly property bool hoverActive:sceneHover.hovered
            readonly property point hoverPosition:sceneHover.point.position
            HoverHandler {id:sceneHover;blocking:false;acceptedDevices:PointerDevice.Mouse|PointerDevice.TouchPad}
        }
        GalleryZoomWheel {
            anchors.fill:parent
            onZoomRequested:function(steps){root.thumbnail=Math.max(72,Math.min(640,Math.round(root.thumbnail+16*steps)))}
        }
        }
        QQC.Label {
            visible:root.showUnmatched&&root.remaining.length>0
            Layout.fillWidth:true;wrapMode:Text.WordWrap
            text:qsTr("Unmatched wallpapers — drag into an editable scene, or right-click to add an empty scene. Nothing is paired without sufficient evidence.")
            color:Native.Appearance.colors.muted
        }
        Item {
            visible:root.showUnmatched&&tray.count>0
            Layout.fillWidth:true
            Layout.preferredHeight:Math.min(180,Math.max(112,root.height*0.18))
            ListView {
                id: tray
                objectName:"matrixUnmatchedTray"
                anchors.fill:parent
                orientation: ListView.Horizontal
                clip: true
                spacing: 6
                model: []
                // The array model is rebuilt as candidates are assigned. Preserve
                // the relative scroll offset, clamping it to the new content.
                property bool readyForCandidates:false
                property real pendingOffset:0
                function clampOffset(offset){
                    contentX=originX+Math.max(0,Math.min(offset,contentWidth-width))
                }
                function scrollByWheel(delta){
                    restoreTrayOffset.stop()
                    cancelFlick()
                    clampOffset(contentX-originX-delta)
                }
                function replaceCandidates(urls){
                    if(!restoreTrayOffset.running)pendingOffset=count>0?contentX-originX:0
                    model=urls
                    restoreTrayOffset.restart()
                }
                // The timer belongs to the editor and is cancelled on destruction.
                Timer {
                    id:restoreTrayOffset
                    interval:0
                    onTriggered:{tray.forceLayout();tray.clampOffset(tray.pendingOffset)}
                }
                Component.onCompleted:{readyForCandidates=true;replaceCandidates(root.remaining)}
                ScrollTooltipGuard {id:trayTipGuard;viewport:tray}
                QQC.ScrollBar.horizontal: QQC.ScrollBar {objectName:"matrixUnmatchedScrollbar";policy:QQC.ScrollBar.AsNeeded}
                delegate: Item {
                    id: candidate
                    required property string modelData
                    required property int index
                    width: Math.max(160,tray.height*1.65)
                    height: Math.max(98,tray.height-14)
                    ArcanePreview {
                        width: parent.width
                        height: parent.height-24
                        originalSource: candidate.modelData
                        previewEdge:256
                        asynchronous: true
                        fillMode: Image.PreserveAspectFit
                        ArtworkHoverDetails {
                            anchors.fill:parent;artworkUrl:candidate.modelData;engine:root.engine
                            detailsFor:root.artworkDetailsFor
                            extraMetadata:metadata.details[candidate.modelData]||{}
                            scrollGuard:trayTipGuard;suspended:tray.moving||candidateDrag.pressed||sceneMenu.visible
                        }
                    }
                    QQC.Label {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        elide: Text.ElideMiddle
                        text: root.engine.filenameFor(candidate.modelData)
                    }
                    MatrixDrag {
                        id:candidateDrag
                        rowNumber: candidate.index
                        imageUrl: candidate.modelData
                        hoverEnabled: true
                    }
                }
            }
            SceneContextArea {
                objectName:"matrixUnmatchedContextArea"
                anchors.fill:parent
                wheelTarget:tray
            }
        }
        QQC.Label {
            visible: !!root.error
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            color: Native.Appearance.colors.danger
            text: root.error
        }
        QQC.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            visible:root.incompleteEdit||root.selected.length<root.rows.length||root.columns.length<2
            color:Native.Appearance.colors.warning
            text:root.columns.length<2?qsTr("Choose at least two displays."):root.incompleteEdit?qsTr("Complete or untick each edited scene before saving."):qsTr("Unchecked and incomplete scenes will not be included.")
        }
        RowLayout {
            id:matrixFooter
            Layout.fillWidth:true
            QQC.Label {
                visible:root.phase==="review"&&!root.quickAddMode
                text:qsTr("Display Order");color:Native.Appearance.colors.muted
            }
            DisplayOrderButtons {
                objectName:"matrixOrderMode"
                visible:root.phase==="review"&&!root.quickAddMode
                Layout.preferredWidth:implicitWidth;Layout.minimumWidth:0
                Layout.minimumHeight:implicitHeight;Layout.preferredHeight:implicitHeight
                mode:root.mode
                enabled:root.phase==="review"&&!root.quickAddMode&&root.playable.length>=2
                onModeRequested:function(mode){root.mode=mode}
            }
            Item { Layout.fillWidth: true }
            ArcaneButton { text: root.dirty?qsTr("Cancel"):qsTr("Close"); onClicked: root.cancelled() }
            ArcaneButton { objectName:"matrixSave";text:root.quickAddMode?qsTr("Add to Set"):root.playing?qsTr("Save Changes"):qsTr("Save");visible:root.dirty;enabled:root.ready&&(!root.quickAddMode||root.selected.length>(root.original.sets||[]).length);highlighted:root.playing;onClicked:root.commit(false) }
            ArcaneButton {
                objectName: "matrixPlay"
                text: qsTr("Save and Play")
                visible:!root.quickAddMode&&root.dirty&&!root.playing
                icon.name: "media-playback-start"
                highlighted: true
                enabled: root.ready && root.playable.length > 0
                onClicked: root.commit(true)
                QQC.ToolTip.visible: hovered
                QQC.ToolTip.text: qsTr("Save this set and start synchronised playback")
            }
        }
    }
    // Context menu overlay: restrict both the press and the completed click
    // to the right button. Other inputs pass to the controls and artwork below.
    component SceneContextArea: MouseArea {
        id:area
        z:2
        enabled:root.phase==="review"
        acceptedButtons:Qt.RightButton
        property var wheelTarget:null
        scrollGestureEnabled:!!wheelTarget
        onPressed:function(mouse){if(mouse.button!==Qt.RightButton)mouse.accepted=false}
        onWheel:function(event){
            if(!wheelTarget||wheelTarget.contentWidth<=wheelTarget.width){event.accepted=false;return}
            var pixels=event.pixelDelta.x||event.pixelDelta.y
            var angle=event.angleDelta.x||event.angleDelta.y
            var delta=pixels||angle/120*80
            if(!delta){event.accepted=false;return}
            wheelTarget.scrollByWheel(delta)
            event.accepted=true
        }
        onClicked:function(mouse){
            if(mouse.button===Qt.RightButton)
                root.openSceneMenu(area,mouse.x,mouse.y)
        }
    }
    component MatrixDrag: MouseArea {
        id: handle
        required property int rowNumber
        property string columnId: ""
        property string imageUrl: ""
        anchors.fill: parent
        cursorShape: Qt.OpenHandCursor
        drag.target: ghost
        preventStealing: true
        onPressed: function(mouse) {
            var p = mapToItem(root, mouse.x, mouse.y)
            ghost.x = p.x
            ghost.y = p.y
        }
        onReleased: if (ghost.Drag.active) ghost.Drag.drop()
        Rectangle {
            id: ghost
            parent: root
            width: 32
            height: 32
            z: 10
            radius: 6
            color: "#aa82cc"
            visible: handle.drag.active
            Drag.active: handle.drag.active
            Drag.source: handle
            Drag.keys: [handle.imageUrl ? "unmatchedImage" : handle.columnId ? "matrixCell" : "matrixRow"]
            QQC.Label { anchors.centerIn: parent; text: handle.rowNumber + 1 }
        }
    }
}
