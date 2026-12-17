import QtQuick
import QtTest
import QtQuick.Controls as QQC
import Arcane.Wallpaper.Native 1.0 as Native
import "../../contents/ui" as UI

Item {
    id:host
    width:1100;height:800
    QtObject {
        id:engine
        property bool nightshade:false
        property var stored:({managed:true,folders:{}})
        property int writes:0
        property var endpoints:initialEndpoints()
        property var playbackCalls:[]
        property bool failWide:false
        function initialEndpoints(){
            return [{id:"fixture-wide",label:"Wide",monitorTag:"21x9",width:3440,height:1440,available:true,local:true,ready:true,intervalSeconds:120,paused:false,playbackLabel:"Local folder"},
                {id:"fixture-normal",label:"Normal",monitorTag:"16x9",width:2560,height:1440,available:true,local:true,ready:true,intervalSeconds:240,paused:true,playbackLabel:"Local folder"}]
        }
        function centralDisplays(){return endpoints}
        function setupPlaybackContext(){
            if(!statusCatalogue.reload())return {error:statusCatalogue.error}
            return {snapshot:statusCatalogue.data,endpoints:endpoints,sets:{},groups:{}}
        }
        function changeInterval(id,seconds){
            endpoints=endpoints.map(function(row){
                var next=JSON.parse(JSON.stringify(row))
                if(next.id===id)next.intervalSeconds=seconds
                return next
            })
        }
        function applySetupPlayback(op,expected){
            playbackCalls=playbackCalls.concat([op.ids[0]])
            if(failWide&&op.ids[0]==="fixture-wide")return {ok:false,error:"Fixture failure"}
            changeInterval(op.ids[0],op.seconds)
            return {ok:true}
        }
        function libraryFolderSettings(){return stored}
        function saveLibraryFolders(){writes++;return "unexpected write"}
    }
    Native.WallpaperCatalogue {id:statusCatalogue}
    QtObject {
        id:namingDiscovery
        property var screens:[]
        signal changed()
        function refresh(){}
        function resolve(registered){return {screens:screens}}
    }
    UI.SetupWizard {id:wizard;engine:engine;parent:host;anchors.centerIn:parent}
    SignalSpy {id:destinationSpy;target:wizard;signalName:"destinationRequested"}
    TestCase {
        name:"SetupWizardDraft"
        when:windowShown
        property var originalDiscovery:null
        function cleanup(){wizard.close();tryCompare(wizard,"visible",false);if(originalDiscovery){wizard.displayDiscoveryProvider=originalDiscovery;originalDiscovery=null};verify(testCatalogueIsolation.restoreCatalogue());verify(statusCatalogue.reload());engine.endpoints=engine.initialEndpoints()}
        function clickRotationControl(control){
            verify(control)
            var scroll=findChild(wizard,"wizardRotationScroll")
            verify(scroll)
            tryVerify(function(){return control.visible&&control.enabled&&control.width>0&&control.height>0})
            wait(75)
            // Scroll real controls into the viewport, rather than clicking a
            // clipped item with stale layout geometry.
            if(control!==findChild(wizard,"wizardAdvancedRotation")){
                var flick=scroll.contentItem
                var local=control.mapToItem(flick,control.width/2,control.height/2)
                flick.contentY=Math.max(0,Math.min(flick.contentHeight-flick.height,flick.contentY+local.y-flick.height/2))
                wait(75)
                tryVerify(function(){var point=control.mapToItem(flick,control.width/2,control.height/2);return point.y>=0&&point.y<flick.height})
            }
            mouseClick(control)
        }
        function test_displayNamingAutomaticallyChoosesIdentity(){
            var hardware={connector:"DP-9",status:"new",uniqueConnector:true,uniqueHardware:true,hardwareKey:"fixture-hardware",portKey:"fixture-port",candidateIds:[],manufacturer:"Fixture",model:"Wide",width:3440,height:1440}
            var port={connector:"HDMI-A-9",status:"unverified",uniqueConnector:true,uniqueHardware:false,hardwareKey:"",portKey:"fixture-hdmi",candidateIds:[],manufacturer:"Fixture",model:"Normal",width:2560,height:1440}
            originalDiscovery=wizard.displayDiscoveryProvider
            namingDiscovery.screens=[hardware,port]
            wizard.displayDiscoveryProvider=namingDiscovery
            wizard.openDraft();tryCompare(wizard,"visible",true)
            wizard.next();wizard.next();compare(wizard.step,1)
            compare(wizard.displays.length,2)
            var dialog=wizard.displayNameDialog
            verify(dialog)
            var field=findChild(dialog.contentItem,"wizardDisplayNameField"),save=findChild(dialog.contentItem,"wizardSaveDisplayName")
            verify(field&&save)
            wizard.requestRegistration(hardware)
            tryCompare(dialog,"visible",true)
            field.text=" "
            verify(!save.enabled)
            field.text="Wide fixture"
            tryVerify(function(){return save.enabled&&save.visible&&save.width>0})
            wait(75);mouseClick(save)
            tryCompare(dialog,"visible",false)
            compare(wizard.registrations.length,1)
            compare(wizard.registrations[0].hardwareKey,"fixture-hardware")
            compare(wizard.registrations[0].bindToPort,false)
            wizard.requestRegistration(port)
            tryCompare(dialog,"visible",true)
            field.text="Normal fixture"
            tryVerify(function(){return save.enabled&&save.visible&&save.width>0})
            wait(75);mouseClick(save)
            tryCompare(dialog,"visible",false)
            compare(wizard.registrations.length,2)
            compare(wizard.registrations[1].portKey,"fixture-hdmi")
            compare(wizard.registrations[1].bindToPort,true)
            // Ambiguous identities must not become automatic registrations.
            var ambiguous=Object.assign({},port,{status:"ambiguous",candidateIds:["saved"]})
            namingDiscovery.screens=[hardware,ambiguous];namingDiscovery.changed()
            wizard.requestRegistration(ambiguous)
            tryCompare(dialog,"visible",true)
            verify(!save.enabled)
            dialog.close()
            tryCompare(dialog,"visible",false)
            compare(wizard.registrations.length,2)
            // A previously valid row must still fail when the live identity changes.
            namingDiscovery.screens=[hardware,port];namingDiscovery.changed()
            wizard.requestRegistration(port)
            tryCompare(dialog,"visible",true)
            field.text="Do not save"
            namingDiscovery.screens=[hardware,Object.assign({},port,{portKey:"changed"})];namingDiscovery.changed()
            wait(75);mouseClick(save)
            tryCompare(dialog,"visible",false)
            verify(wizard.displayNotice.length>0)
            compare(wizard.registrations.length,2)
            compare(wizard.registrations[1].label,"Normal fixture")
        }
        function test_navigationAndCancel(){
            verify(statusCatalogue.setSetupCompleted(false))
            wizard.openDraft()
            tryCompare(wizard,"visible",true)
            compare(wizard.step,0)
            verify(!wizard.sectionButton(6).enabled)
            verify(!wizard.visitSection(6))
            verify(wizard.firstRun)
            compare(wizard.title,"Arcane Wallpaper Engine — Setup")
            compare(wizard.readyDisplayText(1),"1 display is ready")
            compare(wizard.readyDisplayText(2),"2 displays are ready")
            verify(!wizard.dirty)
            wizard.next()
            compare(wizard.step,2)
            var sources=findChild(wizard,"wizardSources")
            verify(sources&&sources.visible&&sources.draftMode)
            verify(!findChild(sources,"applySourceChanges").visible)
            verify(!findChild(sources,"discardFolderChanges").visible)
            var add=findChild(sources,"addLibraryFolder")
            verify(add&&add.visible)
            compare(add.display,QQC.AbstractButton.IconOnly)
            verify(!wizard.renameDraft("unknown","Not a real display"))
            // FolderDialog.selectedFolder is a local file URL, not a plain path.
            var folderUrl="file://"+testFixture.folder
            verify(!wizard.addFolder(testFixture.folder),"Plain paths must not be accepted as file URLs")
            sources.add(folderUrl)
            verify(Object.keys(wizard.folders).length===1,"Shared Sources must write only to the wizard draft")
            compare(engine.writes,0)
            verify(wizard.dirty)
            verify(!wizard.addFolder(folderUrl))
            tryVerify(function(){return wizard.ratios.reduce(function(n,r){return n+r.count},0)===14},10000)
            tryVerify(function(){return wizard.ratios.some(function(r){return r.label==="21:9"&&r.count===3})},10000)
            var missing=folderUrl+"/missing-folder"
            verify(wizard.addFolder(missing))
            tryVerify(function(){return wizard.sourceIssues.some(function(r){return r.status==="unavailable"})},10000)
            var missingPath=Object.keys(wizard.folders).find(function(p){return p.endsWith("/missing-folder")})
            wizard.changeFolder(missingPath,"enabled",false)
            tryVerify(function(){return wizard.sourceIssues.length===0},10000)
            wizard.removeFolder(missingPath)
            tryVerify(function(){return wizard.sourceReady&&wizard.ratios.some(function(r){return r.label==="21:9"&&r.count===3})},10000)
            wizard.next()
            compare(wizard.step,1)
            var preview=findChild(wizard,"wizardDisplayPreview")
            verify(preview&&preview.visible&&preview.showResolution)
            verify(preview.interactive&&preview.identifyActions&&!preview.showCropHint)
            verify(!!findChild(wizard,"wizardSelectedDisplay"))
            wizard.next()
            compare(wizard.step,3)
            verify(!!wizard.playbackModeOption(1))
            mouseClick(wizard.playbackModeOption(1))
            wizard.next()
            compare(wizard.step,8)
            verify(wizard.analyseCompanions())
            compare(wizard.proposals.filter(function(p){return p.status==="ready"}).length,2)
            compare(wizard.chosenSets.length,0)
            var discoveryGallery=findChild(wizard,"wizardDiscoveryGallery")
            var discoveryMenu=wizard.discoverySelectionActions
            verify(discoveryGallery&&discoveryMenu)
            tryVerify(function(){var c=wizard.discoveryCard(0);return !!c&&c.visible&&c.width>0&&c.height>0})
            var discoveryCard=wizard.discoveryCard(0)
            wait(75)
            mouseClick(discoveryCard,Math.round(discoveryCard.width/2),Math.round(discoveryCard.height/2),Qt.RightButton)
            tryCompare(discoveryMenu,"visible",true)
            mouseClick(discoveryMenu.itemAt(0))
            tryCompare(discoveryMenu,"visible",false)
            compare(wizard.chosenSets.length,2)
            verify(wizard.approved.every(function(id){return wizard.proposals.some(function(p){return p.id===id&&p.status==="ready"})}))
            mouseClick(discoveryCard,Math.round(discoveryCard.width/2),Math.round(discoveryCard.height/2),Qt.RightButton)
            tryCompare(discoveryMenu,"visible",true)
            mouseClick(discoveryMenu.itemAt(1))
            tryCompare(discoveryMenu,"visible",false)
            compare(wizard.chosenSets.length,0)
            var ready=wizard.proposals.find(function(p){return p.status==="ready"})
            var uncertain=wizard.proposals.find(function(p){return p.status==="review"})
            verify(!!uncertain)
            wizard.approveCompanion(uncertain.id,true)
            compare(wizard.chosenSets.length,0)
            wizard.approveCompanion(ready.id,true)
            compare(wizard.chosenSets.length,1)
            wizard.next();compare(wizard.step,9)
            verify(wizard.setSceneRefs.length>0)
            wizard.back();compare(wizard.step,8)
            wizard.approveCompanion(ready.id,false)
            wizard.next()
            compare(wizard.step,4)
            // A manual scene is independent of naming conventions, and remains
            // a draft even when the user navigates between stages.
            var picker=findChild(wizard,"wizardManualPicker")
            var choose=wizard.manualChooseButton(0)
            verify(picker&&choose)
            tryVerify(function(){return choose.visible&&choose.enabled&&choose.width>0&&choose.height>0})
            wait(50)
            mouseClick(choose)
            tryCompare(picker,"visible",true)
            tryVerify(function(){return !!wizard.manualArtworkItem(0)})
            var picked=wizard.manualArtworkItem(0).modelData
            mouseClick(wizard.manualArtworkItem(0))
            tryCompare(picker,"visible",false)
            compare(wizard.manualMembers[wizard.companionDisplays[0].id],picked)
            wizard.clearManualWallpaper(wizard.companionDisplays[0].id)
            var members=ready.members
            var ids=Object.keys(members)
            verify(ids.length>=2)
            wizard.approveCompanion(ready.id,true)
            wizard.manualName="Duplicate scene"
            ids.forEach(function(id){verify(wizard.chooseManualWallpaper(id,members[id]))})
            verify(!wizard.addManualScene())
            verify(wizard.manualNotice.length>0)
            wizard.approveCompanion(ready.id,false)
            wizard.manualName="Manual landscape"
            verify(wizard.addManualScene())
            compare(wizard.manualScenes.length,1)
            compare(wizard.chosenSets.length,1)
            compare(engine.writes,0)
            wizard.next()
            compare(wizard.step,9)
            wizard.setName="Test rotation set"
            var key=wizard.sceneOptions.find(function(s){return s.name==="Manual landscape"}).key
            verify(wizard.setSceneRefs.indexOf(key)>=0)
            var chooseImages=findChild(wizard,"wizardChooseSetImages")
            var scroll=findChild(wizard,"wizardSetScroll")
            verify(chooseImages&&scroll)
            tryVerify(function(){return chooseImages.visible&&chooseImages.enabled&&chooseImages.height>0})
            scroll.contentItem.contentY=Math.max(0,Math.min(scroll.contentHeight-scroll.availableHeight,
                scroll.contentItem.contentY+chooseImages.mapToItem(scroll,0,0).y-40))
            wait(50)
            compare(wizard.setImages.length,0)
            mouseClick(chooseImages)
            tryVerify(function(){return picker.selecting&&picker.multiSelect&&picker.visible})
            tryVerify(function(){return !!wizard.manualArtworkItem(0)})
            compare(picker.draftImages.length,0)
            wait(50)
            mouseClick(wizard.manualArtworkItem(0))
            tryCompare(picker,"draftImages",[wizard.manualArtworkItem(0).modelData])
            compare(wizard.setImages.length,0)
            var cancelPicker=findChild(wizard,"wizardCancelArtworkSelection")
            verify(cancelPicker)
            tryVerify(function(){return cancelPicker.visible&&cancelPicker.enabled&&cancelPicker.width>0&&cancelPicker.height>0})
            wait(50)
            mouseClick(cancelPicker)
            tryCompare(picker,"selecting",false)
            tryCompare(picker,"visible",false)
            verify(wizard.visible)
            compare(wizard.step,9)
            compare(wizard.setImages.length,0)
            tryVerify(function(){return chooseImages.visible&&chooseImages.enabled})
            wait(50)
            mouseClick(chooseImages)
            tryVerify(function(){return picker.selecting&&picker.multiSelect&&picker.visible})
            tryVerify(function(){return !!wizard.manualArtworkItem(0)})
            wait(50)
            mouseClick(wizard.manualArtworkItem(0))
            compare(picker.draftImages.length,1)
            compare(wizard.setImages.length,0)
            var acceptPicker=findChild(wizard,"wizardAcceptSetImages")
            tryVerify(function(){return acceptPicker.visible&&acceptPicker.enabled&&acceptPicker.width>0&&acceptPicker.height>0})
            wait(50)
            mouseClick(acceptPicker)
            tryCompare(picker,"selecting",false)
            tryCompare(picker,"visible",false)
            compare(wizard.setImages.length,1)
            wizard.setImages=[]
            wizard.toggleSetScene(key,false)
            wizard.back();wizard.next()
            verify(wizard.setSceneRefs.indexOf(key)<0)
            wizard.toggleSetScene(key,true)
            verify(wizard.addDraftCollection())
            compare(wizard.collectionDrafts.length,1)
            verify(!wizard.setEditorExpanded)
            verify(findChild(wizard,"wizardCreateAnotherSet").visible)
            compare(wizard.currentReviewPlan().collections[0].sceneRefs[0],key)
            compare(engine.writes,0)
            wizard.removeManualScene(0)
            compare(wizard.collectionIssues().length,1)
            wizard.removeDraftCollection(wizard.collectionDrafts[0].draftKey)
            compare(wizard.collectionIssues().length,0)
            wizard.approveCompanion(ready.id,true)
            compare(wizard.chosenSets.length,1)
            wizard.next()
            compare(wizard.step,5)
            compare(wizard.playbackMode,"keep")
            verify(wizard.playbackValid)
            clickRotationControl(findChild(wizard,"wizardAdvancedRotation"))
            tryCompare(wizard,"advancedRotation",true)
            // All three indicators must be to the left of the text, even
            // under a native Qt style that uses leftPadding for indicators.
            for(var i=0;i<3;i++){
                var card=wizard.playbackCard(i)
                verify(!!card)
                tryVerify(function(){return card.visible&&card.contentItem.width>0&&
                    card.indicator.x+card.indicator.width+8<=card.contentItem.x})
            }
            clickRotationControl(wizard.playbackCard(1))
            tryCompare(wizard,"playbackMode","sync")
            verify(wizard.playbackCard(1).checked)
            verify(!wizard.playbackCard(2).checked)
            var editor=findChild(wizard,"wizardIntervalEditor")
            verify(!!editor)
            verify(!!findChild(editor,"clockMinutes"))
            // Repeater controls are visual children of the Flow; exercise
            // the same preset path directly, as well as the real clock fields.
            editor.preset(900)
            compare(wizard.playbackSeconds,900)
            compare(editor.draftSeconds,900)
            editor.preset(300)
            compare(wizard.playbackSeconds,300)
            verify(!wizard.playbackValid)
            wizard.togglePlaybackTarget("fixture-wide",true)
            verify(!wizard.playbackValid)
            wizard.togglePlaybackTarget("fixture-normal",true)
            verify(wizard.playbackValid)
            compare(wizard.matchingSets.length,1)
            wizard.playbackSeconds=600
            verify(wizard.playbackValid)
            var other=wizard.proposals.find(function(p){return p.status==="ready"&&p.id!==ready.id})
            wizard.approveCompanion(other.id,true)
            wizard.next()
            compare(wizard.step,6)
            compare(wizard.demoTracks.length,1)
            compare(wizard.demoTracks[0].frames.length,2)
            var initial=JSON.stringify(wizard.demoImages)
            var beforeDemo=JSON.stringify(engine.endpoints)
            var beforeCatalogue=JSON.stringify(statusCatalogue.data)
            var beforeCalls=JSON.stringify(engine.playbackCalls)
            var demoPreview=findChild(wizard,"wizardReviewPreview")
            var reviewScroll=findChild(wizard,"wizardReviewScroll")
            var playButton=findChild(wizard,"wizardDemoPlay")
            var elapsed=findChild(wizard,"wizardDemoElapsed")
            var countdown=findChild(wizard,"wizardDemoCountdown")
            verify(demoPreview&&reviewScroll&&playButton&&elapsed&&countdown)
            verify(!wizard.showReviewDemo)
            wizard.showReviewDemo=true
            // StackLayout and ScrollView polish asynchronously when Review opens.
            // Wait for the preview to fill the actual viewport before recording geometry.
            tryVerify(function(){return reviewScroll.visible&&reviewScroll.availableWidth>300&&
                Math.abs(demoPreview.width-reviewScroll.availableWidth)<1&&playButton.width>0&&elapsed.width>0})
            wait(50)
            compare(elapsed.text,"00:00:00")
            compare(countdown.text,"00:10:00")
            var screen=findChild(demoPreview,"desktopScreen_fixture-wide")
            function geometry(item){return [item.x,item.y,item.width,item.height]}
            var previewGeometry=geometry(demoPreview),buttonGeometry=geometry(playButton)
            var elapsedGeometry=geometry(elapsed),screenGeometry=screen?geometry(screen):null
            wizard.demoSeconds=599
            wait(0)
            compare(elapsed.text,"00:09:59")
            compare(countdown.text,"00:00:01")
            compare(geometry(demoPreview),previewGeometry)
            compare(geometry(elapsed),elapsedGeometry)
            wizard.demoSeconds=0
            wizard.moveDemo(1)
            compare(wizard.demoSeconds,600)
            compare(elapsed.text,"00:10:00")
            compare(countdown.text,"00:10:00")
            verify(JSON.stringify(wizard.demoImages)!==initial)
            wizard.moveDemo(-1)
            compare(wizard.demoSeconds,0)
            compare(JSON.stringify(wizard.demoImages),initial)
            wizard.demoPlaying=true
            wait(0)
            compare(geometry(playButton),buttonGeometry)
            compare(geometry(demoPreview),previewGeometry)
            if(screen)compare(geometry(screen),screenGeometry)
            wizard.demoPlaying=false
            verify(demoPreview.width<=reviewScroll.availableWidth+1)
            wizard.demoPlaying=true
            tryVerify(function(){return wizard.demoSeconds>0})
            wizard.demoPlaying=false
            compare(JSON.stringify(engine.endpoints),beforeDemo)
            compare(JSON.stringify(engine.playbackCalls),beforeCalls)
            verify(statusCatalogue.reload())
            compare(JSON.stringify(statusCatalogue.data),beforeCatalogue)
            wizard.back()
            compare(wizard.demoTracks.length,0)
            verify(!wizard.demoPlaying)
            wizard.approveCompanion(other.id,false)
            wizard.approveCompanion(ready.id,false)
            verify(!wizard.playbackValid)
            wizard.setPlaybackMode("independent")
            verify(wizard.playbackValid)
            wizard.setPlaybackMode("keep")
            compare(wizard.playbackIds.length,0)
            wizard.setPlaybackMode("independent")
            wizard.togglePlaybackTarget("fixture-normal",true)
            wizard.playbackSeconds=60
            verify(wizard.queueRotation())
            compare(wizard.plannedRotations.length,1)
            wizard.setPlaybackMode("independent")
            wizard.togglePlaybackTarget("fixture-normal",true)
            compare(wizard.playbackIds.length,0)
            wizard.togglePlaybackTarget("fixture-wide",true)
            wizard.playbackSeconds=900
            verify(wizard.queueRotation())
            compare(wizard.rotationDraft().mode,"mixed")
            compare(wizard.currentReviewPlan().playback.operations[0].seconds,60)
            compare(wizard.currentReviewPlan().playback.operations[1].seconds,900)
            verify(wizard.editRotation(0))
            compare(wizard.playbackSeconds,60)
            wizard.setPlaybackMode("keep")
            wizard.removeRotation(0)
            compare(wizard.plannedRotations.length,0)
            compare(engine.writes,0)
            while(wizard.step!==2)wizard.back()
            var path=Object.keys(wizard.folders)[0]
            wizard.changeFolder(path,"recursive",false)
            compare(wizard.folders[path].recursive,false)
            compare(wizard.chosenSets.length,0)
            wizard.back()
            wizard.next()
            compare(wizard.step,2)
            compare(wizard.folders[path].recursive,false)
            while(wizard.step!==6)wizard.next()
            compare(wizard.step,6)
            verify(!!wizard.reviewSnapshot)
            tryVerify(function(){return wizard.sourceReady},10000)
            wizard.refreshReview()
            verify(wizard.reviewCurrent)
            var reviewPreview=findChild(wizard,"wizardReviewPreview")
            verify(reviewPreview&&reviewPreview.showResolution)
            compare(wizard.intervalText(3665),"1 hour 1 minute 5 seconds")
            verify(!findChild(wizard,"wizardRefreshReview").visible)
            verify(wizard.reviewSnapshot.changeFolders)
            verify(wizard.sectionButton(1).enabled)
            mouseClick(wizard.sectionButton(1))
            compare(wizard.step,1)
            verify(!wizard.reviewSnapshot)
            verify(wizard.sectionButton(6).enabled)
            mouseClick(wizard.sectionButton(6))
            compare(wizard.step,6)
            verify(wizard.reviewCurrent)
            compare(wizard.stages.length,wizard.manualStageNeeded?9:8)
            verify(!wizard.sectionButton(7))
            compare(wizard.reviewSnapshot.playback.mode,"keep")
            compare(engine.writes,0)
            var reviewed=wizard.reviewSnapshot
            wizard.changeFolder(path,"recursive",true)
            verify(!wizard.reviewCurrent)
            verify(!wizard.beginReviewedCatalogue())
            verify(wizard.reviewIssues.indexOf("review-changed")>=0)
            verify(!wizard.catalogueApplying)
            compare(reviewed.folders[path].recursive,false)
            tryVerify(function(){return wizard.sourceReady},10000)
            engine.stored={managed:false,folders:{}}
            wizard.refreshReview()
            verify(wizard.reviewIssues.indexOf("source-conflict")>=0)
            verify(!wizard.beginReviewedCatalogue())
            verify(!wizard.catalogueApplying)
            engine.stored={managed:true,folders:{}}
            wizard.refreshReview()
            verify(wizard.reviewIssues.indexOf("source-conflict")<0)
            // Navigation alone must never apply a reviewed draft.
            wizard.next()
            compare(wizard.step,6)
            compare(findChild(wizard,"wizardNext").text,"Finish")
            wizard.close()
            tryCompare(wizard,"visible",false)
            tryCompare(wizard,"dirty",false)
            verify(statusCatalogue.reload())
            verify(!statusCatalogue.data.setupCompleted)
            verify(!wizard.reviewSnapshot)
            compare(engine.writes,0)
            compare(Object.keys(engine.stored.folders).length,0)
            wizard.openDraft()
            tryCompare(wizard,"visible",true)
            compare(wizard.step,0)
            compare(wizard.playbackMode,"keep")
            compare(wizard.playbackSeconds,300)
            verify(!wizard.dirty)
            compare(Object.keys(wizard.folders).length,0)
            // Explicit no-change Apply runs through the native bridge without
            // mutating the catalogue or invoking any playback operations.
            while(wizard.step!==6)wizard.next()
            tryVerify(function(){return wizard.sourceReady},10000)
            wizard.refreshReview()
            verify(wizard.canApply)
            destinationSpy.clear()
            var beforeApply=JSON.parse(JSON.stringify(statusCatalogue.data))
            mouseClick(findChild(wizard,"wizardNext"))
            tryCompare(wizard,"visible",false,10000)
            tryCompare(destinationSpy,"count",1)
            compare(destinationSpy.signalArguments[0][0],0)
            compare(engine.writes,0)
            verify(statusCatalogue.reload())
            beforeApply.setupCompleted=true
            compare(JSON.stringify(statusCatalogue.data),JSON.stringify(beforeApply))
            wizard.openDraft()
            tryCompare(wizard,"visible",true)
            verify(!wizard.firstRun)
            verify(!wizard.skipSetup())
            wizard.close()
            // Explicit Skip is separate from Cancel and doesn't change
            // any catalogue field except the setup completion marker.
            verify(statusCatalogue.setSetupCompleted(false))
            verify(statusCatalogue.reload())
            var before=JSON.parse(JSON.stringify(statusCatalogue.data))
            wizard.openDraft()
            tryCompare(wizard,"visible",true)
            verify(wizard.firstRun)
            mouseClick(findChild(wizard,"wizardSkip"))
            tryCompare(wizard,"visible",false)
            verify(statusCatalogue.reload())
            before.setupCompleted=true
            compare(JSON.stringify(statusCatalogue.data),JSON.stringify(before))
        }
        function test_singleMonitorRoute(){
            engine.endpoints=[engine.initialEndpoints()[0]]
            wizard.openDraft()
            tryCompare(wizard,"visible",true)
            verify(wizard.singleDisplayRoute)
            compare(wizard.stages.length,6)
            compare(wizard.stageIds,[0,2,1,9,5,6])
            verify(!wizard.sectionButton(3))
            wizard.next();compare(wizard.step,2)
            verify(wizard.addFolder("file://"+testFixture.folder))
            tryVerify(function(){return wizard.sourceReady&&wizard.reviewedUrls.length>0},10000)
            wizard.next();compare(wizard.step,1)
            wizard.next();compare(wizard.step,9)
            wizard.next();compare(wizard.step,5)
            verify(findChild(wizard,"wizardSingleRotation").visible)
            verify(!wizard.playbackCard(1).visible)
            wizard.singleChoice="choose"
            verify(!wizard.playbackValid)
            wizard.singleSetName="Nightshade"
            wizard.setImages=[wizard.reviewedUrls[0]]
            wizard.singleOrder="filename"
            verify(wizard.playbackValid)
            compare(wizard.currentReviewPlan().collections[0].name,"Nightshade")
            compare(wizard.currentReviewPlan().collections[0].orderMode,"filename")
            compare(wizard.rotationDraft().collectionId,"draft-set:single")
            wizard.singleChoice="all"
            compare(wizard.effectiveCollectionDrafts[0].folders,wizard.singleSourceFolders)
            verify(wizard.playbackValid)
            wizard.singleOrder="shuffle"
            compare(wizard.rotationDraft().collectionId,"draft-set:single")
            compare(wizard.effectiveCollectionDrafts[0].folders,wizard.singleSourceFolders)
            compare(wizard.effectiveCollectionDrafts[0].orderMode,"shuffle")
            verify(wizard.playbackValid)
            wizard.singleOrder="filename"
            wizard.next();compare(wizard.step,6)
            verify(!wizard.showReviewDemo)
            verify(wizard.demoTracks.length>0)
            wizard.back();compare(wizard.step,5)
            wizard.back();compare(wizard.step,9)
            wizard.next();compare(wizard.step,5)
            compare(wizard.singleOrder,"filename")
            wizard.singleChoice="keep"
            compare(wizard.rotationDraft().mode,"keep")
            compare(wizard.effectiveCollectionDrafts.length,0)
            wizard.close()
            engine.endpoints=engine.initialEndpoints()
        }
        function test_freshMultiPlaybackDefaults(){
            verify(testCatalogueIsolation.beginFreshCatalogue())
            verify(statusCatalogue.reload())
            verify(!statusCatalogue.data.setupCompleted)
            verify(!statusCatalogue.data.setupInvitationDismissed)
            engine.endpoints=engine.initialEndpoints().map(function(row){return Object.assign({},row,{ready:false,current:"",paused:false,playbackLabel:"Folder rotation"})})
            wizard.openDraft()
            tryCompare(wizard,"visible",true)
            wizard.next();compare(wizard.step,2)
            verify(wizard.addFolder("file://"+testFixture.folder))
            tryVerify(function(){return wizard.sourceReady&&wizard.reviewedUrls.length>0},10000)
            wizard.next();compare(wizard.step,1)
            wizard.next();compare(wizard.step,3)
            verify(!!wizard.playbackModeOption(0))
            mouseClick(wizard.playbackModeOption(0))
            wizard.next();compare(wizard.step,9)
            wizard.next();compare(wizard.step,5)
            verify(wizard.freshPlaybackSetup,JSON.stringify({firstRun:wizard.firstRun,existing:wizard.hasExistingPlayback,catalogue:wizard.catalogueSnapshot,endpoints:wizard.liveEndpoints}))
            compare(wizard.playbackMode,"independent")
            compare(wizard.playbackIds.length,2)
            compare(wizard.playbackCollectionId,"draft-set:all-wallpapers")
            verify(wizard.playbackValid)
            compare(wizard.currentReviewPlan().collections[0].folders,wizard.singleSourceFolders)
            wizard.close();tryCompare(wizard,"visible",false)
            engine.endpoints=engine.initialEndpoints()
            wizard.openDraft();tryCompare(wizard,"visible",true)
            verify(wizard.firstRun&&wizard.hasExistingPlayback&&!wizard.freshPlaybackSetup)
            wizard.next();verify(wizard.addFolder("file://"+testFixture.folder))
            tryVerify(function(){return wizard.sourceReady&&wizard.reviewedUrls.length>0},10000)
            wizard.next();wizard.next();compare(wizard.step,3)
            verify(!!wizard.playbackModeOption(1))
            mouseClick(wizard.playbackModeOption(1))
            wizard.next();compare(wizard.step,8)
            verify(wizard.analyseCompanions());wizard.selectAllReadyScenes()
            verify(wizard.chosenSets.length>0)
            wizard.next();compare(wizard.step,9)
            var gallery=findChild(wizard,"wizardSetSceneGallery")
            var menu=wizard.sceneSelectionActions
            verify(!!gallery,"Scene gallery not found")
            verify(!!menu,"Scene selection menu not found")
            tryVerify(function(){return !!wizard.setSceneCard(0)},5000,"Scene card not created")
            var card=wizard.setSceneCard(0)
            tryVerify(function(){return gallery.visible&&card.visible&&card.width>0&&card.height>0})
            verify(card.checked)
            wait(75);mouseClick(card)
            tryCompare(card,"checked",false)
            mouseClick(card)
            tryCompare(card,"checked",true)
            mouseClick(card,Math.round(card.width/2),Math.round(card.height/2),Qt.RightButton)
            tryCompare(menu,"visible",true)
            mouseClick(menu.itemAt(1))
            tryCompare(menu,"visible",false)
            compare(wizard.setSceneRefs.length,0)
            mouseClick(card,Math.round(card.width/2),Math.round(card.height/2),Qt.RightButton)
            tryCompare(menu,"visible",true)
            mouseClick(menu.itemAt(0))
            tryCompare(menu,"visible",false)
            compare(wizard.setSceneRefs.length,wizard.sceneOptions.length)
            var addSet=findChild(wizard,"wizardAddSet")
            var naming=wizard.setNameDialog
            var field=wizard.setNameField
            verify(addSet&&naming&&field)
            tryVerify(function(){return addSet.visible&&addSet.enabled&&addSet.width>0&&addSet.height>0})
            wait(75);mouseClick(addSet)
            tryCompare(naming,"visible",true)
            mouseClick(findChild(naming,"wizardCancelSetName"))
            tryCompare(naming,"visible",false)
            compare(wizard.collectionDrafts.length,0)
            compare(wizard.setSceneRefs.length,wizard.sceneOptions.length)
            mouseClick(addSet)
            tryCompare(naming,"visible",true)
            field.text="Nightshade"
            mouseClick(findChild(naming,"wizardConfirmSetName"))
            tryCompare(naming,"visible",false)
            tryCompare(wizard,"setEditorExpanded",false)
            compare(wizard.collectionDrafts.length,1)
            wizard.next();compare(wizard.step,5)
            compare(wizard.playbackMode,"sync")
            compare(wizard.playbackIds.length,2)
            compare(wizard.playbackCollectionId,wizard.collectionDrafts[0].draftKey)
            verify(!wizard.advancedRotation)
            verify(wizard.playbackValid)
            var rotationScroll=findChild(wizard,"wizardRotationScroll"),next=findChild(wizard,"wizardNext")
            verify(rotationScroll&&next)
            tryVerify(function(){return next.mapToItem(wizard.contentItem,0,next.height).y<=wizard.contentItem.height+1})
            verify(rotationScroll.contentHeight>=0)
            clickRotationControl(findChild(wizard,"wizardAdvancedRotation"))
            tryCompare(wizard,"advancedRotation",true)
            host.height=590
            tryVerify(function(){return next.mapToItem(wizard.contentItem,0,next.height).y<=wizard.contentItem.height+1})
            tryVerify(function(){return rotationScroll.contentHeight>rotationScroll.availableHeight})
            host.height=800
            wizard.next();compare(wizard.step,6)
            compare(wizard.reviewSnapshot.playback.mode,"sync")
            compare(wizard.reviewSnapshot.playback.collectionId,wizard.collectionDrafts[0].draftKey)
            wizard.close();tryCompare(wizard,"visible",false)
            engine.endpoints=engine.initialEndpoints()
        }
        function test_playbackRecovery(){
            verify(statusCatalogue.setSetupCompleted(false))
            engine.endpoints=engine.initialEndpoints()
            engine.playbackCalls=[]
            engine.failWide=true
            wizard.openDraft()
            tryCompare(wizard,"visible",true)
            while(wizard.step!==5)wizard.next()
            wizard.setPlaybackMode("independent")
            wizard.togglePlaybackTarget("fixture-normal",true)
            wizard.togglePlaybackTarget("fixture-wide",true)
            wizard.playbackSeconds=600
            wizard.next()
            tryVerify(function(){return wizard.sourceReady},10000)
            wizard.refreshReview()
            verify(wizard.canApply)
            mouseClick(findChild(wizard,"wizardNext"))
            tryCompare(wizard,"step",7,10000)
            verify(wizard.committed)
            verify(!wizard.playbackHandoffComplete)
            compare(engine.playbackCalls,["fixture-normal","fixture-wide"],
                JSON.stringify({handoff:wizard.playbackHandoffPlan,expected:wizard.playbackExpected,
                    context:engine.setupPlaybackContext(),busy:wizard.catalogueApplying,committed:wizard.committed}))
            compare(wizard.playbackHandoffPlan.operations[0].status,"applied")
            compare(wizard.playbackHandoffPlan.operations[1].status,"failed")
            verify(!wizard.finishSetup())
            verify(!findChild(wizard,"wizardCompletionDestinations"))
            verify(statusCatalogue.reload())
            verify(!statusCatalogue.data.setupCompleted)
            // Already successful operation is never repeated, even when
            // another application changes its interval afterwards.
            engine.changeInterval("fixture-normal",900)
            engine.changeInterval("fixture-wide",180)
            engine.failWide=false
            verify(!wizard.attemptReviewedPlayback())
            compare(engine.playbackCalls.length,2)
            compare(wizard.playbackHandoffPlan.operations[1].error,"endpoint-changed")
            verify(wizard.prepareRenewal())
            compare(wizard.renewalReview.length,1)
            engine.changeInterval("fixture-wide",300)
            verify(!wizard.confirmRenewal())
            compare(engine.playbackCalls.length,2)
            verify(wizard.prepareRenewal())
            destinationSpy.clear()
            verify(wizard.confirmRenewal())
            compare(engine.playbackCalls,["fixture-normal","fixture-wide","fixture-wide"])
            compare(engine.endpoints[0].intervalSeconds,600)
            compare(engine.endpoints[1].intervalSeconds,900)
            verify(engine.endpoints[1].paused)
            tryCompare(wizard,"visible",false)
            tryCompare(destinationSpy,"count",1)
            compare(destinationSpy.signalArguments[0][0],0)
            verify(statusCatalogue.reload())
            verify(statusCatalogue.data.setupCompleted)
            engine.endpoints=engine.initialEndpoints()
            engine.playbackCalls=[]
        }
    }
}
