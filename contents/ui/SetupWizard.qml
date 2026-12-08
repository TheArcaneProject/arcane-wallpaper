import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Dialogs as Dialogs
import Arcane.Wallpaper.Native 1.0 as Native
import "libraryLayout.js" as LibraryLayout
import "setupDraft.js" as Draft
import "companionDiscovery.js" as Companions

// Drafts remain disposable until the explicit Apply action. Catalogue
// persistence and live playback are separate operations with visible results.
QQC.Dialog {
    id:root
    required property var engine
    title:qsTr("Arcane Setup Wizard")
    modal:true
    anchors.centerIn:parent
    width:Math.min(parent?parent.width-32:900,940)
    height:Math.min(parent?parent.height-32:680,700)
    closePolicy:catalogueApplying||committed?QQC.Popup.NoAutoClose:QQC.Popup.CloseOnEscape
    property int step:0
    property var originalFolders:({})
    property var catalogueSnapshot:({})
    property var reviewSnapshot:null
    property var reviewIssues:[]
    // Retain the committed result for the lifetime of this wizard. Never
    // permit navigation back to a draft that has already been committed.
    property var pendingCataloguePlan:null
    property var catalogueApplyResult:null
    property var playbackHandoffPlan:null
    property var playbackExpected:null
    property var renewalReview:[]
    property string recoveryNotice:""
    property string completionError:""
    readonly property bool firstRun:catalogueSnapshot.setupCompleted===false&&!inventoryError
    readonly property bool committed:!!catalogueApplyResult&&catalogueApplyResult.ok
    readonly property bool canApply:step===5&&!catalogueApplying&&!committed&&reviewCurrent&&sourceReady&&reviewIssues.length===0
    readonly property bool playbackHandoffComplete:Draft.handoffComplete(playbackHandoffPlan)
    property string catalogueApplyError:""
    readonly property bool catalogueApplying:applyController.busy
    readonly property bool reviewCurrent:!!reviewSnapshot&&Draft.same(reviewSnapshot,currentReviewPlan())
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
    property var savedSets:({})
    property var liveEndpoints:[]
    property var proposals:[]
    property var approved: []
    property string analysedSignature:""
    property bool scanStarted:false
    property string playbackMode:"keep"
    property var playbackIds:[]
    property int playbackSeconds:300
    readonly property var playbackTargets:Draft.playbackTargets(companionDisplays,liveEndpoints)
    readonly property var matchingSets:Draft.compatibleSets(playbackIds,savedSets,chosenSets)
    readonly property bool playbackValid:Draft.playbackValid(playbackMode,playbackIds,playbackSeconds,playbackTargets,savedSets,chosenSets)
    onPlaybackTargetsChanged: {
        // Remove invalid targets, but do not choose replacements automatically.
        var retained=playbackIds.filter(function(id){return playbackTargets.some(function(row){return row.id===id})})
        if(retained.length!==playbackIds.length)playbackIds=retained
    }
    readonly property var companionDisplays:Draft.companionDisplays(liveEndpoints,displayNames,registrations,displays,LibraryLayout.ratioCategory)
    readonly property string companionSignature:JSON.stringify([folders,companionDisplays,Array.prototype.slice.call(scanner.files).sort()])
    readonly property bool analysed:!!analysedSignature&&analysedSignature===companionSignature
    readonly property var chosenSets:analysed?Draft.chosen(proposals,approved):[]
    onCompanionSignatureChanged:if(analysedSignature&&analysedSignature!==companionSignature)clearCompanions()
    onSourceReadyChanged:if(!sourceReady&&sourceIssues.length)clearCompanions()
    property bool existingManaged:false
    property string inventoryError:""
    readonly property color accent:engine&&engine.nightshade?"#d45b73":"#b486e6"
    readonly property var stages:[qsTr("Welcome"),qsTr("Displays"),qsTr("Sources"),qsTr("Companion sets"),qsTr("Playback"),qsTr("Review"),qsTr("Complete")]
    readonly property bool dirty:displayDirty||registrations.length>0||chosenSets.length>0||playbackMode!=="keep"||JSON.stringify(folders)!==JSON.stringify(originalFolders)
    readonly property var ratios: {
        var counts=Object.create(null),details=index.details
        Array.prototype.forEach.call(scanner.files,function(url){
            var m=details[url]||{},label=LibraryLayout.ratioCategory(m.width,m.height)
            counts[label]=(counts[label]||0)+1
        })
        return Object.keys(counts).sort().map(function(label){return {label:label,count:counts[label]}})
    }
    Native.WallpaperCatalogue {id:catalogue}
    Native.WallpaperCatalogue {id:preflightCatalogue}
    Native.SetupApplyController {
        id:applyController
        onPrepared:{
            if(!root.pendingCataloguePlan||!root.visible||root.step!==5)return
            var problems=root.finalPreflight(root.pendingCataloguePlan)
            root.reviewIssues=problems
            if(!problems.length)approvePrepared()
        }
        onFinished:function(result){
            var plan=root.pendingCataloguePlan
            root.pendingCataloguePlan=null
            if(!plan||!root.visible)return
            root.catalogueApplyResult=root.copy(result)
            root.playbackHandoffPlan=Draft.playbackHandoff(plan,root.catalogueApplyResult)
            root.catalogueApplyError=result.ok?"":String(result.error||qsTr("Catalogue apply failed."))
            root.playbackExpected=result.ok?root.catalogueApplyResult.snapshot:null
            if(result.ok){
                root.step=6
                root.attemptReviewedPlayback()
            }
            // Global first-run completion remains a separate explicit action.
        }
    }
    Native.DisplayDiscovery {id:discovery}
    Native.LibrarySourceScanner {id:scanner;folders:root.visible&&root.scanStarted?root.folders:({})}
    Native.LibraryImageIndex {id:index}
    Connections {target:scanner;function onChanged(){if(root.visible&&root.scanStarted)index.request(scanner.files)}}
    function copy(value){return JSON.parse(JSON.stringify(value||{}))}
    Connections {target:discovery;function onChanged(){if(root.visible)root.refreshDisplays()}}
    function refreshDisplays(){
        displays=Array.prototype.slice.call(discovery.resolve(registered).screens||[])
        liveEndpoints=Array.prototype.slice.call(engine.centralDisplays?engine.centralDisplays():[])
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
    function clearCompanions(){analysedSignature="";proposals=[];approved=[]}
    function analyseCompanions(){
        clearCompanions()
        if(!sourceReady||companionDisplays.length<2||scanner.files.length<2||inventoryError)return false
        proposals=Companions.bulkProposals(Array.prototype.slice.call(scanner.files),companionDisplays,savedSets,
            function(u){return catalogue.assignmentIds(u)},index.details,LibraryLayout.bestFit,function(u){return catalogue.canonicalImage(u)})
        analysedSignature=companionSignature
        return true
    }
    function approveCompanion(id,checked){if(analysed)approved=Draft.approval(proposals,approved,id,checked)}
    function companionLabel(id){var row=companionDisplays.find(function(d){return d.id===id});return row?row.label:id}
    function setPlaybackMode(mode){
        if(["keep","independent","sync"].indexOf(mode)<0)return
        playbackMode=mode
        if(mode==="keep")playbackIds=[]
    }
    function togglePlaybackTarget(id,checked){
        if(!playbackTargets.some(function(row){return row.id===id}))return
        if(checked&&playbackIds.indexOf(id)<0)playbackIds=playbackIds.concat([id])
        else if(!checked)playbackIds=playbackIds.filter(function(k){return k!==id})
    }
    function resetPlayback(){playbackMode="keep";playbackIds=[];playbackSeconds=300;duration.load(300)}
    function openDraft(){
        if(catalogueApplying||visible)return
        completionError=""
        step=0;scanStarted=false;clearCompanions();resetPlayback();inventoryError=""
        if(!catalogue.reload())inventoryError=catalogue.error
        catalogueSnapshot=copy(catalogue.data)
        reviewSnapshot=null;reviewIssues=[];catalogueApplyResult=null;playbackHandoffPlan=null;playbackExpected=null;renewalReview=[];recoveryNotice="";catalogueApplyError=""
        registered=copy(catalogueSnapshot.displays)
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
        savedSets=copy(catalogue.data.sets)
        savedSetCount=Object.keys(savedSets).length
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
    function currentReviewPlan(){
        return Draft.reviewPlan({expected:catalogueSnapshot,registered:registered,names:displayNames,
            sourceBaseline:{managed:existingManaged,folders:originalFolders},folders:folders,
            registrations:registrations,companions:chosenSets,files:scanner.files,liveEndpoints:liveEndpoints,
            playback:{mode:playbackMode,ids:playbackIds,seconds:playbackSeconds}})
    }
    function refreshReview(){
        // Refresh inventory without writing. Keep the original optimistic
        // catalogue snapshot; never silently accept concurrent edits.
        discovery.refresh()
        refreshDisplays()
        reviewSnapshot=currentReviewPlan()
        var liveSources=engine.libraryFolderSettings()
        reviewIssues=Draft.reviewProblems(reviewSnapshot,{inventoryError:inventoryError,sourceReady:sourceReady,
            liveSources:copy(liveSources),screens:displays,companionDisplays:companionDisplays,
            liveEndpoints:liveEndpoints,savedSets:savedSets})
    }
    function finalPreflight(plan){
        // Read fresh engine endpoint/source state and a separate native
        // snapshot. Preserve the original review and optimistic baseline.
        discovery.refresh()
        refreshDisplays()
        var loaded=preflightCatalogue.reload()
        var liveSources=engine.libraryFolderSettings()
        return Draft.finalReviewProblems(plan,currentReviewPlan(),{
            inventoryError:!loaded?(preflightCatalogue.error||"unavailable"):inventoryError,
            sourceReady:sourceReady,liveSources:copy(liveSources),screens:displays,
            companionDisplays:companionDisplays,liveEndpoints:liveEndpoints,
            savedSets:copy(preflightCatalogue.data.sets)
        },copy(preflightCatalogue.data))
    }
    function beginReviewedCatalogue(){
        if(!visible||step!==5||catalogueApplying||pendingCataloguePlan||committed||!reviewSnapshot)return false
        var plan=copy(reviewSnapshot)
        reviewIssues=finalPreflight(plan)
        if(reviewIssues.length)return false
        pendingCataloguePlan=plan;catalogueApplyResult=null;playbackHandoffPlan=null;catalogueApplyError=""
        if(!applyController.prepareReview(plan)){pendingCataloguePlan=null;return false}
        return true
    }
    function attemptReviewedPlayback(){
        if(!visible||step!==6||applyController.busy||!catalogueApplyResult||!catalogueApplyResult.ok||
            !playbackHandoffPlan||!playbackHandoffPlan.ok)return false
        renewalReview=[];recoveryNotice=""
        var expected=playbackExpected
        playbackHandoffPlan=Draft.attemptHandoff(playbackHandoffPlan,function(){
            if(!engine.setupPlaybackContext)return {error:"inventory"}
            return Draft.handoffContext(expected,root.copy(engine.setupPlaybackContext()))
        },function(op){
            if(!engine.applySetupPlayback)return {ok:false,error:qsTr("Playback control unavailable.")}
            return engine.applySetupPlayback(op,expected)
        })
        return playbackHandoffComplete
    }
    // The flag is global; it is never cleared by reopening, cancellation,
    // a failed apply or closing with outstanding playback operations.
    function persistCompletion(){
        completionError=""
        if(!catalogue.reload()||(!catalogue.data.setupCompleted&&!catalogue.setSetupCompleted(true))){
            completionError=catalogue.error||qsTr("Could not save setup completion. Try again.")
            return false
        }
        if(engine.reloadAssignments)engine.reloadAssignments()
        return true
    }
    function skipSetup(){
        if(!visible||step!==0||!firstRun||catalogueApplying||committed)return false
        if(!persistCompletion())return false
        close();return true
    }
    function finishSetup(){
        if(!visible||step!==6||!committed||!playbackHandoffComplete)return false
        if(!persistCompletion())return false
        close();return true
    }
    function recoveryContext(){
        if(!engine.setupPlaybackContext)return {error:"inventory"}
        return Draft.handoffContext(playbackExpected,copy(engine.setupPlaybackContext()))
    }
    function prepareRenewal(){
        if(!committed||step!==6||playbackHandoffComplete)return false
        var context=recoveryContext()
        renewalReview=Draft.renewedOperations(playbackHandoffPlan,context)
        recoveryNotice=renewalReview.length?qsTr("Review the current display settings below before confirming."):
            context.error==="catalogue-conflict"?qsTr("The catalogue has changed. Close setup and review the remaining playback changes in Playback."):
            qsTr("No remaining operation is currently eligible. Reconnect displays or use Playback to resolve conflicts.")
        return renewalReview.length>0
    }
    function confirmRenewal(){
        if(!committed||step!==6||!renewalReview.length)return false
        var renewed=Draft.acceptRenewal(playbackHandoffPlan,renewalReview,recoveryContext())
        renewalReview=[]
        if(!renewed){recoveryNotice=qsTr("Playback changed again. Review the current settings before retrying.");return false}
        playbackHandoffPlan=renewed
        return attemptReviewedPlayback()
    }
    function resultLabel(id){
        var row=playbackExpected&&playbackExpected.displays&&playbackExpected.displays[id]
        return row?row.label:companionLabel(id)
    }
    function playbackResultError(code){
        switch(code){
        case "catalogue-conflict":return qsTr("Catalogue changed since Apply.")
        case "inventory":return qsTr("Playback inventory unavailable.")
        case "endpoint-unavailable":return qsTr("Display is disconnected or not ready for local rotation.")
        case "endpoint-review-required":return qsTr("New display needs explicit playback review.")
        case "endpoint-changed":return qsTr("Display playback settings changed since review.")
        case "saved-group-conflict":return qsTr("Display belongs to an existing saved group.")
        case "no-compatible-sets":return qsTr("No compatible wallpaper sets remain.")
        case "display-mapping":return qsTr("Display registration mapping could not be resolved.")
        case "invalid-playback":return qsTr("The reviewed playback plan is invalid.")
        default:return code||""
        }
    }
    function reviewIssueLabel(code){
        switch(code){
        case "review-changed":return qsTr("The draft changed after review. Refresh the review.")
        case "catalogue-conflict":return qsTr("The catalogue changed elsewhere. Reopen setup to review it.")
        case "inventory":return qsTr("Catalogue inventory is unavailable.")
        case "sources":return qsTr("Wallpaper sources are not fully scanned or available.")
        case "source-conflict":return qsTr("Live source settings changed elsewhere. Reopen setup to review them.")
        case "registration":return qsTr("A draft display registration needs renewed identity review.")
        case "rename":return qsTr("A renamed display is no longer uniquely connected or its name is empty.")
        case "companion":return qsTr("An approved companion display is no longer eligible.")
        case "playback":return qsTr("Playback targets or compatible sets need review.")
        default:return qsTr("Review required.")
        }
    }
    function next(){if(catalogueApplying||step>=5||committed)return;step++;if(step>=2)scanStarted=true;if(step===5)refreshReview()}
    function back(){if(catalogueApplying||committed)return;if(step>0)step--;if(step<5){reviewSnapshot=null;reviewIssues=[];catalogueApplyResult=null;catalogueApplyError=""}}
    onClosed:{completionError="";applyController.cancel();pendingCataloguePlan=null;catalogueApplyResult=null;playbackHandoffPlan=null;playbackExpected=null;renewalReview=[];recoveryNotice="";catalogueApplyError="";reviewSnapshot=null;reviewIssues=[];catalogueSnapshot=({});resetPlayback();clearCompanions();scanStarted=false;savedSets=({});liveEndpoints=[];folders=({});originalFolders=({});displays=[];registered=({});displayNames=({});registrations=[];displayNotice="";step=0;inventoryError=""}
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
            Layout.preferredWidth:root.width<760?140:180;Layout.fillHeight:true;color:"#211c29";radius:8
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
                QQC.Label {text:root.committed?qsTr("Results"):qsTr("Draft");color:root.committed?"#a4d8aa":"#f0cc83";font.pixelSize:11}
            }
        }
        ColumnLayout {
            Layout.fillWidth:true;Layout.fillHeight:true;spacing:10
            QQC.Label {text:root.stages[root.step];font.pixelSize:25;font.bold:true;color:"#f5e8ef";Layout.fillWidth:true}
            QQC.ProgressBar {from:0;to:root.stages.length;value:root.step+1;Layout.fillWidth:true;Accessible.name:qsTr("Setup progress: step %1 of %2").arg(root.step+1).arg(root.stages.length)}
            QQC.Label {visible:!!root.inventoryError;text:root.inventoryError;color:"#ffaaaa";wrapMode:Text.WordWrap;Layout.fillWidth:true}
            StackLayout {
                currentIndex:root.step;Layout.fillWidth:true;Layout.fillHeight:true
                ColumnLayout {
                    spacing:10
                    QQC.Label {text:qsTr("Make your desktop yours.");font.pixelSize:20;color:root.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:qsTr("Arcane guides you through your displays, artwork and wallpaper rotation. Existing settings are kept unless you explicitly choose to change them.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:root.existingManaged?qsTr("Existing managed library detected. Your current sources have been copied into this temporary draft."):qsTr("Existing display folders, if present, have been copied into this temporary draft.");color:"#a4d8aa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:qsTr("Wallpaper settings are not saved until you explicitly select Apply. Skip only remembers your choice.");color:"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap}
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
                    QQC.Label {text:qsTr("Discover companion sets from your draft sources. Only reliable filename or folder evidence can produce a ready proposal; nothing is saved.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    RowLayout {
                        Layout.fillWidth:true
                        QQC.Label {text:qsTr("%1 images · %2 eligible displays").arg(scanner.files.length).arg(root.companionDisplays.length);Layout.fillWidth:true;color:"#c9bfd2";elide:Text.ElideRight}
                        QQC.Button {text:qsTr("Discover companions");enabled:root.sourceReady&&root.companionDisplays.length>=2&&scanner.files.length>=2&&!root.inventoryError;onClicked:root.analyseCompanions()}
                    }
                    QQC.Label {visible:root.analysed;text:qsTr("%1 approved · %2 need review · %3 already saved").arg(root.chosenSets.length).arg(root.proposals.filter(function(p){return p.status==="review"}).length).arg(root.proposals.filter(function(p){return p.status==="existing"}).length);Layout.fillWidth:true;color:root.accent;wrapMode:Text.WordWrap}
                    ListView {
                        id:companionList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:8
                        model:root.analysed?root.proposals:[]
                        QQC.ScrollBar.vertical:QQC.ScrollBar {}
                        delegate:Rectangle {
                            id:proposalCard
                            required property var modelData
                            width:Math.max(1,companionList.width-12);height:proposalDetails.implicitHeight+16;radius:6;color:"#25202e"
                            ColumnLayout {
                                id:proposalDetails;anchors.fill:parent;anchors.margins:8;spacing:5
                                RowLayout {
                                    Layout.fillWidth:true
                                    QQC.CheckBox {visible:proposalCard.modelData.status==="ready";checked:root.approved.indexOf(proposalCard.modelData.id)>=0;onToggled:root.approveCompanion(proposalCard.modelData.id,checked)}
                                    QQC.Label {text:proposalCard.modelData.name;Layout.fillWidth:true;color:"#f5e8ef";font.bold:true;elide:Text.ElideRight}
                                    QQC.Label {text:proposalCard.modelData.status==="ready"?qsTr("Ready"):proposalCard.modelData.status==="existing"?qsTr("Saved"):qsTr("Needs review");color:proposalCard.modelData.status==="review"?"#f0cc83":"#a4d8aa"}
                                }
                                QQC.Label {text:proposalCard.modelData.folder;color:"#c9bfd2";Layout.fillWidth:true;elide:Text.ElideMiddle}
                                GridLayout {
                                    Layout.fillWidth:true;columns:Math.max(1,Math.min(3,proposalCard.modelData.urls.length))
                                    Repeater {
                                        model:proposalCard.modelData.urls.slice(0,6)
                                        delegate:ColumnLayout {
                                            required property string modelData
                                            Layout.fillWidth:true;Layout.preferredWidth:1
                                            Image {source:modelData;Layout.fillWidth:true;Layout.preferredHeight:84;fillMode:Image.PreserveAspectFit;asynchronous:true;sourceSize.width:240;sourceSize.height:160}
                                            QQC.Label {
                                                readonly property var target:Object.keys(proposalCard.modelData.members).find(function(id){return proposalCard.modelData.members[id]===modelData})
                                                text:target?root.companionLabel(target):qsTr("Unassigned");color:"#c9bfd2";Layout.fillWidth:true;elide:Text.ElideRight
                                            }
                                        }
                                    }
                                }
                                QQC.Label {visible:proposalCard.modelData.urls.length>6;text:qsTr("Showing 6 of %1 candidates").arg(proposalCard.modelData.urls.length);color:"#c9bfd2"}
                            }
                        }
                    }
                    QQC.Label {text:root.analysed?qsTr("Only ticked ready sets enter your draft. Ambiguous candidates can be reviewed later in Sets."):qsTr("Discovery is optional. Continue without creating sets, or scan ready sources with at least two eligible displays.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                }
                ColumnLayout {
                    QQC.Label {text:qsTr("How should your wallpapers rotate?");font.pixelSize:18;color:root.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.ButtonGroup {id:playbackChoice}
                    QQC.RadioButton {text:qsTr("Keep current playback");checked:root.playbackMode==="keep";QQC.ButtonGroup.group:playbackChoice;onClicked:root.setPlaybackMode("keep")}
                    QQC.RadioButton {text:qsTr("Independent rotation");checked:root.playbackMode==="independent";QQC.ButtonGroup.group:playbackChoice;onClicked:root.setPlaybackMode("independent")}
                    QQC.RadioButton {text:qsTr("Synchronised rotation");checked:root.playbackMode==="sync";QQC.ButtonGroup.group:playbackChoice;onClicked:root.setPlaybackMode("sync")}
                    QQC.Label {visible:root.playbackMode!=="keep";text:qsTr("Choose displays explicitly. Existing groups, remote sources and legacy linked playback are left unchanged.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    ListView {
                        id:playbackList;visible:root.playbackMode!=="keep";Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:4
                        model:root.playbackTargets
                        QQC.ScrollBar.vertical:QQC.ScrollBar {}
                        delegate:QQC.CheckBox {
                            required property var modelData
                            width:Math.max(1,playbackList.width-12)
                            text:modelData.label+(modelData.id.indexOf("draft:")===0?qsTr(" (new registration)"):"")
                            checked:root.playbackIds.indexOf(modelData.id)>=0
                            onToggled:root.togglePlaybackTarget(modelData.id,checked)
                        }
                    }
                    RowLayout {
                        visible:root.playbackMode!=="keep";Layout.fillWidth:true
                        QQC.Label {text:qsTr("Interval");font.bold:true;color:"#f5e8ef"}
                        DurationEditor {id:duration;onEdited:function(value){root.playbackSeconds=value}}
                        Item {Layout.fillWidth:true}
                    }
                    QQC.Label {visible:root.playbackMode==="independent";text:qsTr("Only the interval changes. Existing paused or running state is preserved.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:root.playbackMode==="sync";text:qsTr("%1 compatible saved or approved sets (all collections)").arg(root.matchingSets.length);color:root.matchingSets.length?"#a4d8aa":"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:!root.playbackValid;text:qsTr("Select eligible displays and, for synchronised playback, at least one exact-layout compatible set.");color:"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:qsTr("Nothing starts until Apply. New display endpoints require explicit renewed review before playback can begin.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    Item {visible:root.playbackMode==="keep";Layout.fillHeight:true}
                }
                QQC.ScrollView {
                    id:reviewScroll
                    clip:true
                    contentWidth:availableWidth
                    QQC.ScrollBar.horizontal.policy:QQC.ScrollBar.AlwaysOff
                    ColumnLayout {
                    width:reviewScroll.availableWidth
                    QQC.Label {text:qsTr("Review your temporary draft");font.pixelSize:18;color:root.accent}
                    QQC.Label {text:qsTr("%1 detected displays · %2 draft sources · %3 existing sets").arg(root.displays.length).arg(Object.keys(root.folders).length).arg(root.savedSetCount);color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:JSON.stringify(root.folders)!==JSON.stringify(root.originalFolders)?qsTr("Source draft differs from your current settings."):qsTr("No source changes proposed.");color:root.dirty?"#f0cc83":"#a4d8aa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:root.displayDirty?qsTr("Draft display names: %1").arg(Object.keys(root.displayNames).filter(function(id){return root.displayNames[id]!==root.registered[id].label}).map(function(id){return root.registered[id].label+" → "+(root.displayNames[id]||qsTr("(empty)"))}).join("; ")):qsTr("No display names changed.");color:root.displayDirty?"#f0cc83":"#a4d8aa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:qsTr("%1 new registrations in draft; %2 need renewed identity review.").arg(root.registrations.length).arg(root.staleRegistrations.length);color:root.staleRegistrations.length?"#f0cc83":"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:qsTr("%1 explicitly approved new companion sets").arg(root.chosenSets.length);color:root.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:root.playbackMode==="keep"?qsTr("Playback: keep current configuration"):qsTr("Playback: %1 · %2 · every %3 seconds").arg(root.playbackMode==="sync"?qsTr("Synchronised"):qsTr("Independent")).arg(root.playbackIds.map(function(id){return root.companionLabel(id)}).join(", ")).arg(root.playbackSeconds);color:root.playbackValid?"#a4d8aa":"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:!root.playbackValid;text:qsTr("Playback draft needs review.");color:"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:root.sourceReady?qsTr("Source scan complete."):qsTr("Sources are not fully ready; review the Sources page.");color:root.sourceReady?"#a4d8aa":"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:!root.reviewCurrent;text:qsTr("The draft changed after review. Refresh the review before continuing.");color:"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    Repeater {
                        model:root.reviewIssues
                        delegate:QQC.Label {
                            required property string modelData
                            text:root.reviewIssueLabel(modelData);color:"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap
                        }
                    }
                    QQC.Button {objectName:"wizardRefreshReview";text:qsTr("Refresh review");enabled:!root.catalogueApplying;onClicked:root.refreshReview()}
                    QQC.Label {visible:!!root.catalogueApplyError;text:root.catalogueApplyError;color:"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {text:root.catalogueApplying?qsTr("Checking sources and reviewed settings…"):qsTr("Apply saves the reviewed catalogue changes first, then applies the selected live playback operations. Playback failures are reported separately.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    }
                }
                ColumnLayout {
                    QQC.Label {text:root.playbackHandoffComplete?qsTr("Setup changes applied"):qsTr("Setup needs attention");font.pixelSize:20;color:root.accent}
                    QQC.Label {text:root.catalogueApplyResult&&root.catalogueApplyResult.catalogueSaved?qsTr("Catalogue changes saved."):qsTr("No catalogue changes were required.");color:"#a4d8aa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:root.playbackHandoffComplete&&root.playbackHandoffPlan&&root.playbackHandoffPlan.operations.length===0;text:qsTr("Current playback preserved.");color:"#a4d8aa";Layout.fillWidth:true}
                    QQC.Label {visible:!!root.playbackHandoffPlan&&!root.playbackHandoffPlan.ok;text:root.playbackResultError(root.playbackHandoffPlan?root.playbackHandoffPlan.error:"");color:"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    ListView {
                        id:resultList
                        Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:8
                        model:root.playbackHandoffPlan?root.playbackHandoffPlan.operations:[]
                        QQC.ScrollBar.vertical:QQC.ScrollBar {}
                        delegate:ColumnLayout {
                            required property var modelData
                            width:Math.max(1,resultList.width-12)
                            QQC.Label {text:modelData.ids.map(function(id){return root.resultLabel(id)}).join(" + ")+" · "+qsTr("%1 seconds").arg(modelData.seconds);font.bold:true;color:"#f5e8ef";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                            QQC.Label {text:modelData.status==="applied"?qsTr("Applied"):qsTr("Not applied: %1").arg(root.playbackResultError(modelData.error));color:modelData.status==="applied"?"#a4d8aa":"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                        }
                    }
                    QQC.Label {visible:!root.playbackHandoffComplete;text:qsTr("Saved catalogue changes and successful playback operations are retained. Closing does not undo them.");color:"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    QQC.Label {visible:!!root.recoveryNotice;text:root.recoveryNotice;color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
                    ListView {
                        id:renewalList
                        visible:root.renewalReview.length>0
                        Layout.fillWidth:true;Layout.preferredHeight:Math.min(150,contentHeight);clip:true
                        model:root.renewalReview
                        delegate:QQC.Label {
                            required property var modelData
                            width:Math.max(1,renewalList.width-12);wrapMode:Text.WordWrap;color:"#f5e8ef"
                            text:modelData.operation.ids.map(function(id,i){
                                var b=modelData.operation.baseline[id]
                                return modelData.labels[i]+": "+qsTr("%1 s, %2, %3 → %4 s").arg(b.intervalSeconds).arg(b.paused?qsTr("paused"):qsTr("running")).arg(b.playbackLabel).arg(modelData.operation.seconds)
                            }).join("; ")+(modelData.operation.kind==="sync"?qsTr(" (start synchronised rotation)"):"")
                        }
                    }
                    GridLayout {
                        columns:root.width<830?1:3
                        Layout.fillWidth:true
                        visible:!!root.playbackHandoffPlan&&root.playbackHandoffPlan.ok&&!root.playbackHandoffComplete
                        QQC.Button {objectName:"wizardRetryPlayback";text:qsTr("Retry unchanged");Layout.fillWidth:true;onClicked:root.attemptReviewedPlayback()}
                        QQC.Button {objectName:"wizardRenewPlayback";text:qsTr("Review current displays");Layout.fillWidth:true;onClicked:root.prepareRenewal()}
                        QQC.Button {objectName:"wizardConfirmRenewal";visible:root.renewalReview.length>0;text:qsTr("Confirm and retry");Layout.fillWidth:true;onClicked:root.confirmRenewal()}
                    }
                }
            }
            QQC.Label {visible:!!root.completionError;text:root.completionError;color:"#f0cc83";Layout.fillWidth:true;wrapMode:Text.WordWrap}
            RowLayout {
                Layout.fillWidth:true
                QQC.Button {objectName:"wizardCancel";visible:!root.committed;text:qsTr("Cancel");onClicked:root.close()}
                QQC.Button {objectName:"wizardSkip";visible:root.step===0&&root.firstRun;text:qsTr("Skip setup");onClicked:root.skipSetup()}
                Item {Layout.fillWidth:true}
                QQC.Button {objectName:"wizardBack";visible:!root.committed;text:qsTr("Back");enabled:root.step>0&&!root.catalogueApplying;onClicked:root.back()}
                QQC.Button {
                    objectName:"wizardNext"
                    text:root.step===6?(root.playbackHandoffComplete?qsTr("Finish"):qsTr("Close with remaining changes")):root.step===5?qsTr("Apply"):qsTr("Next")
                    enabled:root.step===5?root.canApply:!root.catalogueApplying&&(root.step!==4||root.playbackValid)
                    onClicked:if(root.step===6){if(root.playbackHandoffComplete)root.finishSetup();else root.close()}else if(root.step===5)root.beginReviewedCatalogue();else root.next()
                }
            }
        }
    }
}
