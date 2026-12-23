import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Dialogs as Dialogs
import Arcane.Wallpaper.Native 1.0 as Native
import "companionDiscovery.js" as Companions
import "libraryLayout.js" as LibraryLayout
import "librarySelection.js" as Selection
import "collectionSequence.js" as Sequence
import "setWorkspace.js" as Workspace
import "monitorMatrix.js" as Matrix
import "firstRun.js" as FirstRun

Item {
    id:win
    required property var engine
    property var artworkDetailsFor:null
    signal returnToLibrary()
    signal manageSavedGroups()
    signal setCreated(string id)
    signal configureDisplaysRequested()
    property bool useSharedLibrary:false
    signal sharedLibraryRequested(string mode,var urls,var context)
    // A suspended Library selection must never attach to a different draft.
    signal sharedLibraryInvalidated()
    function requestSharedAdditions(forMatrix){
        if(forMatrix&&(!matrix.active||!matrix.item||matrix.item.phase!=="review"))return
        reload()
        var rows=forMatrix?matrix.item.rows:effectiveImages.map(function(u){return {members:{image:u},included:true}})
        var context=Matrix.libraryContext(pool,rows,forMatrix?matrix.item.columns:[],forMatrix?sets:{},function(u){return catalogue.canonicalImage(u)},picker.folderUrl)
        // Index the context by actual Library URLs, not just canonical keys.
        var info={}
        pool.forEach(function(u){info[u]=context[catalogue.canonicalImage(u)]||{kind:"other",scene:""}})
        sharedLibraryRequested(forMatrix?"matrix-add":"single-add",[],info)
    }
    function completeSharedLibrarySelection(mode,urls,folder){
        if(mode==="matrix-add"){if(matrix.active&&matrix.item)matrix.item.addLibraryArtwork(urls);return}
        if(mode==="single-add"){if(editing&&!matrix.active)addManual(urls);return}
        requestCreation(mode,urls,folder)
    }
    property bool embeddedWorkspace:false
    readonly property Item settingsHost:matrix.active&&matrix.item?matrix.item.settingsHost:superSetDialog.opened?superSetDialog.settingsHost:collectionFooter
    property bool expertControls:!embeddedWorkspace
    // A Library creation request is an intent, not just navigation.
    // Snapshot its selection before asking about the previous editor.
    property var pendingCreation:null
    property bool savingForCreation:false
    readonly property bool creationDraftDirty:matrix.active&&matrix.item
        ? matrix.item.dirty||matrix.item.phase!=="review" : superSetDialog.opened?superSetDialog.dirty:dirty
    readonly property bool creationCanSave:matrix.active&&matrix.item
        ? matrix.item.ready : superSetDialog.opened?superSetDialog.valid&&superSetDialog.dirty:editing&&dirty&&!!nameField.text.trim()
    // The window can ask about a draft even while this page is hidden.
    readonly property bool hasUnsavedSet:creationDraftDirty
    readonly property bool canSaveUnsavedSet:creationCanSave
    function saveUnsavedSet(){
        if(!canSaveUnsavedSet)return false
        if(superSetDialog.opened)return superSetDialog.save()
        if(matrix.active&&matrix.item){
            matrix.item.commit(false)
            return !matrix.active
        }
        return save(false)
    }
    function discardUnsavedSet(){
        pendingCreation=null;savingForCreation=false
        creationHandover.close()
        if(superSetDialog.opened){superSetDialog.cancel();return}
        if(matrix.active)matrix.active=false
        load(editId)
    }
    function requestCreation(mode,urls,folder){
        if((mode!=="single"&&mode!=="multi")||engine.assignmentError)return false
        var selection=Array.prototype.slice.call(urls||[])
        if(folder){
            if(!folderScanner.localPath(folder))return false
        }else if(!selection.length||selection.some(function(u){return !catalogue.canonicalImage(u)})){
            announce(qsTr("Choose local wallpaper files."),true);return false
        }
        reload()
        var request={mode:mode,urls:selection,folder:folder||""}
        if(creationDraftDirty){
            pendingCreation=request
            creationHandover.open()
            return false
        }
        return runCreation(request)
    }
    function runCreation(request){
        if(!request)return false
        if(superSetDialog.opened)superSetDialog.close()
        if(matrix.active)matrix.active=false
        load("")
        chooseMonitorMode(request.mode)
        if(request.folder)createFromFolder(request.folder,true)
        else createFromImages(request.urls)
        return editing||matrix.active
    }
    function resolveCreation(choice){
        var request=pendingCreation
        if(!request)return
        if(choice==="cancel"){pendingCreation=null;creationHandover.close();return}
        if(choice==="discard"){
            pendingCreation=null;creationHandover.close();runCreation(request);return
        }
        if(choice!=="save"||!creationCanSave)return
        creationHandover.close()
        if(superSetDialog.opened){pendingCreation=null;if(superSetDialog.save())runCreation(request);return}
        if(matrix.active&&matrix.item){
            savingForCreation=true
            matrix.item.commit(false)
            // A failed transaction keeps its editor and error intact.
            if(matrix.active){savingForCreation=false;pendingCreation=null}
        }else{
            pendingCreation=null
            if(save(false))runCreation(request)
        }
    }
    function requestFolderSet(mode,url){return requestCreation(mode,[],url)}
    function requestMultiSet(urls){return requestCreation("multi",urls,"")}
    readonly property var catalogues:catalogue.data.superSets||({})
    function openCatalogue(id){
        if(creationDraftDirty){announce(qsTr("Save or discard your changes before switching."),true);if(superSetDialog.opened)superSetDialog.notice=win.notice;return}
        if(editing)load(editId)
        superSetDialog.show(id)
    }
    function closeCatalogueForSet(){
        if(!superSetDialog.opened)return true
        if(superSetDialog.dirty){superSetDialog.notice=qsTr("Save or discard your Catalogue changes first.");return false}
        superSetDialog.close();if(editId&&collections[editId])load(editId);return true
    }
    function catalogueCover(record){
        var child=(record.children||[])[0]
        return child?coverFor(child.collectionId,collections[child.collectionId]||{}):""
    }
    Native.WallpaperCatalogue {id:catalogue}
    Native.DisplayControl {id:control}
    Native.DisplayDiscovery {id:playDiscovery}
    property var displays:[]
    readonly property var unregisteredTargets:{
        var screens=playDiscovery.screens // Keep the binding live across display changes.
        return FirstRun.newDisplays(playDiscovery.resolve(catalogue.data.displays||{}),control.endpoints||{})
    }
    function rememberAndPlay(target){
        if(!catalogue.reload()){announce(catalogue.error,true);return}
        playDiscovery.refresh()
        var row=FirstRun.newDisplays(playDiscovery.resolve(catalogue.data.displays||{}),control.endpoints||{}).find(function(r){return FirstRun.sameDisplay(r,target)})
        if(!row){announce(qsTr("The display changed. Choose a display again."),true);return}
        // The explicit Remember and Play button also authorises a port binding
        // when the screen has no unique serial number.
        var id=catalogue.rememberDisplay("",row.label||qsTr("Display %1").arg(row.number),
            row.connector,row.manufacturer||"",row.model||"",row.hardwareKey||"",!row.uniqueHardware)
        if(!id){announce(catalogue.error,true);return}
        engine.reloadAssignments();reload()
        var registered=displays.find(function(d){return d.id===id&&d.available&&d.local&&!d.linked})
        if(!registered){announce(qsTr("Display remembered. It is not ready for playback yet; choose it again when available."),true);return}
        displayDialog.close()
        playOnDisplay(registered)
    }
    readonly property var bindings:catalogue.data.displayCollections||({})
    readonly property var groups:catalogue.data.rotationGroups||({})
    property var selected:[]
    property string anchor:""
    GallerySelectionShortcuts {
        active:win.visible&&win.editing&&!matrix.active&&!win.sequenceActive
        hasSelection:win.selected.length>0
        onSelectAllRequested:win.selectAll()
        onClearRequested:win.clearSelection()
    }
    property int thumbnailWidth:240
    function setGalleryZoom(value){thumbnailWidth=Math.max(120,Math.min(400,Math.round(value)))}
    property bool sequenceActive:false
    property int sequenceThumbnailWidth:300
    // A pure scene set has no visible content tabs. Derive its gallery from
    // the saved membership, not the state of a hidden TabBar.
    readonly property bool setsMode:!editing&&!mixedSet?setIds.length>0:tabs.currentIndex===1
    readonly property var galleryItems:orderMode==="shuffle"?(setsMode?setIds:effectiveImages):sequenceItems(setsMode,false)
    function selectItem(key,modifiers,context){
        if(context){selected=Selection.choose(selected,key,"context");anchor=key;return}
        if(modifiers&Qt.ShiftModifier){
            selected=Selection.range(selected,galleryItems,anchor,key,!!(modifiers&Qt.ControlModifier))
        }else{
            selected=Selection.choose(selected,key,(modifiers&Qt.ControlModifier)?"toggle":"replace")
            anchor=key
        }
    }
    function selectAll(){selected=galleryItems.slice();anchor=selected[0]||""}
    function clearSelection(){selected=[];anchor=""}
    function removeSelected(){
        if(!editing)return
        if(setsMode)setIds=setIds.filter(function(id){return selected.indexOf(id)<0})
        else {
            var keys=selected.map(function(u){return catalogue.canonicalImage(u)})
            images=images.filter(function(u){return keys.indexOf(catalogue.canonicalImage(u))<0})
            // Removing a wallpaper from a folder-backed collection excludes it
            // from future scans as well as removing any explicit membership.
            if(Object.keys(folders).length)
                excludedImages=uniqueImages(excludedImages.concat(keys))
        }
        if(setsMode)setOrder=setOrder.filter(function(id){return setIds.indexOf(id)>=0})
        else imageOrder=imageOrder.filter(function(u){return selected.indexOf(u)<0&&excludedImages.indexOf(u)<0})
        clearSelection()
    }
    function displayLabel(id){var row=displays.find(function(d){return d.id===id});return row?row.label:qsTr("Registered Display")}
    function arrangementLabel(row){
        var members=Array.prototype.map.call(row.members||[],function(id){return win.displayLabel(id)}).join(" + ")
        return win.expertControls?(row.name||members):members
    }
    function activeLabels(id){
        if(!id)return []
        var labels=[]
        Object.keys(bindings).forEach(function(d){if(bindings[d]===id&&!displays.some(function(row){return row.id===d&&row.group&&row.group===superSetDialog.activeId})&&!Object.keys(groups).some(function(g){return groups[g].enabled&&Array.prototype.indexOf.call(groups[g].members||[],d)>=0}))labels.push(displayLabel(d))})
        Object.keys(groups).forEach(function(g){var row=groups[g];if(row.enabled&&row.collectionId===id)labels.push(win.expertControls?win.arrangementLabel(row)+qsTr(" (synchronised)"):qsTr("Synchronised across %1 displays").arg((row.members||[]).length))})
        return labels
    }
    readonly property var compatibleArrangements:Object.keys(groups).filter(function(id){
        var row=groups[id]
        if(!row.enabled)return false
        var members=Array.prototype.slice.call(row.members||[]).sort()
        return setIds.some(function(key){
            return JSON.stringify(Object.keys((sets[key]||{}).members||{}).sort())===JSON.stringify(members)
        })
    })
    readonly property bool canQuickPlay: !!editId && !editing && !dirty &&
        (monitorMode==="multi" ? setIds.length>0 : canPlayIndependent)
    function playSaved(id){
        if(editing||dirty||!id)return
        reload()
        if(catalogue.error||!collections[id]){
            announce(catalogue.error||qsTr("This set no longer exists."),true)
            return
        }
        load(id)
        if(!canQuickPlay){announce(qsTr("Add wallpapers before playing this set."),true);return}
        if(monitorMode==="single"){
            playDiscovery.refresh()
            if(displays.length===1 && displays[0].available && displays[0].local && !displays[0].linked&&!unregisteredTargets.length)
                playOnDisplay(displays[0])
            else displayDialog.showTargets(true)
            return
        }
        var columns=Matrix.commonColumns(setIds,sets)
        if(!columns.length){openSync();return}
        var seconds=Matrix.intervalFor(groups,columns)
        var error=Matrix.playSet(control,groups,columns,id,seconds)
        engine.reloadAssignments()
        reload()
        announce(error||qsTr("Synchronised set applied • %1 s").arg(seconds),!!error)
    }
    function playOnDisplay(row){
        var previous=bindings[row.id]||""
        if(row.group)confirmIndependent.ask(row,previous)
        else setDisplay(row.id,editId)
    }
    function openSync(){
        reload()
        if(compatibleArrangements.length===1){switchArrangement(compatibleArrangements[0]);return}
        if(compatibleArrangements.length>1){arrangementChoice.open();return}
        syncDialog.openFor(editId,[],300,"")
    }
    function switchArrangement(id){
        var row=groups[id]
        if(!row||!row.enabled)return
        syncDialog.openFor(editId,row.members,row.seconds||(row.minutes||5)*60,id)
    }
    readonly property var collections:catalogue.data.collections||({})
    readonly property var sets:catalogue.data.sets||({})
    property string monitorMode:"single"
    readonly property var collectionList:Workspace.visibleSets(collections,monitorMode)
    property real setSidebarWidth:0
    property bool setsSidebarOpen:true
    property bool sidebarPreferencesLoaded:false
    readonly property real effectiveSetSidebarWidth:Math.max(160,Math.min(640,setSidebarWidth>0?setSidebarWidth:Math.min(265,width*0.23),Math.max(160,width-340)))
    function restoreSidebarPreferences(){
        var p=catalogue.data.libraryPreferences||{}
        setSidebarWidth=p.setsSidebarWidth===undefined?0:p.setsSidebarWidth
        setsSidebarOpen=p.setsSidebarOpen===undefined?true:p.setsSidebarOpen
        sidebarPreferencesLoaded=true
    }
    function saveSidebarPreferences(){
        if(!catalogue.saveSetsSidebar(setsSidebarOpen,Math.round(setSidebarWidth)))announce(catalogue.error,true)
    }
    function toggleSetsSidebar(){setsSidebarOpen=!setsSidebarOpen;saveSidebarPreferences()}
    readonly property bool hasMultiCategory:sidebarSets.some(function(r){return r.category==="multi"})
    readonly property string setContentSummary:mixedSet?qsTr("%1 wallpapers · %2 scenes").arg(effectiveImages.length).arg(setIds.length):setsMode?qsTr("%1 scenes").arg(setIds.length):qsTr("%1 wallpapers").arg(effectiveImages.length)
    readonly property string setManagementSummary:original.monitorFolder?qsTr("Linked Folder"):hasFolders?qsTr("Folder-backed set"):qsTr("Manually Managed")
    readonly property var sidebarSets:Workspace.sidebarSets(collections).concat(Object.keys(catalogues).map(function(id){
        return {id:id,label:catalogues[id].name,category:"catalogue"}
    }).sort(function(a,b){return a.label.localeCompare(b.label)}))
    property var collapsedCategories:[]
    readonly property var visibleSidebarSets:sidebarSets.filter(function(r,i){return collapsedCategories.indexOf(r.category)<0||i===0||sidebarSets[i-1].category!==r.category})
    function toggleCategory(key){collapsedCategories=collapsedCategories.indexOf(key)>=0?collapsedCategories.filter(function(k){return k!==key}):collapsedCategories.concat([key])}
    Native.DisplayDiscovery {id:galleryDiscovery}
    readonly property var galleryScreens:{var screens=galleryDiscovery.screens;return galleryDiscovery.resolve(catalogue.data.displays||{}).screens}
    function galleryMonitors(members){
        var ids=Object.keys(members)
        var rows=ids.map(function(id){return displays.find(function(d){return d.id===id})||{id:id,width:0,height:0}})
        return Matrix.visualColumns(rows,ids,galleryScreens)
    }
    readonly property bool mixedSet:setIds.length>0&&(images.length>0||hasFolders)
    function editSelected(){
        if(!editId||editing||dirty)return
        if(monitorMode==="multi"&&!mixedSet&&setIds.length>0)openMatrix("",editId)
        else beginEdit()
    }
    function chooseMonitorMode(mode){
        if(editing||dirty||mode===monitorMode)return
        monitorMode=mode
        load(collectionList.length?collectionList[0].id:"")
    }
    readonly property var setList:Object.keys(sets).map(function(id){return {id:id,label:sets[id].name}}).sort(function(a,b){return a.label.localeCompare(b.label)||a.id.localeCompare(b.id)})
    property string editId:""
    property bool editing:false
    readonly property bool showingCollection:!!editId||editing
    function coverFor(id,record){
        var manual=record.images||[]
        if(manual.length)return manual[0]
        var refs=record.sets||[]
        for(var i=0;i<refs.length;i++){var m=(sets[refs[i]]||{}).members||{},keys=Object.keys(m);if(keys.length)return m[keys[0]]}
        return id===editId&&effectiveImages.length?effectiveImages[0]:""
    }
    function browseFallback(){
        var available=sidebarSets.filter(function(r){return !!collections[r.id]})
        var choice=available.find(function(r){return r.id===editId})||available.find(function(r){return activeLabels(r.id).length>0})||available.find(function(r){return Workspace.matches(collections[r.id],monitorMode)})||available[0]
        load(choice?choice.id:"")
    }
    function beginEdit(){if(editId){sharedLibraryInvalidated();editing=true;clearSelection()}}
    function finishEdit(){if(!dirty){sharedLibraryInvalidated();sequenceActive=false;editing=false;clearSelection()}}
    property var original:({})
    property var images:[]
    property var setIds:[]
    property var folders:({})
    property var excludedImages:[]
    property string orderMode:"shuffle"
    property var imageOrder:[]
    property var setOrder:[]
    function sequenceLabel(id,forSets){
        return forSets?((sets[id]||{}).name||id):engine.filenameFor(id)
    }
    function sequenceItems(forSets,includeDormant){
        var active=forSets?setIds.slice():effectiveImages.slice()
        var preferred=forSets?setOrder:imageOrder
        // Show saved folder entries even when a source is unavailable.
        if(includeDormant!==false&&!forSets&&hasFolders)active=Sequence.unique(active.concat(preferred.filter(function(u){return excludedImages.indexOf(u)<0})))
        var ordered=Sequence.unique(active).sort(function(a,b){
            return Sequence.naturalCompare(sequenceLabel(a,forSets),sequenceLabel(b,forSets))||Sequence.compareText(a,b)
        })
        if(orderMode==="filename")return ordered
        var leading=preferred.filter(function(id){return active.indexOf(id)>=0})
        return Sequence.unique(leading.concat(ordered))
    }
    function setSequenceMode(mode){
        if(!editing)return
        if(mode==="custom"&&orderMode!=="custom"){
            if(!imageOrder.length)imageOrder=sequenceItems(false)
            if(!setOrder.length)setOrder=sequenceItems(true)
        }
        orderMode=mode
    }
    function moveSequence(id,where,forSets){
        if(!editing||orderMode!=="custom")return
        var current=sequenceItems(forSets),i=current.indexOf(id)
        if(i<0)return
        var target=where==="first"?0:where==="last"?current.length-1:where==="up"?Math.max(0,i-1):Math.min(current.length-1,i+1)
        if(target===i)return
        current.splice(i,1);current.splice(target,0,id)
        if(forSets)setOrder=current;else imageOrder=current
    }
    function dropSequence(id,target,after,forSets,expected){
        if(!editing||orderMode!=="custom"||forSets!==setsMode)return
        var current=sequenceItems(forSets)
        if(JSON.stringify(current)!==JSON.stringify(expected))return
        var next=Sequence.moveRelative(current,id,target,after)
        if(JSON.stringify(next)===JSON.stringify(current))return
        if(forSets)setOrder=next;else imageOrder=next
    }
    readonly property bool hasFolders:Object.keys(folders).length>0
    readonly property bool hasEnabledFolders:Object.keys(folders).some(function(path){return folders[path].enabled})
    Native.LibrarySourceScanner {
        id:folderScanner
        folders:win.visible?win.folders:({})
    }
    readonly property var membership:catalogue.collectionMembership(
        {images:images,folders:folders,excludedImages:excludedImages},[],
        folderScanner.files,folderScanner.status)
    readonly property var effectiveImages:Array.prototype.slice.call(membership.members||[])
    readonly property var discoveredImages:Array.prototype.slice.call(membership.dynamic||[])
    readonly property bool canPlayIndependent:effectiveImages.length>0||hasEnabledFolders
    readonly property string collectionKind:hasFolders?(images.length||setIds.length?qsTr("Hybrid"):qsTr("Dynamic")):qsTr("Manual")
    property var pool:[]
    property bool started:false
    property string notice:""
    property bool problem:false
    readonly property bool dirty:signature(nameField.text,images,setIds,folders,excludedImages,orderMode,imageOrder,setOrder)!==signature(original.name||"",original.images||[],original.sets||[],original.folders||{},original.excludedImages||[],original.orderMode||"shuffle",original.imageOrder||[],original.setOrder||[])
    function signature(name,urls,refs,rules,excluded,mode,orderedImages,orderedSets){
        return JSON.stringify([name.trim(),Array.prototype.slice.call(urls),Array.prototype.slice.call(refs),
            Object.keys(rules).sort().map(function(p){return [p,!!rules[p].enabled,!!rules[p].recursive]}),
            Array.prototype.slice.call(excluded).sort(),mode,Array.prototype.slice.call(orderedImages),Array.prototype.slice.call(orderedSets)])
    }
    function addFolder(url,recursive){
        var path=folderScanner.localPath(url)
        if(!path){announce(qsTr("Choose an absolute local folder."),true);return}
        if(folders[path])return
        var next=Object.assign({},folders)
        next[path]={enabled:true,recursive:!!recursive}
        folders=next
    }
    function setFolder(path,enabled,recursive){
        if(!folders[path])return
        var next=Object.assign({},folders)
        next[path]={enabled:enabled,recursive:recursive}
        folders=next
    }
    function removeFolder(path){
        var next=Object.assign({},folders)
        delete next[path]
        folders=next
    }
    function addManual(urls){
        var keys=urls.map(function(u){return catalogue.canonicalImage(u)}).filter(function(u){return !!u})
        images=uniqueImages(images.concat(keys))
        excludedImages=excludedImages.filter(function(u){return keys.indexOf(catalogue.canonicalImage(u))<0})
    }
    function restoreExcluded(url){
        excludedImages=excludedImages.filter(function(u){return u!==url})
    }
    function origin(url){
        var key=catalogue.canonicalImage(url)
        var manual=images.some(function(u){return catalogue.canonicalImage(u)===key})
        var dynamic=discoveredImages.indexOf(key)>=0
        return manual&&dynamic?qsTr("Manual + folder"):dynamic?qsTr("Folder"):qsTr("Manual")
    }
    function monitorTags(columns){
        var tags={}
        columns.forEach(function(id){var row=displays.find(function(d){return d.id===id});tags[id]=row?String(row.monitorTag||"").trim():""})
        return tags
    }
    function linkSelectedMonitorFolder(url){
        reload()
        var path=folderScanner.localPath(url),columns=Matrix.commonColumns(setIds,sets)
        if(!path||!columns.length){announce(qsTr("Choose a local folder and a set with one consistent monitor layout."),true);return}
        if(!catalogue.linkMonitorFolder(editId,original,path,monitorTags(columns))){announce(catalogue.error,true);return}
        engine.reloadAssignments();reload();load(editId);announce(qsTr("Live folder linked. Complete new pairs will join this set automatically."),false)
    }
    Dialogs.FolderDialog {
        id:linkMonitorFolderDialog
        title:qsTr("Link Live Multi-Monitor Folder")
        onAccepted:win.linkSelectedMonitorFolder(selectedFolder)
    }
    function reload(){
        catalogue.reload()
        if(!superSetDialog.opened&&editId&&!editing&&!dirty&&!matrix.active&&collections[editId]&&JSON.stringify(original)!==JSON.stringify(collections[editId])){
            var keep=selected.slice(),oldAnchor=anchor
            load(editId);selected=keep.filter(function(k){return galleryItems.indexOf(k)>=0});anchor=selected.indexOf(oldAnchor)>=0?oldAnchor:""
        }
        var live=control.libraryDisplays(catalogue.data.displays||({}))
        if(JSON.stringify(live)!==JSON.stringify(displays))displays=live
        var next=engine.centralFiles()
        if(JSON.stringify(next)!==JSON.stringify(pool))pool=next
    }
    function load(id){
        sharedLibraryInvalidated()
        sequenceActive=false
        editing=false
        editId=collections[id]?id:""
        if(editId&&!Workspace.matches(collections[id],monitorMode))monitorMode=monitorMode==="single"?"multi":"single"
        original=editId?JSON.parse(JSON.stringify(collections[id])):({})
        images=Array.prototype.slice.call(original.images||[])
        setIds=Array.prototype.slice.call(original.sets||[])
        folders=JSON.parse(JSON.stringify(original.folders||{}))
        excludedImages=Array.prototype.slice.call(original.excludedImages||[])
        orderMode=original.orderMode||"shuffle"
        imageOrder=Array.prototype.slice.call(original.imageOrder||[])
        setOrder=Array.prototype.slice.call(original.setOrder||[])
        nameField.text=original.name||""
        tabs.currentIndex=monitorMode==="multi"||( !(original.images||[]).length&&!Object.keys(original.folders||{}).length&&(original.sets||[]).length)?1:0
        clearSelection()
        successNoticeTimer.stop();notice="";problem=false
    }
    function uniqueImages(urls){
        var keys={},result=[]
        urls.forEach(function(url){var key=Companions.key(url);if(!keys[key]){keys[key]=true;result.push(url)}})
        return result
    }
    function draft(urls){
        load("")
        editing=true
        if(urls.length){monitorMode="single";tabs.currentIndex=0}
        images=uniqueImages(urls)
        var folder=urls.length?Companions.directory(urls[0]):""
        if(folder && urls.every(function(u){return Companions.directory(u)===folder}))nameField.text=folder.slice(folder.lastIndexOf("/")+1)
    }
    function requestDraft(urls){
        return requestCreation("single",urls,"")
    }
    function requestLoad(id,create){
        if(!closeCatalogueForSet())return
        if(dirty){discard.pendingId=id;discard.pendingImages=[];discard.createDraft=!!create;discard.open();return}
        if(create)draft([]);else load(id)
    }
    Timer {id:successNoticeTimer;interval:5000;repeat:false;onTriggered:if(!win.problem)win.notice=""}
    function announce(message,error){successNoticeTimer.stop();notice=message;problem=error;if(message&&!error)successNoticeTimer.restart()}
    function save(play){
        if(!editing)return false
        var creating=!editId
        var id=catalogue.saveCollectionOrdered(editId,original,nameField.text,images,setIds,folders,excludedImages,orderMode,imageOrder,setOrder)
        if(!id){announce(catalogue.error,true);return false}
        reload()
        if(!Workspace.matches(collections[id]||{},monitorMode))monitorMode=monitorMode==="single"?"multi":"single"
        load(id);announce(qsTr("Set saved."),false)
        if(creating)setCreated(id)
        if(play)playSaved(id)
        return true
    }
    function requestDelete(id){
        if(editing||dirty||!collections[id])return
        if(!catalogue.reload()){announce(catalogue.error,true);return}
        if(!collections[id]){announce(qsTr("This set no longer exists."),true);return}
        var affected=Object.keys(catalogues).filter(function(key){
            var row=catalogues[key]
            return (row.children||[]).some(function(c){return c.collectionId===id})||Object.keys(row.fallbacks||{}).some(function(d){return row.fallbacks[d].collectionId===id})
        })
        if(affected.length){announce(qsTr("Remove this set from these Catalogues before deleting it: %1").arg(affected.map(function(key){return catalogues[key].name}).join(", ")),true);return}
        var links=Workspace.deletionLinks(id,groups,bindings)
        confirmDelete.targetId=id
        confirmDelete.expected=JSON.parse(JSON.stringify(collections[id]))
        confirmDelete.links=links
        var lines=[qsTr("Delete “%1”?").arg(collections[id].name)]
        var names=Object.keys(links.groups).map(function(key){
            var g=links.groups[key]
            return g.name+(g.enabled?qsTr(" (active)"):qsTr(" (inactive)"))
        })
        if(names.length)lines.push(qsTr("These arrangements will use All Compatible Scenes. Active arrangements will keep playing if compatible scenes remain; inactive ones will stay off.")+"\n• "+names.join("\n• "))
        if(links.displays.length)lines.push(qsTr("Independent playback will return to folder rotation on %1.").arg(links.displays.map(function(key){return win.displayLabel(key)}).join(", ")))
        lines.push(qsTr("Original wallpapers, standalone scenes and scenes shared with other sets will be kept. Scenes managed only by this set will be removed."))
        confirmDelete.prompt=lines.join("\n\n")
        confirmDelete.open()
    }
    function remove(id,expected,links){
        if(!catalogue.removeReviewedCollection(id,expected,links.groups,links.displays)){announce(catalogue.error,true);return}
        engine.reloadAssignments()
        reload()
        if(editId===id)browseFallback()
        announce(qsTr("Set deleted. Original wallpapers are unchanged."),false)
    }
    function setDisplay(id,collection){
        var expected=bindings[id]||""
        if(!catalogue.reload()){announce(catalogue.error,true);return}
        var row=control.libraryDisplays(catalogue.data.displays||({})).find(function(d){return d.id===id})
        if(collection && row && row.available && (!row.local||row.linked)){
            announce(qsTr("Switch this display to local independent playback first."),true);return
        }
        if(!catalogue.setDisplayCollection(id,expected,collection)){
            announce(catalogue.error,true);return
        }
        reload();engine.reloadAssignments()
        announce(collection?qsTr("Collection selected. Resume the display slideshow if paused."):qsTr("Collection cleared; previous folder settings retained."),false)
    }
    function toggleSet(id,checked){
        if(checked && setIds.indexOf(id)<0)setIds=setIds.concat([id])
        else if(!checked){setIds=setIds.filter(function(s){return s!==id});setOrder=setOrder.filter(function(s){return s!==id})}
    }
    onVisibleChanged:if(visible){reload();if(!sidebarPreferencesLoaded)restoreSidebarPreferences();if(!started||(!collections[editId]&&!editing&&!matrix.active)){started=true;browseFallback()}}
    Component.onCompleted:if(visible&&!started){reload();restoreSidebarPreferences();started=true;browseFallback()}
    Timer {interval:2000;repeat:true;running:win.visible;onTriggered:win.reload()}
    QQC.Dialog {
        id:creationHandover
        objectName:"newSetHandover"
        title:qsTr("Unsaved Changes")
        modal:true;anchors.centerIn:parent
        width:Math.min(win.width-24,460)
        closePolicy:QQC.Popup.CloseOnEscape
        onRejected:win.pendingCreation=null
        contentItem:ColumnLayout {
            spacing:12
            QQC.Label {
                Layout.fillWidth:true;wrapMode:Text.WordWrap
                text:qsTr("Save the current set before creating a new one, discard its unsaved changes, or keep editing it.")
            }
            RowLayout {
                Layout.fillWidth:true
                Item {Layout.fillWidth:true}
                ArcaneButton {objectName:"cancelNewSet";text:qsTr("Cancel");onClicked:win.resolveCreation("cancel")}
                ArcaneButton {objectName:"discardForNewSet";text:qsTr("Discard");onClicked:win.resolveCreation("discard")}
                ArcaneButton {objectName:"saveForNewSet";text:qsTr("Save");enabled:win.creationCanSave;highlighted:true;onClicked:win.resolveCreation("save")}
            }
        }
    }
    QQC.Dialog {
        id:discard;title:qsTr("Discard unsaved changes?");modal:true;anchors.centerIn:parent
        property string pendingId:""
        property var pendingImages:[]
        property bool createDraft:false
        standardButtons:QQC.Dialog.Yes|QQC.Dialog.No
        onAccepted:{if(createDraft)win.draft(pendingImages);else win.load(pendingId);pendingImages=[];createDraft=false}
        onRejected:{pendingImages=[];createDraft=false}
        QQC.Label {text:qsTr("Your unsaved collection edits will be lost.")}
    }
    QQC.Dialog {
        id:confirmDelete;title:qsTr("Delete set?");modal:true;anchors.centerIn:parent
        property string targetId:""
        property var expected:({})
        property var links:({groups:{},displays:[]})
        property string prompt:""
        width:Math.min(win.width-24,500)
        height:Math.min(win.height-24,deleteText.implicitHeight+150)
        onAccepted:win.remove(targetId,expected,links)
        contentItem:QQC.ScrollView {
            id:deleteScroll
            clip:true
            contentWidth:availableWidth
            QQC.Label {
                id:deleteText
                width:deleteScroll.availableWidth
                text:confirmDelete.prompt
                textFormat:Text.PlainText
                wrapMode:Text.Wrap
            }
        }
        footer:QQC.DialogButtonBox {
            ArcaneButton {text:qsTr("Cancel");QQC.DialogButtonBox.buttonRole:QQC.DialogButtonBox.RejectRole}
            ArcaneButton {
                text:Object.keys(confirmDelete.links.groups).length?qsTr("Detach and delete"):qsTr("Delete set")
                QQC.DialogButtonBox.buttonRole:QQC.DialogButtonBox.AcceptRole
            }
        }
    }
    QQC.Dialog {
        id:arrangementChoice;title:qsTr("Choose Synchronised Arrangement");modal:true;anchors.centerIn:parent
        width:Math.min(win.width-24,600);height:Math.min(win.height-24,360)
        contentItem:ColumnLayout {
            QQC.Label {text:qsTr("Use this collection on an existing arrangement without stopping synchronised playback.");Layout.fillWidth:true;wrapMode:Text.WordWrap}
            ListView {
                id:arrangementList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:5
                model:win.compatibleArrangements
                QQC.ScrollBar.vertical:QQC.ScrollBar {}
                delegate:ArcaneButton {
                    required property string modelData
                    width:Math.max(1,arrangementList.width-12)
                    text:win.arrangementLabel(win.groups[modelData]||{})
                    onClicked:{arrangementChoice.close();win.switchArrangement(modelData)}
                }
            }
            ArcaneButton {text:qsTr("Cancel");Layout.alignment:Qt.AlignRight;onClicked:arrangementChoice.close()}
        }
    }
    SyncPlaybackDialog {
        id:syncDialog;anchors.centerIn:parent;width:Math.min(win.width-24,620);height:Math.min(win.height-24,530)
        onStarted:{win.reload();engine.reloadAssignments();win.announce(qsTr("Synchronised playback started."),false)}
    }
    QQC.Dialog {
        id:confirmIndependent
        title:qsTr("Switch to independent playback?")
        modal:true
        anchors.centerIn:parent
        width:Math.min(win.width-24,520)
        property string displayId:""
        property string previous:""
        property string collectionId:""
        property string groupId:""
        property var snapshot:({})
        property string prompt:""
        function ask(row,current){
            var profile=win.catalogues[row.group]
            var group=win.groups[row.group]
            if(profile&&superSetDialog.activeId===row.group){
                displayId=row.id;previous=current;collectionId=win.editId;groupId=row.group;snapshot=JSON.parse(JSON.stringify(profile))
                prompt=qsTr("Stop Catalogue “%1” and play “%2” on %3? Other displays will return to independent playback.").arg(profile.name).arg(nameField.text).arg(row.label)
                open();return
            }
            if(!group||!group.enabled){win.reload();win.announce(qsTr("Playback changed. Check the displays again."),true);return}
            displayId=row.id
            previous=current
            collectionId=win.editId
            groupId=row.group
            snapshot=JSON.parse(JSON.stringify(group))
            var others=snapshot.members.filter(function(k){return k!==row.id}).map(function(k){return win.displayLabel(k)})
            prompt=qsTr("Use “%1” on %2 and stop synchronised playback for “%3”?").arg(nameField.text).arg(row.label).arg(win.arrangementLabel(group))
                +"\n\n"+qsTr("These monitors will return to their own sets or folders — %1. The arrangement will stay saved.").arg(others.join(", "))
            open()
        }
        onAccepted:{
            var error=control.switchToIndependent(displayId,previous,collectionId,groupId,snapshot)
            win.engine.reloadAssignments()
            win.reload()
            win.announce(error||qsTr("Independent playback selected. Resume the slideshow if paused."),!!error)
        }
        contentItem:QQC.Label {text:confirmIndependent.prompt;textFormat:Text.PlainText;wrapMode:Text.WordWrap}
        footer:QQC.DialogButtonBox {
            ArcaneButton {text:qsTr("Cancel");QQC.DialogButtonBox.buttonRole:QQC.DialogButtonBox.RejectRole}
            ArcaneButton {text:qsTr("Switch to Independent");QQC.DialogButtonBox.buttonRole:QQC.DialogButtonBox.AcceptRole}
        }
    }
    QQC.Dialog {
        id:displayDialog
        objectName:"displayChooser"
        property bool quick:false
        function showTargets(simple){quick=simple;open()}
        title:quick?qsTr("Play “%1” on…").arg(nameField.text):qsTr("Independent display playback")
        modal:true;anchors.centerIn:parent
        width:Math.min(win.width-24,620);height:Math.min(win.height-24,410)
        onOpened:{win.reload();playDiscovery.refresh()}
        contentItem:ColumnLayout {
            QQC.Label {
                visible:win.unregisteredTargets.length>0
                text:qsTr("Choose a display to remember and play your set. You can rename it later in Displays.")
                Layout.fillWidth:true;wrapMode:Text.WordWrap
            }
            QQC.Label {visible:!displayDialog.quick;text:qsTr("Choose a monitor for this set. Switching a synchronised monitor will ask for confirmation first. Clear restores folder rotation.");Layout.fillWidth:true;wrapMode:Text.WordWrap}
            ListView {
                id:displayList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:6
                model:win.displays.concat(win.unregisteredTargets.map(function(r){return Object.assign({},r,{unregistered:true})}))
                QQC.ScrollBar.vertical:QQC.ScrollBar {}
                delegate:Rectangle {
                    id:displayRow;required property var modelData
                    readonly property string currentId:win.bindings[modelData.id]||""
                    width:Math.max(1,displayList.width-16);height:76;radius:5;color:Native.Appearance.colors.panel
                    RowLayout {
                        anchors.fill:parent;anchors.margins:8
                        ColumnLayout {
                            Layout.fillWidth:true
                            QQC.Label {text:displayRow.modelData.unregistered?qsTr("Display %1").arg(displayRow.modelData.number):displayRow.modelData.label;color:Native.Appearance.colors.text;font.bold:true;Layout.fillWidth:true;elide:Text.ElideRight}
                            QQC.Label {text:displayRow.modelData.unregistered?qsTr("Connected · not yet remembered"):displayRow.modelData.group?qsTr("Synchronised • %1").arg(win.arrangementLabel(win.groups[displayRow.modelData.group]||{})||qsTr("Active")):displayRow.currentId && win.collections[displayRow.currentId]?win.collections[displayRow.currentId].name:qsTr("Folder rotation");color:Native.Appearance.colors.muted;Layout.fillWidth:true;elide:Text.ElideRight}
                            QQC.Label {visible:!displayRow.modelData.unregistered&&!displayRow.modelData.available;text:qsTr("Offline — applies when available");color:Native.Appearance.colors.warning;font.pixelSize:11}
                        }
                        ArcaneButton {
                            objectName:displayRow.modelData.unregistered?"rememberAndPlay_"+displayRow.modelData.connector:"playOnDisplay_"+displayRow.modelData.id
                            text:displayRow.modelData.unregistered?qsTr("Remember and Play"):displayRow.modelData.group?qsTr("Use independently…"):
                                displayDialog.quick?qsTr("Play"):
                                displayRow.currentId===win.editId?qsTr("Selected"):qsTr("Use collection")
                            enabled:win.canPlayIndependent&&(displayDialog.quick||!!displayRow.modelData.group||displayRow.currentId!==win.editId)
                                &&(displayRow.modelData.unregistered||!displayRow.modelData.available||(displayRow.modelData.local&&!displayRow.modelData.linked))
                            onClicked:{
                                if(displayRow.modelData.unregistered){win.rememberAndPlay(displayRow.modelData);return}
                                if(displayDialog.quick)displayDialog.close()
                                win.playOnDisplay(displayRow.modelData)
                            }
                        }
                        ArcaneButton {visible:!displayDialog.quick;text:qsTr("Clear");enabled:!!displayRow.currentId&&!displayRow.modelData.group;onClicked:win.setDisplay(displayRow.modelData.id,"")}
                    }
                }
            }
            QQC.Label {
                visible:displayList.count===0
                text:qsTr("No displays are ready for local playback. Open Displays to check your connected monitors. You do not need to run the Setup Wizard.")
                Layout.fillWidth:true;wrapMode:Text.WordWrap
            }
            ArcaneButton {
                objectName:"configurePlaybackDisplays";visible:displayList.count===0
                text:qsTr("Open Displays");Layout.alignment:Qt.AlignHCenter
                onClicked:{displayDialog.close();win.configureDisplaysRequested()}
            }
            QQC.Label {visible:!!win.notice;text:win.notice;color:win.problem?Native.Appearance.colors.danger:Native.Appearance.colors.success;Layout.fillWidth:true;wrapMode:Text.WordWrap}
            ArcaneButton {text:displayDialog.quick?qsTr("Cancel"):qsTr("Done");Layout.alignment:Qt.AlignRight;onClicked:displayDialog.close()}
        }
    }
    QQC.Dialog {
        id:picker;objectName:"addWallpapersPicker";title:creating?qsTr("Choose wallpapers from Library"):qsTr("Add wallpapers");modal:true;anchors.centerIn:parent
        width:Math.min(win.width-24,940);height:Math.min(win.height-24,640)
        property var chosen:[]
        property bool creating:false
        property bool addingToMatrix:false
        property string folderFilter:""
        property bool suggestionsOnly:false
        readonly property var contextRows:creating?[]:addingToMatrix&&matrix.active&&matrix.item?matrix.item.rows:win.effectiveImages.map(function(u){return {members:{image:u},included:true}})
        readonly property var contextInfo:creating?({}):Matrix.libraryContext(win.pool,contextRows,addingToMatrix&&matrix.active&&matrix.item?matrix.item.columns:[],addingToMatrix?win.sets:{},function(u){return catalogue.canonicalImage(u)},picker.folderUrl)
        function info(u){return contextInfo[catalogue.canonicalImage(u)]||{kind:"other",scene:""}}
        readonly property int suggestedCount:win.pool.filter(function(u){return info(u).kind==="suggested"}).length
        function folderUrl(url){var s=String(url);return s.slice(0,s.lastIndexOf("/"))}
        readonly property var libraryFolders:[{path:"",label:qsTr("All Library Folders")}].concat(Array.from(new Set(win.pool.map(function(u){return picker.folderUrl(u)}).filter(function(p){return !!p}))).sort().map(function(p){return {path:p,label:LibraryLayout.folder(p+"/image")}}))
        readonly property var candidates:win.pool.filter(function(u){return (!suggestionsOnly||info(u).kind==="suggested")&&(!folderFilter||picker.folderUrl(u)===folderFilter||picker.folderUrl(u).indexOf(folderFilter+"/")===0)&&(engine.filenameFor(u)+" "+u).toLowerCase().indexOf(pickerSearch.text.toLowerCase())>=0})
        function openForCreation(){
            if(win.useSharedLibrary){win.sharedLibraryRequested(win.monitorMode,[],{});return}
            addingToMatrix=false;creating=true;open()
        }
        function useFolder(){
            if(!creating||!folderFilter)return
            var path=folderFilter;close();win.createFromFolder(path,true)
        }
        function openForMatrix(){if(win.useSharedLibrary){win.requestSharedAdditions(true);return}creating=false;addingToMatrix=true;open()}
        property string rangeAnchor:""
        function select(url,modifiers){
            chosen=Selection.pickerChoice(chosen,candidates,rangeAnchor,url,!!(modifiers&Qt.ShiftModifier))
            if(!(modifiers&Qt.ShiftModifier)||candidates.indexOf(rangeAnchor)<0)rangeAnchor=url
        }
        onOpened:{chosen=[];rangeAnchor="";folderFilter="";libraryFolderChoice.currentIndex=0;pickerSearch.text="";win.reload();suggestionsOnly=!creating&&suggestedCount>0}
        onClosed:{creating=false;addingToMatrix=false;suggestionsOnly=false}
        contentItem:ColumnLayout {
            ArcaneTextField {id:pickerSearch;Layout.fillWidth:true;placeholderText:qsTr("Search Library…");onTextChanged:picker.rangeAnchor=""}
            ArcaneComboBox {id:libraryFolderChoice;objectName:"setLibraryFolderFilter";Layout.fillWidth:true;model:picker.libraryFolders;textRole:"label";currentIndex:0;onActivated:{picker.folderFilter=picker.libraryFolders[currentIndex].path;picker.rangeAnchor=""}}
            RowLayout {
                visible:!picker.creating;Layout.fillWidth:true
                ArcaneCheckBox {objectName:"suggestedArtworkOnly";text:qsTr("Suggested Additions (%1)").arg(picker.suggestedCount);checked:picker.suggestionsOnly;onToggled:{picker.suggestionsOnly=checked;picker.rangeAnchor=""}}
                QQC.Label {text:qsTr("From folders already used by this set");color:Native.Appearance.colors.muted;Layout.fillWidth:true;elide:Text.ElideRight}
            }
            QQC.Label {text:qsTr("Click to toggle individual images. Shift-click to add a range.");Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.muted}
            RowLayout {
                Layout.fillWidth:true
                QQC.Label {text:qsTr("%1 selected").arg(picker.chosen.length)}
                Item {Layout.fillWidth:true}
                ArcaneButton {objectName:"useLibraryFolder";visible:picker.creating&&!!picker.folderFilter;text:qsTr("Use Entire Folder");onClicked:picker.useFolder();QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("Use this existing library folder and keep its membership updated.")}
                ArcaneButton {text:qsTr("Select All Shown");onClicked:picker.chosen=win.uniqueImages(picker.chosen.concat(picker.candidates))}
                ArcaneButton {text:qsTr("Clear");onClicked:{picker.chosen=[];picker.rangeAnchor=""}}
            }
            GridView {
                id:pickerGrid;Layout.fillWidth:true;Layout.fillHeight:true;clip:true
                cellWidth:width/Math.max(1,Math.floor(width/145));cellHeight:116
                model:picker.candidates
                    ScrollTooltipGuard {id:pickerGridTipGuard;viewport:pickerGrid}
                QQC.ScrollBar.vertical:QQC.ScrollBar {}
                delegate:Item {
                    id:tile;required property string modelData
                    readonly property var context:picker.info(modelData)
                    width:pickerGrid.cellWidth;height:pickerGrid.cellHeight
                    Rectangle {anchors.fill:parent;anchors.margins:3;radius:5;color:picker.chosen.indexOf(tile.modelData)>=0?Native.Appearance.colors.selection:Native.Appearance.colors.panel;border.color:picker.chosen.indexOf(tile.modelData)>=0?Native.Appearance.colors.accent:tile.context.kind==="suggested"?Native.Appearance.colors.success:"transparent"}
                    ColumnLayout {
                        anchors.fill:parent;anchors.margins:7;spacing:3
                        ArcanePreview {
                            originalSource:tile.modelData;Layout.fillWidth:true;Layout.fillHeight:true;fillMode:Image.PreserveAspectFit;previewEdge:256;asynchronous:true
                            ArtworkHoverDetails {anchors.fill:parent;artworkUrl:tile.modelData;engine:win.engine;detailsFor:win.artworkDetailsFor;scrollGuard:pickerGridTipGuard;suspended:pickerGrid.moving}
                        }
                        QQC.Label {text:engine.filenameFor(tile.modelData);Layout.fillWidth:true;elide:Text.ElideMiddle;font.pixelSize:11;color:Native.Appearance.colors.text}
                        QQC.Label {visible:tile.context.kind!=="other";text:tile.context.kind==="included"?qsTr("✓ Included"):tile.context.scene?qsTr("Missing: %1").arg(tile.context.scene):qsTr("Suggested");Layout.fillWidth:true;elide:Text.ElideRight;font.pixelSize:10;color:tile.context.kind==="included"?Native.Appearance.colors.muted:Native.Appearance.colors.success}
                    }
                    MouseArea {anchors.fill:parent;onClicked:function(mouse){picker.select(tile.modelData,mouse.modifiers)}}
                }
            }
            RowLayout {
                Item {Layout.fillWidth:true}
                ArcaneButton {text:qsTr("Cancel");onClicked:picker.close()}
                ArcaneButton {objectName:"confirmLibrarySelection";text:picker.addingToMatrix?qsTr("Add to set"):picker.creating?(win.monitorMode==="multi"?qsTr("Review scenes"):qsTr("Create set")):qsTr("Add to set");enabled:picker.chosen.length>0;onClicked:{var urls=picker.chosen.slice(),create=picker.creating,append=picker.addingToMatrix;picker.close();if(append&&matrix.active&&matrix.item)matrix.item.addLibraryArtwork(urls);else if(create)win.createFromImages(urls);else if(!append)win.addManual(urls)}}
            }
        }
    }
    QQC.Dialog {
        id:setPicker;title:qsTr("Add Saved Scenes");modal:true;anchors.centerIn:parent
        width:Math.min(win.width-24,720);height:Math.min(win.height-24,560)
        property var chosen:[]
        property string query:""
        readonly property var candidates:win.setList.filter(function(r){return win.setIds.indexOf(r.id)<0 && r.label.toLowerCase().indexOf(query.trim().toLowerCase())>=0})
        function selectVisible(){var next=chosen.slice();candidates.forEach(function(r){if(next.indexOf(r.id)<0)next.push(r.id)});chosen=next}
        onOpened:{win.reload();chosen=[];query="";sceneSearch.text="";sceneSearch.forceActiveFocus()}
        contentItem:ColumnLayout {
            QQC.Label {text:qsTr("Select saved scenes to add.");Layout.fillWidth:true;wrapMode:Text.WordWrap}
            RowLayout {
                Layout.fillWidth:true
                ArcaneTextField {id:sceneSearch;objectName:"savedSceneSearch";Layout.fillWidth:true;placeholderText:qsTr("Search Saved Scenes…");onTextChanged:setPicker.query=text}
                ArcaneButton {objectName:"selectVisibleScenes";text:qsTr("Select All Visible");enabled:setPicker.candidates.length>0;onClicked:setPicker.selectVisible()}
                ArcaneButton {text:qsTr("Clear Selection");enabled:setPicker.chosen.length>0;onClicked:setPicker.chosen=[]}
            }
            QQC.Label {text:qsTr("%1 matching · %2 selected").arg(setPicker.candidates.length).arg(setPicker.chosen.length);color:Native.Appearance.colors.muted;Layout.fillWidth:true}
            ListView {
                id:setChoices;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:5
                model:setPicker.candidates
                    ScrollTooltipGuard {id:setChoicesTipGuard;viewport:setChoices}
                QQC.ScrollBar.vertical:QQC.ScrollBar {}
                delegate:Rectangle {
                    id:setChoice;required property var modelData
                    width:Math.max(1,setChoices.width-12);height:88;radius:5;color:Native.Appearance.colors.panel
                    RowLayout {
                        anchors.fill:parent;anchors.margins:6
                        Repeater {
                            model:Object.keys((win.sets[setChoice.modelData.id]||{}).members||{}).sort()
                            delegate:ArcanePreview {
                                required property string modelData
                                originalSource:(win.sets[setChoice.modelData.id]||{}).members[modelData]||""
                                ArtworkHoverDetails {anchors.fill:parent;artworkUrl:String(parent.originalSource);engine:win.engine;detailsFor:win.artworkDetailsFor;scrollGuard:setChoicesTipGuard;suspended:setChoices.moving}
                                Layout.preferredWidth:95;Layout.fillHeight:true
                                fillMode:Image.PreserveAspectFit;previewEdge:256;asynchronous:true
                            }
                        }
                        ArcaneCheckBox {
                            Layout.fillWidth:true;text:setChoice.modelData.label
                            checked:setPicker.chosen.indexOf(setChoice.modelData.id)>=0
                            onToggled:{
                                var id=setChoice.modelData.id
                                if(checked&&setPicker.chosen.indexOf(id)<0)setPicker.chosen=setPicker.chosen.concat([id])
                                else if(!checked)setPicker.chosen=setPicker.chosen.filter(function(v){return v!==id})
                            }
                        }
                    }
                }
            }
            QQC.Label {visible:!setChoices.count;text:setPicker.query.trim()?qsTr("No saved scenes match your search."):qsTr("No additional saved scenes available.");Layout.fillWidth:true;wrapMode:Text.WordWrap}
            RowLayout {
                Item {Layout.fillWidth:true}
                ArcaneButton {text:qsTr("Cancel");onClicked:setPicker.close()}
                ArcaneButton {text:qsTr("Add Selected (%1)").arg(setPicker.chosen.length);enabled:setPicker.chosen.length>0;onClicked:{setPicker.chosen.forEach(function(id){win.toggleSet(id,true)});setPicker.close()}}
            }
        }
    }
    Dialogs.FolderDialog {
        id:chooseFolder
        title:qsTr("Add Collection Folder")
        onAccepted:win.addFolder(selectedFolder)
    }
    QQC.Dialog {
        id:foldersDialog
        title:qsTr("Collection Folders and Exclusions")
        modal:true;anchors.centerIn:parent
        width:Math.min(win.width-24,760);height:Math.min(win.height-24,590)
        contentItem:ColumnLayout {
            spacing:8
            QQC.Label {
                text:qsTr("Folder membership updates automatically. Manual images and sets remain separate. Save the collection to apply these changes to playback.")
                Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.muted
            }
            RowLayout {
                Layout.fillWidth:true
                QQC.Label {text:qsTr("Folders");font.bold:true;Layout.fillWidth:true}
                ArcaneButton {text:qsTr("Add Folder…");icon.name:"folder-new";onClicked:chooseFolder.open()}
                ArcaneToolButton {icon.name:"view-refresh";enabled:!folderScanner.scanning;onClicked:folderScanner.rescan()}
            }
            ListView {
                id:folderList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:5
                model:Object.keys(win.folders).sort()
                    ScrollTooltipGuard {id:folderListTipGuard;viewport:folderList}
                QQC.ScrollBar.vertical:QQC.ScrollBar {}
                delegate:Rectangle {
                    id:folderRow;required property string modelData
                    readonly property var rule:win.folders[modelData]||({})
                    readonly property string status:folderScanner.status[modelData]||"waiting"
                    width:Math.max(1,folderList.width-12);height:folderInfo.implicitHeight+14
                    radius:5;color:Native.Appearance.colors.panel
                    ColumnLayout {
                        id:folderInfo;anchors.left:parent.left;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;anchors.margins:7;spacing:3
                        QQC.Label {id:folderPathText;text:folderRow.modelData;Layout.fillWidth:true;elide:Text.ElideMiddle;color:Native.Appearance.colors.text;QQC.ToolTip.visible:folderPathHover.hovered&&folderListTipGuard.allows(folderPathText,folderPathHover.point.position);QQC.ToolTip.delay:600;QQC.ToolTip.text:folderRow.modelData;HoverHandler{id:folderPathHover}}
                        RowLayout {
                            Layout.fillWidth:true
                            ArcaneCheckBox {text:qsTr("Enabled");checked:!!folderRow.rule.enabled;onToggled:win.setFolder(folderRow.modelData,checked,!!folderRow.rule.recursive)}
                            ArcaneCheckBox {text:qsTr("Include Subfolders");checked:!!folderRow.rule.recursive;onToggled:win.setFolder(folderRow.modelData,!!folderRow.rule.enabled,checked)}
                            QQC.Label {
                                Layout.fillWidth:true;elide:Text.ElideRight
                                text:!folderRow.rule.enabled?qsTr("Disabled"):folderRow.status==="ready"?qsTr("%1 images").arg((folderScanner.details[folderRow.modelData]||{}).count||0):folderRow.status==="unavailable"?qsTr("Unavailable"):qsTr("Waiting")
                                color:folderRow.status==="unavailable"?Native.Appearance.colors.warning:Native.Appearance.colors.muted
                            }
                            ArcaneToolButton {id:removeFolderRule;icon.name:"list-remove";onClicked:win.removeFolder(folderRow.modelData);QQC.ToolTip.visible:hovered&&folderListTipGuard.allows(removeFolderRule);QQC.ToolTip.delay:600;QQC.ToolTip.text:qsTr("Remove Folder Rule")}
                        }
                    }
                }
                QQC.Label {anchors.centerIn:parent;visible:!folderList.count;text:qsTr("No collection folders selected");color:Native.Appearance.colors.muted}
            }
            RowLayout {
                Layout.fillWidth:true
                QQC.Label {text:qsTr("Excluded Wallpapers (%1)").arg(win.excludedImages.length);font.bold:true;Layout.fillWidth:true}
                ArcaneButton {text:qsTr("Restore All");enabled:win.excludedImages.length>0;onClicked:win.excludedImages=[]}
            }
            ListView {
                id:excludedList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:4
                model:win.excludedImages
                QQC.ScrollBar.vertical:QQC.ScrollBar {}
                delegate:Rectangle {
                    id:excludedRow;required property string modelData
                    width:Math.max(1,excludedList.width-12);height:58;radius:5;color:Native.Appearance.colors.panel
                    RowLayout {
                        anchors.fill:parent;anchors.margins:5
                        ArcanePreview {originalSource:excludedRow.modelData;Layout.preferredWidth:72;Layout.fillHeight:true;fillMode:Image.PreserveAspectFit;previewEdge:256;asynchronous:true}
                        QQC.Label {text:engine.filenameFor(excludedRow.modelData);Layout.fillWidth:true;elide:Text.ElideMiddle;color:Native.Appearance.colors.text}
                        ArcaneButton {text:qsTr("Restore");onClicked:win.restoreExcluded(excludedRow.modelData)}
                    }
                }
                QQC.Label {anchors.centerIn:parent;visible:!excludedList.count;text:qsTr("No excluded wallpapers");color:Native.Appearance.colors.muted}
            }
            QQC.Label {text:qsTr("Removing a folder or excluding an image never deletes the original files.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
            ArcaneButton {text:qsTr("Done");Layout.alignment:Qt.AlignRight;onClicked:foldersDialog.close()}
        }
    }
    QQC.Dialog {
        id:discardForNew
        title:qsTr("Discard changes and start a new set?")
        modal:true
        anchors.centerIn:parent
        standardButtons:QQC.Dialog.Yes | QQC.Dialog.No
        onAccepted:{win.load(win.editId);Qt.callLater(function(){createMenu.popup()})}
    }
    function startCreation(mode, source) {
        if(!closeCatalogueForSet()||editing||dirty)return
        chooseMonitorMode(mode)
        if(source==="folder")sourceFolder.open()
        else if(source==="images")picker.openForCreation()
        else requestLoad("",true)
    }
    // The toolbar and both sidebar menus share the same creation paths.
    QQC.Action {
        id:newSetAction
        text:qsTr("New Set")
        icon.name:"list-add"
        onTriggered:{
            if(!win.closeCatalogueForSet())return
            if(win.dirty){discardForNew.open();return}
            if(win.editing)win.load(win.editId)
            createMenu.popup()
        }
    }
    QQC.Action {
        id:fromFolder
        text:qsTr("Link External Folder…")
        icon.name:"folder-new"
        enabled:!win.editing&&!win.dirty
        onTriggered:sourceFolder.open()
    }
    QQC.Action {
        id:fromImages
        text:qsTr("Choose from Library…")
        icon.name:"folder-pictures"
        enabled:!win.editing&&!win.dirty
        onTriggered:picker.openForCreation()
    }
    QQC.Menu {
        id:createMenu
        objectName:"setSourceMenu"
        QQC.Menu {
            id:singleCreationMenu;objectName:"singleSetSourceMenu"
            title:qsTr("Single Monitor")
            QQC.MenuItem {visible:win.expertControls;text:qsTr("Link External Folder…");onTriggered:win.startCreation("single","folder")}
            QQC.MenuItem {text:qsTr("Choose from Library…");onTriggered:win.startCreation("single","images")}
            QQC.MenuItem {objectName:"blankSingleSetAction";text:qsTr("Blank Set");onTriggered:win.startCreation("single","blank")}
        }
        QQC.Menu {
            title:qsTr("Multi-Monitor")
            QQC.MenuItem {visible:win.expertControls;text:qsTr("Link External Folder…");onTriggered:win.startCreation("multi","folder")}
            QQC.MenuItem {text:qsTr("Choose from Library…");onTriggered:win.startCreation("multi","images")}
            QQC.MenuItem {objectName:"blankSetAction";visible:win.expertControls;text:qsTr("Blank Set (Advanced)");onTriggered:win.startCreation("multi","blank")}
        }
        QQC.MenuItem {objectName:"newCatalogueAction";text:qsTr("Catalogue");onTriggered:win.openCatalogue("")}
    }
    QQC.Action {
        id:manageGroupsAction
        text:qsTr("Manage Scenes…")
        icon.name:"view-grid"
        enabled:win.expertControls&&win.embeddedWorkspace&&!win.editing&&!win.dirty
        onTriggered:win.manageSavedGroups()
    }
    QQC.Menu {
        id:multiCategoryMenu
        objectName:"multiCategoryMenu"
        QQC.MenuItem {action:manageGroupsAction}
    }
    QQC.Menu {
        id:sidebarMenu
        objectName:"emptySidebarMenu"
        QQC.MenuItem {action:newSetAction}
        QQC.MenuItem {action:fromFolder;visible:win.expertControls}
        QQC.MenuItem {action:fromImages}
        QQC.MenuSeparator {visible:win.expertControls&&win.embeddedWorkspace}
        QQC.MenuItem {action:manageGroupsAction;visible:win.expertControls&&win.embeddedWorkspace}
    }
    QQC.Menu {
        id:setContext
        objectName:"savedSetMenu"
        property string targetId:""
        QQC.MenuItem {text:qsTr("Play");icon.name:"media-playback-start";enabled:!win.editing&&!win.dirty;onTriggered:win.playSaved(setContext.targetId)}
        QQC.MenuItem {text:qsTr("Play on…");enabled:!win.editing&&!win.dirty;onTriggered:{win.load(setContext.targetId);if(win.editId&&(win.canPlayIndependent||win.setIds.length))playMenu.popup()}}
        QQC.MenuItem {text:qsTr("Edit Set");enabled:!win.editing&&!win.dirty;onTriggered:{win.load(setContext.targetId);win.editSelected()}}
        QQC.MenuItem {text:qsTr("Rename Set…");enabled:!win.editing&&!win.dirty;onTriggered:{win.load(setContext.targetId);win.beginEdit();nameField.forceActiveFocus();nameField.selectAll()}}
        QQC.MenuSeparator {}
        QQC.MenuItem {text:qsTr("Delete Set…");enabled:!win.editing&&!win.dirty;onTriggered:win.requestDelete(setContext.targetId)}
        QQC.MenuSeparator {}
        QQC.MenuItem {action:newSetAction}
        QQC.MenuItem {action:fromFolder;visible:win.expertControls}
        QQC.MenuItem {action:fromImages}
    }
    QQC.Menu {
        id:playMenu
        QQC.MenuItem {text:qsTr("Independent Displays…");icon.name:"video-display";enabled:win.canPlayIndependent;onTriggered:displayDialog.showTargets(false)}
        QQC.MenuItem {text:win.compatibleArrangements.length?qsTr("Switch synchronised set…"):qsTr("Synchronised displays…");icon.name:"view-grid";enabled:win.setIds.length>0;onTriggered:win.openSync()}
        QQC.MenuItem {text:qsTr("New Synchronised Arrangement…");visible:win.compatibleArrangements.length>0;enabled:win.setIds.length>0;onTriggered:syncDialog.openFor(win.editId,[],300,"")}
        QQC.MenuSeparator {}
        QQC.MenuItem {text:qsTr("Manage Independent Playback…");onTriggered:displayDialog.showTargets(false)}
    }
    QQC.Menu {
        id:setWhitespaceMenu;objectName:"setWhitespaceMenu"
        QQC.MenuItem {objectName:"editSetFromWhitespace";text:qsTr("Edit Set");enabled:!!win.editId&&!win.editing&&!win.dirty;onTriggered:win.editSelected()}
    }
    QQC.Menu {
        id:itemMenu
        QQC.MenuItem {text:qsTr("Open Image");visible:!win.setsMode;enabled:win.selected.length===1;onTriggered:Qt.openUrlExternally(win.selected[0])}
        QQC.MenuItem {text:qsTr("Select All");visible:win.editing;onTriggered:win.selectAll()}
        QQC.MenuItem {text:qsTr("Remove Selected from Set (%1)").arg(win.selected.length);visible:win.editing;enabled:win.selected.length>0;onTriggered:win.removeSelected()}
    }
    Dialogs.FolderDialog {
        id:sourceFolder
        title:win.monitorMode==="multi"?qsTr("Choose a folder to match across monitors"):qsTr("Choose a wallpaper folder")
        onAccepted:win.createFromFolder(selectedFolder)
    }
    Dialogs.FileDialog {
        id:sourceImages
        title:qsTr("Choose Wallpapers")
        fileMode:Dialogs.FileDialog.OpenFiles
        nameFilters:[qsTr("Wallpapers (*.png *.jpg *.jpeg *.webp *.bmp *.avif)"),qsTr("All files (*)")]
        onAccepted:win.createFromImages(selectedFiles)
    }
    function createFromFolder(url,recursive){
        if(editing||dirty||matrix.active)return
        var path=folderScanner.localPath(url)
        if(!path){announce(qsTr("Choose a local wallpaper folder."),true);return}
        if(monitorMode==="multi"){openMatrix(path,"");return}
        draft([])
        addFolder(url,recursive)
        nameField.text=path.split("/").pop()||qsTr("New Set")
    }
    function createFromImages(urls){
        if(editing||dirty||matrix.active)return
        var chosen=Array.prototype.slice.call(urls).map(function(url){return catalogue.canonicalImage(url)})
        if(!chosen.length||chosen.some(function(u){return !u})){
            announce(qsTr("Choose local wallpaper files."),true)
            return
        }
        if(monitorMode==="multi")openMatrix("","",chosen)
        else {
            draft(chosen)
            if(!nameField.text)nameField.text=qsTr("New Set")
        }
    }
    function openMatrix(path, id, selection) {
        if (editing || dirty || matrix.active) return
        sharedLibraryInvalidated()
        matrix.existingSetId=id||""
        matrix.active = true
        matrix.item.begin(path, id, selection || [])
    }
    Loader {
        id: matrix
        property string existingSetId:""
        objectName: "monitorReviewLoader"
        anchors.fill: parent
        active: false
        onActiveChanged:if(!active)win.sharedLibraryInvalidated()
        sourceComponent: MonitorMatrix {
            engine: win.engine
            playback: control
            artworkDetailsFor:win.artworkDetailsFor
            expertControls:win.expertControls
            onLibraryRequested: picker.openForMatrix()
            onCancelled: matrix.active = false
            onSaved: function(key, play, error) {
                var continuation=win.savingForCreation?win.pendingCreation:null
                win.savingForCreation=false;win.pendingCreation=null
                var created=!matrix.existingSetId
                matrix.active = false
                if(created)win.setCreated(key)
                win.engine.reloadAssignments()
                win.reload()
                win.monitorMode = "multi"
                // Reveal the saved record even if its category was collapsed.
                win.collapsedCategories=win.collapsedCategories.filter(function(k){return k!=="multi"})
                if(!win.collections[key]){
                    win.announce(qsTr("Set saved, but could not reload its record. Use Refresh to reload the catalogue."),true)
                    return
                }
                win.load(key)
                win.announce(error ? qsTr("Set saved. Playback could not start. %1").arg(error)
                                   : play ? qsTr("Synchronised set applied.") : qsTr("Set saved."), !!error)
                if(continuation)Qt.callLater(function(){win.runCreation(continuation)})
            }
        }
    }
    ColumnLayout {
        visible: !matrix.active
        anchors.fill:parent;anchors.margins:12;spacing:10
        RowLayout {
            Layout.fillWidth:true;Layout.fillHeight:true;spacing:6+6*setsSidebar.reveal
            ArcaneSidebarPanel {
                id:setsSidebar;objectName:"setsSidebar"
                expanded:win.setsSidebarOpen;expandedWidth:win.effectiveSetSidebarWidth
                heading:qsTr("Sets (%1)").arg(win.sidebarSets.length)
                sidebarName:qsTr("Sets sidebar")
                toggleObjectName:"setsSidebarToggle"
                onToggleRequested:win.toggleSetsSidebar()
                animate:win.sidebarPreferencesLoaded&&win.visible
                MouseArea {
                    objectName:"setSidebarBackground"
                    anchors.fill:parent
                    acceptedButtons:Qt.RightButton
                    onClicked:sidebarMenu.popup()
                }
                ColumnLayout {
                    anchors.fill:parent;anchors.margins:4;spacing:6
                    ArcaneButton {objectName:win.setsSidebarOpen?"newCollection":"newCollectionHidden";action:newSetAction;Layout.fillWidth:true;highlighted:!win.showingCollection}
                    ListView {
                        id:sideList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:2
                        model:win.visibleSidebarSets
                    ScrollTooltipGuard {id:sideListTipGuard;viewport:sideList}
                        QQC.ScrollBar.vertical:QQC.ScrollBar {}
                        delegate:Item {
                            id:sidebarEntry
                            required property var modelData
                            required property int index
                            readonly property bool firstInCategory:index===0||!win.visibleSidebarSets[index-1]||win.visibleSidebarSets[index-1].category!==modelData.category
                            width:Math.max(1,sideList.width-10)
                            readonly property bool collapsed:win.collapsedCategories.indexOf(modelData.category)>=0
                            height:(collapsed?0:collectionRow.height)+(firstInCategory?categoryLabel.height+6:0)
                            QQC.ItemDelegate {
                                id:categoryLabel
                                visible:sidebarEntry.firstInCategory
                                width:parent.width;height:30;padding:4
                                text:sidebarEntry.modelData.category==="single"?qsTr("Single Monitor"):sidebarEntry.modelData.category==="multi"?qsTr("Multi-Monitor"):sidebarEntry.modelData.category==="catalogue"?qsTr("Catalogues"):qsTr("Mixed / Unclassified")
                                onClicked:win.toggleCategory(sidebarEntry.modelData.category)
                                TapHandler {
                                    acceptedButtons:Qt.RightButton
                                    enabled:win.embeddedWorkspace&&sidebarEntry.modelData.category==="multi"
                                    onTapped:multiCategoryMenu.popup()
                                }
                                background:ArcaneSelectionSurface {hovered:categoryLabel.hovered}
                                contentItem:RowLayout {
                                    spacing:5
                                    ArcaneGlyph {glyph:sidebarEntry.modelData.category==="single"?"displays":"sets";color:Native.Appearance.colors.accentText;Layout.preferredWidth:16;Layout.preferredHeight:16}
                                    QQC.Label {text:categoryLabel.text;font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true;elide:Text.ElideRight}
                                    QQC.Label {text:String(win.sidebarSets.filter(function(r){return r.category===sidebarEntry.modelData.category}).length);color:Native.Appearance.colors.muted}
                                    ArcaneToolButton {
                                        visible:win.expertControls&&win.embeddedWorkspace&&sidebarEntry.modelData.category==="multi"
                                        icon.name:"view-grid";Layout.preferredWidth:26;Layout.preferredHeight:26;padding:3
                                        enabled:manageGroupsAction.enabled
                                        Accessible.name:manageGroupsAction.text
                                        QQC.ToolTip.visible:hovered;QQC.ToolTip.text:manageGroupsAction.text
                                        onClicked:multiCategoryMenu.popup()
                                    }
                                    QQC.Label {text:sidebarEntry.collapsed?"▸":"▾";color:Native.Appearance.colors.accentText}
                                }
                            }
                            Rectangle {
                            id:collectionRow
                            visible:!sidebarEntry.collapsed
                            property var modelData:sidebarEntry.modelData
                            anchors.bottom:parent.bottom
                            width:parent.width
                            objectName:"savedSet_"+modelData.id
                            readonly property bool isCatalogue:modelData.category==="catalogue"
                            readonly property var record:(isCatalogue?win.catalogues[modelData.id]:win.collections[modelData.id])||({})
                            readonly property var active:isCatalogue?(superSetDialog.activeId===modelData.id?[qsTr("Playing")]:[]):win.activeLabels(modelData.id)
                            readonly property bool chosen:isCatalogue?superSetDialog.opened&&superSetDialog.profileId===modelData.id:!superSetDialog.opened&&win.editId===modelData.id
                            height:Math.max(58,collectionText.implicitHeight+14);radius:7;clip:true
                            color:"transparent"
                            ArcaneSelectionSurface {anchors.fill:parent;selected:collectionRow.chosen;hovered:hover.containsMouse}
                            Rectangle {visible:collectionRow.chosen&&collectionRow.active.length===0;anchors.left:parent.left;anchors.verticalCenter:parent.verticalCenter;width:3;height:parent.height-14;radius:1.5;color:Native.Appearance.colors.accent}
                            Rectangle {visible:collectionRow.active.length>0;anchors.left:parent.left;anchors.top:parent.top;anchors.bottom:parent.bottom;anchors.margins:2;width:3;radius:1;color:Native.Appearance.colors.success}
                            Rectangle {
                                id:cover;anchors.left:parent.left;anchors.leftMargin:7;anchors.verticalCenter:parent.verticalCenter
                                width:48;height:38;radius:4;color:"transparent"
                                ArcanePreview {id:coverImage;anchors.fill:parent;anchors.margins:2;originalSource:collectionRow.isCatalogue?win.catalogueCover(collectionRow.record):win.coverFor(collectionRow.modelData.id,collectionRow.record);fillMode:Image.PreserveAspectFit;previewEdge:256;asynchronous:true}
                                QQC.Label {anchors.centerIn:parent;visible:!coverImage.source.toString()||coverImage.status===Image.Error;text:"▣";color:Native.Appearance.colors.accent;font.pixelSize:20}
                            }
                            ColumnLayout {
                                id:collectionText;anchors.left:cover.right;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;anchors.margins:8;spacing:3
                                QQC.Label {text:collectionRow.modelData.label;color:Native.Appearance.colors.text;font.bold:true;Layout.fillWidth:true;elide:Text.ElideRight}
                                QQC.Label {text:collectionRow.isCatalogue?qsTr("%1 sets").arg((collectionRow.record.children||[]).length):collectionRow.modelData.category==="multi"?qsTr("%1 scenes").arg((collectionRow.record.sets||[]).length):collectionRow.modelData.category==="single"?(Object.keys(collectionRow.record.folders||{}).length?qsTr("%1 folders · %2 manual").arg(Object.keys(collectionRow.record.folders).length).arg((collectionRow.record.images||[]).length):qsTr("%1 wallpapers").arg((collectionRow.record.images||[]).length)):qsTr("%1 wallpapers · %2 scenes").arg((collectionRow.record.images||[]).length).arg((collectionRow.record.sets||[]).length);color:Native.Appearance.colors.muted;font.pixelSize:11;Layout.fillWidth:true;elide:Text.ElideRight}
                                QQC.Label {visible:collectionRow.active.length>0;text:qsTr("Active · %1").arg(collectionRow.active.join(", "));color:Native.Appearance.colors.success;font.pixelSize:11;Layout.fillWidth:true;elide:Text.ElideRight}
                            }
                            MouseArea {
                                id:hover;anchors.fill:parent;hoverEnabled:true;acceptedButtons:Qt.LeftButton|Qt.RightButton
                                onClicked:function(mouse){
                                    if(collectionRow.isCatalogue){win.openCatalogue(collectionRow.modelData.id);if(mouse.button===Qt.RightButton&&superSetDialog.profileId===collectionRow.modelData.id)superSetDialog.openActions();return}
                                    if(!win.closeCatalogueForSet())return
                                    if(mouse.button===Qt.RightButton){setContext.targetId=collectionRow.modelData.id;setContext.popup()}
                                    else {if(win.editId!==collectionRow.modelData.id)win.requestLoad(collectionRow.modelData.id);gallery.forceActiveFocus()}
                                }
                            }
                            QQC.ToolTip.visible:hover.containsMouse&&!setContext.visible&&sideListTipGuard.allows(collectionRow,Qt.point(hover.mouseX,hover.mouseY))
                            QQC.ToolTip.delay:600
                            QQC.ToolTip.text:collectionRow.modelData.label+(collectionRow.active.length?"\n"+collectionRow.active.join(", "):"")
                        }
                        }
                    }
                    QQC.Label {visible:!win.sidebarSets.length;text:qsTr("Create a set to organise your wallpapers.");Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.muted}
                    QQC.Label {visible:win.editing&&!win.editId;text:qsTr("New Set Draft");color:Native.Appearance.colors.accent;Layout.fillWidth:true}
                }
            }
            Rectangle {
                visible:setsSidebar.reveal>0.001;enabled:win.setsSidebarOpen&&setsSidebar.reveal>=0.999
                Layout.preferredWidth:5*setsSidebar.reveal;Layout.fillHeight:true;radius:2;opacity:setsSidebar.reveal
                color:setResize.containsMouse||setResize.pressed?Native.Appearance.colors.accent:Native.Appearance.colors.border
                MouseArea {
                    id:setResize;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.SplitHCursor
                    property real startX:0
                    property real startWidth:0
                    onPressed:function(mouse){startX=mapToItem(null,mouse.x,mouse.y).x;startWidth=win.effectiveSetSidebarWidth}
                    onPositionChanged:function(mouse){if(pressed)win.setSidebarWidth=Math.round(Math.max(160,Math.min(640,win.width-340,startWidth+mapToItem(null,mouse.x,mouse.y).x-startX)))}
                    onReleased:win.saveSidebarPreferences()
                }
            }
            SuperSetDialog {
                id:superSetDialog;catalogueStore:catalogue;playbackControl:control
                Layout.fillWidth:true;Layout.fillHeight:true;visible:opened
                liveDisplays:win.displays;coverFor:function(id,record){return win.coverFor(id,record)}
                onCommitted:{win.engine.reloadAssignments();win.reload()}
                onNewRequested:win.openCatalogue("")
            }
            ColumnLayout {
                Layout.fillWidth:true;Layout.fillHeight:true;spacing:7
                visible:!superSetDialog.opened
                GridLayout {
                    id:setHeader
                    Layout.fillWidth:true;columns:width>=650?2:1
                    columnSpacing:12;rowSpacing:6
                    RowLayout {
                        Layout.fillWidth:true
                    ArcaneGlyph {
                        visible:!win.editing;glyph:win.showingCollection&&win.monitorMode==="multi"?"sets":"library"
                        color:Native.Appearance.colors.accent;Layout.preferredWidth:32;Layout.preferredHeight:32
                    }
                    ColumnLayout {
                        visible:!win.editing;Layout.fillWidth:true;spacing:3
                        QQC.Label {text:win.showingCollection?nameField.text:qsTr("Your Sets");font.pixelSize:24;font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true;elide:Text.ElideRight}
                        QQC.Label {objectName:"setSummary";visible:win.showingCollection&&!win.mixedSet;text:win.setManagementSummary;color:Native.Appearance.colors.muted;Layout.fillWidth:true;elide:Text.ElideRight}
                        QQC.Label {visible:win.showingCollection&&win.mixedSet;text:win.setManagementSummary;color:Native.Appearance.colors.muted;Layout.fillWidth:true;elide:Text.ElideRight}
                    }
                    ArcaneTextField {id:nameField;objectName:"collectionName";visible:win.editing;Layout.fillWidth:true;placeholderText:qsTr("Name Your Set");font.pixelSize:19}
                    }
                    RowLayout {
                        objectName:"setHeaderActions"
                        Layout.alignment:Qt.AlignRight
                        spacing:6
                        ArcaneButton {objectName:win.setsSidebarOpen?"newCollectionCollapsed":"newCollection";action:newSetAction;visible:!win.setsSidebarOpen;highlighted:!win.showingCollection}
                    ArcaneButton {
                        objectName:"playSavedSet"
                        visible:win.showingCollection&&!win.editing
                        text:qsTr("Play Set")
                        icon.name:"media-playback-start"
                        highlighted:true
                        enabled:win.canQuickPlay
                        onClicked:win.playSaved(win.editId)
                    }
                    ArcaneButton {objectName:"editCollection";text:qsTr("Edit Set");icon.name:"document-edit";visible:!win.editing&&!!win.editId;onClicked:win.editSelected()}
                    ArcaneToolButton {
                        objectName:"setActionsMenuButton"
                        visible:(!!win.editId&&!win.editing)||(win.expertControls&&win.embeddedWorkspace);text:"⋮";Accessible.name:qsTr("Set Actions");onClicked:collectionMenu.open()
                        QQC.Menu {id:collectionMenu;objectName:"setActionsMenu"
                             QQC.MenuItem {objectName:"manageScenesAction";action:manageGroupsAction;visible:win.expertControls&&win.embeddedWorkspace}
                             QQC.MenuSeparator {visible:win.expertControls&&win.embeddedWorkspace&&!!win.editId&&!win.editing}
                             QQC.MenuItem {text:qsTr("Edit Scenes…");visible:win.expertControls&&!!win.editId&&!win.editing&&win.setIds.length>0;onTriggered:win.openMatrix("",win.editId)}
                             QQC.MenuItem {text:qsTr("Edit Set Details and Membership…");visible:(win.expertControls||win.mixedSet)&&!!win.editId&&!win.editing;onTriggered:win.beginEdit()}
                             QQC.MenuSeparator {visible:!!win.editId&&!win.editing}
                            QQC.MenuItem {objectName:"linkMonitorFolder";text:win.original.monitorFolder?qsTr("Change Folder…"):qsTr("Link Folder…");visible:win.monitorMode==="multi"&&!win.editing&&!!win.editId;enabled:Matrix.commonColumns(win.setIds,win.sets).length>0&&!win.dirty;onTriggered:linkMonitorFolderDialog.open()}
                            QQC.MenuItem {text:qsTr("Unlink Folder");visible:!!win.editId&&!win.editing&&!!win.original.monitorFolder;onTriggered:{
                                if(catalogue.linkMonitorFolder(win.editId,win.original,"",{})){win.reload();win.load(win.editId);win.announce(qsTr("Live folder unlinked; saved scenes retained."),false)}
                                else win.announce(catalogue.error,true)
                            }}
                        }
                    }
                    }
                }
                QQC.Label {visible:!win.showingCollection;text:qsTr("Choose a saved set or create one to organise your artwork.");Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Native.Appearance.colors.muted}
                QQC.Label {visible:win.activeLabels(win.editId).length>0;text:qsTr("Active on: %1").arg(win.activeLabels(win.editId).join(", "));color:Native.Appearance.colors.success;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                RowLayout {
                    Layout.fillWidth:true;visible:win.showingCollection&&(win.editing||win.mixedSet)
                    QQC.TabBar {
                        id:tabs;Layout.fillWidth:true
                         visible:win.editing||win.mixedSet
                         onCurrentIndexChanged:win.clearSelection()
                        QQC.TabButton {text:qsTr("Wallpapers (%1)").arg(win.effectiveImages.length)}
                        QQC.TabButton {text:qsTr("Scenes (%1)").arg(win.setIds.length)}
                    }
                    SetArtworkButton {
                        objectName:"setAddArtwork"
                        visible:win.editing&&!win.sequenceActive
                        text:win.setsMode?qsTr("Add saved scenes…"):qsTr("Add wallpapers…")
                        symbol:win.setsMode?"scene-add":"artwork-add"
                        explanation:win.setsMode?qsTr("Choose existing scenes for this set."):qsTr("Choose wallpapers from the library.")
                        highlighted:true
                        onClicked:if(win.setsMode)setPicker.open();else if(win.useSharedLibrary)win.requestSharedAdditions(false);else picker.open()
                    }
                    ArcaneButton {objectName:"toggleCollectionSequence";visible:win.editing;text:win.sequenceActive?qsTr("Back to set"):qsTr("Arrange wallpapers…");icon.name:win.sequenceActive?"go-previous":"view-list";onClicked:{win.sequenceActive=!win.sequenceActive;if(win.sequenceActive)sequenceView.selectFirst()}}
                    ArcaneButton {visible:win.editing&&!win.sequenceActive;text:(win.monitorMode==="multi"?qsTr("Single-monitor folders (%1)"):qsTr("Folders (%1)")).arg(Object.keys(win.folders).length);icon.name:"folder";onClicked:foldersDialog.open()}
                }
                RowLayout {
                    Layout.fillWidth:true;visible:win.showingCollection&&(win.editing||win.hasFolders||!!win.original.monitorFolder)
                    QQC.Label {
                        visible:win.editing||win.hasFolders||!!win.original.monitorFolder
                        text:(win.original.monitorFolder?qsTr("Linked folder · %1").arg(win.original.monitorFolder.path):win.hasFolders?qsTr("Folder-backed set"):qsTr("Manually managed set"))+(win.hasFolders?qsTr(" · %1 manual · %2 discovered · %3 excluded").arg(win.images.length).arg(win.discoveredImages.length).arg(win.excludedImages.length):"")
                        color:Native.Appearance.colors.muted;Layout.fillWidth:true;elide:Text.ElideRight
                    }
                    ArcaneButton {
                         objectName:"linkMonitorFolder"
                         visible:win.monitorMode==="multi"&&!win.editing&&!!win.editId
                         text:win.original.monitorFolder?qsTr("Change Folder…"):qsTr("Link folder…")
                         enabled:Matrix.commonColumns(win.setIds,win.sets).length>0&&!win.dirty
                         icon.name:"folder"
                         onClicked:linkMonitorFolderDialog.open()
                     }
                     ArcaneToolButton {
                         visible:win.hasFolders
                         icon.name:"view-refresh";enabled:!folderScanner.scanning;onClicked:folderScanner.rescan()
                        QQC.ToolTip.visible:hovered;QQC.ToolTip.text:qsTr("Rescan Collection Folders")
                    }
                    QQC.BusyIndicator {visible:folderScanner.scanning;running:visible;Layout.preferredHeight:20;Layout.preferredWidth:20}
                }
                QQC.Label {
                    visible:win.hasFolders&&win.membership.ready===false
                    text:(win.membership.unavailable||[]).length?qsTr("A collection folder is unavailable. Playback waits until all enabled folders are accessible."):qsTr("Waiting for collection folders to scan…")
                    color:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap
                }
                Flow {
                    Layout.fillWidth:true;Layout.preferredHeight:childrenRect.height;spacing:5;visible:win.showingCollection&&win.editing&&!win.sequenceActive;layoutDirection:Qt.RightToLeft
                    ArcaneToolButton {visible:win.editing;text:qsTr("Select All");enabled:win.galleryItems.length>0;onClicked:win.selectAll()}
                    ArcaneToolButton {visible:win.editing;text:qsTr("Clear Selection");enabled:win.selected.length>0;onClicked:win.clearSelection()}
                    ArcaneToolButton {visible:win.editing;text:qsTr("Remove Selected (%1)").arg(win.selected.length);icon.name:"list-remove";enabled:win.selected.length>0;onClicked:win.removeSelected()}
                    GalleryZoomBar {
                        id:thumb;sliderName:"setsThumbnailSize";from:120;to:400;stepSize:10;value:win.thumbnailWidth
                        onMoved:function(value){win.setGalleryZoom(value)}
                    }
                }
                Item {
                    Layout.fillWidth:true;Layout.fillHeight:true;visible:!win.sequenceActive
                GridView {
                    id:gallery;objectName:"setsPreviewGallery";anchors.fill:parent;clip:true;focus:visible
                    readonly property real availableWidth:Math.max(1,width-12)
                    readonly property real baseWidth:win.thumbnailWidth*(win.setsMode?1.5:1)
                    readonly property real fitWidth:{
                        var n=Math.max(1,candidateItems.length)
                        var minimum=win.setsMode?180:140
                        var best=0
                        var maxCols=Math.max(1,Math.min(n,Math.floor(availableWidth/minimum)))
                        for(var cols=1;cols<=maxCols;cols++){
                            var rows=Math.ceil(n/cols)
                            var rowBudget=Math.floor(height/rows)
                            if(rowBudget<90)continue
                            var w=Math.min(availableWidth/cols,Math.floor((rowBudget-(win.setsMode?28:24))/(win.setsMode?0.29:0.57)))
                            if(w>=Math.min(minimum,availableWidth))best=Math.max(best,w)
                        }
                        return best||availableWidth/maxCols
                    }
                    cellWidth:win.editing?Math.min(availableWidth,baseWidth):fitWidth
                    cellHeight:win.setsMode?Math.max(win.editing?100:90,Math.ceil(cellWidth*0.29)+(win.editing?36:28)):Math.max(90,Math.ceil(cellWidth*0.57)+24)
                    // Keep a bounded offscreen buffer so images can decode before
                    // entering the viewport, and survive short reverse scrolls.
                    cacheBuffer:LibraryLayout.galleryCacheBuffer(cellHeight,720)
                    readonly property var candidateItems:win.showingCollection&&!win.sequenceActive?win.galleryItems:[]
                    property var stableItems:[]
                    function updateItems(){
                        if(JSON.stringify(stableItems)!==JSON.stringify(candidateItems))stableItems=Array.prototype.slice.call(candidateItems)
                    }
                    onCandidateItemsChanged:updateItems()
                    Component.onCompleted:updateItems()
                    model:stableItems
                    ScrollTooltipGuard {id:galleryTipGuard;viewport:gallery}
                    TapHandler {
                        acceptedButtons:Qt.RightButton
                        enabled:win.showingCollection&&!win.editing&&!win.dirty&&!!win.editId
                        onTapped:function(point){
                            if(gallery.indexAt(point.position.x+gallery.contentX,point.position.y+gallery.contentY)<0)
                                setWhitespaceMenu.popup()
                        }
                    }
                    QQC.ScrollBar.vertical:QQC.ScrollBar {}
                    Keys.onPressed:function(event){
                         if(event.key===Qt.Key_Delete&&event.modifiers===Qt.NoModifier){
                             if(win.editing&&win.selected.length){win.removeSelected();event.accepted=true}
                             else if(!win.editing&&!win.dirty&&win.editId){win.requestDelete(win.editId);event.accepted=true}
                         }
                    }
                    delegate:Item {
                        id:tile;required property string modelData;required property int index
                        width:gallery.cellWidth;height:gallery.cellHeight
                        readonly property var members:win.setsMode?((win.sets[modelData]||{}).members||{}):({"wallpaper":modelData})
                        readonly property var computedMonitorRows:win.setsMode?win.galleryMonitors(members):[]
                        property var monitorRows:[]
                        function updateMonitorRows(){
                            if(JSON.stringify(monitorRows)!==JSON.stringify(computedMonitorRows))monitorRows=computedMonitorRows
                        }
                        onComputedMonitorRowsChanged:updateMonitorRows()
                        Component.onCompleted:updateMonitorRows()
                        readonly property string label:win.setsMode?((win.sets[modelData]||{}).name||modelData):engine.filenameFor(modelData)
                        readonly property bool marked:win.editing&&win.selected.indexOf(modelData)>=0
                        ArcaneSelectionSurface {anchors.fill:parent;anchors.margins:3;selected:tile.marked;hovered:tileMouse.containsMouse&&!gallery.moving;border.color:tile.marked?Native.Appearance.colors.accent:"transparent";border.width:tile.marked?2:0}
                        ColumnLayout {
                            anchors.fill:parent;anchors.margins:5;spacing:win.editing?3:1
                            Item {
                                id:artwork;Layout.fillWidth:true;Layout.fillHeight:true
                                Row {
                                    anchors.fill:parent;spacing:3
                                    Repeater {
                                        model:tile.monitorRows
                                        delegate:ArcanePreview {
                                            required property var modelData
                                            originalSource:tile.members[modelData.id]||""
                                            showUnavailable:true
                                            ArtworkHoverDetails {
                                                objectName:"setArtworkHover"
                                                anchors.fill:parent;artworkUrl:String(parent.originalSource);engine:win.engine;detailsFor:win.artworkDetailsFor
                                                hoverSource:tileMouse;hoverSourceActive:tileMouse.containsMouse
                                                hoverPosition:Qt.point(tileMouse.mouseX,tileMouse.mouseY);hoverRevision:gallery.contentY
                                                scrollGuard:galleryTipGuard;suspended:gallery.moving||tileMouse.pressed||itemMenu.visible||setWhitespaceMenu.visible
                                            }
                                            width:Matrix.columnWidth(modelData,tile.monitorRows,Math.max(1,artwork.width-3*(tile.monitorRows.length-1)))
                                            height:artwork.height
                                            fillMode:Image.PreserveAspectFit;previewEdge:1024
                                            asynchronous:true
                                        }
                                    }
                                }
                                ArcanePreview {
                                    anchors.fill:parent;visible:!win.setsMode;originalSource:win.setsMode?"":tile.modelData;showUnavailable:true;fillMode:Image.PreserveAspectFit;previewEdge:1024;asynchronous:true
                                    ArtworkHoverDetails {
                                        objectName:"singleArtworkHover"
                                        anchors.fill:parent;artworkUrl:tile.modelData;engine:win.engine;detailsFor:win.artworkDetailsFor
                                        hoverSource:tileMouse;hoverSourceActive:tileMouse.containsMouse
                                        hoverPosition:Qt.point(tileMouse.mouseX,tileMouse.mouseY);hoverRevision:gallery.contentY
                                        scrollGuard:galleryTipGuard;suspended:gallery.moving||tileMouse.pressed||itemMenu.visible||setWhitespaceMenu.visible
                                    }
                                }
                            }
                            QQC.Label {text:tile.label;Layout.fillWidth:true;elide:Text.ElideMiddle;color:Native.Appearance.colors.text}
                            QQC.Label {visible:!win.setsMode&&win.hasFolders;text:win.origin(tile.modelData);font.pixelSize:11;color:Native.Appearance.colors.muted}
                        }
                        Rectangle {
                            visible:win.orderMode!=="shuffle"
                            anchors.top:parent.top;anchors.left:parent.left;anchors.margins:10
                            width:Math.max(34,galleryNumber.implicitWidth+14);height:27;radius:4;color:"#e622192d"
                            QQC.Label {id:galleryNumber;anchors.centerIn:parent;text:String(tile.index+1).padStart(2,"0");font.bold:true;color:Native.Appearance.colors.text}
                        }
                        QQC.Label {visible:tile.marked;anchors.top:parent.top;anchors.right:parent.right;anchors.margins:9;text:"✓";font.bold:true;color:Native.Appearance.colors.accentText}
                        MouseArea {
                            id:tileMouse;anchors.fill:parent;hoverEnabled:true;acceptedButtons:Qt.LeftButton|Qt.RightButton
                            onClicked:function(mouse){gallery.forceActiveFocus();if(win.editing){win.selectItem(tile.modelData,mouse.modifiers,mouse.button===Qt.RightButton);if(mouse.button===Qt.RightButton)itemMenu.popup()}else if(mouse.button===Qt.RightButton&&!win.setsMode){win.selected=[tile.modelData];itemMenu.popup()}}
                            onDoubleClicked:function(mouse){if(!win.setsMode&&mouse.button===Qt.LeftButton&&!(mouse.modifiers&(Qt.ControlModifier|Qt.ShiftModifier)))Qt.openUrlExternally(tile.modelData)}
                        }

                    }
                    QQC.Label {anchors.centerIn:parent;visible:win.showingCollection&&!gallery.count;text:win.setsMode?qsTr("No scenes in this set"):qsTr("No wallpapers in this collection");color:Native.Appearance.colors.muted}
                }
                // Intercept modified wheel events before the Flickable can scroll.
                // No mouse buttons are accepted; clicks and ordinary scrolling pass through.
                GalleryZoomWheel {
                    objectName:"setsPreviewZoomWheel";anchors.fill:parent;enabled:win.editing;visible:win.editing
                    onZoomRequested:function(steps){win.setGalleryZoom(win.thumbnailWidth+20*steps)}
                }
                }
                CollectionSequenceView {
                    id:sequenceView
                    objectName:"collectionSequenceView"
                    artworkEngine:win.engine
                    artworkDetailsFor:win.artworkDetailsFor
                    Layout.fillWidth:true;Layout.fillHeight:true
                    visible:win.showingCollection&&win.sequenceActive
                    editing:win.editing
                    forSets:win.setsMode
                    orderMode:win.orderMode
                    entries:visible?win.sequenceItems(forSets):[]
                    setRecords:win.sets
                    // Compare the same canonical identities used by sequenceItems, not
                    // the pretty-decoded playback URL spelling.
                    readableImages:Array.prototype.map.call(win.membership.urls||[],function(u){return catalogue.canonicalImage(u)})
                    thumbnailWidth:win.sequenceThumbnailWidth
                    labelFor:function(id){return win.sequenceLabel(id,win.setsMode)}
                    folderFor:function(id){return Companions.directory(id)}
                    onModeRequested:function(mode){win.setSequenceMode(mode)}
                    onMoveRequested:function(id,where){win.moveSequence(id,where,forSets)}
                    onDropRequested:function(id,target,after,expected){win.dropSequence(id,target,after,forSets,expected)}
                    onThumbnailWidthRequested:function(value){win.sequenceThumbnailWidth=value}
                }
                QQC.Label {visible:!!win.notice||!!catalogue.error;text:win.notice||catalogue.error;color:win.problem||catalogue.error?Native.Appearance.colors.danger:Native.Appearance.colors.success;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                RowLayout {
                    Layout.fillWidth:true;visible:win.showingCollection&&win.editing&&!win.sequenceActive
                    QQC.Label {text:qsTr("Display Order");color:Native.Appearance.colors.muted}
                    DisplayOrderButtons {
                        objectName:"setEditorOrderMode"
                        Layout.fillWidth:true;Layout.minimumWidth:0
                        Layout.minimumHeight:implicitHeight;Layout.preferredHeight:implicitHeight
                        mode:win.orderMode
                        enabled:win.effectiveImages.length>=2||win.setIds.length>=2
                        onModeRequested:function(mode){win.setSequenceMode(mode)}
                    }
                }
                RowLayout {
                    id:collectionFooter
                    visible:win.editing||win.embeddedWorkspace
                    Layout.fillWidth:true
                    QQC.Label {text:win.dirty?qsTr("Unsaved Changes"):"";color:Native.Appearance.colors.warning;Layout.fillWidth:true;elide:Text.ElideRight}
                    ArcaneButton {objectName:"discardCollection";visible:win.editing;text:win.dirty?qsTr("Cancel"):qsTr("Close");onClicked:if(win.editId)win.load(win.editId);else win.browseFallback()}
                    ArcaneButton {objectName:"saveCollection";visible:win.editing&&win.dirty;text:win.activeLabels(win.editId).length?qsTr("Save Changes"):qsTr("Save");enabled:win.dirty&&!!nameField.text.trim();highlighted:win.activeLabels(win.editId).length>0;onClicked:win.save()}
                    ArcaneButton {
                        objectName:"saveAndPlaySingle"
                        visible:win.editing&&win.dirty&&win.activeLabels(win.editId).length===0&&win.monitorMode==="single"
                        text:qsTr("Save and Play…")
                        highlighted:true
                        enabled:win.dirty&&!!nameField.text.trim()&&win.canPlayIndependent
                        onClicked:win.save(true)
                    }
                }
            }
        }
    }
}
