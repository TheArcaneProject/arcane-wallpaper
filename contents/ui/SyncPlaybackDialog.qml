import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Arcane.Wallpaper.Native 1.0 as Native

QQC.Dialog {
    id:dialog
    title:switching?qsTr("Change synchronised collection"):qsTr("Synchronised playback")
    modal:true
    property var selectedIds:[]
    property string collectionId:""
    property var displays:[]
    property string notice:""
    property string groupId:""
    property var expectedGroup:({})
    readonly property bool switching:!!groupId
    signal started()
    Native.WallpaperCatalogue {id:catalogue}
    Native.DisplayControl {id:control}
    readonly property var saved:catalogue.data.collections||({})
    readonly property var sets:catalogue.data.sets||({})
    readonly property var choices:[{id:"",label:qsTr("All compatible sets")}].concat(Object.keys(saved).sort(function(a,b){return saved[a].name.localeCompare(saved[b].name)}).map(function(id){return {id:id,label:saved[id].name}}))
    readonly property var matching:Object.keys(sets).filter(function(id){
        return (!collectionId||(saved[collectionId]&&Array.prototype.indexOf.call(saved[collectionId].sets||[],id)>=0))&&
            JSON.stringify(Object.keys(sets[id].members||{}).sort())===JSON.stringify(selectedIds.slice().sort())
    })
    function openFor(id,members,seconds,arrangementId){
        groupId=arrangementId||""
        expectedGroup=({})
        notice=""
        if(!catalogue.reload()){notice=catalogue.error;open();return}
        if(switching){
            var record=(catalogue.data.rotationGroups||{})[groupId]
            if(!record||!record.enabled){notice=qsTr("Synchronised playback is no longer active.");open();return}
            expectedGroup=JSON.parse(JSON.stringify(record))
            members=record.members
            seconds=record.seconds||(record.minutes||5)*60
        }
        displays=control.libraryDisplays(catalogue.data.displays||({}))
        collectionId=id||""
        selectedIds=Array.prototype.slice.call(members||[])
        // If all compatible sets share one layout, suggest that layout.
        if(!selectedIds.length){
            var keys=Object.keys(sets).filter(function(key){return !collectionId||(saved[collectionId]&&Array.prototype.indexOf.call(saved[collectionId].sets||[],key)>=0)})
            var layouts=keys.map(function(key){return JSON.stringify(Object.keys(sets[key].members||{}).sort())})
            if(layouts.length&&layouts.every(function(layout){return layout===layouts[0]}))selectedIds=JSON.parse(layouts[0])
        }
        duration.load(seconds||300)
        notice=""
        open()
    }
    function toggle(id,value){
        if(value&&selectedIds.indexOf(id)<0)selectedIds=selectedIds.concat([id])
        else if(!value)selectedIds=selectedIds.filter(function(v){return v!==id})
    }
    function start(){
        var error=switching?control.switchSynchronisedCollection(groupId,expectedGroup,collectionId,duration.seconds):
            control.startSynchronisedPlayback(selectedIds,collectionId,duration.seconds)
        if(error){notice=error;return}
        close();started()
    }
    contentItem:ColumnLayout {
        spacing:10
        QQC.Label {text:dialog.switching?qsTr("Choose a collection for this existing arrangement. Display membership, pause state and independent sources are retained."):qsTr("Choose the displays that should change together. Arcane manages the synchronised arrangement automatically.");Layout.fillWidth:true;wrapMode:Text.WordWrap}
        QQC.Label {text:qsTr("Collection");font.bold:true}
        QQC.ComboBox {
            Layout.fillWidth:true;model:dialog.choices;textRole:"label"
            currentIndex:dialog.choices.findIndex(function(c){return c.id===dialog.collectionId})
            onActivated:{var row=dialog.choices[currentIndex];if(row)dialog.collectionId=row.id}
        }
        QQC.Label {text:qsTr("Displays");font.bold:true}
        ListView {
            id:list;Layout.fillWidth:true;Layout.fillHeight:true;clip:true
            model:dialog.displays;spacing:4
            QQC.ScrollBar.vertical:QQC.ScrollBar {}
            delegate:ArcaneCheckBox {
                required property var modelData
                width:Math.max(1,list.width-16)
                text:modelData.label+(!modelData.available?qsTr(" (offline)"):modelData.linked||!modelData.local?qsTr(" (incompatible mode)"):"")
                checked:dialog.selectedIds.indexOf(modelData.id)>=0
                enabled:!dialog.switching&&(!modelData.available||(modelData.local&&!modelData.linked))
                onToggled:dialog.toggle(modelData.id,checked)
            }
        }
        QQC.Label {text:qsTr("Rotation interval");font.bold:true}
        DurationEditor {id:duration}
        QQC.Label {text:qsTr("%1 compatible saved sets").arg(dialog.matching.length);color:dialog.matching.length?Native.Appearance.colors.success:Native.Appearance.colors.warning;Layout.fillWidth:true;wrapMode:Text.WordWrap}
        QQC.Label {visible:!!dialog.notice;text:dialog.notice;color:Native.Appearance.colors.danger;Layout.fillWidth:true;wrapMode:Text.WordWrap}
        RowLayout {
            Item {Layout.fillWidth:true}
            QQC.Button {text:qsTr("Cancel");onClicked:dialog.close()}
            QQC.Button {text:dialog.switching?qsTr("Apply to arrangement"):qsTr("Start synchronised playback");enabled:dialog.selectedIds.length>=2&&dialog.matching.length>0&&(!dialog.switching||!!dialog.expectedGroup.enabled);onClicked:dialog.start()}
        }
    }
}
