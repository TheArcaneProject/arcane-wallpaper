import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window

Item {
    id:page
    required property var engine
    signal returnToLibrary()
    property var targets:[]
    property string targetKey:""
    property string notice:""
    property bool showHistory:false
    property bool intervalDirty:false
    property bool followDisplay:true
    property int remainingMs:-1
    function sampleCountdown(){
        var row=selected
        remainingMs=row.id&&row.available&&!row.paused&&row.timerRunning&&!row.legacy?engine.playbackRemaining(row.kind,row.id):-1
    }
    function countdownText(ms){
        var seconds=Math.max(0,Math.ceil(ms/1000))
        var h=Math.floor(seconds/3600),m=Math.floor(seconds%3600/60),sec=seconds%60
        function pad(n){return n<10?"0"+n:String(n)}
        return h?pad(h)+":"+pad(m)+":"+pad(sec):pad(m)+":"+pad(sec)
    }
    readonly property bool countdownActive:selected.available&&!selected.paused&&selected.timerRunning&&!selected.legacy&&remainingMs>=0&&selected.interval>0
    readonly property real rotationProgress:countdownActive?Math.max(0,Math.min(1,1-remainingMs/selected.interval)):0
    readonly property var workspaceWindow:page.Window.window
    function followWindow(){
        if(!followDisplay||!workspaceWindow)return
        if(intervalDirty){notice=qsTr("Apply your interval edit before following the window to another display.");return}
        var key=engine.playbackTargetForWindow(workspaceWindow)
        if(key&&targets.some(function(t){return t.kind+":"+t.id===key}))targetKey=key
    }
    Connections {
        target:page.workspaceWindow
        function onScreenChanged(){page.refresh();page.followWindow()}
    }
    function setFollow(value){
        var error=engine.saveFollowWindowDisplay(value)
        if(error){notice=error;followDisplay=engine.followWindowDisplay();return}
        followDisplay=value
        if(value)followWindow()
    }
    readonly property var activeGroups:targets.filter(function(t){return t.kind==="group"})
    readonly property var independentTargets:targets.filter(function(t){return t.kind==="display"&&!t.legacy&&(!t.available||t.local)})
    readonly property bool hasLegacy:targets.some(function(t){return t.kind==="display"&&t.legacy})
    function groupMembers(row){
        return Array.prototype.map.call(row.members||[],function(id){
            var display=engine.assignmentDisplays[id]
            return display?display.label:id
        }).join(" + ")
    }
    function startSync(row){
        if(intervalDirty){notice=qsTr("Apply your interval edit before changing playback mode.");return}
        synchronise.openFor(row?row.collectionId||"":"",row?row.members:[],row&&row.interval?row.interval/1000:300)
    }
    function chooseArrangement(action){
        if(intervalDirty){notice=qsTr("Apply your interval edit before changing playback mode.");return}
        refresh()
        if(!activeGroups.length)return
        if(activeGroups.length===1){
            if(action==="stop")stopSync(activeGroups[0].id)
            else startSync(activeGroups[0])
            return
        }
        arrangementPicker.action=action
        arrangementPicker.open()
    }
    function stopSync(id){
        if(intervalDirty){notice=qsTr("Apply your interval edit before changing playback mode.");return}
        notice=engine.displayEndpoint.stopSynchronisedPlayback(id)
        engine.reloadAssignments();refresh()
        if(!notice){
            if(followDisplay)followWindow()
            showHistory=false
        }
    }
    readonly property int observedInterval:selected.interval||0
    onObservedIntervalChanged:if(duration&&!intervalDirty&&observedInterval>0)duration.load(observedInterval/1000)
    onTargetKeyChanged:{intervalDirty=false;if(duration)duration.load(observedInterval>0?observedInterval/1000:300);sampleCountdown()}
    readonly property var selected:targets.find(function(t){return t.kind+":"+t.id===targetKey})||({})
    readonly property bool grouped:selected.kind==="group"
    readonly property var upcoming:grouped?(selected.upcomingRows||[]):(selected.upcoming||[]).map(function(u){return {name:engine.filenameFor(u),images:{"display":u}}})
    readonly property var previous:grouped?(selected.historyRows||[]):(selected.history||[]).map(function(u){return {name:engine.filenameFor(u),images:{"display":u}}})
    readonly property var currentImages:grouped?(selected.images||{}):(selected.current?{"display":selected.current}:({}))
    function refresh(){
        var rows=engine.playbackTargets()
        if(JSON.stringify(rows)!==JSON.stringify(targets))targets=rows
        if(!targets.some(function(t){return t.kind+":"+t.id===targetKey})){
            var key=followDisplay&&workspaceWindow?engine.playbackTargetForWindow(workspaceWindow):""
            var preferred=targets.find(function(t){return t.kind+":"+t.id===key})||targets.find(function(t){return t.id===engine.assignmentDisplayId})||targets[0]
            targetKey=preferred?preferred.kind+":"+preferred.id:""
        }
        sampleCountdown()
    }
    function command(action){
        notice=engine.requestPlaybackCommand(selected.kind,selected.id,action)
        refresh()
    }
    function displayName(id){return engine.assignmentDisplays[id]?engine.assignmentDisplays[id].label:selected.label||""}
    function period(ms){
        if(!ms)return ""
        var s=Math.round(ms/1000),h=Math.floor(s/3600),m=Math.floor(s%3600/60),r=s%60
        return [h?qsTr("%1 h").arg(h):"",m?qsTr("%1 m").arg(m):"",r?qsTr("%1 s").arg(r):""].filter(function(v){return v}).join(" ")
    }
    function applyInterval(){
        notice=engine.requestPlaybackInterval(selected.kind,selected.id,duration.seconds)
        if(!notice){
            intervalDirty=false
            duration.load(duration.seconds)
        }
        refresh()
    }
    onVisibleChanged:if(visible){engine.reloadAssignments();followDisplay=engine.followWindowDisplay();refresh()}
    Component.onCompleted:if(visible){followDisplay=engine.followWindowDisplay();refresh();followWindow()}
    SyncPlaybackDialog {
        id:synchronise;anchors.centerIn:parent;width:Math.min(page.width-24,620);height:Math.min(page.height-24,530)
        onStarted:{engine.reloadAssignments();page.refresh();page.followWindow()}
    }
    QQC.Dialog {
        id:arrangementPicker
        property string action:"stop"
        title:action==="stop"?qsTr("Return displays to independent playback"):qsTr("Change synchronised playback")
        modal:true;anchors.centerIn:parent
        width:Math.min(page.width-24,600);height:Math.min(page.height-24,420)
        contentItem:ColumnLayout {
            spacing:8
            QQC.Label {
                text:arrangementPicker.action==="stop"?qsTr("Choose which arrangement to stop. Its displays will return to their previous independent collections or folders. Other arrangements are unchanged."):qsTr("Choose the synchronised arrangement to configure.")
                Layout.fillWidth:true;wrapMode:Text.WordWrap
            }
            ListView {
                id:arrangements;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:6
                model:page.activeGroups
                QQC.ScrollBar.vertical:QQC.ScrollBar {}
                delegate:Rectangle {
                    id:arrangementRow;required property var modelData
                    width:Math.max(1,arrangements.width-12);height:arrangementDetails.implicitHeight+20
                    color:"#25202e";radius:5
                    RowLayout {
                        id:arrangementDetails
                        anchors.left:parent.left;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;anchors.margins:10
                        ColumnLayout {
                            Layout.fillWidth:true
                            QQC.Label {text:arrangementRow.modelData.label;Layout.fillWidth:true;font.bold:true;color:"#f5e8ef";elide:Text.ElideRight}
                            QQC.Label {text:page.groupMembers(arrangementRow.modelData);Layout.fillWidth:true;wrapMode:Text.WordWrap;color:"#c9bfd2"}
                            QQC.Label {text:arrangementRow.modelData.collectionName||qsTr("All compatible sets");Layout.fillWidth:true;elide:Text.ElideRight;color:"#c9bfd2"}
                        }
                        QQC.Button {
                            text:arrangementPicker.action==="stop"?qsTr("Return to independent"):qsTr("Change…")
                            onClicked:{
                                var row=arrangementRow.modelData
                                arrangementPicker.close()
                                if(arrangementPicker.action==="stop")page.stopSync(row.id)
                                else page.startSync(row)
                            }
                        }
                    }
                }
            }
            QQC.Label {visible:!arrangements.count;text:qsTr("No active synchronised arrangements.");Layout.fillWidth:true}
            QQC.Button {text:qsTr("Cancel");Layout.alignment:Qt.AlignRight;onClicked:arrangementPicker.close()}
        }
    }
    QQC.Dialog {
        id:advanced;title:qsTr("Advanced playback");modal:true;anchors.centerIn:parent
        width:Math.min(page.width-24,920);height:Math.min(page.height-24,660)
        contentItem:Loader {
            id:advancedLoader;active:advanced.visible;source:"RotationGroupsPage.qml"
            Connections {target:advancedLoader.item;function onReturnToLibrary(){advanced.close()}}
        }
        onClosed:{engine.reloadAssignments();page.refresh()}
    }
    Timer {interval:500;repeat:true;running:page.visible;onTriggered:page.refresh()}
    Timer {interval:200;repeat:true;running:page.visible;onTriggered:page.sampleCountdown()}
    ColumnLayout {
        anchors.fill:parent;anchors.margins:12;spacing:6
        RowLayout {
            Layout.fillWidth:true
            QQC.Label {text:qsTr("Playback");font.pixelSize:22;font.bold:true;color:"#f5e8ef"}
            Item {Layout.fillWidth:true}
            QQC.Button {text:qsTr("Advanced playback…");onClicked:advanced.open()}
        }
        RowLayout {
            Layout.fillWidth:true;spacing:8
            Rectangle {
                Layout.fillWidth:true;Layout.preferredWidth:1
                Layout.preferredHeight:Math.max(independentCard.implicitHeight,syncCard.implicitHeight)+14
                color:"#25202e";radius:6
                border.color:page.independentTargets.length?"#9665c9":"#44394f"
                ColumnLayout {
                    id:independentCard;anchors.fill:parent;anchors.margins:7;spacing:3
                    QQC.Label {text:qsTr("Independent");font.bold:true;color:"#f5e8ef"}
                    QQC.Label {
                        text:page.independentTargets.length?qsTr("%1 display(s) configured independently").arg(page.independentTargets.length):qsTr("No independent displays")
                        color:page.independentTargets.length?"#a4d8aa":"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap
                    }
                    Item {Layout.fillHeight:true}
                    QQC.Button {
                        text:qsTr("Return to independent")
                        icon.name:"video-display"
                        enabled:page.activeGroups.length>0&&!page.intervalDirty
                        onClicked:page.chooseArrangement("stop")
                        QQC.ToolTip.visible:hovered
                        QQC.ToolTip.text:qsTr("Stop synchronised playback and restore previous individual sources.")
                    }
                }
            }
            Rectangle {
                Layout.fillWidth:true;Layout.preferredWidth:1
                Layout.preferredHeight:Math.max(independentCard.implicitHeight,syncCard.implicitHeight)+14
                color:"#25202e";radius:6
                border.color:page.activeGroups.length?"#9665c9":"#44394f"
                ColumnLayout {
                    id:syncCard;anchors.fill:parent;anchors.margins:7;spacing:3
                    QQC.Label {text:qsTr("Synchronised");font.bold:true;color:"#f5e8ef"}
                    QQC.Label {
                        text:page.activeGroups.length===1?page.groupMembers(page.activeGroups[0]):page.activeGroups.length?qsTr("%1 active arrangements").arg(page.activeGroups.length):qsTr("Not active")
                        color:page.activeGroups.length?"#a4d8aa":"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap
                    }
                    Item {Layout.fillHeight:true}
                    Flow {
                        Layout.fillWidth:true;Layout.preferredHeight:childrenRect.height;spacing:5
                        QQC.Button {text:page.activeGroups.length?qsTr("New arrangement…"):qsTr("Start synchronised playback…");enabled:!page.intervalDirty;onClicked:page.startSync(null)}
                        QQC.Button {text:qsTr("Change…");visible:page.activeGroups.length>0;enabled:!page.intervalDirty;onClicked:page.chooseArrangement("change")}
                    }
                }
            }
        }
        QQC.Label {
            visible:page.hasLegacy;text:qsTr("Legacy duo playback is configured separately in Displays.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap
        }
        RowLayout {
            Layout.fillWidth:true
            QQC.Label {text:qsTr("Inspect playback");color:"#c9bfd2"}
            QQC.ComboBox {
                id:choice;Layout.fillWidth:true
                model:page.targets.map(function(t){return {key:t.kind+":"+t.id,label:t.label+(t.kind==="group"?qsTr(" (synchronised)"):!t.available?qsTr(" (offline)"):"")}})
                textRole:"label"
                currentIndex:page.targets.findIndex(function(t){return t.kind+":"+t.id===page.targetKey})
                onActivated:{var row=page.targets[currentIndex];if(row){page.targetKey=row.kind+":"+row.id;page.notice="";page.showHistory=false}}
            }
        }
        Flow {
            Layout.fillWidth:true;Layout.preferredHeight:childrenRect.height;spacing:6
            QQC.CheckBox {text:qsTr("Follow window’s display");checked:page.followDisplay;onToggled:page.setFollow(checked)}
            QQC.Label {visible:page.intervalDirty;text:qsTr("Apply interval before switching mode.");color:"#f0cc83"}
        }
        QQC.Label {visible:!page.targets.length;text:qsTr("Register a display to inspect its playback.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
        RowLayout {
            Layout.fillWidth:true;Layout.fillHeight:true;spacing:12;visible:!!page.selected.id
            ColumnLayout {
                Layout.fillWidth:true;Layout.fillHeight:true;Layout.preferredWidth:1.4;spacing:5
                QQC.Label {text:qsTr("Now displaying");font.bold:true;color:"#f5e8ef"}
                QQC.Label {text:page.grouped?(page.selected.collectionName||qsTr("All compatible sets")):(page.selected.source||qsTr("Unavailable"));color:"#c9bfd2";Layout.fillWidth:true;elide:Text.ElideRight}
                Rectangle {
                    Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumHeight:96;radius:6;color:"#25202e"
                    GridLayout {
                        anchors.fill:parent;anchors.margins:8;columns:Math.max(1,Math.min(2,Object.keys(page.currentImages).length))
                        Repeater {
                            model:Object.keys(page.currentImages)
                            delegate:ColumnLayout {
                                required property string modelData
                                Layout.fillWidth:true;Layout.fillHeight:true
                                Image {source:page.currentImages[modelData]||"";Layout.fillWidth:true;Layout.fillHeight:true;fillMode:Image.PreserveAspectFit;sourceSize.width:900;sourceSize.height:500;asynchronous:true}
                                QQC.Label {text:page.displayName(modelData);color:"#c9bfd2";Layout.alignment:Qt.AlignHCenter}
                            }
                        }
                    }
                    QQC.Label {anchors.centerIn:parent;visible:!Object.keys(page.currentImages).length;text:qsTr("No current wallpaper available");color:"#c9bfd2"}
                }
                QQC.Label {text:page.grouped?(page.selected.setName||""):engine.filenameFor(page.selected.current||"");color:"#f5e8ef";Layout.fillWidth:true;elide:Text.ElideMiddle}
                RowLayout {
                    Layout.fillWidth:true
                    QQC.Label {
                        text:!page.selected.available?qsTr("Offline"):page.selected.paused?qsTr("Paused"):page.selected.timerRunning?qsTr("Rotating · %1 interval").arg(page.period(page.selected.interval)):qsTr("Not advancing automatically")
                        color:page.countdownActive?"#a4d8aa":"#c9bfd2";Layout.fillWidth:true;elide:Text.ElideRight
                    }
                    QQC.Label {
                        text:page.countdownActive?qsTr("Next in %1").arg(page.countdownText(page.remainingMs)):page.selected.paused?qsTr("Timer paused"):qsTr("—")
                        color:"#f5e8ef";font.bold:true
                    }
                }
                Rectangle {
                    Layout.fillWidth:true;Layout.preferredHeight:6;radius:3;color:"#44394f"
                    Rectangle {height:parent.height;width:parent.width*page.rotationProgress;radius:3;color:"#9665c9"}
                }
                Flow {
                    Layout.fillWidth:true;Layout.preferredHeight:childrenRect.height;spacing:6
                    QQC.Label {text:qsTr("Interval");color:"#f5e8ef";font.bold:true}
                    DurationEditor {
                        id:duration;enabled:page.selected.available&&(page.grouped||page.selected.local&&!page.selected.legacy)
                        onEdited:function(value){page.intervalDirty=true}
                    }
                    QQC.Button {
                        text:qsTr("Apply")
                        enabled:duration.enabled&&page.intervalDirty
                        onClicked:page.applyInterval()
                        QQC.ToolTip.visible:hovered
                        QQC.ToolTip.text:qsTr("Apply rotation interval")
                    }
                }
                RowLayout {
                    Layout.fillWidth:true;spacing:6
                    RowLayout {
                        spacing:2
                        QQC.ToolButton {
                            icon.name:"media-skip-backward"
                            enabled:page.selected.available&&!!page.selected.canPrevious
                            onClicked:page.command("previous")
                            QQC.ToolTip.visible:hovered
                            QQC.ToolTip.text:qsTr("Previous wallpaper")
                            Accessible.name:qsTr("Previous wallpaper")
                        }
                        QQC.Button {
                            icon.name:page.selected.paused?"media-playback-start":"media-playback-pause"
                            text:page.selected.paused?qsTr("Resume"):qsTr("Pause")
                            enabled:page.selected.available&&(page.grouped?page.selected.count>0:page.selected.local&&!page.selected.legacy)
                            onClicked:page.command("pause")
                        }
                        QQC.ToolButton {
                            icon.name:"media-skip-forward"
                            enabled:page.selected.available&&!!page.selected.canNext
                            onClicked:page.command("next")
                            QQC.ToolTip.visible:hovered
                            QQC.ToolTip.text:qsTr("Next wallpaper")
                            Accessible.name:qsTr("Next wallpaper")
                        }
                    }
                    Item {Layout.fillWidth:true}
                    QQC.Button {
                        text:qsTr("Reshuffle");icon.name:"media-playlist-shuffle"
                        enabled:page.selected.available&&(page.grouped?(page.selected.queue||[]).length>1:!!page.selected.canShuffle)
                        onClicked:page.command("reshuffle")
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth:true;Layout.fillHeight:true;Layout.preferredWidth:1
                RowLayout {
                    QQC.Button {text:qsTr("Up next (%1)").arg(page.upcoming.length);checkable:true;checked:!page.showHistory;onClicked:page.showHistory=false}
                    QQC.Button {text:qsTr("History (%1)").arg(page.previous.length);checkable:true;checked:page.showHistory;onClicked:page.showHistory=true}
                }
                ListView {
                    id:queueList;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:5
                    model:page.showHistory?page.previous:page.upcoming
                    QQC.ScrollBar.vertical:QQC.ScrollBar {}
                    delegate:Rectangle {
                        id:queueRow;required property var modelData;required property int index
                        width:Math.max(1,queueList.width-16);height:100;radius:5;color:"#25202e"
                        RowLayout {
                            anchors.fill:parent;anchors.margins:6;spacing:6
                            QQC.Label {text:queueRow.index+1;color:"#c9bfd2"}
                            Repeater {
                                model:Object.keys(queueRow.modelData.images||{})
                                delegate:Image {
                                    required property string modelData
                                    source:queueRow.modelData.images[modelData];Layout.preferredWidth:Math.min(120,queueRow.width/Math.max(3,Object.keys(queueRow.modelData.images).length+2));Layout.fillHeight:true;fillMode:Image.PreserveAspectFit;sourceSize.width:180;sourceSize.height:100;asynchronous:true
                                }
                            }
                            QQC.Label {text:queueRow.modelData.name||"";color:"#f5e8ef";Layout.fillWidth:true;wrapMode:Text.WordWrap;maximumLineCount:3;elide:Text.ElideRight}
                        }
                    }
                }
                QQC.Label {
                    visible:queueList.count===0;Layout.fillWidth:true;wrapMode:Text.WordWrap;color:"#c9bfd2"
                    text:page.selected.legacy?qsTr("Legacy duo queue is not exposed. Use the desktop controls."):page.showHistory?qsTr("No recorded history yet."):qsTr("No remaining items in this cycle. A new shuffled queue is generated when the next cycle starts.")
                }
            }
        }
        QQC.Label {visible:!!page.notice;text:page.notice;color:"#ffaaaa";Layout.fillWidth:true;wrapMode:Text.WordWrap}
    }
}
