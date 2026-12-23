import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Arcane.Wallpaper.Native 1.0 as Native
import "monitorMatrix.js" as Matrix

// Inline Sets workspace. Persisted superSets keys deliberately remain unchanged.
Item {
    id:page
    required property var catalogueStore
    required property var playbackControl
    property var liveDisplays:[]
    property var coverFor:null
    signal committed()
    signal closed()
    signal newRequested()
    property bool opened:false
    readonly property Item settingsHost:settingsFooter
    function openActions(){if(!editing)profileMenu.popup()}
    property bool editing:false
    property bool choosing:false
    property var picked:[]
    property string profileId:""
    property var original:({})
    property var draft:({name:"",orderMode:"custom",members:[],children:[],fallbacks:{}})
    property string notice:""
    readonly property var profiles:catalogueStore.data.superSets||({})
    readonly property var displays:catalogueStore.data.displays||({})
    readonly property var collections:catalogueStore.data.collections||({})
    readonly property var scenes:catalogueStore.data.sets||({})
    readonly property string activeId:(catalogueStore.data.activeSuperSet||({})).id||""
    readonly property bool active:!!profileId&&activeId===profileId
    readonly property bool dirty:editing&&JSON.stringify(draft)!==JSON.stringify(original)
    readonly property var setRows: {
        var rows=[]
        Object.keys(collections).forEach(function(id){
            var c=collections[id]
            if((c.images||[]).length||Object.keys(c.folders||{}).length)rows.push({collectionId:id,kind:"single"})
            if((c.sets||[]).length||c.monitorFolder)rows.push({collectionId:id,kind:"multi"})
        })
        return rows.sort(function(a,b){return collections[a.collectionId].name.localeCompare(collections[b.collectionId].name)})
    }
    readonly property var singleRows:setRows.filter(function(row){return row.kind==="single"})
    readonly property var uncovered:draft.members.filter(function(id){
        return draft.children.some(function(c){return c.kind==="single"&&c.displayId!==id})
    })
    readonly property string layoutError:layoutProblem(draft.children)
    readonly property bool valid:!!draft.name.trim()&&draft.members.length>0&&draft.children.length>0&&!layoutError&&
        draft.children.every(function(row){return !!collections[row.collectionId]&&
            (row.kind==="multi"?draft.members.length>=2:draft.members.indexOf(row.displayId)>=0)})&&
        draft.children.every(function(row,i){return draft.children.findIndex(function(other){return other.collectionId===row.collectionId})===i})&&
        uncovered.every(function(id){var f=draft.fallbacks[id]||{};return f.policy!=="set"||singleRows.some(function(r){return r.collectionId===f.collectionId})})
    function clone(value){return JSON.parse(JSON.stringify(value))}
    function modeLabel(id){var c=collections[id]||{};return c.orderMode==="custom"?qsTr("Custom Order"):c.orderMode==="filename"?qsTr("Name Order"):qsTr("Shuffle")}
    function childLabel(row){return (collections[row.collectionId]||{}).name||qsTr("Unavailable Set")}
    // Each linked set retains its own recursion and exclusion rules. Do not
    // use the selected set's scanner or the count of saved manual URLs.
    property int membershipRevision:0
    Repeater {
        id:linkedMemberships
        model:page.opened?page.singleRows.filter(function(row){
            return Object.keys((page.collections[row.collectionId]||{}).folders||{}).length&&
                (page.choosing||page.draft.children.some(function(child){return child.collectionId===row.collectionId}))
        }):[]
        onItemAdded:page.membershipRevision++
        onItemRemoved:page.membershipRevision++
        delegate:Item {
            id:membershipRow
            required property var modelData
            visible:false
            readonly property var record:page.collections[modelData.collectionId]||({})
            Native.LibrarySourceScanner {id:linkedScanner;folders:membershipRow.record.folders||({})}
            readonly property var membership:page.catalogueStore.collectionMembership(record,[],linkedScanner.files,linkedScanner.status)
            onMembershipChanged:page.membershipRevision++
        }
    }
    function summary(row){
        var c=collections[row.collectionId]||{}
        if(row.kind==="multi")return qsTr("%1 scenes · Multi-Monitor").arg((c.sets||[]).length)
        if(!Object.keys(c.folders||{}).length)return qsTr("%1 wallpapers · Single Monitor").arg((c.images||[]).length)
        var revision=membershipRevision
        for(var i=0;i<linkedMemberships.count;i++){
            var item=linkedMemberships.itemAt(i)
            if(!item||item.modelData.collectionId!==row.collectionId)continue
            var m=item.membership||{}
            if((m.waiting||[]).length)return qsTr("Scanning wallpapers… · Single Monitor")
            if((m.unavailable||[]).length)return qsTr("%1 wallpapers · Linked folder unavailable").arg(m.total||0)
            return qsTr("%1 wallpapers · Single Monitor · Linked folders").arg(m.total||0)
        }
        return qsTr("Scanning wallpapers… · Single Monitor")
    }
    function layoutProblem(children){
        var layout=""
        for(var i=0;i<children.length;i++){
            var row=children[i]
            if(row.kind!=="multi")continue
            var cols=Matrix.commonColumns((collections[row.collectionId]||{}).sets||[],scenes)
            if(!cols.length)return qsTr("“%1” needs a consistent multi-monitor scene arrangement.").arg(childLabel(row))
            var key=JSON.stringify(cols)
            if(layout&&layout!==key)return qsTr("Multi-monitor sets must use the same display arrangement.")
            layout=key
        }
        return ""
    }
    function inferredMembers(children){
        var multi=children.find(function(row){return row.kind==="multi"})
        if(multi)return Matrix.commonColumns((collections[multi.collectionId]||{}).sets||[],scenes)
        // No scene arrangement to inherit: use the currently available displays,
        // retaining explicitly assigned displays if temporarily disconnected.
        var ids=liveDisplays.filter(function(d){return d.available&&d.local&&!d.linked}).map(function(d){return d.id})
        if(!ids.length)ids=Object.keys(displays)
        children.forEach(function(c){if(c.displayId&&displays[c.displayId]&&ids.indexOf(c.displayId)<0)ids.push(c.displayId)})
        return ids.sort()
    }
    function normalise(next){
        next.orderMode="custom"
        next.members=inferredMembers(next.children)
        next.children.forEach(function(c){
            if(c.kind==="single"&&next.members.indexOf(c.displayId)<0)c.displayId=next.members.length===1?next.members[0]:""
        })
        Object.keys(next.fallbacks).forEach(function(id){
            if(next.members.indexOf(id)<0||!next.children.some(function(c){return c.kind==="single"&&c.displayId!==id}))delete next.fallbacks[id]
        })
        return next
    }
    function field(key,value){var next=clone(draft);next[key]=value;draft=next}
    function show(id){
        if(!catalogueStore.reload()){notice=catalogueStore.error;return}
        profileId=id||""
        var row=profiles[profileId]
        original=row?clone(row):({name:"",orderMode:"custom",members:[],children:[],fallbacks:{}})
        draft=clone(original);opened=true;editing=!row;choosing=false;picked=[];notice=""
    }
    function beginEdit(){
        if(active)return
        editing=true;draft=normalise(clone(draft));notice=""
    }
    function close(){
        choosing=false;picked=[];editing=false;opened=false;closed()
    }
    function cancel(){
        if(profileId)show(profileId)
        else close()
    }
    function addPicked(){
        var next=clone(draft)
        picked.forEach(function(c){if(!next.children.some(function(r){return r.collectionId===c.collectionId}))
            next.children.push(c.kind==="single"?{collectionId:c.collectionId,kind:"single",displayId:""}:{collectionId:c.collectionId,kind:"multi"})})
        draft=normalise(next);choosing=false;picked=[]
    }
    function togglePick(row){
        var found=picked.some(function(c){return c.collectionId===row.collectionId&&c.kind===row.kind})
        picked=picked.filter(function(c){return c.collectionId!==row.collectionId})
        if(!found)picked=picked.concat([row])
    }
    function replaceChild(index,row){var next=clone(draft);next.children[index]=row;draft=normalise(next)}
    function removeChild(index){var next=clone(draft);next.children.splice(index,1);draft=normalise(next)}
    function moveChild(index,offset){
        var rows=clone(draft.children),target=index+offset
        if(target<0||target>=rows.length)return
        var row=rows.splice(index,1)[0];rows.splice(target,0,row);field("children",rows)
    }
    function dropChild(id,target,after,expected){
        if(!editing||choosing||id===target||JSON.stringify(draft.children)!==expected)return
        var rows=clone(draft.children)
        var from=rows.findIndex(function(c){return c.collectionId===id})
        if(from<0)return
        var moved=rows.splice(from,1)[0]
        var to=rows.findIndex(function(c){return c.collectionId===target})
        if(to<0)return
        rows.splice(to+(after?1:0),0,moved);field("children",rows)
    }
    function setFallback(id,policy,collection){
        var next=clone(draft.fallbacks),row={policy:policy}
        if(policy==="set")row.collectionId=collection||""
        next[id]=row;field("fallbacks",next)
    }
    function save(){
        if(!valid)return false
        var key=catalogueStore.saveSuperSet(profileId,profileId?original:({}),draft)
        if(!key){notice=catalogueStore.error;return false}
        catalogueStore.reload();show(key);committed();return true
    }
    function intervalFor(){
        var groups=catalogueStore.data.rotationGroups||{}
        var group=Object.keys(groups).find(function(id){return JSON.stringify(groups[id].members.slice().sort())===JSON.stringify(draft.members.slice().sort())})
        if(group)return Matrix.intervalFor(groups,draft.members)
        var live=liveDisplays.find(function(d){return draft.members.indexOf(d.id)>=0&&d.intervalSeconds>=5})
        return live?live.intervalSeconds:300
    }
    function play(){
        if(dirty||!profileId)return
        var overlapping={},groups=catalogueStore.data.rotationGroups||{}
        Object.keys(groups).forEach(function(id){
            var g=groups[id]
            if(g.enabled&&g.members.some(function(d){return original.members.indexOf(d)>=0}))overlapping[id]=clone(g)
        })
        if(Object.keys(overlapping).length){
            confirmPlay.reviewed=overlapping;confirmPlay.seconds=intervalFor();confirmPlay.open()
        }else startPlayback(intervalFor(),null)
    }
    function startPlayback(seconds,reviewed){
        notice=reviewed?playbackControl.startReviewedCataloguePlayback(profileId,original,seconds,reviewed):
            playbackControl.startSuperSetPlayback(profileId,original,seconds)
        catalogueStore.reload();committed()
    }
    function stop(){
        notice=playbackControl.stopSuperSetPlayback(profileId)
        catalogueStore.reload();committed()
    }
    function remove(){
        if(!catalogueStore.removeSuperSet(profileId,original)){notice=catalogueStore.error;return}
        catalogueStore.reload();close();committed()
    }
    function changeOrder(id,mode){
        if(!catalogueStore.reload()){notice=catalogueStore.error;return}
        var record=collections[id]
        if(!record){notice=qsTr("This set no longer exists.");return}
        if((record.orderMode||"shuffle")===mode)return
        if(!catalogueStore.saveCollectionOrdered(id,record,record.name,record.images||[],record.sets||[],record.folders||{},record.excludedImages||[],mode,record.imageOrder||[],record.setOrder||[])){
            notice=catalogueStore.error;return
        }
        catalogueStore.reload();committed()
        notice=qsTr("Playback order updated in the original set.")
    }
    QQC.Menu {
        id:orderMenu
        property string childId:""
        QQC.MenuItem {text:qsTr("Shuffle");checkable:true;checked:(page.collections[orderMenu.childId]||{}).orderMode===undefined||(page.collections[orderMenu.childId]||{}).orderMode==="shuffle";onTriggered:page.changeOrder(orderMenu.childId,"shuffle")}
        QQC.MenuItem {text:qsTr("Custom Order");checkable:true;checked:(page.collections[orderMenu.childId]||{}).orderMode==="custom";onTriggered:page.changeOrder(orderMenu.childId,"custom")}
        QQC.MenuItem {text:qsTr("Name Order");checkable:true;checked:(page.collections[orderMenu.childId]||{}).orderMode==="filename";onTriggered:page.changeOrder(orderMenu.childId,"filename")}
    }
    ColumnLayout {
        anchors.fill:parent;spacing:8
        RowLayout {
            Layout.fillWidth:true
            ArcaneGlyph {glyph:"sets";color:Native.Appearance.colors.accent;Layout.preferredWidth:32;Layout.preferredHeight:32}
            QQC.Label {visible:!page.editing;text:page.draft.name;font.pixelSize:22;font.bold:true;elide:Text.ElideRight;Layout.fillWidth:true;color:Native.Appearance.colors.text}
            ArcaneTextField {objectName:"superSetName";visible:page.editing;Layout.fillWidth:true;placeholderText:qsTr("Name Your Catalogue");font.pixelSize:19;text:page.draft.name;onTextEdited:page.field("name",text)}
            ArcaneButton {text:qsTr("New Catalogue");visible:!page.editing;onClicked:page.newRequested()}
            ArcaneButton {objectName:"playSuperSet";visible:!page.editing;text:page.active?qsTr("Stop"):qsTr("Play Catalogue");highlighted:!page.active;enabled:page.active||!!page.profileId&&!page.activeId;onClicked:page.active?page.stop():page.play()}
            ArcaneButton {text:qsTr("Edit Catalogue");visible:!page.editing;enabled:!page.active;onClicked:page.beginEdit()}
            ArcaneButton {text:"⋮";visible:!page.editing;Accessible.name:qsTr("Catalogue Actions");onClicked:profileMenu.popup()
                QQC.Menu {id:profileMenu
                    QQC.MenuItem {text:qsTr("Rename Catalogue…");enabled:!page.active;onTriggered:page.beginEdit()}
                    QQC.MenuItem {text:qsTr("Delete Catalogue…");enabled:!page.active;onTriggered:confirmDelete.open()}
                }
            }
        }
        QQC.Label {visible:page.active;text:qsTr("Active Catalogue");color:Native.Appearance.colors.success}
        QQC.Label {visible:!page.editing&&page.draft.orderMode!=="custom";Layout.fillWidth:true;wrapMode:Text.WordWrap;text:qsTr("This older Catalogue uses a different set order. Edit and save to use the listed order.");color:Native.Appearance.colors.warning}
        RowLayout {
            Layout.fillWidth:true
            QQC.Label {text:page.choosing?qsTr("Choose Sets"):qsTr("Included Sets (%1)").arg(page.draft.children.length);font.bold:true;color:Native.Appearance.colors.text;Layout.fillWidth:true}
            ArcaneButton {objectName:"addSuperSetChild";visible:page.editing&&!page.choosing;text:qsTr("Add Sets");icon.name:"list-add";onClicked:{page.picked=[];page.choosing=true}}
        }
        QQC.ScrollView {
            id:scroll;Layout.fillHeight:true;Layout.fillWidth:true;clip:true;contentWidth:availableWidth;contentHeight:pickerBody.implicitHeight
            QQC.ScrollBar.horizontal.policy:QQC.ScrollBar.AlwaysOff
            ColumnLayout {
                id:pickerBody;width:scroll.availableWidth;height:implicitHeight;spacing:6
                Repeater {
                    model:page.choosing?page.setRows:page.draft.children
                    delegate:Rectangle {
                        id:row
                        objectName:"catalogueRow_"+modelData.collectionId+"_"+modelData.kind
                        required property var modelData
                        required property int index
                        readonly property bool included:page.draft.children.some(function(c){return c.collectionId===modelData.collectionId})
                        readonly property bool marked:page.picked.some(function(c){return c.collectionId===modelData.collectionId&&c.kind===modelData.kind})
                        Layout.fillWidth:true;implicitHeight:rowBody.implicitHeight+16;radius:6;color:"transparent"
                        ArcaneSelectionSurface {anchors.fill:parent;selected:page.choosing&&row.marked;hovered:rowHover.hovered}
                        HoverHandler {id:rowHover}
                        ColumnLayout {
                            id:rowBody;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:8;spacing:6
                            RowLayout {
                                Layout.fillWidth:true;spacing:8
                                QQC.CheckBox {objectName:"pickCatalogueSet_"+row.modelData.collectionId+"_"+row.modelData.kind;visible:page.choosing;enabled:!row.included;checked:row.included||row.marked;onClicked:page.togglePick(row.modelData)}
                                Item {
                                    id:handle;objectName:"catalogueDrag_"+row.modelData.collectionId;visible:!page.choosing;Layout.preferredWidth:24;Layout.preferredHeight:34
                                    QQC.Label {anchors.centerIn:parent;text:page.editing?"⋮⋮":String(row.index+1);color:Native.Appearance.colors.muted}
                                    MouseArea {
                                        id:dragHandle;anchors.fill:parent;enabled:page.editing
                                        preventStealing:true;cursorShape:drag.active?Qt.ClosedHandCursor:Qt.OpenHandCursor
                                        drag.target:dragProxy;drag.axis:Drag.XAndYAxis
                                        onPressed:function(mouse){
                                            var point=mapToItem(row,mouse.x,mouse.y)
                                            dragProxy.x=point.x-dragProxy.width/2;dragProxy.y=point.y-dragProxy.height/2
                                            dragProxy.payload={id:row.modelData.collectionId,expected:JSON.stringify(page.draft.children)}
                                        }
                                        onReleased:{if(dragProxy.Drag.active)dragProxy.Drag.drop();dragProxy.payload=null}
                                        onCanceled:{dragProxy.Drag.cancel();dragProxy.payload=null}
                                    }
                                }
                                ArcanePreview {Layout.preferredWidth:page.width<500?64:100;Layout.preferredHeight:page.width<500?40:57;originalSource:page.coverFor?page.coverFor(row.modelData.collectionId,page.collections[row.modelData.collectionId]||{}):"";previewEdge:256;fillMode:Image.PreserveAspectFit;asynchronous:true}
                                ColumnLayout {
                                    Layout.fillWidth:true;Layout.minimumWidth:0;spacing:3
                                    QQC.Label {text:page.childLabel(row.modelData);font.bold:true;Layout.fillWidth:true;elide:Text.ElideRight;color:Native.Appearance.colors.text}
                                    QQC.Label {objectName:"catalogueSummary_"+row.modelData.collectionId+"_"+row.modelData.kind;text:page.summary(row.modelData);Layout.fillWidth:true;elide:Text.ElideRight;color:Native.Appearance.colors.muted}
                                    QQC.Label {text:page.modeLabel(row.modelData.collectionId);Layout.fillWidth:true;color:Native.Appearance.colors.accentText}
                                }
                                ArcaneToolButton {visible:!page.choosing;text:"⋮";Accessible.name:qsTr("Set Playback Order");onClicked:{orderMenu.childId=row.modelData.collectionId;orderMenu.popup()}}
                                ArcaneToolButton {visible:!page.choosing&&page.editing;text:"↑";enabled:row.index>0;Accessible.name:qsTr("Move set up");onClicked:page.moveChild(row.index,-1)}
                                ArcaneToolButton {visible:!page.choosing&&page.editing;text:"↓";enabled:row.index<page.draft.children.length-1;Accessible.name:qsTr("Move set down");onClicked:page.moveChild(row.index,1)}
                                ArcaneToolButton {visible:!page.choosing&&page.editing;text:"×";Accessible.name:qsTr("Remove set");onClicked:page.removeChild(row.index)}
                            }
                            RowLayout {
                                visible:!page.choosing&&row.modelData.kind==="single";Layout.fillWidth:true
                                QQC.Label {text:qsTr("Play on");color:Native.Appearance.colors.muted}
                                ArcaneComboBox {
                                    objectName:"catalogueDisplay_"+row.modelData.collectionId
                                    Layout.fillWidth:true;enabled:page.editing
                                    model:page.draft.members.map(function(id){return {id:id,label:(page.displays[id]||{}).label||id}})
                                    textRole:"label";currentIndex:page.draft.members.indexOf(row.modelData.displayId)
                                    displayText:currentIndex<0?qsTr("Choose display"):currentText
                                    onActivated:function(index){var next=page.clone(row.modelData);next.displayId=page.draft.members[index];page.replaceChild(row.index,next)}
                                }
                            }
                        }
                        Rectangle {
                            id:dragProxy;width:Math.min(row.width-12,180);height:36;radius:5;z:20
                            color:Native.Appearance.colors.selection;visible:dragHandle.drag.active
                            property var payload:null
                            Drag.active:dragHandle.drag.active;Drag.source:dragProxy;Drag.keys:["arcane-catalogue-order"]
                            Drag.supportedActions:Qt.MoveAction;Drag.hotSpot.x:width/2;Drag.hotSpot.y:height/2
                            QQC.Label {anchors.fill:parent;anchors.margins:6;text:page.childLabel(row.modelData);elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter;color:Native.Appearance.colors.text}
                        }
                        DropArea {
                            id:dropTarget;anchors.fill:parent;enabled:page.editing&&!page.choosing;keys:["arcane-catalogue-order"]
                            property bool after:false
                            onEntered:function(event){after=event.y>height/2}
                            onPositionChanged:function(event){after=event.y>height/2}
                            onDropped:function(event){
                                var payload=event.source?event.source.payload:null,target=row.modelData.collectionId,insertAfter=event.y>height/2
                                if(!payload||payload.id===target)return
                                event.acceptProposedAction()
                                Qt.callLater(function(){page.dropChild(payload.id,target,insertAfter,payload.expected)})
                            }
                            Rectangle {visible:dropTarget.containsDrag&&dropTarget.drag.source&&dropTarget.drag.source.payload&&dropTarget.drag.source.payload.id!==row.modelData.collectionId
                                x:4;y:dropTarget.after?parent.height-3:0;width:parent.width-8;height:3;radius:1;color:Native.Appearance.colors.accent}
                        }
                        TapHandler {acceptedButtons:Qt.RightButton;enabled:!page.choosing;onTapped:{orderMenu.childId=row.modelData.collectionId;orderMenu.popup()}}
                    }
                }
                QQC.Label {visible:!page.choosing&&!page.draft.children.length;text:qsTr("Add existing sets to build your Catalogue.");color:Native.Appearance.colors.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                QQC.Label {visible:!page.choosing&&page.uncovered.length>0;text:qsTr("When a set leaves a display uncovered");font.bold:true;color:Native.Appearance.colors.text;Layout.topMargin:8}
                Repeater {
                    model:page.choosing?[]:page.uncovered
                    delegate:ColumnLayout {
                        id:fallback
                        required property string modelData
                        readonly property var policy:page.draft.fallbacks[modelData]||({policy:"keep"})
                        Layout.fillWidth:true
                        QQC.Label {text:(page.displays[fallback.modelData]||{}).label||fallback.modelData;color:Native.Appearance.colors.muted}
                        ArcaneComboBox {
                            objectName:"catalogueFallback_"+fallback.modelData;Layout.fillWidth:true;enabled:page.editing
                            model:[qsTr("Keep Current Wallpaper"),qsTr("Continue Independent"),qsTr("All Compatible Wallpapers"),qsTr("Use a Set")]
                            currentIndex:["keep","independent","compatible","set"].indexOf(fallback.policy.policy)
                            onActivated:function(index){page.setFallback(fallback.modelData,["keep","independent","compatible","set"][index],fallback.policy.collectionId)}
                        }
                        ArcaneComboBox {
                            visible:fallback.policy.policy==="set";Layout.fillWidth:true;enabled:page.editing
                            model:page.singleRows.map(function(c){return {id:c.collectionId,label:page.childLabel(c)}});textRole:"label"
                            currentIndex:page.singleRows.findIndex(function(c){return c.collectionId===fallback.policy.collectionId})
                            displayText:currentIndex<0?qsTr("Choose set"):currentText
                            onActivated:function(index){page.setFallback(fallback.modelData,"set",page.singleRows[index].collectionId)}
                        }
                    }
                }
            }
        }
        QQC.Label {visible:!!page.notice||!!page.layoutError;text:page.notice||page.layoutError;color:Native.Appearance.colors.muted;wrapMode:Text.WordWrap;Layout.fillWidth:true}
        RowLayout {
            visible:page.choosing;Layout.fillWidth:true
            Item {Layout.fillWidth:true}
            ArcaneButton {text:qsTr("Cancel");onClicked:{page.choosing=false;page.picked=[]}}
            ArcaneButton {objectName:"confirmCataloguePicks";text:qsTr("Add Selected (%1)").arg(page.picked.length);enabled:page.picked.length>0;highlighted:true;onClicked:page.addPicked()}
        }
        RowLayout {
            id:settingsFooter;Layout.fillWidth:true
            Item {Layout.fillWidth:true}
        }
        RowLayout {
            visible:page.editing&&!page.choosing;Layout.fillWidth:true
            Item {Layout.fillWidth:true}
            ArcaneButton {text:qsTr("Cancel");onClicked:page.cancel()}
            ArcaneButton {objectName:"saveSuperSet";text:qsTr("Save");enabled:page.valid&&page.dirty;onClicked:page.save()}
            ArcaneButton {text:qsTr("Save and Play");highlighted:true;enabled:page.valid&&!page.activeId;onClicked:if(page.save())page.play()}
        }
    }
    QQC.Dialog {
        id:confirmPlay;title:qsTr("Play Catalogue?");modal:true
        anchors.centerIn:parent;width:Math.min(page.width,480)
        property var reviewed:({})
        property int seconds:300
        standardButtons:QQC.Dialog.Yes|QQC.Dialog.No
        QQC.Label {width:parent.width;text:qsTr("The following synchronised arrangements will stop but remain saved: %1.").arg(Object.keys(confirmPlay.reviewed).map(function(k){return confirmPlay.reviewed[k].name}).join(", "));wrapMode:Text.WordWrap}
        onAccepted:page.startPlayback(seconds,reviewed)
    }
    QQC.Dialog {
        id:confirmDelete;title:qsTr("Delete Catalogue?");modal:true
        anchors.centerIn:parent;standardButtons:QQC.Dialog.Yes|QQC.Dialog.No
        QQC.Label {text:qsTr("Its original sets and wallpapers will remain.")}
        onAccepted:page.remove()
    }
}
