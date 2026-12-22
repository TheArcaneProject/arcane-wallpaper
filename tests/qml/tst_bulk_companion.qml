import QtQuick
import QtQuick.Controls as QQC
import QtTest
import Arcane.Wallpaper.Native 1.0 as Native
import "../../contents/ui" as UI

Item {
    id: host
    width: 1280
    height: 900

    Native.WallpaperCatalogue { id: catalogue }
    QtObject {
        id: fakeEngine
        property string assignmentError: ""
        property var displays: []
        property int reloads: 0
        property string playbackMarker: "unchanged"
        property var libraryFiles:[]
        function startSynchronisedPlayback(columns, key, seconds) {
            playbackMarker = key
            return ""
        }
        function reloadAssignments() { reloads++ }
        function centralFiles() { return libraryFiles }
        function centralDisplays() { return displays }
        function filenameFor(u) { return String(u).split("/").pop() }
    }
    UI.BulkCompanionDialog {
        id: dialog
        parent: host
        engine: fakeEngine
        width: 1100
        height: 780
        x: 30
        y: 30
    }
    Component {
        id: workspaceComponent
        UI.CollectionsPage { width: 1200; height: 850; engine: fakeEngine }
    }
    Component {
        id: reviewComponent
        UI.MonitorMatrix {
            width: 1100
            height: 780
            engine: fakeEngine
            playback: fakeEngine
            property string result: ""
            onSaved: function(key, play, error) { result = key }
        }
    }
    SignalSpy { id: savedSpy; target: dialog; signalName: "saved" }
    SignalSpy { id: reviewSpy; target: dialog; signalName: "reviewRequested" }

    TestCase {
        name: "BulkCompanionIntegration"
        when: windowShown

        function control(name) {
            var item = findChild(dialog,name)
            verify(item !== null && item !== undefined, "Missing control: " + name)
            return item
        }
        function ready() {
            var discover = control("discoverCompanions")
            tryCompare(discover,"enabled",true,10000)
            mouseClick(discover)
            tryCompare(dialog,"analysed",true,5000)
        }
        function start(folder) {
            dialog.openFor([testFixture.urls.starWide,testFixture.urls.starRegular])
            if (folder) dialog.folderPath = testFixture.folder
            tryCompare(dialog,"opened",true,5000)
            tryVerify(function(){return dialog.scope.length === (folder ? 14 : 2)},10000)
        }
        function countSets() {
            verify(catalogue.reload(),catalogue.error)
            return Object.keys(catalogue.data.sets || {}).length
        }

        // Layouts and Flow recalculate on a polish pass, particularly after
        // changing draft mode or loading a new editor. Check actual settled
        // viewport bounds, including the containing toolbar, not transient
        // child positions during the change.
        function checkEditorGeometry(editor,add,gallery,order) {
            var toolbar=add.parent
            var footer=order.parent
            tryVerify(function(){
                if(!add.visible||!order.visible||gallery.height<=0||gallery.width<=0||
                   toolbar.height<=0||footer.height<=0||order.height<=0)return false
                var top=gallery.mapToItem(editor,0,0).y
                var bottom=gallery.mapToItem(editor,0,gallery.height).y
                return toolbar.mapToItem(editor,0,toolbar.height).y<=top+0.5&&
                       footer.mapToItem(editor,0,0).y>=bottom-0.5&&
                       order.mapToItem(editor,0,0).y>=bottom-0.5
            },5000,"Artwork toolbar must be above the gallery and order controls below it")
        }
        function checkArtworkHover(viewport,objectName){
            var target
            tryVerify(function(){
                // Find a real, visible delegate, not a recycled offscreen one.
                var delegate=viewport.itemAtIndex(0)
                target=delegate?findChild(delegate,objectName):null
                return target&&target.visible&&target.width>20&&target.height>20
            },5000,"Missing artwork hover target: "+objectName)
            mouseMove(target,Math.round(target.width/2),Math.round(target.height/2))
            tryVerify(function(){return target.popupActive},5000,"Hover did not open for "+objectName)
            var popup=findChild(target,"artworkHoverPopup")
            tryVerify(function(){return popup&&popup.visible})
            verify(popup.details.heading.length>0)
            verify(popup.text.indexOf("%20")<0)
            mouseMove(viewport,Math.round(viewport.width-3),Math.round(viewport.height-3))
            tryVerify(function(){return !target.popupActive})
        }
        function test_unmatchedTrayWheel() {
            var review=createTemporaryObject(reviewComponent,host,{width:760,height:700})
            verify(review)
            review.displays=[{id:"a",width:3440,height:1440},{id:"b",width:2560,height:1440}]
            review.columns=["a","b"]
            review.phase="review"
            review.rows=[{id:"",name:"Manual",members:{},included:true}]
            var candidates=[]
            for(var i=0;i<20;i++)candidates.push("file:///unmatched/Wallpaper-"+i+".png")
            review.unmatched=candidates
            review.showUnmatched=true
            var tray=findChild(review,"matrixUnmatchedTray")
            var overlay=findChild(review,"matrixUnmatchedContextArea")
            verify(tray&&overlay)
            tryVerify(function(){return tray.visible&&overlay.visible&&overlay.enabled&&tray.width>0&&
                overlay.width===tray.width&&overlay.height===tray.height&&tray.count===20&&tray.contentWidth>tray.width*2})
            wait(50) // Let the model's initial layout and offset restoration settle.
            var before=tray.contentX
            mouseWheel(tray,tray.width/2,tray.height/2,0,-480)
            tryVerify(function(){return tray.contentX>before+100},5000,"Vertical wheel should scroll unmatched artwork horizontally")
            var scrolled=tray.contentX-tray.originX
            review.assign(0,"a",candidates[0])
            tryCompare(tray,"count",19)
            tryVerify(function(){return Math.abs(tray.contentX-tray.originX-scrolled)<2})
            mouseWheel(tray,tray.width/2,tray.height/2,480,0)
            tryVerify(function(){return tray.contentX-tray.originX<scrolled})
            verify(findChild(tray,"matrixUnmatchedScrollbar"))
            mouseWheel(tray,tray.width/2,tray.height/2,0,-480)
            tryVerify(function(){return tray.contentX-tray.originX>100})
            var candidate,cell
            tryVerify(function(){
                candidate=tray.itemAt(tray.contentX+tray.width/2,tray.contentY+40)
                cell=findChild(review,"matrixCell_0_b")
                return candidate&&cell&&cell.visible&&cell.width>0&&cell.height>0
            })
            var source=tray.mapToItem(candidate,tray.width/2,40)
            var target=cell.mapToItem(candidate,cell.width/2,cell.height/2)
            var url=candidate.modelData
            mouseDrag(candidate,Math.round(source.x),Math.round(source.y),
                      Math.round(target.x-source.x),Math.round(target.y-source.y),Qt.LeftButton)
            tryCompare(tray,"count",18)
            compare(review.rows[0].members.b,url)
        }
        function test_bulkWorkflow() {
            verify(catalogue.filePath.indexOf(testFixture.config + "/") === 0,
                   "Refusing to write outside the temporary catalogue")
            compare(countSets(),0)
            var a = catalogue.createDisplay("Ultrawide","TEST-A","test-main")
            var b = catalogue.createDisplay("Secondary","TEST-B","test-secondary")
            verify(a !== "" && b !== "",catalogue.error)
            fakeEngine.displays = [
                {id:a,label:"Ultrawide",monitorTag:"21x9",width:3440,height:1440,available:true,local:true},
                {id:b,label:"Secondary",monitorTag:"16x9",width:2560,height:1440,available:true,local:true}
            ]
            var collection = catalogue.saveCollection("",{},"Test collection",[],[])
            verify(collection !== "",catalogue.error)

            // Real legacy catalogue recovery: do not rename or claim an
            // unreferenced scene until the explicit confirmation is accepted.
            var legacyMembers={}
            legacyMembers[a]=testFixture.urls.starWide
            legacyMembers[b]=testFixture.urls.starRegular
            var legacy=catalogue.saveSet("","Scene 9",legacyMembers)
            verify(legacy,catalogue.error)
            var recovery=createTemporaryObject(reviewComponent,host)
            recovery.begin(testFixture.folder,"")
            tryCompare(recovery,"phase","review",10000)
            var candidate=recovery.rows.find(function(row){return row.recoveryId===legacy})
            verify(candidate)
            compare(candidate.name,"StarWars")
            compare(candidate.id,"")
            recovery.rows.forEach(function(row,index){if(row!==candidate)recovery.update(index,{included:false})})
            recovery.commit(false)
            var confirmation=findChild(recovery,"matrixRecoverScenes")
            tryCompare(confirmation,"opened",true)
            compare(recovery.result,"")
            compare(confirmation.title,"Save Set")
            compare(findChild(recovery,"matrixAdoptScenes").text,"Save Set")
            verify(!findChild(recovery,"matrixKeepOldScenes"))
            var summary=findChild(recovery,"matrixRecoverySummary")
            verify(summary.text.indexOf("Scene 9 → StarWars")>=0)
            verify(summary.text.indexOf("Your original wallpaper files will remain unchanged.")>=0)
            verify(catalogue.reload())
            compare(catalogue.data.sets[legacy].name,"Scene 9")
            mouseClick(findChild(recovery,"matrixCancelRecovery"))
            tryCompare(confirmation,"visible",false)
            compare(recovery.result,"")
            // Keeping the reviewed name must not list a needless rename.
            var candidateIndex=recovery.rows.findIndex(function(row){return row.recoveryId===legacy})
            recovery.update(candidateIndex,{name:"Scene 9"})
            recovery.commit(false)
            tryCompare(confirmation,"opened",true)
            compare(confirmation.renamed.length,0)
            verify(summary.text.indexOf("Scene name to be updated:")<0)
            mouseClick(findChild(recovery,"matrixCancelRecovery"))
            tryCompare(confirmation,"visible",false)
            recovery.update(candidateIndex,{name:"StarWars"})
            recovery.commit(true)
            tryCompare(confirmation,"opened",true)
            compare(confirmation.title,"Save and Play")
            compare(findChild(recovery,"matrixAdoptScenes").text,"Save and Play")
            mouseClick(findChild(recovery,"matrixCancelRecovery"))
            tryCompare(confirmation,"visible",false)
            compare(recovery.result,"")
            recovery.commit(false)
            tryCompare(confirmation,"opened",true)
            mouseClick(findChild(recovery,"matrixAdoptScenes"))
            tryVerify(function(){return recovery.result!==""},5000,recovery.error)
            verify(catalogue.reload())
            compare(countSets(),1)
            compare(catalogue.data.sets[legacy].name,"StarWars")
            compare(catalogue.data.sets[legacy].collectionOwned,true)
            compare(Array.prototype.slice.call(catalogue.data.collections[recovery.result].sets),[legacy])
            verify(catalogue.removeCollection(recovery.result,catalogue.data.collections[recovery.result]),catalogue.error)
            recovery.destroy()
            compare(countSets(),0)

            // A fresh folder should need no manual discovery or catalogue writes.
            var fresh = createTemporaryObject(reviewComponent, host)
            verify(fresh)
            fresh.begin(testFixture.folder, "")
            tryCompare(fresh, "phase", "review", 10000)
            compare(fresh.playable.length, 2)
            compare(fresh.remaining.length, 10)
            compare(fresh.playable[0].id, "")
            fresh.showUnmatched = true
            var first = fresh.remaining[0]
            var before = fresh.rows[0].members[a]
            fresh.assign(0, a, first)
            compare(fresh.remaining.length, 9)
            fresh.assign(0, a, before)
            compare(fresh.remaining.length, 10)
            fresh.move(0, 1)
            compare(fresh.mode, "custom")
            compare(fresh.rows[1].members[a], before)
            fresh.destroy()
            compare(countSets(), 0)
            compare(fakeEngine.playbackMarker, "unchanged")

            // Selection scope, cancellation and explicit approval.
            start(false)
            ready()
            compare(dialog.readyCount,1)
            compare(dialog.approved.length,0)
            compare(control("createCompanions").enabled,false)
            mouseClick(control("approveAllReady"))
            compare(dialog.approved.length,1)
            mouseClick(control("cancelCompanions"))
            tryCompare(dialog,"visible",false)
            compare(countSets(),0)

            // Recursive folder scan, actual native catalogue and metadata index.
            start(true)
            ready()
            compare(dialog.readyCount,2)
            compare(dialog.reviewCount,1)
            compare(dialog.existingCount,0)
            var star = dialog.proposals.find(function(p){return p.name==="StarWars"})
            verify(!!star)
            compare(star.members[a],catalogue.canonicalImage(testFixture.urls.starWide))
            compare(star.members[b],catalogue.canonicalImage(testFixture.urls.starRegular))
            var uncertain = dialog.proposals.find(function(p){return p.status==="review"})
            compare(uncertain.urls.length,10)
            compare(countSets(),0)

            mouseClick(control("approveAllReady"))
            compare(dialog.approved.length,2)
            verify(dialog.approved.indexOf(uncertain.id)<0)
            dialog.setName(star.id,"")
            tryCompare(control("createCompanions"),"enabled",false)
            dialog.setName(star.id,"Renamed Star Wars")
            tryCompare(control("createCompanions"),"enabled",true)
            var scanner = control("bulkScanner")
            scanner.rescan()
            tryCompare(scanner,"scanning",false,10000)
            // Re-run the scope handler with the same content in a different order.
            dialog.updateScope()
            compare(dialog.approved.length,2)
            compare(dialog.names[star.id],"Renamed Star Wars")
            mouseClick(control("clearApprovals"))
            compare(dialog.approved.length,0)
            mouseClick(control("approveAllReady"))
            compare(dialog.approved.length,2)

            var destination = control("collectionDestination")
            var index = dialog.destinations.findIndex(function(d){return d.id===collection})
            verify(index>0)
            destination.currentIndex=index
            savedSpy.clear()
            mouseClick(control("createCompanions"))
            tryCompare(savedSpy,"count",1,5000)
            compare(savedSpy.signalArguments[0][0],2)
            tryCompare(dialog,"visible",false)
            compare(countSets(),2)
            var sets = catalogue.data.sets
            verify(Object.keys(sets).some(function(k){return sets[k].name==="Renamed Star Wars"}))
            compare(catalogue.data.collections[collection].sets.length,2)
            compare(fakeEngine.playbackMarker,"unchanged")

            // A fresh discovery recognises both saved mappings and won't approve them.
            start(true)
            ready()
            compare(dialog.existingCount,2)
            compare(dialog.readyCount,0)
            compare(dialog.reviewCount,1)
            compare(control("approveAllReady").enabled,false)
            compare(control("createCompanions").enabled,false)
            mouseClick(control("cancelCompanions"))
            tryCompare(dialog,"visible",false)
            compare(countSets(),2)

            // Direct folder review reuses both mappings without modifying the
            // source collection. No manual discovery or destination step.
            var matrix = createTemporaryObject(reviewComponent, host)
            verify(matrix)
            matrix.begin(testFixture.folder, "")
            tryCompare(matrix, "phase", "review", 10000)
            compare(matrix.playable.length, 2)
            compare(matrix.unmatched.length, 10)
            compare(matrix.ready, true)
            compare(fakeEngine.playbackMarker, "unchanged")
            matrix.update(0, {included:false})
            compare(matrix.selected.length, 1)
            matrix.commit(true)
            verify(matrix.result !== "", matrix.error)
            compare(fakeEngine.playbackMarker, matrix.result)
            compare(countSets(), 2)
            compare(catalogue.data.collections[collection].sets.length, 2)
            compare(catalogue.data.collections[matrix.result].sets.length, 1)
            // Quick append reuses the saved mapping, preserves the original
            // row/order, and never starts playback or changes another set.
            var sourceRefs=Array.prototype.slice.call(catalogue.data.collections[collection].sets)
            var firstRef=sourceRefs[0],secondRef=sourceRefs[1]
            var quickId=catalogue.saveCollectionOrdered("",{},"Quick multi fixture",[],[firstRef],{},[],"custom",[],[firstRef])
            verify(quickId,catalogue.error)
            var firstRecord=catalogue.data.sets[firstRef]
            var secondRecord=catalogue.data.sets[secondRef]
            var quick=createTemporaryObject(reviewComponent,host,{quickAddMode:true})
            verify(quick)
            quick.begin("",quickId,[])
            compare(quick.rows.length,1)
            var extra=Object.keys(secondRecord.members).map(function(k){return secondRecord.members[k]})
            extra.push(firstRecord.members[a])
            quick.addLibraryArtwork(extra)
            tryCompare(quick,"phase","review",10000)
            compare(quick.selected.length,2)
            compare(quick.rows[0].id,firstRef)
            quick.update(0,{included:false})
            compare(quick.rows[0].included,true)
            verify(!findChild(quick,"matrixPlay").visible)
            verify(!findChild(quick,"matrixAddLibraryArtwork").visible)
            verify(!findChild(quick,"matrixOrderMode").visible)
            verify(findChild(quick,"matrixAddManualScene").enabled)
            verify(!findChild(quick,"matrixSceneContextMenu").visible)
            var saveQuick=findChild(quick,"matrixSave")
            tryVerify(function(){return saveQuick.visible&&saveQuick.enabled})
            mouseClick(saveQuick)
            tryCompare(quick,"result",quickId)
            verify(catalogue.reload(),catalogue.error)
            compare(Array.prototype.slice.call(catalogue.data.collections[quickId].setOrder),[firstRef,secondRef])
            compare(catalogue.data.collections[quickId].orderMode,"custom")
            compare(fakeEngine.playbackMarker,matrix.result)
            compare(countSets(),2)
            verify(catalogue.removeCollection(quickId,catalogue.data.collections[quickId]),catalogue.error)
            quick.destroy()
            var edit = createTemporaryObject(reviewComponent, host)
            edit.begin("", matrix.result)
            compare(edit.playable.length, 1)
            // Real mouse events through the gallery overlay on a saved scene.
            var editGallery=findChild(edit,"matrixPreviewGallery")
            var editMenu=findChild(edit,"matrixSceneContextMenu")
            var checkbox,artwork
            tryVerify(function(){
                var row=editGallery.itemAtIndex(0)
                checkbox=row?findChild(row,"matrixSceneCheck"):null
                artwork=row?findChild(row,"assignedArtworkHover"):null
                return checkbox&&checkbox.visible&&checkbox.width>0&&
                    artwork&&artwork.visible&&artwork.width>20&&artwork.height>20
            })
            mouseClick(checkbox,Math.round(checkbox.width/2),Math.round(checkbox.height/2),Qt.LeftButton)
            tryCompare(checkbox,"checked",false)
            compare(edit.selected.length,0)
            verify(!editMenu.visible)
            mouseClick(artwork,Math.round(artwork.width/2),Math.round(artwork.height/2),Qt.LeftButton)
            tryCompare(checkbox,"checked",true)
            compare(edit.selected.length,1)
            verify(!editMenu.visible)
            mouseClick(artwork,Math.round(artwork.width/2),Math.round(artwork.height/2),Qt.LeftButton)
            tryCompare(checkbox,"checked",false)
            compare(edit.selected.length,0)
            verify(!editMenu.visible)
            mouseClick(checkbox,Math.round(checkbox.width/2),Math.round(checkbox.height/2),Qt.LeftButton)
            tryCompare(checkbox,"checked",true)
            compare(edit.selected.length,1)
            mouseClick(artwork,Math.round(artwork.width/2),Math.round(artwork.height/2),Qt.RightButton)
            tryCompare(editMenu,"opened",true)
            compare(edit.selected.length,1)
            editMenu.close()
            tryCompare(editMenu,"visible",false)
            edit.update(0, {id:""})
            edit.assign(0, a, "")
            compare(edit.ready, false)
            edit.commit(false)
            compare(edit.result, "")
            compare(countSets(), 2)

            // Run both creation paths in the real workspace, using the isolated catalogue.
            var page = createTemporaryObject(workspaceComponent, host)
            verify(page)
            page.reload();page.load(matrix.result)
            page.editSelected()
            var oldLoader=findChild(page,"monitorReviewLoader")
            tryVerify(function(){return oldLoader.active&&oldLoader.item.phase==="review"&&!oldLoader.item.dirty})
            verify(page.requestMultiSet([testFixture.urls.starWide,testFixture.urls.starRegular]))
            tryVerify(function(){return oldLoader.active&&oldLoader.item.phase==="review"&&!oldLoader.item.setId})
            var oldDraft=oldLoader.item
            verify(!page.requestDraft([testFixture.urls.parkWide]))
            var handover=findChild(page,"newSetHandover")
            tryCompare(handover,"opened",true)
            mouseClick(findChild(page,"cancelNewSet"))
            tryCompare(handover,"visible",false)
            compare(oldLoader.item,oldDraft)
            verify(!page.requestDraft([testFixture.urls.parkWide]))
            tryCompare(handover,"opened",true)
            mouseClick(findChild(page,"discardForNewSet"))
            tryVerify(function(){return !oldLoader.active&&page.editing&&page.images.length===1})
            compare(page.images[0],catalogue.canonicalImage(testFixture.urls.parkWide))
            page.load("")
            var sidebar = findChild(page, "setSidebarBackground")
            verify(sidebar)
            tryVerify(function(){ return sidebar.height > 300 })
            mouseClick(sidebar, 20, sidebar.height - 40, Qt.RightButton)
            var menu = findChild(page, "emptySidebarMenu")
            tryCompare(menu, "opened", true)
            menu.close()
            tryCompare(menu, "visible", false)
            var newButton=findChild(page,"newCollection")
            tryVerify(function(){return newButton.visible&&newButton.enabled&&newButton.width>0&&newButton.height>0})
            wait(100)
            mouseClick(newButton)
            var sourceMenu = findChild(page, "setSourceMenu")
            tryCompare(sourceMenu, "opened", true)
            sourceMenu.close()
            tryCompare(sourceMenu, "visible", false)
            // Automatic initial selection may select a multi-monitor set.
            // The real Single Monitor creation menu explicitly chooses this mode.
            var pair = [testFixture.urls.starWide, testFixture.urls.starRegular]
            page.chooseMonitorMode("single")
            page.createFromImages(pair)
            compare(page.images.length, 2)
            compare(page.monitorMode, "single")
            compare(page.editing, true)
            var editorOrder=findChild(page,"setEditorOrderMode")
            verify(editorOrder)
            tryVerify(function(){return editorOrder.visible&&editorOrder.buttonFor("filename").width>0})
            mouseClick(editorOrder.buttonFor("filename"))
            tryCompare(page,"orderMode","filename")
            verify(editorOrder.buttonFor("filename").selected)
            var singleGallery=findChild(page,"setsPreviewGallery")
            var addArtwork=findChild(page,"setAddArtwork")
            verify(addArtwork.visible)
            compare(addArtwork.display,QQC.AbstractButton.IconOnly)
            checkEditorGeometry(page,addArtwork,singleGallery,editorOrder)
            checkArtworkHover(singleGallery,"singleArtworkHover")
            var savedImages=page.images.slice()
            page.images=[]
            tryVerify(function(){return !editorOrder.enabled})
            page.addManual([pair[0]])
            tryVerify(function(){return page.effectiveImages.length===1})
            verify(!editorOrder.enabled)
            page.images=savedImages
            tryVerify(function(){return editorOrder.enabled})
            compare(page.orderMode,"filename")
            page.load("")
            page.createFromFolder("file://" + testFixture.folder)
            compare(Object.keys(page.folders).length, 1)
            compare(page.folders[testFixture.folder].recursive, false)
            page.load("")
            page.chooseMonitorMode("multi")
            var loader = findChild(page, "monitorReviewLoader")
            page.createFromImages(pair)
            tryCompare(loader.item, "phase", "review", 10000)
            compare(loader.item.playable.length, 1)
            compare(loader.item.files.length, 2)
            // Test the shared Library round-trip using the registered display IDs
            // that actually own these saved scene mappings in the test catalogue.
            var review=loader.item
            page.expertControls=false
            var order=findChild(review,"matrixOrderMode")
            verify(order)
            tryVerify(function(){return order.visible&&!order.enabled})
            var matrixGallery=findChild(review,"matrixPreviewGallery")
            var matrixAdd=findChild(review,"matrixAddLibraryArtwork")
            var manualAdd=findChild(review,"matrixAddManualScene")
            var sceneMenu=findChild(review,"matrixSceneContextMenu")
            verify(matrixAdd.visible&&manualAdd.enabled&&!sceneMenu.visible)
            compare(matrixAdd.display,QQC.AbstractButton.IconOnly)
            checkEditorGeometry(review,matrixAdd,matrixGallery,order)
            checkArtworkHover(matrixGallery,"assignedArtworkHover")
            var initialRows=review.rows.slice()
            var contextArea=findChild(review,"matrixSceneContextArea")
            tryVerify(function(){return contextArea.visible&&contextArea.enabled&&contextArea.width>0&&contextArea.height>0})
            // Hit the actual visible viewport, including its right-button overlay.
            mouseClick(matrixGallery,Math.round(matrixGallery.width/2),Math.round(matrixGallery.height/2),Qt.RightButton)
            tryCompare(sceneMenu,"opened",true)
            mouseClick(manualAdd)
            tryCompare(sceneMenu,"visible",false)
            compare(review.rows.length,initialRows.length+1)
            compare(Object.keys(review.rows[review.rows.length-1].members).length,0)
            verify(!order.enabled)
            review.rows=initialRows.concat([{id:"",name:"Second complete scene",members:secondRecord.members,included:true}])
            tryVerify(function(){return review.playable.length>=2&&order.enabled})
            var customButton=order.buttonFor("custom"),filenameButton=order.buttonFor("filename"),shuffleButton=order.buttonFor("shuffle")
            verify(shuffleButton.selected)
            mouseClick(filenameButton)
            tryCompare(review,"mode","filename")
            verify(filenameButton.selected&&!shuffleButton.selected)
            mouseClick(customButton)
            tryCompare(review,"mode","custom")
            verify(customButton.selected&&!filenameButton.selected)
            mouseClick(shuffleButton)
            tryCompare(review,"mode","shuffle")
            review.rows=initialRows
            tryVerify(function(){return !order.enabled})
            compare(review.mode,"shuffle")
            compare(review.monitors.length,2)
            tryVerify(function(){return review.width>600})
            review.thumbnail=72
            var compact=review.reviewMetrics.width
            review.thumbnail=640
            verify(review.reviewMetrics.width>compact,
                   "Zoom should grow a two-display review: "+compact+" -> "+review.reviewMetrics.width)
            verify(review.reviewMetrics.width<=review.width-24+0.01)
            // Make the saved row editable and modify its name. Keep the membership
            // intact so the append operation must preserve the edited draft.
            review.update(0,{id:"",name:"Manually edited scene"})
            var before=JSON.stringify(review.rows[0])
            var cols=JSON.stringify(review.columns)
            var count=review.rows.length
            fakeEngine.libraryFiles=pair.concat([testFixture.urls.parkWide,testFixture.urls.parkRegular])
            page.useSharedLibrary=true
            var requests=[]
            function capture(mode,urls,context){requests.push({mode:mode,urls:urls,context:context})}
            page.sharedLibraryRequested.connect(capture)
            review.libraryRequested()
            compare(requests.length,1)
            compare(requests[0].mode,"matrix-add")
            compare(requests[0].context[testFixture.urls.starWide].kind,"included")
            // Simulate leaving and returning without accepting new artwork.
            page.visible=false
            wait(80)
            page.visible=true
            verify(loader.item===review)
            compare(JSON.stringify(review.rows[0]),before)
            compare(JSON.stringify(review.columns),cols)
            // A second visit accepts the other saved pair; the existing edit survives.
            review.libraryRequested()
            compare(requests.length,2)
            page.completeSharedLibrarySelection("matrix-add",[testFixture.urls.parkWide,testFixture.urls.parkRegular],"")
            tryCompare(review,"phase","review",10000)
            tryVerify(function(){return review.rows.length>count},10000)
            compare(JSON.stringify(review.rows[0]),before)
            compare(JSON.stringify(review.columns),cols)
            compare(review.playable.length,2)
            page.sharedLibraryRequested.disconnect(capture)
            page.useSharedLibrary=false
            fakeEngine.libraryFiles=[]
            loader.item.cancelled()
            compare(loader.active,false)
            page.createFromFolder("file://" + testFixture.folder)
            tryCompare(loader.item, "phase", "review", 10000)
            compare(loader.item.playable.length, 2)
            loader.item.cancelled()
            page.load(matrix.result)
            compare(page.canQuickPlay, true)
            page.playSaved(matrix.result)
            verify(!page.problem, page.notice)
            verify(catalogue.reload())
            var active = Object.values(catalogue.data.rotationGroups || {})
            compare(active.length, 1)
            compare(active[0].collectionId, matrix.result)
            compare(active[0].enabled, true)
        }
    }
}
