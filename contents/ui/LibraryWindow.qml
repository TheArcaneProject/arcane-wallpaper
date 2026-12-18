import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import Arcane.Wallpaper.Native 1.0 as Native
import "wallpaperAssignments.js" as Assignments
import "libraryLayout.js" as LibraryLayout
import "companionDiscovery.js" as Companions
import "librarySelection.js" as Selection
import "firstRun.js" as FirstRun
import "setWorkspace.js" as SetWorkspace
import "collectionSequence.js" as Sequence
import "artworkDetails.js" as ArtworkDetails
Window {
        id: library; title: library.expertControls ? qsTr("Arcane Wallpaper Engine (Expert Mode)") : qsTr("Arcane Wallpaper Engine"); width: 1180; height: 780; minimumWidth: 700; minimumHeight: 580; color:Native.Appearance.colors.background
        SystemPalette { id: systemPalette }
        property var engine
        property var dashboard
        property var setupWizard:null
        property bool setupSuccessNotice:false
        Timer {id:setupNoticeTimer;interval:4500;onTriggered:library.setupSuccessNotice=false}
        Native.WindowIdentity {id:windowIdentity}
        Component.onCompleted:{windowIdentity.apply(library,Qt.resolvedUrl("icons/arcane-wallpaper-128.png"));Native.Appearance.setLegacyTheme(!!engine&&engine.nightshade)}
        Connections {target:library.engine;ignoreUnknownSignals:true;function onNightshadeChanged(){Native.Appearance.setLegacyTheme(!!library.engine&&library.engine.nightshade)}}
        function openImagePreview(url) {
            if(!url)return
            imagePreview.urls=visibleImages().slice()
            if(imagePreview.urls.indexOf(url)<0)imagePreview.urls=[url]
            imagePreview.position=imagePreview.urls.indexOf(url)
            imagePreview.zoom=1
            imagePreview.previewDisplay=""
            viewport.resetPan()
            imagePreview.open()
        }
        QQC.Popup {
            id:imagePreview;objectName:"libraryImagePreview";parent:library.contentItem
            anchors.centerIn:parent;width:Math.max(1,parent.width-32);height:Math.max(1,parent.height-32)
            modal:true;focus:true;padding:12;closePolicy:QQC.Popup.CloseOnEscape
            property var urls:[]
            property int position:0
            property real zoom:1
            property bool showInfo:false
            property string previewDisplay:""
            readonly property var displayChoices:[{id:"",label:qsTr("Fit Original Image")}].concat(library.displayRows.filter(function(d){return d.available&&d.width>0&&d.height>0}))
            readonly property var targetDisplay:displayChoices.find(function(d){return d.id===imagePreview.previewDisplay})||displayChoices[0]
            readonly property bool cropPreview:previewDisplay!==""&&!!targetDisplay.id
            readonly property string url:urls[position]||""
            function fitImage(){previewDisplay="";zoom=1;viewport.resetPan()}
            function move(delta){
                var next=position+delta
                if(next>=0&&next<urls.length){position=next;zoom=1;viewport.resetPan()}
            }
            Shortcut {
                sequence:"F"
                enabled:imagePreview.visible
                context:Qt.WindowShortcut
                onActivated:imagePreview.fitImage()
            }
            background:Rectangle {color:Native.Appearance.colors.background;radius:10;border.color:library.accent}
            contentItem:FocusScope {
                focus:true
                Keys.onLeftPressed:imagePreview.move(-1)
                Keys.onRightPressed:imagePreview.move(1)
                Keys.onEscapePressed:imagePreview.close()
                ColumnLayout {
                    anchors.fill:parent;spacing:8
                    RowLayout {
                        Layout.fillWidth:true
                        QQC.Label {text:imagePreview.url?engine.filenameFor(imagePreview.url):"";font.bold:true;elide:Text.ElideMiddle;Layout.fillWidth:true;color:Native.Appearance.colors.text}
                        QQC.Label {text:(imagePreview.position+1)+" / "+imagePreview.urls.length;color:library.muted}
                        ArcaneToolButton {text:qsTr("Info");checkable:true;checked:imagePreview.showInfo;onClicked:imagePreview.showInfo=checked}
                        ArcaneToolButton {text:qsTr("Close");icon.name:"window-close";onClicked:imagePreview.close()}
                    }
                    RowLayout {
                        Layout.fillWidth:true;Layout.fillHeight:true
                        ImagePreviewCanvas {
                            id:viewport
                            Layout.fillWidth:true;Layout.fillHeight:true
                            imageUrl:imagePreview.visible?imagePreview.url:""
                            zoom:imagePreview.zoom
                            onZoomRequested:function(value){imagePreview.zoom=value}
                            cropMode:imagePreview.cropPreview
                            targetWidth:imagePreview.targetDisplay.width||16
                            targetHeight:imagePreview.targetDisplay.height||9
                        }
                        QQC.ScrollView {
                            visible:imagePreview.showInfo;Layout.preferredWidth:Math.min(240,imagePreview.width*0.3);Layout.fillHeight:true
                            contentWidth:availableWidth
                            ColumnLayout {
                                width:parent.width
                                Repeater {
                                    model:imagePreview.showInfo&&imagePreview.url?library.imageTooltip(imagePreview.url).rows:[]
                                    delegate:ColumnLayout {
                                        required property var modelData
                                        Layout.fillWidth:true
                                        QQC.Label {text:modelData.label;color:library.muted;Layout.fillWidth:true}
                                        QQC.Label {text:modelData.value;wrapMode:Text.WrapAnywhere;Layout.fillWidth:true;color:Native.Appearance.colors.text}
                                    }
                                }
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth:true
                        visible:imagePreview.displayChoices.length>1
                        QQC.Label {text:qsTr("Preview on Display");color:library.muted}
                        ArcaneComboBox {
                            model:imagePreview.displayChoices;textRole:"label";valueRole:"id"
                            currentIndex:Math.max(0,imagePreview.displayChoices.findIndex(function(d){return d.id===imagePreview.previewDisplay}))
                            Layout.preferredWidth:180
                            onActivated:{imagePreview.previewDisplay=currentValue;viewport.resetPan()}
                        }
                        QQC.Label {visible:imagePreview.cropPreview;text:qsTr("Illustrative fill crop — does not change your wallpaper.");color:library.muted;Layout.fillWidth:true;elide:Text.ElideRight}
                        Item {Layout.fillWidth:true}
                    }
                    RowLayout {
                        Layout.fillWidth:true
                        ArcaneButton {text:qsTr("Previous");icon.name:"go-previous";enabled:imagePreview.position>0;onClicked:imagePreview.move(-1)}
                        ArcaneButton {text:qsTr("Next");icon.name:"go-next";enabled:imagePreview.position+1<imagePreview.urls.length;onClicked:imagePreview.move(1)}
                        QQC.Label {visible:!imagePreview.cropPreview;text:qsTr("Ctrl + scroll to zoom · Drag to pan");color:library.muted;Layout.fillWidth:true;elide:Text.ElideRight}
                        Item {Layout.fillWidth:true}
                        QQC.Label {text:qsTr("Zoom");color:library.muted;visible:!imagePreview.cropPreview}
                        ArcaneSlider {visible:!imagePreview.cropPreview;from:1;to:4;stepSize:0.1;value:imagePreview.zoom;Layout.preferredWidth:110;onMoved:imagePreview.zoom=value;Accessible.name:qsTr("Preview Zoom")}
                        ArcaneButton {visible:!imagePreview.cropPreview;text:qsTr("Fit");onClicked:imagePreview.fitImage();QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("Fit to Window (F)")}
                        ArcaneToolButton {text:qsTr("Open Externally");icon.name:"document-open";onClicked:Qt.openUrlExternally(imagePreview.url)}
                    }
                }
            }
            onClosed:grid.forceActiveFocus()
        }
        Native.WallpaperCatalogue {id:setupStatus}
        readonly property bool expertControls:!!setupStatus.data.expertControls
        QQC.Dialog {
            id:advancedPreferences;objectName:"advancedPreferences";parent:library.contentItem;anchors.centerIn:parent;modal:true
            title:qsTr("Settings");width:Math.min(library.width-32,480)
            property string problem:""
            onOpened:{setupStatus.reload();problem=""}
            contentItem:ColumnLayout {
                spacing:10
                ArcaneCheckBox {objectName:"expertControlsPreference";text:qsTr("Enable Expert Controls");checked:library.expertControls;onToggled:{if(!setupStatus.saveExpertControls(checked)){advancedPreferences.problem=setupStatus.error;checked=library.expertControls}else if(!checked&&library.pageIndex===2)library.navigate(1)}}
                QQC.Label {text:qsTr("Expose standalone scene administration and additional playback controls. Your wallpaper configuration is unchanged.");Layout.fillWidth:true;wrapMode:Text.WordWrap;color:library.muted}
                ArcaneCheckBox {objectName:"followDisplayPreference";visible:engine.sourceMode===0;text:qsTr("Follow Window’s Display");checked:setupStatus.data.followWindowDisplay!==false;onToggled:{var error=engine.saveFollowWindowDisplay(checked);setupStatus.reload();if(error){advancedPreferences.problem=error;checked=setupStatus.data.followWindowDisplay!==false}else if(playbackLoader.item){playbackLoader.item.followDisplay=checked;if(checked)playbackLoader.item.followWindow()}}}
                QQC.Label {visible:engine.sourceMode===0;text:qsTr("Automatically show the playback session for the monitor containing this window. This does not change your wallpapers.");Layout.fillWidth:true;wrapMode:Text.WordWrap;color:library.muted}
                ArcaneButton {objectName:"settingsSetupWizard";visible:engine.sourceMode===0;text:qsTr("Setup Wizard");Layout.fillWidth:true;onClicked:{advancedPreferences.close();library.openSetupWizard()}}
                QQC.Label {text:qsTr("Persistent Preview Cache");font.bold:true;color:Native.Appearance.colors.text}
                RowLayout {
                    Layout.fillWidth:true
                    QQC.Label {text:qsTr("Disk Budget (MiB)");Layout.fillWidth:true}
                    QQC.SpinBox {objectName:"previewCacheBudget";from:128;to:16384;stepSize:128;editable:true;value:Native.PreviewCache.budgetMiB;onValueModified:Native.PreviewCache.budgetMiB=value}
                }
                QQC.Label {text:qsTr("Prepared previews are shared across tabs and retained between sessions. Original wallpapers are never modified.");Layout.fillWidth:true;wrapMode:Text.WordWrap;color:library.muted}
                QQC.Label {visible:!!advancedPreferences.problem;text:advancedPreferences.problem;Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.danger}
                ArcaneButton {text:qsTr("Done");Layout.alignment:Qt.AlignRight;onClicked:advancedPreferences.close()}
            }
        }
        readonly property bool setupOffered:FirstRun.offerSetup(setupStatus.data,setupStatus.error,engine&&engine.sourceMode===0)
        function dismissSetupInvitation(){
            if(!setupStatus.dismissSetupInvitation()){actionError=true;actionNotice=setupStatus.error}
        }
        function checkManualSetup(){
            if(setupOffered&&engine&&FirstRun.configured(engine.centralDisplays()))dismissSetupInvitation()
        }
        // Only poll during first run; normal playback never incurs this work.
        Timer {
            interval:1000;repeat:true;running:library.visible&&library.setupOffered
            onTriggered:library.checkManualSetup()
        }
        Connections {
            target:library.setupWizard
            function onClosed(){
                setupStatus.reload();library.refresh()
                var closedWizard=library.setupWizard
                Qt.callLater(function(){
                    if(closedWizard&&library.setupWizard===closedWizard&&!closedWizard.visible){
                        library.setupWizard=null;closedWizard.destroy()
                    }
                })
            }
            function onDestinationRequested(pageIndex){library.navigate(0);library.setupSuccessNotice=true;setupNoticeTimer.restart()}
        }
        function openSetupWizard(){
            if(!setupWizard){
                var component=Qt.createComponent(Qt.resolvedUrl("SetupWizard.qml"),Component.PreferSynchronous)
                if(component.status===Component.Ready)setupWizard=component.createObject(library.contentItem,{engine:library.engine,parent:library.contentItem})
                if(!setupWizard){actionNotice=qsTr("Setup Wizard could not be loaded.");actionError=true;console.warn("Arcane setup: "+component.errorString());component.destroy();return}
                component.destroy()
            }
            setupWizard.openDraft()
        }
        onVisibleChanged: if (visible) {setupStatus.reload();engine.reloadAssignments();loadPreferences();refresh();checkManualSetup()}
        // Check every loaded editor, not just the currently visible tab.
        property string closingDraft:""
        function nextClosingDraft(){
            var quick=quickMatrixLoader.item
            if(quickMatrixDialog.visible&&quick&&(quick.dirty||quick.phase!=="review"))return "quick"
            if(collectionsLoader.item&&collectionsLoader.item.hasUnsavedSet)return "collection"
            if(setsLoader.item&&setsLoader.item.hasUnsavedSet)return "scene"
            return ""
        }
        readonly property bool canSaveClosingDraft:closingDraft==="quick"
            ? !!quickMatrixLoader.item&&quickMatrixLoader.item.ready&&quickMatrixLoader.item.selected.length>(quickMatrixLoader.item.original.sets||[]).length
            : closingDraft==="collection"?!!collectionsLoader.item&&collectionsLoader.item.canSaveUnsavedSet
            : closingDraft==="scene"?!!setsLoader.item&&setsLoader.item.canSaveUnsavedSet:false
        function resolveWindowClose(choice){
            var target=closingDraft
            if(!target)return
            if(choice==="cancel"){
                closingDraft="";closeSetPrompt.close();return
            }
            if(choice==="save"&&!canSaveClosingDraft)return
            closeSetPrompt.close();closingDraft=""
            var ok=true
            if(target==="quick"){
                if(choice==="save"){
                    quickMatrixLoader.item.commit(false)
                    ok=!quickMatrixDialog.visible
                }else quickMatrixDialog.close()
            }else{
                var editor=target==="collection"?collectionsLoader.item:setsLoader.item
                if(choice==="save")ok=editor.saveUnsavedSet()
                else editor.discardUnsavedSet()
            }
            // A failed save leaves the draft open and exposes its error.
            if(!ok){
                if(target!=="quick")navigate(target==="collection"?1:2)
                return
            }
            Qt.callLater(function(){library.close()})
        }
        onClosing:function(event){
            var target=nextClosingDraft()
            if(target){
                event.accepted=false
                if(!closeSetPrompt.visible){
                    closingDraft=target
                    closeSetPrompt.open()
                }
                return
            }
            if(libraryPickMode)finishSetLibrarySelection(false,"",true)
            clearTemporarySelection()
        }
        QQC.Dialog {
            id:closeSetPrompt
            objectName:"closeUnsavedSetPrompt"
            parent:library.contentItem;anchors.centerIn:parent
            modal:true;closePolicy:QQC.Popup.CloseOnEscape
            width:Math.min(library.width-24,470)
            title:qsTr("Unsaved Changes")
            onRejected:library.closingDraft=""
            contentItem:ColumnLayout {
                spacing:12
                QQC.Label {
                    Layout.fillWidth:true;wrapMode:Text.WordWrap
                    text:library.closingDraft==="scene"?qsTr("Save the changes to your scene before closing Arcane Wallpaper Engine?"):
                        library.closingDraft==="quick"?qsTr("Save the new scenes before closing Arcane Wallpaper Engine?"):
                        qsTr("Save the changes to your set before closing Arcane Wallpaper Engine?")
                }
                RowLayout {
                    Layout.fillWidth:true
                    Item {Layout.fillWidth:true}
                    ArcaneButton {objectName:"cancelWindowClose";text:qsTr("Cancel");onClicked:library.resolveWindowClose("cancel")}
                    ArcaneButton {objectName:"discardWindowClose";text:qsTr("Discard");onClicked:library.resolveWindowClose("discard")}
                    ArcaneButton {objectName:"saveWindowClose";text:qsTr("Save");highlighted:true;enabled:library.canSaveClosingDraft;onClicked:library.resolveWindowClose("save")}
                }
            }
        }
        function clearTemporarySelection(){
            contextClick.cancelDrag()
            dragBase=[]
            setSelection([],"")
        }
        property var entries: []
        property string selectionAnchor:""
        property int sidebarWidth:260
        readonly property int effectiveSidebarWidth:Math.min(sidebarWidth,Math.max(140,library.width-310))
        property var sourceRoots:[]
        function folderLabel(path) {
            if(typeof path!=="string"||!path.length)return ""
            var relative=LibraryLayout.relativeFolder(path,sourceRoots)
            if(relative===path)return path
            if(sourceRoots.length>1) {
                var root=sourceRoots.filter(function(r){return path===r || path.indexOf(r==="/"?"/":r+"/")===0}).sort(function(a,b){return b.length-a.length})[0]
                return (root.split("/").pop()||"/")+(relative==="."?"":"/"+relative)
            }
            return relative==="."?(path.split("/").pop()||"/"):relative
        }
        function visibleImages(){return Selection.visibleOrder(layoutRows)}
        function selectRange(url,add) {
            var order=visibleImages()
            if(order.indexOf(selectionAnchor)<0)selectionAnchor=url
            setSelection(Selection.range(marked,order,selectionAnchor,url,add),url,true)
        }
        property var dragBase:[]
        function selectRectangle(rect,add){
            var tiles=[]
            grid.visibleArtwork().forEach(function(item){
                var x=item.itemX-grid.contentX,y=item.itemY-grid.contentY
                if(x>=grid.width||x+item.itemWidth<=0)return
                var left=Math.max(0,x),top=Math.max(0,y)
                tiles.push({url:item.artworkUrl,x:left,y:top,
                    width:Math.min(grid.width,x+item.itemWidth)-left,
                    height:Math.min(grid.height,y+item.itemHeight)-top})
            })
            var chosen=Selection.rectangleSelection(tiles,rect,dragBase,add)
            if(JSON.stringify(chosen)!==JSON.stringify(marked))setSelection(chosen,selected)
        }
        function selectVisible() {
            var order=visibleImages()
            if(libraryPickMode){var next=marked.slice();order.forEach(function(u){if(next.indexOf(u)<0)next.push(u)});setSelection(next,order[0]||selected)}
            else setSelection(order,order[0]||"")
        }
        property var baseEntries: []
        property var navigationGroups: []
        property var closedFolderBranches:[]
        readonly property var sidebarGroups:navigationMode===1?LibraryLayout.folderTreeRows(navigationGroups,sourceRoots,closedFolderBranches):navigationGroups
        function toggleFolderBranch(key){closedFolderBranches=closedFolderBranches.indexOf(key)>=0?closedFolderBranches.filter(function(k){return k!==key}):closedFolderBranches.concat([key])}
        property var navigationKey: null
        readonly property var imageMetadata: engine ? engine.libraryImageMetadata : ({})
        readonly property int unavailableSourceCount:{
            var endpoint=engine&&engine.sourceMode===0?engine.displayEndpoint:null
            var statuses=endpoint&&endpoint.managedLibrary&&endpoint.sourceScanner?endpoint.sourceScanner.status||{}:{}
            return Object.keys(statuses).filter(function(path){return statuses[path]==="unavailable"}).length
        }
        onImageMetadataChanged: if(visible)requestBackgroundRefresh()
        function ratioFor(url) {
            var m=imageMetadata[url] || {}
            return LibraryLayout.ratioCategory(m.width,m.height)
        }
        function imageTooltip(url,extra) {
            return ArtworkDetails.describe(engine,url,extra,{
                metadata:imageMetadata,displays:displayRows,
                showing:displayNames(url),relation:relationText(relationFor(url)),
                sets:knownSets,folder:folderLabel(LibraryLayout.folder(url))
            })
        }
        property bool sidebarOpen: true
        function toggleSidebar() {
            sidebarOpen=!sidebarOpen
            var error=engine.saveLibrarySidebarOpen(sidebarOpen)
            if(error){actionNotice=error;actionError=true}
        }
        function folderDepthColour(depth,selected) {
            if(selected)return Native.Appearance.colors.text
            var p=Native.Appearance.colors
            var a=p.accentText,b=p.muted,t=Math.min(1,Math.max(0,depth)/3)
            return Qt.rgba(a.r+(b.r-a.r)*t,a.g+(b.g-a.g)*t,a.b+(b.b-a.b)*t,1)
        }
        property color accent:Native.Appearance.colors.accent
        property color panel:Native.Appearance.colors.panel
        property color muted: Native.Appearance.colors.muted
        readonly property int navigationMode: engine && engine.sourceMode===0 && grouping ? grouping.currentIndex : 0
        function chooseGroup(key) {navigationKey=key;applyNavigation();grid.positionViewAtBeginning()}
        function applyNavigation() {
            if(!engine || !grouping)return
            var next=LibraryLayout.navigationFilter(baseEntries,navigationMode,navigationKey,usage,function(u){return engine.assignmentLabel(u)},function(u){return library.ratioFor(u)})
            if(JSON.stringify(entries)!==JSON.stringify(next))entries=next
            // Preserve explicit selection across categories.
            rebuildRows()
        }
        property var usage: ({})
        property var collapsed: []
        function browseSource(path,urls){
            navigate(0)
            grouping.currentIndex=1
            navigationKey=path;collapsed=[]
            closedFolderBranches=closedFolderBranches.filter(function(k){return k!==path})
            search.text="";filter.currentIndex=0;thisDisplay.checked=false
            preferencesChanged()
            refresh();grid.positionViewAtBeginning()
        }
        Native.MenuBridge {id:fileManagerBridge}
        function collapseAll(){
            var keys=navigationGroups.map(function(g){return g.key})
            collapsed=collapsed.concat(keys.filter(function(k){return collapsed.indexOf(k)<0}))
            rebuildRows()
        }
        function expandAll(){collapsed=[];rebuildRows()}
        property bool showTileUsage:false
        property bool showTileDetails:false
        property bool loadingPreferences: false
        property real appliedThumbnailWidth:240
        readonly property var thumbnailMetrics: LibraryLayout.thumbnailMetrics(Math.max(1,grid.width-12),appliedThumbnailWidth)
        function queueThumbnailZoom(){
            if(loadingPreferences){appliedThumbnailWidth=thumbnail.value;return}
            if(!zoomFrame.running)zoomFrame.start()
        }
        Timer {id:zoomFrame;interval:16;onTriggered:library.appliedThumbnailWidth=thumbnail.value}
        property int columns: thumbnailMetrics.columns
        property real tileWidth: thumbnailMetrics.width
        property real tileHeight: showTileDetails?thumbnailMetrics.height:Math.ceil(tileWidth*0.57+(showTileUsage?48:32))
        readonly property bool compactTiles: tileWidth<150
        readonly property bool mediumTiles: tileWidth>=150 && tileWidth<220
        // A single tier for the whole Library. Update after zoom settles,
        // never on every slider tick. Physical pixels account for HiDPI.
        property int galleryPreviewEdge:512
        readonly property real galleryPixelRatio:Screen.devicePixelRatio
        function settleGalleryPreviewTier(){
            galleryPreviewEdge=LibraryLayout.galleryPreviewEdge(tileWidth,galleryPixelRatio,galleryPreviewEdge)
        }
        onTileWidthChanged:previewTierTimer.restart()
        onGalleryPixelRatioChanged:previewTierTimer.restart()
        Timer {id:previewTierTimer;interval:350;onTriggered:library.settleGalleryPreviewTier()}
        readonly property bool detailedTileCaptions:showTileDetails&&!compactTiles&&!mediumTiles
        readonly property var markedLookup:{
            var out=Object.create(null)
            marked.forEach(function(url){out[url]=true})
            return out
        }
        readonly property var displayNameLookup:{
            var out=Object.create(null)
            displayRows.forEach(function(row){
                if(row.current)out[row.current]=(out[row.current]?out[row.current]+", ":"")+row.label
            })
            return out
        }
        readonly property var relatedLookup:{
            var out=Object.create(null)
            related.urls.forEach(function(url){out[Companions.key(url)]=true})
            return out
        }
        readonly property var eligibleTileLookup:{
            var out=Object.create(null)
            // Do not ask the engine for an entire eligible list per tile.
            if(detailedTileCaptions&&engine)engine.eligible().forEach(function(url){out[url]=true})
            return out
        }
        property var layoutRows: []
        property var sortedSections: []
        property int packedSectionMode:0
        onColumnsChanged: repackRows()
        function groupLabel(key) {
            if(key===undefined||key===null)return ""
            if (grouping.currentIndex===4) return key
            if (grouping.currentIndex===2) return key==="fav"?qsTr("Favourites"):qsTr("Other wallpapers")
            if (grouping.currentIndex===3) return key || qsTr("Automatic filename rules")
            return folderLabel(key)
        }
        function rebuildRows() {
            if(!engine || !grouping || !sorting || !sections || !sectionSort || !compactSections) return
            packedSectionMode=sections.checked && navigationKey===null ? navigationMode : 0
            sortedSections=LibraryLayout.sectionsFor(entries,packedSectionMode,usage,function(u){return engine.assignmentLabel(u)},function(u){return engine.filenameFor(u)},sorting.currentIndex,function(u){return library.ratioFor(u)},sectionSort.currentIndex)
            repackRows()
        }
        function repackRows(){
            if(!compactSections)return
            var rows=LibraryLayout.packRows(sortedSections,packedSectionMode,columns,collapsed,compactSections.checked)
            if(JSON.stringify(rows)!==JSON.stringify(layoutRows)) layoutRows=rows
        }
        function toggleGroup(key) {
            collapsed=collapsed.indexOf(key)>=0?collapsed.filter(function(k){return k!==key}):collapsed.concat([key])
            rebuildRows()
        }
        function loadPreferences() {
            loadingPreferences=true
            var p=engine.libraryPreferences()
            navigationKey=null
            grouping.currentIndex=p.grouping===undefined?4:p.grouping
            sorting.currentIndex=p.sorting===undefined?0:p.sorting
            thumbnail.value=LibraryLayout.thumbnailWidth(p.thumbnail)
            sidebarWidth=p.sidebarWidth===undefined?260:p.sidebarWidth
            sidebarOpen=p.sidebarOpen===undefined?true:p.sidebarOpen
            sections.checked=!!p.sections
            sectionSort.currentIndex=p.sectionSort===undefined?2:p.sectionSort
            compactSections.checked=p.compactSections===undefined?true:p.compactSections
            loadingPreferences=false
        }
        function sectionPreferencesChanged() {
            if(loadingPreferences)return
            var error=engine.saveLibrarySectionOptions(sections.checked,sectionSort.currentIndex,compactSections.checked)
            if(error){actionNotice=error;actionError=true}
            rebuildRows()
        }
        function saveGalleryPreferences() {
            if(loadingPreferences)return
            var error=engine.saveLibraryPreferences(grouping.currentIndex,sorting.currentIndex,Math.round(thumbnail.value))
            if(error){actionNotice=error;actionError=true}
        }
        function preferencesChanged() {
            saveGalleryPreferences()
            if(!loadingPreferences)refresh()
        }
        // Preserve the existing internal page IDs used by desktop actions.
        // IDs 1 and 2 now share one visible Sets workspace.
        property int pageIndex:0
        property bool deferredLibraryRefresh:false
        function requestBackgroundRefresh(){
            if(pageIndex===3){deferredLibraryRefresh=true;return}
            refresh()
        }
        onPageIndexChanged:if(pageIndex!==3&&deferredLibraryRefresh)refresh()
        readonly property int workspaceIndex:pageIndex>1?pageIndex-1:pageIndex
        readonly property Item activeSettingsHost:pageIndex===1&&collectionsLoader.item?collectionsLoader.item.settingsHost:pageIndex===2&&setsLoader.item?setsLoader.item.settingsHost:pageIndex===5&&foldersLoader.item?foldersLoader.item.settingsHost:null
        property string libraryPickMode:""
        property var beforeLibraryPick:({})
        property var libraryPickContext:({})
        property bool libraryPickSuggestedOnly:false
        readonly property bool libraryPickAdding:libraryPickMode==="matrix-add"||libraryPickMode==="single-add"
        readonly property int libraryPickSuggestionCount:Object.keys(libraryPickContext).filter(function(u){return libraryPickContext[u].kind==="suggested"}).length
        function beginSetLibrarySelection(mode,urls,context){
            if(libraryPickMode){
                if(libraryPickMode===mode){navigate(0);return}
                finishSetLibrarySelection(false,"",true)
            }
            beforeLibraryPick={marked:marked.slice(),selected:selected,anchor:selectionAnchor,displayOnly:thisDisplay.checked}
            libraryPickMode=mode
            libraryPickContext=context||({})
            libraryPickSuggestedOnly=libraryPickAdding&&libraryPickSuggestionCount>0
            thisDisplay.checked=false
            setSelection(urls||[],"")
            navigate(0)
            refresh()
        }
        function finishSetLibrarySelection(accept,folder,stayOnPage){
            if(!libraryPickMode)return
            var mode=libraryPickMode,urls=markedImages(),saved=beforeLibraryPick
            if(accept&&!folder&&!urls.length)return
            pickerMenu.close()
            contextClick.cancelDrag();dragBase=[]
            libraryPickMode="";beforeLibraryPick=({});libraryPickContext=({});libraryPickSuggestedOnly=false
            thisDisplay.checked=!!saved.displayOnly
            setSelection(saved.marked||[],saved.selected||"")
            selectionAnchor=saved.anchor||""
            refresh()
            if(!stayOnPage&&navigate(1)&&accept)collectionsLoader.item.completeSharedLibrarySelection(mode,urls,folder||"")
        }
        function invalidateSetLibrarySelection(){
            if(!libraryPickMode)return
            finishSetLibrarySelection(false,"",true)
            actionNotice=qsTr("Wallpaper selection cancelled because the set editor changed.")
            actionError=false
        }
        readonly property string libraryPickConfirmText:libraryPickAdding?qsTr("Add to set"):libraryPickMode==="multi"?qsTr("Review scenes"):qsTr("Create set")
        function openPickerMenu(url){
            if(!libraryPickMode||!url)return
            if(marked.indexOf(url)<0)selectTile(url,"context")
            menuUrl=url
            pickerMenu.popup()
        }
        QQC.Menu {
            id:pickerMenu
            objectName:"sharedLibraryContextMenu"
            QQC.MenuItem {
                objectName:"contextSharedLibraryConfirm"
                text:library.libraryPickConfirmText
                enabled:library.markedImages().length>0
                onTriggered:library.finishSetLibrarySelection(true,"")
            }
            QQC.MenuItem {text:qsTr("Select All Shown");enabled:library.visibleImages().length>0;onTriggered:library.selectVisible()}
            QQC.MenuItem {text:qsTr("Clear Selection");enabled:library.markedImages().length>0;onTriggered:library.setSelection([],"")}
            QQC.MenuItem {text:qsTr("Preview");visible:!library.multiSelected;onTriggered:library.openImagePreview(library.menuUrl)}
        }
        function folderUrlForPath(path){
            return typeof path==="string"&&path.startsWith("/")?"file://"+path.split("/").map(encodeURIComponent).join("/"):""
        }
        function selectedFolderUrl(){
            return navigationMode===1?folderUrlForPath(navigationKey):""
        }
        property string folderMenuPath:""
        function folderHasArtwork(path){
            return !!folderUrlForPath(path)&&centralPool.some(function(u){
                var folder=LibraryLayout.folder(u)
                return folder===path||folder.indexOf(path==="/"?"/":path+"/")===0
            })
        }
        function openFolderMenu(path,position){
            if(navigationMode!==1||engine.sourceMode!==0||libraryPickMode||!folderHasArtwork(path))return
            folderMenuPath=path
            if(position)folderMenu.popup(position)
            else folderMenu.popup()
        }
        function createFolderSet(mode,path){
            if(libraryPickMode||engine.sourceMode!==0||engine.assignmentError||!folderHasArtwork(path)||
                (mode!=="single"&&mode!=="multi"))return false
            if(mode==="multi"&&(engine.assignmentError||Object.keys(engine.assignmentDisplays).length<2))return false
            if(!navigate(1))return false
            return collectionsLoader.item.requestFolderSet(mode,folderUrlForPath(path))
        }
        QQC.Menu {
            id:folderMenu
            parent:library.contentItem
            objectName:"libraryFolderContextMenu"
            QQC.MenuItem {
                objectName:"folderCreateSingleSet"
                text:qsTr("Create Single Monitor Set…")
                enabled:!engine.assignmentError&&library.folderHasArtwork(library.folderMenuPath)
                onTriggered:library.createFolderSet("single",library.folderMenuPath)
            }
            QQC.MenuItem {
                objectName:"folderCreateMultiSet"
                text:qsTr("Create Multi-Monitor Set…")
                enabled:!engine.assignmentError&&Object.keys(engine.assignmentDisplays).length>=2&&library.folderHasArtwork(library.folderMenuPath)
                onTriggered:library.createFolderSet("multi",library.folderMenuPath)
            }
        }
        function navigate(index){
            if(index<0||index>5||(index>0&&engine.sourceMode!==0))return false
            if(index!==pageIndex){pickerMenu.close();folderMenu.close();contextClick.cancelDrag();dragBase=[]}
            var loader=[null,collectionsLoader,setsLoader,playbackLoader,displaysLoader,foldersLoader][index]
            if(loader&&!loader.active){
                var files=["","CollectionsPage.qml","WallpaperSetsPage.qml","PlaybackPage.qml","DisplayDiscoveryPage.qml","LibraryFoldersPage.qml"]
                loader.setSource(Qt.resolvedUrl(files[index]),index===4?({embedded:true}):(index===2||index===5)?({engine:library.engine,embedded:true}):({engine:library.engine}))
                loader.active=true
            }
            if(loader&&loader.status!==Loader.Ready){
                actionError=true;actionNotice=qsTr("Could not open this page. Check the native module installation.")
                loader.active=false;return false
            }
            pageIndex=index
            return true
        }
        function openFolders(){navigate(5)}
        function openCollections(urls){
            if(navigate(1)&&urls&&urls.length)collectionsLoader.item.requestDraft(urls)
        }
        readonly property var setsWindow:setsLoader.item
        function openSets(){return navigate(2)}
        function openPlayback(){return navigate(3)}
        function openDisplays(){return navigate(4)}
        property string selected: ""
        property var related: ({kind:"",urls:[],setIds:[],name:""})
        property var centralPool:[]
        property var knownSets:({})
        property string relatedSignature:""
        function updateRelated() {
            if(!engine || engine.sourceMode!==0 || !selected || marked.length>1) {
                related={kind:"",urls:[],setIds:[],name:""};relatedSignature="";return
            }
            var signature=JSON.stringify([selected,centralPool,knownSets,displayRows.map(function(d){return [d.id,d.monitorTag]})])
            if(signature===relatedSignature)return
            relatedSignature=signature
            related=Companions.discover(selected,centralPool,knownSets,displayRows)
        }
        onSelectedChanged:updateRelated()
        function relationFor(url) {
            return related.urls.length&&relatedLookup[Companions.key(url)]?related.kind:""
        }
        function relationText(kind) {
            return kind==="saved"?qsTr("Saved scene member"):kind==="detected"?qsTr("Detected companion"):kind==="suggested"?qsTr("Same-folder suggestion"):""
        }
        function relationColour(kind) {return kind==="suggested"?"#e0bb75":"#89d5b1"}
        function showRelated() {
            var anchor=selected
            search.text="";filter.currentIndex=0;thisDisplay.checked=false
            navigationKey=null;sections.checked=false
            refresh()
            if(entries.indexOf(anchor)>=0)selected=anchor
        }
        function createRelatedSet() {
            if(!selected)return
            if(!library.expertControls){if(navigate(1))collectionsLoader.item.requestMultiSet([selected].concat(related.urls));return}
            if(!openSets())return
            if(related.setIds.length===1)setsWindow.requestLoad(related.setIds[0])
            else setsWindow.requestDraft([selected].concat(related.urls),related.name)
        }
        property var marked: []
        readonly property bool multiSelected: marked.length>1
        function setSelection(urls,preferred,keepAnchor) {
            marked=urls
            selected=Selection.focus(marked,preferred)
            if(!keepAnchor)selectionAnchor=selected
            updateRelated()
        }
        function selectTile(url,mode) {
            setSelection(Selection.choose(marked,url,mode),url)
        }
        // Set creation always uses the unified review, regardless of expert mode.
        function createMultiMonitorSet(){
            var urls=markedImages()
            if(urls.length<2)return
            if(navigate(1))collectionsLoader.item.requestMultiSet(urls)
        }
        // Expert scene discovery remains available as a separate operation.
        function createBulkSets(){
            var urls=markedImages()
            if(urls.length<2)return
            if(openSets())setsWindow.openBulk(urls)
        }
        function createSelectedSet() {
            var urls=markedImages()
            if(urls.length<2)return
            engine.reloadAssignments()
            if(engine.assignmentError){actionError=true;actionNotice=engine.assignmentError;return}
            if(urls.length>Object.keys(engine.assignmentDisplays).length) {
                actionError=true;actionNotice=qsTr("Select no more than one image per registered display.");return
            }
            if(!openSets())return
            var folder=Companions.directory(urls[0])
            var same=urls.every(function(u){return Companions.directory(u)===folder})
            setsWindow.requestDraft(urls,same?folder.slice(folder.lastIndexOf("/")+1):"",true)
        }
        readonly property bool assignmentMode: false
        property var displayRows: []
        property string menuUrl: ""
        property string actionNotice: ""
        property bool actionError: false
        function displayNames(url) {
            return displayNameLookup[url]||""
        }
        function canDisplay(row,url) {
            return !row.group && row.available && row.local && row.ready && (!row.linked || Array.prototype.indexOf.call(row.eligible || [],url)>=0)
        }
        function displayOn(row,url) {
            var error=engine.requestLibraryWallpaper(row.id,url)
            actionError=!!error
            actionNotice=error || qsTr("Wallpaper requested on %1.").arg(row.label)
        }
        Native.WallpaperCatalogue {id:quickSetCatalogue}
        Native.DisplayControl {id:quickSetPlayback}
        property var quickSetChoices:[]
        property var quickSetSelection:[]
        property var pendingQuickSetAdd:null
        Native.LibrarySourceScanner {
            id:quickSetScanner
            folders:library.pendingQuickSetAdd?library.pendingQuickSetAdd.record.folders||{}:({})
            onChanged:Qt.callLater(library.finishQuickSetAdd)
        }
        function prepareQuickSetChoices(){
            quickSetSelection=markedImages()
            quickSetChoices=[]
            if(engine.sourceMode!==0||!quickSetSelection.length||!quickSetCatalogue.reload())return
            var records=quickSetCatalogue.data.collections||{},items=[]
            for(var mode of ["single","multi"]){
                var rows=SetWorkspace.visibleSets(records,mode).filter(function(row){
                    return mode==="single"||((records[row.id].sets||[]).length>0)
                })
                if(rows.length){
                    items.push({header:true,label:mode==="single"?qsTr("Single Monitor"):qsTr("Multi-Monitor")})
                    rows.forEach(function(row){items.push({id:row.id,label:row.label,mode:mode})})
                }
            }
            quickSetChoices=items
        }
        function quickSetNotice(message,error){actionNotice=message;actionError=!!error}
        function addSelectionToSet(id,mode,urls){
            if(pendingQuickSetAdd||quickMatrixDialog.visible||libraryPickMode||!urls.length)return
            engine.reloadAssignments()
            if(engine.assignmentError||!quickSetCatalogue.reload()){
                quickSetNotice(engine.assignmentError||quickSetCatalogue.error,true);return
            }
            var record=(quickSetCatalogue.data.collections||{})[id]
            if(!record||!SetWorkspace.matches(record,mode)){
                quickSetNotice(qsTr("This set is no longer available."),true);return
            }
            if(collectionsLoader.item&&collectionsLoader.item.editId===id&&collectionsLoader.item.editing){
                quickSetNotice(qsTr("Finish or cancel the open edit of this set first."),true);return
            }
            if(mode==="multi"){
                quickMatrixDialog.targetId=id
                quickMatrixDialog.urls=urls.slice()
                quickMatrixLoader.active=true
                quickMatrixDialog.open()
                return
            }
            pendingQuickSetAdd={id:id,record:JSON.parse(JSON.stringify(record)),urls:urls.slice()}
            Qt.callLater(finishQuickSetAdd)
        }
        function finishQuickSetAdd(){
            var job=pendingQuickSetAdd
            if(!job)return
            var folders=job.record.folders||{},hasFolders=Object.keys(folders).length>0
            if(hasFolders&&quickSetScanner.scanning)return
            var membership=quickSetCatalogue.collectionMembership(job.record,[],hasFolders?quickSetScanner.files:[],hasFolders?quickSetScanner.status:{})
            if(!membership.ready){
                if((membership.waiting||[]).length)return
                pendingQuickSetAdd=null
                quickSetNotice(qsTr("A linked folder is unavailable. Reconnect it before adding wallpapers to this set."),true);return
            }
            var next=SetWorkspace.appendImages(job.record,job.urls,membership,function(u){return quickSetCatalogue.canonicalImage(u)},Sequence.naturalCompare)
            pendingQuickSetAdd=null
            if(!next){quickSetNotice(qsTr("Choose local wallpaper files."),true);return}
            if(!quickSetCatalogue.reload()){quickSetNotice(quickSetCatalogue.error,true);return}
            var current=(quickSetCatalogue.data.collections||{})[job.id]
            if(!current||JSON.stringify(current)!==JSON.stringify(job.record)){
                quickSetNotice(qsTr("The set changed while checking its folders. Try adding the selection again."),true);return
            }
            if(!next.added){quickSetNotice(qsTr("The selected wallpapers are already in %1.").arg(job.record.name),false);return}
            var record=job.record
            var saved=quickSetCatalogue.saveCollectionOrdered(job.id,record,record.name,next.images,record.sets||[],folders,next.excludedImages,record.orderMode||"shuffle",next.imageOrder,record.setOrder||[])
            if(!saved){quickSetNotice(quickSetCatalogue.error,true);return}
            engine.reloadAssignments()
            refresh()
            quickSetNotice((next.added===1?qsTr("Added one wallpaper to %1."):qsTr("Added %1 wallpapers to %2.").arg(next.added)).arg(record.name),false)
        }
        QQC.Dialog {
            id:quickMatrixDialog;objectName:"quickAddMatrixDialog"
            parent:library.contentItem;anchors.centerIn:parent
            modal:true;closePolicy:QQC.Popup.CloseOnEscape
            title:qsTr("Add to Multi-Monitor Set")
            width:Math.min(library.width-24,1400);height:Math.min(library.height-24,940)
            property string targetId:""
            property var urls:[]
            contentItem:Loader {
                id:quickMatrixLoader;active:false
                sourceComponent:MonitorMatrix {
                    id:quickMatrix
                    engine:library.engine;playback:quickSetPlayback
                    artworkDetailsFor:function(url,extra){return library.imageTooltip(url,extra)}
                    expertControls:library.expertControls;quickAddMode:true
                    onCancelled:quickMatrixDialog.close()
                    onSaved:function(key,play,error){
                        var count=quickMatrix.selected.length-(quickMatrix.original.sets||[]).length
                        var name=quickMatrix.original.name
                        quickMatrixDialog.close()
                        library.engine.reloadAssignments();library.refresh()
                        library.quickSetNotice((count===1?qsTr("Added one scene to %1."):qsTr("Added %1 scenes to %2.").arg(count)).arg(name),false)
                    }
                }
                onLoaded:{item.begin("",quickMatrixDialog.targetId,[]);if(item.phase==="review")item.addLibraryArtwork(quickMatrixDialog.urls)}
            }
            onClosed:quickMatrixLoader.active=false
        }
        function openDisplayMenu(url) {
            if (!url) return
            if(engine.sourceMode===0 && marked.indexOf(url)<0)selectTile(url,"context")
            engine.reloadAssignments()
            displayRows=engine.centralDisplays()
            menuUrl=url
            prepareQuickSetChoices()
            imageMenu.popup()
        }
        QQC.Menu {
            id:imageMenu;objectName:"libraryImageContextMenu"
            QQC.Menu {
                id:quickAddSetMenu;objectName:"quickAddSetMenu"
                title:qsTr("Add to Set")
                enabled:engine.sourceMode===0&&!engine.assignmentError&&!library.pendingQuickSetAdd&&!library.libraryPickMode&&library.quickSetSelection.length>0
                Instantiator {
                    model:library.quickSetChoices
                    delegate:QQC.MenuItem {
                        required property var modelData
                        objectName:modelData.header?"quickAddCategory":"quickAddSet_"+modelData.mode+"_"+modelData.id
                        text:modelData.label
                        enabled:!modelData.header&&(modelData.mode!=="multi"||Object.keys(engine.assignmentDisplays).length>=2)
                        onTriggered:{
                            var id=modelData.id,mode=modelData.mode,urls=library.quickSetSelection.slice()
                            Qt.callLater(function(){library.addSelectionToSet(id,mode,urls)})
                        }
                    }
                    onObjectAdded:function(index,object){quickAddSetMenu.insertItem(index,object)}
                    onObjectRemoved:function(index,object){quickAddSetMenu.removeItem(object)}
                }
                QQC.MenuSeparator {visible:library.quickSetChoices.length>0}
                QQC.MenuItem {text:qsTr("Create New Set…");onTriggered:library.openCollections(library.quickSetSelection.slice())}
            }
            QQC.MenuItem {
                visible:engine.sourceMode===0 && library.markedImages().length>0
                text:qsTr("Create Single Monitor Set…")
                enabled:!engine.assignmentError
                onTriggered:library.openCollections(library.markedImages())
            }
            QQC.MenuItem {
                visible:library.expertControls&&engine.sourceMode===0 && library.multiSelected
                text:qsTr("Create Scene from %1 Selected Images…").arg(library.marked.length)
                enabled:!engine.assignmentError && Object.keys(engine.assignmentDisplays).length>=library.marked.length
                onTriggered:library.createSelectedSet()
            }
            QQC.MenuItem {
                visible:engine.sourceMode===0&&library.multiSelected
                objectName:"contextCreateMultiMonitorSet"
                text:qsTr("Create Multi-Monitor Set…")
                enabled:!engine.assignmentError&&Object.keys(engine.assignmentDisplays).length>=2
                onTriggered:library.createMultiMonitorSet()
            }
            QQC.MenuItem {
                objectName:"contextDiscoverScenes"
                visible:library.expertControls&&engine.sourceMode===0&&library.multiSelected
                text:qsTr("Discover Scenes…")
                enabled:!engine.assignmentError&&Object.keys(engine.assignmentDisplays).length>=2
                onTriggered:library.createBulkSets()
            }
            QQC.MenuItem {text:qsTr("Display on This Desktop");visible:!library.multiSelected && (engine.sourceMode!==0 || displayRows.length===0);enabled:visible && engine.eligible().indexOf(library.menuUrl)>=0;onTriggered:engine.selectWallpaper(library.menuUrl)}
            Instantiator {
                model:engine.sourceMode===0 && !library.multiSelected?library.displayRows:[]
                delegate:QQC.MenuItem {
                    required property var modelData
                    text:qsTr("Display on %1").arg(modelData.label)+(modelData.available ? modelData.local ? modelData.group ? qsTr(" (set rotation)") : modelData.linked && !library.canDisplay(modelData,library.menuUrl) ? qsTr(" (not an eligible duo)") : "" : qsTr(" (Wallhaven)") : qsTr(" (offline or unavailable)"))
                    enabled:library.canDisplay(modelData,library.menuUrl)
                    onTriggered:library.displayOn(modelData,library.menuUrl)
                }
                onObjectAdded:function(index,object){imageMenu.insertItem(index,object)}
                onObjectRemoved:function(index,object){imageMenu.removeItem(object)}
            }
            QQC.MenuSeparator {visible:engine.sourceMode===0}
            QQC.MenuItem {
                text:qsTr("Assign to Displays…");visible:engine.sourceMode===0
                enabled:visible && Object.keys(engine.assignmentDisplays).length>0 && !engine.assignmentError
                onTriggered:library.openAssignments(library.markedImages())
            }
            QQC.MenuItem {
                objectName:"contextShowRelated"
                text:qsTr("Show Related in Library")
                visible:engine.sourceMode===0&&!library.multiSelected&&!!library.selected&&library.related.urls.some(function(u){return library.entries.indexOf(u)<0})
                onTriggered:library.showRelated()
            }
            QQC.MenuItem {
                objectName:"contextOpenRelatedScene"
                visible:engine.sourceMode===0&&!library.multiSelected&&!!library.selected&&(library.related.urls.length>0||library.related.setIds.length>0)
                text:library.related.setIds.length===1?qsTr("Open Scene…"):qsTr("Create Scene from Related Images…")
                enabled:Object.keys(engine.assignmentDisplays).length>=2&&!engine.assignmentError
                onTriggered:library.createRelatedSet()
            }
            QQC.MenuSeparator {visible:!library.multiSelected}
            QQC.MenuItem {text:qsTr("Preview");visible:!library.multiSelected;onTriggered:library.openImagePreview(library.menuUrl)}
            QQC.MenuItem {text:engine.favourites.indexOf(library.menuUrl)>=0?qsTr("Remove favourite"):qsTr("Add favourite");visible:!library.multiSelected;enabled:engine.files().indexOf(library.menuUrl)>=0;onTriggered:engine.toggleLibraryFavourite(library.menuUrl)}
            QQC.MenuItem {text:engine.excluded.indexOf(library.menuUrl)>=0?qsTr("Include in solo rotation"):qsTr("Exclude from solo rotation");visible:!library.multiSelected;enabled:engine.files().indexOf(library.menuUrl)>=0;onTriggered:engine.toggleExcluded(library.menuUrl)}
            QQC.MenuItem {text:qsTr("Open Image");visible:!library.multiSelected;onTriggered:Qt.openUrlExternally(library.menuUrl)}
            QQC.MenuItem {text:qsTr("Open Containing Folder");visible:!library.multiSelected&&String(library.menuUrl).indexOf("file:")===0;onTriggered:{if(!fileManagerBridge.showContainingFolder(library.menuUrl)){library.actionNotice=qsTr("Could not open containing folder.");library.actionError=true}}}
        }
        onAssignmentModeChanged: if (visible) refresh()
        function markedImages() {
            return marked.length ? marked.slice() : selected ? [selected] : []
        }
        function toggleMarked(url,checked) {
            if(checked !== (marked.indexOf(url)>=0))selectTile(url,"toggle")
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
            title: qsTr("Assign Wallpapers to Displays")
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
                if (!problem) {close();library.refresh()}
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
                            delegate:ArcaneCheckBox {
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
                QQC.Label {visible:assignmentDialog.problem!=="";text:assignmentDialog.problem;color:Native.Appearance.colors.danger;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                ArcaneButton {
                    text:qsTr("Clear Assignments — Use Filename Rules")
                    Layout.fillWidth:true
                    enabled:!engine.assignmentError
                    onClicked:assignmentDialog.save([])
                }
                RowLayout {
                    Item {Layout.fillWidth:true}
                    ArcaneButton {text:qsTr("Cancel");onClicked:assignmentDialog.close()}
                    ArcaneButton {
                        text:qsTr("Save Assignments")
                        enabled:assignmentDialog.chosen.length>0 && !engine.assignmentError
                        onClicked:assignmentDialog.save(assignmentDialog.chosen)
                    }
                }
            }
        }
        function refresh() {
            if (!engine || !search || !filter) return;
            deferredLibraryRefresh=false
            if(engine.sourceMode===0){var sources=engine.libraryFolderSettings().folders||{};var roots=Object.keys(sources).filter(function(k){return sources[k]!==false&&(!sources[k]||sources[k].enabled!==false)}).sort();if(JSON.stringify(roots)!==JSON.stringify(sourceRoots))sourceRoots=roots}
            engine.updatePairIndex();
            var query=search.text.toLowerCase(); var mode=filter.currentIndex;
            var all=engine.sourceMode===0?engine.centralFiles():[]
            var pool=engine.sourceMode===0?(thisDisplay.checked?engine.libraryFilesForDisplay():all):engine.files();
            if(engine.sourceMode===0){engine.indexLibraryImages(all);Native.PreviewCache.prepare(all)}
            // Do not recreate menu delegates while a context menu is open.
            if (!imageMenu.visible) {
                var nextDisplays=engine.centralDisplays()
                if(JSON.stringify(nextDisplays)!==JSON.stringify(displayRows))displayRows=nextDisplays
            }
            if(JSON.stringify(all)!==JSON.stringify(centralPool))centralPool=all
            var saved=engine.savedWallpaperSets()
            if(JSON.stringify(saved)!==JSON.stringify(knownSets))knownSets=saved
            updateRelated();
            var nextUsage=engine.centralUsage()
            if(JSON.stringify(nextUsage)!==JSON.stringify(usage)) usage=nextUsage
            var nextEntries=pool.filter(function(u){
                if(libraryPickSuggestedOnly&&(!libraryPickContext[u]||libraryPickContext[u].kind!=="suggested"))return false;
                var name=(engine.filenameFor(u) + ' ' + LibraryLayout.folder(u)).toLowerCase();
                var ex=engine.excluded.indexOf(u)>=0;
                return name.indexOf(query)>=0 && (assignmentMode || mode===0 || (mode===1 && usage[u] && usage[u].favourite) || (mode===2 && !ex && engine.isUnseen(u)) || (mode===3 && ex) || (mode===4 && engine.companionFor(u)!==""));
            });
            if(JSON.stringify(baseEntries)!==JSON.stringify(nextEntries))baseEntries=nextEntries;
            var groups=LibraryLayout.navigationGroups(baseEntries,navigationMode,usage,function(u){return engine.assignmentLabel(u)},function(u){return library.ratioFor(u)})
            if(JSON.stringify(navigationGroups)!==JSON.stringify(groups))navigationGroups=groups
            applyNavigation();
            var retained=Selection.keep(marked,engine.sourceMode===0&&!thisDisplay.checked?centralPool:pool)
            if(JSON.stringify(retained)!==JSON.stringify(marked))setSelection(retained,selected)
            else if(selected && !marked.length && pool.indexOf(selected)<0)selected="";
        }
        readonly property bool galleryShortcutAvailable:pageIndex===0&&visible&&!viewOptions.visible&&!selectionActions.visible&&!imageMenu.visible&&!pickerMenu.visible&&!folderMenu.visible&&!assignmentDialog.visible&&!imagePreview.visible&&!advancedPreferences.visible&&!(setupWizard&&setupWizard.visible)
        GallerySelectionShortcuts {
            active:library.galleryShortcutAvailable
            canSelectAll:!!engine&&engine.sourceMode===0
            hasSelection:library.marked.length>0||!!library.selected
            onSelectAllRequested:library.selectVisible()
            onClearRequested:{contextClick.cancelDrag();library.dragBase=[];library.setSelection([],"")}
        }
        ArcaneAmbient {objectName:"workspaceAmbient";anchors.fill:parent;z:-1}
        ColumnLayout {
            anchors.fill:parent;anchors.margins:12;spacing:8
            RowLayout {
                Layout.fillWidth:true
                Image {
                    objectName:"workspaceBranding"
                    source:Qt.resolvedUrl("icons/arcane-wallpaper-header.png")
                    Layout.preferredWidth:208;Layout.preferredHeight:54
                    fillMode:Image.PreserveAspectFit
                    Accessible.name:qsTr("Arcane Wallpaper Engine")
                }
                Item {Layout.fillWidth:true}
                ArcaneAppearanceButton {
                    objectName:"workspaceAppearance";display:QQC.AbstractButton.IconOnly
                    contentItem:Item {Rectangle {anchors.centerIn:parent;width:17;height:17;radius:9;color:Native.Appearance.colors.accent;border.color:Native.Appearance.colors.border}}
                    Layout.preferredWidth:40;Layout.preferredHeight:40
                    Accessible.name:text;QQC.ToolTip.visible:hovered;QQC.ToolTip.text:text
                }
                ArcaneWizardButton {accent:library.accent;visible:engine.sourceMode===0&&!setupStatus.data.setupCompleted;enabled:visible;onClicked:library.openSetupWizard()}
            }
            RowLayout {
                objectName:"setupInvitation"
                visible:library.setupOffered
                Layout.fillWidth:true
                QQC.Label {text:qsTr("New to Arcane Wallpaper Engine? Configure displays, sources and rotation with the optional setup wizard.");color:library.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                ArcaneButton {text:qsTr("Get Started");onClicked:library.openSetupWizard()}
                ArcaneToolButton {objectName:"dismissSetupInvitation";text:qsTr("Dismiss");icon.name:"window-close";display:QQC.AbstractButton.IconOnly;Accessible.name:text;QQC.ToolTip.visible:hovered;QQC.ToolTip.text:text;onClicked:library.dismissSetupInvitation()}
            }
            QQC.Label {visible:library.setupSuccessNotice;Layout.fillWidth:true;text:qsTr("Setup complete — your wallpaper settings are ready.");color:Native.Appearance.colors.success;wrapMode:Text.WordWrap}
            WorkspaceNavigation {
                id:workspaceTabs
                objectName:"workspaceTabs"
                Layout.fillWidth:true
                Layout.preferredHeight:implicitHeight
                currentIndex:library.workspaceIndex
                localMode:!!library.engine&&library.engine.sourceMode===0
                accent:library.accent
                muted:library.muted
                onRequested:function(index){library.navigate(index>1?index+1:index)}
            }
            RowLayout {
                objectName:"suspendedLibraryPicker"
                visible:!!library.libraryPickMode&&library.pageIndex!==0
                Layout.fillWidth:true
                QQC.Label {text:qsTr("Wallpaper selection in progress · %1 selected").arg(library.markedImages().length);color:library.muted;Layout.fillWidth:true;elide:Text.ElideRight}
                ArcaneButton {text:qsTr("Resume Selection");onClicked:library.navigate(0)}
                ArcaneButton {text:qsTr("Cancel Selection");onClicked:library.finishSetLibrarySelection(false,"",true)}
            }
            StackLayout {
                Layout.fillWidth:true;Layout.fillHeight:true;currentIndex:library.workspaceIndex
                ColumnLayout {
                    spacing:8
            RowLayout {
                visible:!!library.libraryPickMode;Layout.fillWidth:true
                QQC.Label {text:library.libraryPickAdding?qsTr("Add wallpapers to the current set"):library.libraryPickMode==="multi"?qsTr("Choose wallpapers for a Multi-Monitor Set"):qsTr("Choose wallpapers for a Single Monitor Set");font.bold:true;color:Native.Appearance.colors.accentText;Layout.fillWidth:true}
                ArcaneCheckBox {visible:library.libraryPickAdding;text:qsTr("Suggested Additions (%1)").arg(library.libraryPickSuggestionCount);checked:library.libraryPickSuggestedOnly;onToggled:{library.libraryPickSuggestedOnly=checked;library.refresh()}}
                ArcaneButton {text:qsTr("Cancel");onClicked:library.finishSetLibrarySelection(false,"")}
            }
            RowLayout {
                Layout.fillWidth:true
                Item {Layout.fillWidth:true;Layout.preferredWidth:1}
                ArcaneTextField {id:search;objectName:"librarySearch";placeholderText:qsTr("Search Wallpapers…");Layout.fillWidth:true;Layout.preferredWidth:720;Layout.minimumWidth:100;Layout.maximumWidth:720;onTextChanged:if(library.visible)library.refresh()}
                Item {Layout.fillWidth:true;Layout.preferredWidth:1}
            }
            RowLayout {
                Layout.fillWidth:true;spacing:12
                RowLayout {
                    objectName:"libraryBrowseToolbar"
                    visible:engine.sourceMode===0
                    Layout.alignment:Qt.AlignTop
                    Layout.preferredWidth:librarySidebar.available&&library.sidebarOpen?library.effectiveSidebarWidth:Math.min(260,library.width*0.35)
                    Layout.minimumWidth:140
                    spacing:5
                    QQC.Label {text:qsTr("Browse By")}
                    ArcaneComboBox {id:grouping;objectName:"libraryBrowseBy";Layout.fillWidth:true;Layout.minimumWidth:75;model:[qsTr("None"),qsTr("Folder"),qsTr("Favourites"),qsTr("Assigned displays"),qsTr("Aspect ratio")];currentIndex:4;onActivated:{library.collapsed=[];library.navigationKey=null;library.preferencesChanged()}}
                }
                Flow {
                objectName:"libraryGalleryToolbar"
                Layout.fillWidth:true;Layout.minimumWidth:0;Layout.preferredHeight:childrenRect.height;spacing:8
                layoutDirection:Qt.RightToLeft
                ArcaneLibraryFilter {id:filter;objectName:"libraryFilter";enabled:!library.assignmentMode;onActivated:library.refresh()}
                Row {
                    spacing:5
                    QQC.Label {text:qsTr("Sort By");anchors.verticalCenter:parent.verticalCenter}
                    ArcaneComboBox {id:sorting;model:[qsTr("Filename"),qsTr("Most used (views)"),qsTr("Least used (views)"),qsTr("Display time")];onActivated:library.preferencesChanged()}
                }
                ArcaneButton {
                    id:viewButton
                    text:qsTr("View…");icon.name:"view-list-details"
                    onClicked:viewOptions.open()
                    QQC.Popup {
                        id:viewOptions
                        y:viewButton.height+4
                        x:Math.min(0,library.width-viewButton.mapToItem(null,0,0).x-width-16)
                        width:Math.min(390,library.width-32)
                        padding:12
                        closePolicy:QQC.Popup.CloseOnEscape|QQC.Popup.CloseOnPressOutside
                        contentItem:ColumnLayout {
                            spacing:8
                            QQC.Label {text:qsTr("Library View");font.bold:true;color:Native.Appearance.colors.text}
                            Flow {
                                Layout.fillWidth:true;Layout.preferredHeight:childrenRect.height;spacing:5
                                ArcaneCheckBox {id:sections;visible:library.navigationMode!==0;enabled:library.navigationKey===null;text:qsTr("Sections");onToggled:library.sectionPreferencesChanged()}
                                ArcaneToolButton {visible:sections.visible&&sections.checked;text:qsTr("Expand All");icon.name:"go-down";enabled:sections.enabled&&library.collapsed.length>0;onClicked:library.expandAll()}
                                ArcaneToolButton {visible:sections.visible&&sections.checked;text:qsTr("Collapse All");icon.name:"go-up";enabled:sections.enabled&&library.navigationGroups.some(function(g){return library.collapsed.indexOf(g.key)<0});onClicked:library.collapseAll()}
                            }
                            RowLayout {
                                visible:sections.checked&&library.navigationMode!==0&&library.navigationKey===null
                                Layout.fillWidth:true
                                QQC.Label {text:qsTr("Section Order")}
                                ArcaneComboBox {id:sectionSort;Layout.fillWidth:true;model:[qsTr("Folder name A–Z"),qsTr("Smallest first"),qsTr("Largest first"),qsTr("Folder name Z–A")];currentIndex:2;onActivated:library.sectionPreferencesChanged()}
                            }
                            ArcaneCheckBox {id:compactSections;visible:sections.checked&&library.navigationMode!==0&&library.navigationKey===null;text:qsTr("Compact Sections");checked:true;onToggled:library.sectionPreferencesChanged()}
                            ArcaneCheckBox {text:qsTr("Show Detailed Thumbnail Captions");checked:library.showTileDetails;onToggled:library.showTileDetails=checked}
                            ArcaneCheckBox {text:qsTr("Show Usage Statistics on Thumbnails");checked:library.showTileUsage;onToggled:library.showTileUsage=checked}
                        }
                    }
                }
                ArcaneCheckBox {id:thisDisplay;objectName:"libraryThisDisplayOnly";visible:engine.sourceMode===0;enabled:!library.libraryPickMode;text:qsTr("This Display Only");onToggled:library.refresh()}
                }
            }
            QQC.Label {
                objectName:"libraryStatusWarning"
                // The legacy display-folder scanner does not describe the managed central library.
                readonly property bool managedCentralLibrary:!!engine.displayEndpoint && engine.displayEndpoint.managedLibrary
                readonly property bool relevantLegacyError:engine.sourceMode===0 && !!engine.recursiveError && (!managedCentralLibrary || (thisDisplay.checked && !engine.groupActive && !engine.collectionActive))
                visible:!!engine.assignmentError || (engine.sourceMode===0 && engine.assignmentDisplayId==="") || relevantLegacyError
                text:engine.assignmentError || (relevantLegacyError?engine.recursiveError:qsTr("Go to the Displays tab to register your monitors."))
                color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap
            }
            QQC.Label {
                objectName:"libraryUnavailableSources"
                visible:library.unavailableSourceCount>0
                text:library.unavailableSourceCount===1?qsTr("One source is unavailable. Wallpapers will return when it reconnects."):
                    qsTr("%1 sources are unavailable. Wallpapers will return when they reconnect.").arg(library.unavailableSourceCount)
                color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap
            }
            RowLayout {
                Layout.fillWidth:true;Layout.fillHeight:true;spacing:librarySidebar.available?6+6*librarySidebar.reveal:0
                ArcaneSidebarPanel {
                    id:librarySidebar
                    objectName:"librarySidebar"
                    available:library.navigationMode!==0
                    expanded:library.sidebarOpen
                    heading:library.navigationMode===1?qsTr("Library Folders"):library.navigationMode===2?qsTr("Favourites"):library.navigationMode===4?qsTr("Aspect ratios"):qsTr("Assignments")
                    sidebarName:qsTr("library sidebar")
                    toggleObjectName:"librarySidebarToggle"
                    onToggleRequested:library.toggleSidebar()
                    expandedWidth:library.effectiveSidebarWidth
                    animate:!library.loadingPreferences && library.visible
                    ColumnLayout {
                        anchors.fill:parent;anchors.margins:4;spacing:2
                        QQC.ItemDelegate {
                            id:allFolders
                            Layout.fillWidth:true;implicitHeight:34;text:qsTr("All Wallpapers");highlighted:library.navigationKey===null
                            Accessible.name:text+" ("+library.baseEntries.length+")"
                            contentItem:RowLayout {
                                spacing:6
                                ArcaneGlyph {glyph:"library";color:Native.Appearance.colors.accent;Layout.preferredWidth:19;Layout.preferredHeight:19}
                                QQC.Label {text:allFolders.text;color:Native.Appearance.colors.text;font.bold:true;Layout.fillWidth:true;elide:Text.ElideRight}
                                QQC.Label {text:String(library.baseEntries.length);color:Native.Appearance.colors.muted}
                            }
                            background:ArcaneSelectionSurface {selected:allFolders.highlighted;hovered:allFolders.hovered}
                            onClicked:library.chooseGroup(null)
                        }
                        ListView {
                            id:nav;objectName:"libraryFolderList";Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:0
                            model:library.sidebarGroups
                            ScrollTooltipGuard {id:navTipGuard;viewport:nav}
                            QQC.ScrollBar.vertical:QQC.ScrollBar {id:navScroll}
                            delegate:QQC.ItemDelegate {
                                id:navItem
                                required property var modelData
                                objectName:"libraryFolderRow_"+modelData.key
                                width:Math.max(1,nav.width-Math.max(10,navScroll.implicitWidth+2));height:32;padding:3;highlighted:library.navigationKey===modelData.key
                                contentItem:RowLayout {
                                    spacing:5
                                    Item {visible:library.navigationMode===1;Layout.preferredWidth:Math.min(6,navItem.modelData.depth||0)*9}
                                    ArcaneToolButton {
                                        visible:library.navigationMode===1&&!!navItem.modelData.branch
                                        text:navItem.modelData.expanded?"▾":"▸"
                                        Layout.preferredWidth:18;Layout.preferredHeight:24;padding:0
                                        Accessible.name:navItem.modelData.expanded?qsTr("Collapse folder"):qsTr("Expand folder")
                                        onClicked:library.toggleFolderBranch(navItem.modelData.key)
                                    }
                                    Item {visible:library.navigationMode===1&&!navItem.modelData.branch;Layout.preferredWidth:18}
                                    ArcaneGlyph {glyph:library.navigationMode===1?"sources":"library";color:library.navigationMode===1?library.folderDepthColour(navItem.modelData.depth||0,navItem.highlighted):navItem.highlighted?library.accent:library.muted;Layout.preferredWidth:16;Layout.preferredHeight:16}
                                    QQC.Label {text:library.navigationMode===1?navItem.modelData.label:library.groupLabel(navItem.modelData.key);color:library.navigationMode===1?library.folderDepthColour(navItem.modelData.depth||0,navItem.highlighted):Native.Appearance.colors.text;font.weight:library.navigationMode===1&&(navItem.modelData.depth||0)===0?Font.DemiBold:Font.Normal;elide:Text.ElideRight;Layout.fillWidth:true}
                                    QQC.Label {text:String(library.navigationMode===1?navItem.modelData.total:navItem.modelData.count);color:library.muted}
                                }
                                background:ArcaneSelectionSurface {selected:navItem.highlighted;hovered:navItem.hovered;selectedFill:Native.Appearance.colors.selection;hoverFill:Native.Appearance.colors.hover}
                                onClicked:library.chooseGroup(modelData.key)
                                TapHandler {
                                    objectName:"folderContextTap"
                                    enabled:library.navigationMode===1&&!library.libraryPickMode
                                    acceptedButtons:Qt.RightButton
                                    gesturePolicy:TapHandler.ReleaseWithinBounds
                                    onTapped:function(point,button){
                                        library.openFolderMenu(navItem.modelData.key,navItem.mapToItem(library.contentItem,point.position.x,point.position.y))
                                    }
                                }
                                QQC.ToolTip.visible:hovered&&navTipGuard.allows(navItem)
                                QQC.ToolTip.delay:600
                                QQC.ToolTip.text:library.navigationMode===1?modelData.key:library.groupLabel(modelData.key)
                            }
                        }
                    }
                }
                Rectangle {
                    visible:librarySidebar.available&&librarySidebar.reveal>0.001
                    Layout.preferredWidth:6*librarySidebar.reveal;Layout.fillHeight:true
                    opacity:librarySidebar.reveal;enabled:library.sidebarOpen && librarySidebar.reveal>=0.999
                    radius:3;color:sideHandle.containsMouse||sideHandle.pressed?library.accent:Native.Appearance.colors.border
                    MouseArea {
                        id:sideHandle;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.SplitHCursor
                        property real originX:0
                        property int originWidth:0
                        onPressed:function(mouse){originX=mapToItem(null,mouse.x,mouse.y).x;originWidth=library.effectiveSidebarWidth}
                        onPositionChanged:function(mouse){if(pressed)library.sidebarWidth=Math.round(Math.max(140,Math.min(640,library.width-310,originWidth+mapToItem(null,mouse.x,mouse.y).x-originX)))}
                        onReleased:{var error=engine.saveLibrarySidebarWidth(library.sidebarWidth);if(error){library.actionNotice=error;library.actionError=true}}
                    }
                }
                ColumnLayout {
                    Layout.fillWidth:true;Layout.fillHeight:true;spacing:4
                    RowLayout {
                        Layout.fillWidth:true
                        QQC.Label {text:library.navigationKey===null?qsTr("All Wallpapers"):library.groupLabel(library.navigationKey);font.pixelSize:16;font.bold:true;color:Native.Appearance.colors.text;elide:Text.ElideMiddle;Layout.fillWidth:true}
                        QQC.Label {text:engine.libraryImageIndexing?qsTr("Reading image dimensions…"):qsTr("%1 images").arg(library.entries.length);color:library.muted}
                        GalleryZoomBar {
                            id:thumbnail;sliderName:"libraryThumbnailSize";from:80;to:400;value:240
                            onValueChanged:library.queueThumbnailZoom()
                            onMoved:thumbnailSave.restart()
                        }
                        Timer {id:thumbnailSave;interval:250;onTriggered:library.saveGalleryPreferences()}
                    }
            Item {
                Layout.fillWidth:true;Layout.fillHeight:true
            LibraryGalleryViewport {
                id:grid;objectName:"libraryPreviewGallery";anchors.fill:parent;clip:true
                rows:library.layoutRows;tileWidth:library.tileWidth;tileHeight:library.tileHeight
                ScrollTooltipGuard {id:libraryTipGuard;viewport:grid}
                focus:true
                // Mouse drags select tiles; wheel/touch scrolling remains available.
                acceptedButtons:Qt.NoButton
                Keys.onPressed:function(event){
                    if(event.key===Qt.Key_Space && library.selected && !library.assignmentMode){library.openImagePreview(library.selected);event.accepted=true}
                }
                cacheBuffer:LibraryLayout.galleryCacheBuffer(library.tileHeight+3,480)
                retainedTileLimit:LibraryLayout.retainedGalleryTiles(library.galleryPreviewEdge)
                QQC.ScrollBar.vertical: QQC.ScrollBar {}
                headerDelegate:Item {
                    id:line
                    required property string groupKey
                    required property bool packedHeader
                    required property int groupCount
                    required property real itemX
                    required property real itemY
                    required property real itemWidth
                    required property real itemHeight
                    x:itemX;y:itemY;width:itemWidth;height:itemHeight
                    RowLayout {
                        anchors.fill:parent;anchors.leftMargin:line.packedHeader?7:8;anchors.rightMargin:line.packedHeader?7:8
                        QQC.Label {text:library.collapsed.indexOf(line.groupKey)>=0?"▸":"▾";color:library.accent}
                        QQC.Label {text:library.groupLabel(line.groupKey);color:Native.Appearance.colors.text;font.bold:true;elide:Text.ElideMiddle;Layout.fillWidth:line.packedHeader;Layout.maximumWidth:line.packedHeader?parent.width:parent.width*0.7}
                        QQC.Label {text:String(line.groupCount);color:library.muted}
                        Rectangle {visible:!line.packedHeader;Layout.fillWidth:true;height:1;color:library.panel}
                    }
                    MouseArea {anchors.fill:parent;hoverEnabled:true;onClicked:library.toggleGroup(line.groupKey);QQC.ToolTip.visible:line.packedHeader&&containsMouse&&libraryTipGuard.allows(line);QQC.ToolTip.delay:500;QQC.ToolTip.text:library.groupLabel(line.groupKey)}
                }
                tileDelegate:Item {
                    id:tile
                    required property bool parked
                    visible:!parked
                    required property string artworkUrl
                    required property real itemX
                    required property real itemY
                    required property real itemWidth
                    required property real itemHeight
                    readonly property string modelData:artworkUrl
                    x:itemX;y:itemY;width:itemWidth;height:itemHeight
                                readonly property string relation:library.relationFor(modelData)
                                readonly property bool selectedTile:library.selected===modelData||!!library.markedLookup[modelData]
                                readonly property string displayingOn:library.displayNames(modelData)
                                readonly property bool currentTile:displayingOn!==""||engine.currentImage===modelData
                    ArcaneSelectionSurface { anchors.fill: parent; anchors.margins: 3; selected:tile.selectedTile;hovered:tileMouse.containsMouse&&!grid.moving;selectedFill:engine.nightshade?Native.Appearance.colors.selection:Native.Appearance.colors.selection;hoverFill:engine.nightshade?Native.Appearance.colors.hover:Native.Appearance.colors.hover;border.color:tile.selectedTile?library.accent:tile.relation?library.relationColour(tile.relation):"transparent";border.width:tile.selectedTile||tile.relation?2:0 }
                    ColumnLayout { anchors.fill: parent; anchors.margins: library.compactTiles?4:5; spacing: library.compactTiles?1:3
                        Item {
                            Layout.fillWidth:true;Layout.fillHeight:true
                            LibraryTilePreview {
                                anchors.fill:parent
                                originalSource:tile.modelData
                                previewEdge:library.galleryPreviewEdge
                                suspended:tile.parked
                            }
                            QQC.Label {
                                anchors.left:parent.left;anchors.bottom:parent.bottom;anchors.margins:3
                                readonly property var info:library.libraryPickContext[tile.modelData]||({})
                                visible:library.libraryPickAdding&&(info.kind==="included"||info.kind==="suggested")
                                text:info.kind==="included"?qsTr("Included"):info.scene?qsTr("Missing: %1").arg(info.scene):qsTr("Suggested")
                                color:Native.Appearance.colors.text;font.pixelSize:11;elide:Text.ElideRight;width:Math.min(implicitWidth+8,parent.width-6)
                                background:Rectangle {color:Native.Appearance.colors.panel;radius:3}
                            }
                            LibraryTileIndicators {
                                anchors.fill:parent
                                selected:tile.selectedTile&&!library.assignmentMode
                                current:tile.currentTile
                                displays:tile.displayingOn
                                accent:library.accent
                            }
                        }
                        RowLayout {
                            id:captionRow
                            Layout.fillWidth:true
                            spacing:4
                            readonly property var caption:Companions.galleryCaption(tile.modelData,library.displayRows,engine.filenameFor(tile.modelData))
                            QQC.Label {
                                objectName:"libraryArtworkTitle"
                                text:formatTag.visible?captionRow.caption.title:engine.filenameFor(tile.modelData)
                                font.pixelSize:library.compactTiles?10:12
                                Layout.fillWidth:true;Layout.minimumWidth:0
                                elide:Text.ElideRight
                                color:library.selected===tile.modelData?"#ffffff":Native.Appearance.colors.text
                            }
                            QQC.Label {
                                id:formatTag
                                objectName:"libraryArtworkFormatTag"
                                visible:!!captionRow.caption.tag&&captionRow.width>=70
                                text:captionRow.caption.tag
                                font.pixelSize:library.compactTiles?9:10
                                color:Native.Appearance.colors.muted
                                Accessible.name:qsTr("Filename format tag: %1").arg(text)
                            }
                        }
                        QQC.Label { visible:library.showTileDetails &&  engine.sourceMode === 0 && !library.compactTiles && !library.mediumTiles && library.navigationKey===null; text: visible?library.folderLabel(LibraryLayout.folder(tile.modelData)):""; Layout.fillWidth: true; elide: Text.ElideMiddle; color: Native.Appearance.colors.muted; font.pixelSize: 11 }
                        QQC.Label { visible:library.detailedTileCaptions && engine.companionFor(tile.modelData)!==""; text: visible?qsTr("Companion: %1").arg(engine.filenameFor(engine.companionFor(tile.modelData))):""; Layout.fillWidth: true; elide: Text.ElideMiddle; color: engine.nightshade ? Native.Appearance.colors.accentText : Native.Appearance.colors.accentText; font.pixelSize: 11 }
                        QQC.Label {
                            visible:library.showTileDetails && engine.sourceMode===0 && !library.compactTiles && !library.mediumTiles
                            text:visible?(engine.assignmentLabel(tile.modelData)?qsTr("Assigned: %1").arg(engine.assignmentLabel(tile.modelData)):qsTr("Automatic filename rules")):""
                            color:Native.Appearance.colors.accentText;font.pixelSize:11;Layout.fillWidth:true;elide:Text.ElideRight
                        }
                        QQC.Label { visible:library.showTileUsage&&!library.compactTiles; text: visible?qsTr("%1 views · %2 min").arg(Math.floor((library.usage[tile.modelData]||{}).views||0)).arg(Math.floor(((library.usage[tile.modelData]||{}).seconds||0)/60)):"";color:Native.Appearance.colors.muted;font.pixelSize:11;Layout.fillWidth:true;elide:Text.ElideRight }
                        QQC.Label { visible:library.showTileDetails && !library.compactTiles && !library.mediumTiles; Layout.fillWidth:true;elide:Text.ElideRight; text: visible?((engine.favourites.indexOf(tile.modelData)>=0?"★ · ":"")+(engine.excluded.indexOf(tile.modelData)>=0?"Excluded":!library.eligibleTileLookup[tile.modelData]?qsTr("Not in this display’s rotation"):qsTr("In this display’s rotation"))):""; color: library.selected===tile.modelData ? "#ffffff" : (engine && engine.nightshade ? Native.Appearance.colors.text : Native.Appearance.colors.text) }
                    }
                    MouseArea {
                        id:tileMouse
                        anchors.fill:parent
                        hoverEnabled:true
                        acceptedButtons:Qt.LeftButton
                        onClicked:function(mouse){
                            if(engine.sourceMode===0) {
                                grid.forceActiveFocus()
                                if(mouse.modifiers & Qt.ShiftModifier)library.selectRange(tile.modelData,!!library.libraryPickMode||!!(mouse.modifiers & Qt.ControlModifier))
                                else library.selectTile(tile.modelData,(library.libraryPickMode||(mouse.modifiers & Qt.ControlModifier))?"toggle":"single")
                            } else {
                                library.setSelection([tile.modelData],tile.modelData)
                            }
                        }
                        onDoubleClicked:function(mouse){if (mouse.button===Qt.LeftButton && !library.assignmentMode && !library.multiSelected && !(mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))) {library.openImagePreview(tile.modelData)}}
                    }
                    ArtworkHoverDetails {
                        anchors.fill:parent
                        artworkUrl:tile.modelData
                        engine:library.engine
                        detailsFor:function(url,extra){return library.imageTooltip(url,extra)}
                        accent:library.accent
                        scrollGuard:libraryTipGuard
                        suspended:grid.moving||rubberBand.pressed||imageMenu.visible||pickerMenu.visible||!library.galleryShortcutAvailable
                    }
                    ArcaneCheckBox {
                        visible:library.assignmentMode
                        anchors.top:parent.top;anchors.right:parent.right;anchors.margins:5
                        checked:!!library.markedLookup[tile.modelData]
                        onToggled:library.toggleMarked(tile.modelData,checked)
                    }

                }
            }
                    GallerySelectionInput {
                        id:rubberBand;objectName:"librarySelectionInput"
                        anchors.fill:grid;z:2
                        enabled:library.galleryShortcutAvailable&&engine.sourceMode===0
                        onSelectionStarted:function(add){library.dragBase=add?library.markedImages():[];grid.forceActiveFocus()}
                        onSelectionChanged:function(rect,add){library.selectRectangle(rect,add)}
                        onArtworkClicked:function(x,y,modifiers){
                            var url=grid.artworkAt(x,y)
                            if(url){
                                grid.forceActiveFocus()
                                if(modifiers&Qt.ShiftModifier)library.selectRange(url,!!library.libraryPickMode||!!(modifiers&Qt.ControlModifier))
                                else library.selectTile(url,(library.libraryPickMode||(modifiers&Qt.ControlModifier))?"toggle":"single")
                                return
                            }
                            var header=grid.headerAt(x,y)
                            if(header!==null)library.toggleGroup(header)
                        }
                        onArtworkDoubleClicked:function(x,y,modifiers){
                            var url=grid.artworkAt(x,y)
                            if(url&&!library.assignmentMode&&!library.multiSelected&&!(modifiers&(Qt.ControlModifier|Qt.ShiftModifier)))library.openImagePreview(url)
                        }
                    }
                    GalleryContextClick {
                        id:contextClick;anchors.fill:grid;z:4
                        gallery:grid;bands:[rubberBand]
                        enabled:library.galleryShortcutAvailable
                        onClearRequested:{library.dragBase=[];library.setSelection([],"");grid.forceActiveFocus()}
                        onArtworkRequested:function(url){
                            if(engine.sourceMode===0){
                                if(library.libraryPickMode)library.openPickerMenu(url)
                                else library.openDisplayMenu(url)
                            }else{
                                library.setSelection([url],url)
                                library.openDisplayMenu(url)
                            }
                        }
                    }
                    Rectangle {
                        readonly property rect activeRect:rubberBand.selectionRect
                        visible:rubberBand.selecting;z:3
                        x:activeRect.x;y:activeRect.y
                        width:activeRect.width;height:activeRect.height
                        color:Qt.rgba(Native.Appearance.colors.accent.r,Native.Appearance.colors.accent.g,Native.Appearance.colors.accent.b,0.20)
                        border.color:Native.Appearance.colors.accent;border.width:1
                    }
                    GalleryZoomWheel {anchors.fill:parent;onZoomRequested:function(steps){thumbnail.value=Math.max(thumbnail.from,Math.min(thumbnail.to,thumbnail.value+20*steps));thumbnailSave.restart()}}
                    }
                    QQC.Label {visible:library.entries.length===0;text:library.unavailableSourceCount>0&&library.baseEntries.length===0?qsTr("No available wallpapers."):qsTr("No wallpapers match this view.");color:library.muted;Layout.alignment:Qt.AlignHCenter}
                }
            }
            QQC.Label {visible:library.actionNotice!=="";text:library.actionNotice;color:library.actionError?Native.Appearance.colors.danger:library.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}

                }
                ColumnLayout {
                    spacing:4
                    RowLayout {
                        Layout.fillWidth:true;visible:library.pageIndex===2
                        ArcaneToolButton {visible:library.pageIndex===2;text:qsTr("Back to Sets");icon.name:"go-previous";onClicked:library.navigate(1)}
                        QQC.Label {visible:library.pageIndex===2;text:qsTr("Saved Scenes");font.bold:true;color:library.muted}
                        Item {Layout.fillWidth:true}
                    }
                    StackLayout {
                        Layout.fillWidth:true;Layout.fillHeight:true;currentIndex:library.pageIndex===2?1:0
                        Loader {id:collectionsLoader;active:false;asynchronous:false
                            Connections {target:collectionsLoader.item;function onReturnToLibrary(){library.navigate(0)}
                                function onManageSavedGroups(){library.navigate(2)}
                                function onSetCreated(id){library.clearTemporarySelection()}
                                function onConfigureDisplaysRequested(){library.navigate(4)}
                                function onSharedLibraryRequested(mode,urls,context){library.beginSetLibrarySelection(mode,urls,context)}
                                function onSharedLibraryInvalidated(){library.invalidateSetLibrarySelection()}}
                            onLoaded:if(item){item.embeddedWorkspace=true;item.useSharedLibrary=true;item.artworkDetailsFor=function(url,extra){return library.imageTooltip(url,extra)};item.expertControls=Qt.binding(function(){return library.expertControls})}
                        }
                        Loader {id:setsLoader;active:false;asynchronous:false
                            onLoaded:if(item){item.sharedSettings=true;item.artworkDetailsFor=function(url,extra){return library.imageTooltip(url,extra)}}
                            Connections {target:setsLoader.item;function onReturnToLibrary(){library.navigate(1)}}
                        }
                    }
                }
                Loader {id:playbackLoader;active:false;asynchronous:false
                    onLoaded:if(item){item.artworkDetailsFor=function(url,extra){return library.imageTooltip(url,extra)};item.expertControls=Qt.binding(function(){return library.expertControls})}
                    Connections {target:playbackLoader.item;function onReturnToLibrary(){library.navigate(0)}}
                }
                Loader {id:displaysLoader;active:false;asynchronous:false
                    onLoaded:if(item)item.expertControls=Qt.binding(function(){return library.expertControls})
                    Connections {target:displaysLoader.item;function onReturnToLibrary(){library.navigate(0)}
                        function onShowGroups(){library.navigate(3)}}
                }
                Loader {id:foldersLoader;active:false;asynchronous:false
                    onLoaded:if(item){
                        item.expertControls=Qt.binding(function(){return library.expertControls})
                        item.backupAllowed=Qt.binding(function(){
                            return !library.nextClosingDraft()&&!library.libraryPickMode&&!library.pendingQuickSetAdd&&!(library.setupWizard&&library.setupWizard.visible)
                        })
                    }
                    Connections {target:foldersLoader.item;function onReturnToLibrary(){library.navigate(0)}
                        function onBrowseSource(path,urls){library.browseSource(path,urls)}
                        function onRescanRequested(){engine.reloadAssignments();engine.refreshLibraryImageIndex();Native.PreviewCache.refresh();library.refresh();if(displaysLoader.item)displaysLoader.item.refresh()}}
                }
            }
            RowLayout {
                id:globalFooter
                objectName:"workspaceFooter"
                visible:!library.activeSettingsHost
                Layout.fillWidth:true;spacing:0
                Layout.preferredHeight:40
                Layout.minimumHeight:40
                Layout.maximumHeight:40
                RowLayout {
                    objectName:"libraryFooterActions"
                    visible:library.pageIndex===0&&!library.libraryPickMode
                    Layout.fillWidth:true;Layout.minimumWidth:0;spacing:8
                    QQC.Label {text:library.multiSelected?qsTr("%1 images selected (%2 outside this view)").arg(library.marked.length).arg(library.marked.filter(function(u){return library.entries.indexOf(u)<0}).length):library.selected?engine.filenameFor(library.selected): "";color:Native.Appearance.colors.text;elide:Text.ElideMiddle;Layout.fillWidth:true;Layout.minimumWidth:0;QQC.ToolTip.visible:truncated&&footerHover.hovered;QQC.ToolTip.text:text;HoverHandler {id:footerHover}}
                    ArcaneButton {text:qsTr("Display Now");visible:engine.sourceMode!==0&&library.selected!==""&&!library.multiSelected;enabled:visible&&engine.eligible().indexOf(library.selected)>=0;onClicked:engine.selectWallpaper(library.selected)}
                ArcaneToolButton {
                    objectName:"librarySelectionActions";text:qsTr("More");icon.name:"application-menu";Accessible.name:qsTr("More Library Actions")
                    onClicked:selectionActions.open()
                    QQC.Menu {
                        id:selectionActions
                            QQC.MenuItem {text:qsTr("Assign to Displays…");visible:engine.sourceMode===0&&library.markedImages().length>0;enabled:Object.keys(engine.assignmentDisplays).length>0&&!engine.assignmentError;onTriggered:library.openAssignments(library.markedImages())}
                            QQC.MenuItem {text:qsTr("Select All")+"    Ctrl+A";visible:engine.sourceMode===0;enabled:library.visibleImages().length>0;onTriggered:library.selectVisible()}
                            QQC.MenuItem {text:qsTr("Clear Selection")+"    Esc";enabled:library.marked.length>0||!!library.selected;onTriggered:library.setSelection([],"")}
                            QQC.MenuSeparator {}
                            QQC.MenuItem {text:qsTr("Create Single Monitor Set…");visible:engine.sourceMode===0 && library.multiSelected;enabled:!engine.assignmentError;onTriggered:library.openCollections(library.markedImages())}
                            QQC.MenuItem {objectName:"moreCreateMultiMonitorSet";text:qsTr("Create Multi-Monitor Set…");visible:engine.sourceMode===0&&library.multiSelected;enabled:!engine.assignmentError&&Object.keys(engine.assignmentDisplays).length>=2;onTriggered:library.createMultiMonitorSet()}
                            QQC.MenuItem {objectName:"moreDiscoverScenes";text:qsTr("Discover Scenes…");visible:library.expertControls&&engine.sourceMode===0&&library.multiSelected;enabled:!engine.assignmentError&&Object.keys(engine.assignmentDisplays).length>=2;onTriggered:library.createBulkSets()}
                            QQC.MenuItem {text:qsTr("Create Scene…");visible:engine.sourceMode===0 && library.multiSelected && library.marked.length<=Object.keys(engine.assignmentDisplays).length;enabled:!engine.assignmentError;onTriggered:library.createSelectedSet()}
                            QQC.MenuItem { text: engine.favourites.indexOf(library.selected)>=0 ? qsTr("Remove favourite") : qsTr("Add favourite"); visible:library.selected!==""&&!library.multiSelected; enabled: !library.multiSelected && library.selected!=="" && engine.files().indexOf(library.selected)>=0; onTriggered: engine.toggleLibraryFavourite(library.selected) }
                            QQC.MenuItem { text: engine.excluded.indexOf(library.selected)>=0 ? qsTr("Include in solo rotation") : qsTr("Exclude from solo rotation"); visible:library.selected!==""&&!library.multiSelected; enabled: !library.multiSelected && library.selected!=="" && engine.files().indexOf(library.selected)>=0; onTriggered: engine.toggleExcluded(library.selected) }
                            QQC.MenuItem {objectName:"moreShowRelated";text:qsTr("Show Related in Library");visible:engine.sourceMode===0&&!library.multiSelected&&!!library.selected&&library.related.urls.some(function(u){return library.entries.indexOf(u)<0});onTriggered:library.showRelated()}
                            QQC.MenuItem {objectName:"moreOpenRelatedScene";text:library.related.setIds.length===1?qsTr("Open Scene…"):qsTr("Create Scene from Related Images…");visible:engine.sourceMode===0&&!library.multiSelected&&!!library.selected&&(library.related.urls.length>0||library.related.setIds.length>0);enabled:Object.keys(engine.assignmentDisplays).length>=2&&!engine.assignmentError;onTriggered:library.createRelatedSet()}
                            QQC.MenuItem {text:qsTr("Preview");visible:library.selected!==""&&!library.multiSelected;onTriggered:library.openImagePreview(library.selected)}
                            QQC.MenuItem { text: qsTr("Open Image"); visible:library.selected!==""&&!library.multiSelected; enabled: !library.multiSelected && library.selected!==""; onTriggered: Qt.openUrlExternally(library.selected) }
                            QQC.MenuItem { text: qsTr("Statistics"); visible:library.expertControls; onTriggered: { engine.account(); dashboard.refresh(); dashboard.show(); dashboard.raise(); dashboard.requestActivate() } }
                    }
                }
                }
                RowLayout {
                    visible:library.pageIndex===0&&!!library.libraryPickMode;Layout.fillWidth:true
                    QQC.Label {text:qsTr("%1 selected · %2 outside this view").arg(library.markedImages().length).arg(library.markedImages().filter(function(u){return library.entries.indexOf(u)<0}).length);Layout.fillWidth:true;color:Native.Appearance.colors.text}
                    ArcaneButton {text:qsTr("Use Entire Folder");visible:!library.libraryPickAdding&&!!library.selectedFolderUrl();onClicked:library.finishSetLibrarySelection(true,library.selectedFolderUrl());QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("Link this library folder recursively and keep its membership updated.")}
                    ArcaneButton {objectName:"sharedLibraryConfirm";text:library.libraryPickConfirmText;highlighted:true;enabled:library.markedImages().length>0;onClicked:library.finishSetLibrarySelection(true,"")}
                }
                Item {visible:library.pageIndex!==0;Layout.fillWidth:true}
                Item {
                    objectName:"settingsFooterSpace"
                    parent:library.activeSettingsHost||globalFooter
                    Layout.preferredWidth:42;Layout.minimumWidth:42;Layout.preferredHeight:34
                }
            }
        }
        ArcaneToolButton {
                    objectName:"workspaceSettings";text:qsTr("Settings");display:QQC.AbstractButton.IconOnly
                    parent:library.contentItem;z:10
                    anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.rightMargin:12;anchors.bottomMargin:15
                    contentItem:Item {ArcaneGlyph {anchors.centerIn:parent;width:20;height:20;glyph:"settings";color:Native.Appearance.colors.text}}
                    width:34;height:34
                    Accessible.name:text;QQC.ToolTip.visible:hovered;QQC.ToolTip.text:text
                    onClicked:advancedPreferences.open()
        }
    }
