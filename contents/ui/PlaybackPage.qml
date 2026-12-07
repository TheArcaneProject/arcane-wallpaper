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
    function startSync(){
        synchronise.openFor(grouped?selected.collectionId||"":"",grouped?selected.members:[],selected.interval?selected.interval/1000:300)
    }
    function stopSync(){
        notice=engine.displayEndpoint.stopSynchronisedPlayback(selected.id)
        engine.reloadAssignments();refresh()
    }
    readonly property int observedInterval:selected.interval||0
    onObservedIntervalChanged:if(duration&&!intervalDirty&&observedInterval>0)duration.load(observedInterval/1000)
    onTargetKeyChanged:{intervalDirty=false;if(duration)duration.load(observedInterval>0?observedInterval/1000:300)}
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
        if(!notice)intervalDirty=false
        refresh()
    }
    onVisibleChanged:if(visible){engine.reloadAssignments();followDisplay=engine.followWindowDisplay();refresh()}
    Component.onCompleted:if(visible){followDisplay=engine.followWindowDisplay();refresh();followWindow()}
    SyncPlaybackDialog {
        id:synchronise;anchors.centerIn:parent;width:Math.min(page.width-24,620);height:Math.min(page.height-24,530)
        onStarted:{engine.reloadAssignments();page.refresh();page.followWindow()}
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
    ColumnLayout {
        anchors.fill:parent;anchors.margins:16;spacing:10
        QQC.Label {text:qsTr("Playback");font.pixelSize:22;font.bold:true;color:"#f5e8ef"}
        RowLayout {
            Layout.fillWidth:true
            QQC.Label {text:qsTr("Playback target");color:"#c9bfd2"}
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
            QQC.Button {text:page.grouped?qsTr("Change synchronised playback…"):qsTr("Synchronised playback…");onClicked:page.startSync()}
            QQC.Button {text:qsTr("Return to independent");visible:page.grouped;onClicked:page.stopSync()}
            QQC.Button {text:qsTr("Advanced playback…");onClicked:advanced.open()}
        }
        QQC.Label {visible:!page.targets.length;text:qsTr("Register a display to inspect its playback.");color:"#c9bfd2";Layout.fillWidth:true;wrapMode:Text.WordWrap}
        RowLayout {
            Layout.fillWidth:true;Layout.fillHeight:true;spacing:12;visible:!!page.selected.id
            ColumnLayout {
                Layout.fillWidth:true;Layout.fillHeight:true;Layout.preferredWidth:1
                QQC.Label {text:qsTr("Now displaying");font.bold:true;color:"#f5e8ef"}
                QQC.Label {text:page.grouped?(page.selected.collectionName||qsTr("All compatible sets")):(page.selected.source||qsTr("Unavailable"));color:"#c9bfd2";Layout.fillWidth:true;elide:Text.ElideRight}
                Rectangle {
                    Layout.fillWidth:true;Layout.fillHeight:true;radius:6;color:"#25202e"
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
                QQC.Label {text:!page.selected.available?qsTr("Offline"):page.selected.paused?qsTr("Paused"):page.selected.timerRunning?qsTr("Rotating · %1 interval").arg(page.period(page.selected.interval)):qsTr("Not advancing automatically");color:"#c9bfd2"}
                QQC.Label {text:qsTr("Rotation interval");color:"#f5e8ef";font.bold:true}
                DurationEditor {
                    id:duration;enabled:page.selected.available&&(page.grouped||page.selected.local&&!page.selected.legacy)
                    onEdited:function(value){page.intervalDirty=true}
                }
                QQC.Button {
                    text:qsTr("Apply interval")
                    enabled:duration.enabled&&page.intervalDirty
                    onClicked:page.applyInterval()
                }
                Flow {
                    Layout.fillWidth:true;Layout.preferredHeight:childrenRect.height;spacing:5
                    QQC.Button {text:qsTr("Previous");enabled:page.selected.available&&!!page.selected.canPrevious;onClicked:page.command("previous")}
                    QQC.Button {text:page.selected.paused?qsTr("Resume"):qsTr("Pause");enabled:page.selected.available&&(page.grouped?page.selected.count>0:page.selected.local&&!page.selected.legacy);onClicked:page.command("pause")}
                    QQC.Button {text:qsTr("Next");enabled:page.selected.available&&!!page.selected.canNext;onClicked:page.command("next")}
                    QQC.Button {text:qsTr("Reshuffle");enabled:page.selected.available&&(page.grouped?(page.selected.queue||[]).length>1:!!page.selected.canShuffle);onClicked:page.command("reshuffle")}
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
        QQC.Button {text:qsTr("Back to library");onClicked:page.returnToLibrary()}
    }
}
