import QtQuick
import QtTest
import "../../contents/ui" as UI

Item {
    id:host
    width:1050;height:700
    property var screenRows:[
        {connector:"DP-1",number:1,label:"Ultrawide",displayId:"wide",hardwareKey:"wide-key",portKey:"wide-port",uniqueConnector:true,uniqueHardware:true,status:"matched",x:0,y:0,width:3440,height:1440,primary:true,scale:1,priorityKnown:true,priority:1},
        {connector:"HDMI-A-1",number:2,label:"The Other One",displayId:"normal",hardwareKey:"normal-key",portKey:"normal-port",uniqueConnector:true,uniqueHardware:true,status:"matched",x:3440,y:0,width:2560,height:1440,scale:1},
        {connector:"DP-2",number:3,label:"Unpositioned display",displayId:"",hardwareKey:"third-key",portKey:"third-port",uniqueConnector:true,uniqueHardware:true,status:"unmatched",width:1920,height:1080,scale:1}
    ]
    UI.DisplayDiscoveryPage {
        id:page
        anchors.fill:parent
        embedded:true
        resolved:({screens:host.screenRows,registered:[{displayId:"wide",label:"Ultrawide",status:"connected"},{displayId:"normal",label:"The Other One",status:"connected"},{displayId:"offline",label:"Offline display",status:"offline"}]})
        endpoints:({"DP-1":{available:true,sourceMode:0,linked:false},"HDMI-A-1":{available:true,sourceMode:0,linked:true}})
    }
    TestCase {
        name:"DisplayWorkspace"
        when:windowShown
        function clickControl(item,button){
            verify(item)
            tryVerify(function(){return item.visible&&item.width>0&&item.height>0})
            wait(50)
            mouseClick(item,item.width/2,item.height/2,button||Qt.LeftButton)
        }
        function cleanup(){
            page.inspectedScreen="DP-1#1"
            page.detailsExpanded=false
            host.width=1050;host.height=700
            page.endpoints=({"DP-1":{available:true,sourceMode:0,linked:false},"HDMI-A-1":{available:true,sourceMode:0,linked:true}})
        }
        function test_balancedDesktopLayout(){
            host.width=1150;host.height=620
            // Normal desktop layout; legacy restrictions are covered separately below.
            page.endpoints=({"DP-1":{available:true,sourceMode:0,linked:false},"HDMI-A-1":{available:true,sourceMode:0,linked:false}})
            var content=findChild(page,"displayContent")
            var preview=findChild(page,"displaysDesktopArrangement")
            var wide=findChild(page,"desktopScreen_DP-1#1")
            var normal=findChild(page,"desktopScreen_HDMI-A-1#2")
            var summary=findChild(page,"displaySummary_DP-1#1")
            var title=findChild(page,"selectedDisplayName_DP-1#1")
            var more=findChild(page,"displayMore_DP-1#1")
            var facts=findChild(page,"displayFacts_DP-1#1")
            var toggle=findChild(page,"advancedDetailsToggle_DP-1#1")
            verify(content&&preview&&wide&&normal&&summary&&title&&more&&facts&&toggle)
            tryVerify(function(){return content.width<=920&&content.width>=800},3000,"Constrained content width: "+content.width)
            tryVerify(function(){return Math.abs(content.mapToItem(page,content.width/2,0).x-page.width/2)<18},3000,"Content centre: "+content.mapToItem(page,content.width/2,0).x+" / "+page.width)
            tryVerify(function(){return wide.width+normal.width>=730},3000,"Combined monitor width: "+(wide.width+normal.width))
            tryVerify(function(){return facts.height>=120},3000,"Labelled facts height: "+facts.height)
            verify(more.mapToItem(page,0,0).x-title.mapToItem(page,title.width,0).x<20)
            verify(!page.detailsExpanded)
            var label=findChild(page,"desktopScreenLabel_DP-1#1")
            verify(label)
            verify(label.x>=wide.border.width)
            verify(label.y+label.height<=wide.height-wide.border.width+0.5)
            verify(label.x+label.width<=wide.width-wide.border.width+0.5)
            clickControl(toggle)
            verify(page.detailsExpanded)
            verify(findChild(page,"advancedDetails_DP-1#1").visible)
            clickControl(toggle)
            verify(!page.detailsExpanded)
            var scroll=findChild(page,"displayWorkspaceScroll")
            verify(scroll)
            // No phantom bottom padding beyond the actual content.
            tryVerify(function(){return Math.abs(scroll.contentHeight-content.implicitHeight-4)<1})
            var normalFont=title.font.pixelSize
            host.width=2600;host.height=1200
            tryVerify(function(){return content.width>1500&&wide.width+normal.width>1200},3000,"Display arrangement expands on an ultrawide window")
            verify(title.font.pixelSize>normalFont)
            var source={syncActive:true,playbackCollectionName:"Assassins Creed",playbackLabel:"Nightshade — Assassins Creed"}
            compare(page.displayPlaybackLabel(source),"Assassins Creed")
            page.expertControls=true
            compare(page.displayPlaybackLabel(source),"Nightshade — Assassins Creed")
            page.expertControls=false
            host.width=700;host.height=620
            tryVerify(function(){return content.width<=700&&wide.width+normal.width<=content.width})
        }
        function test_scrollDismissesMonitorTooltip(){
            host.height=620;page.detailsExpanded=true
            var scroll=findChild(page,"displayWorkspaceScroll")
            var preview=findChild(page,"displaysDesktopArrangement")
            verify(scroll&&preview)
            var flick=scroll.contentItem
            tryVerify(function(){return flick.contentHeight>flick.height+10})
            flick.contentY=10
            tryCompare(preview,"tooltipsSuspended",true)
            tryCompare(preview,"tooltipsSuspended",false,2000)
            verify(!preview.tooltipAllowed(preview,Qt.point(0,-10000)))
            flick.contentY=0
        }
        function test_monitorSelectionAndActions(){
            var wide=findChild(page,"desktopScreen_DP-1#1")
            var normal=findChild(page,"desktopScreen_HDMI-A-1#2")
            var unknown=findChild(page,"unpositionedScreen_DP-2#3")
            var menu=findChild(page,"displayActionsMenu")
            verify(wide&&normal&&unknown&&menu)
            clickControl(wide)
            compare(page.effectiveInspected,"DP-1#1")
            verify(!menu.visible)
            clickControl(normal,Qt.RightButton)
            tryCompare(menu,"visible",true)
            compare(page.effectiveInspected,"HDMI-A-1#2")
            compare(menu.screenId,"HDMI-A-1#2")
            compare(menu.itemAt(0).enabled,true)
            compare(menu.itemAt(1).enabled,false) // Linked endpoint cannot be configured.
            verify(!findChild(menu,"monitorTagsAction").enabled)
            compare(menu.itemAt(2).text,"Rename")
            menu.close()
            tryCompare(menu,"visible",false)
            var more=findChild(page,"displayMore_HDMI-A-1#2")
            clickControl(more)
            tryCompare(menu,"visible",true)
            compare(menu.screenId,"HDMI-A-1#2")
            clickControl(findChild(menu,"advancedDisplayAction"))
            tryCompare(menu,"visible",false)
            verify(page.detailsExpanded)
            verify(findChild(page,"advancedDetails_HDMI-A-1#2").visible)
            clickControl(wide)
            compare(page.effectiveInspected,"DP-1#1")
            verify(!page.detailsExpanded)
            clickControl(wide,Qt.RightButton)
            tryCompare(menu,"visible",true)
            compare(menu.itemAt(1).enabled,true)
            var tagsAction=findChild(menu,"monitorTagsAction")
            verify(tagsAction.enabled) // No folder is configured on this endpoint.
            clickControl(tagsAction)
            var tags=findChild(page,"monitorTagsDialog")
            tryCompare(tags,"opened",true)
            var monitor=findChild(tags,"monitorTagField"),companion=findChild(tags,"companionTagField")
            verify(monitor&&companion)
            compare(monitor.text,"")
            compare(companion.text,"")
            verify(findChild(tags,"applyMonitorTags").enabled)
            tags.close()
            tryCompare(tags,"visible",false)
            clickControl(unknown)
            compare(page.effectiveInspected,"DP-2#3")
            clickControl(findChild(page,"displayMore_DP-2#3"))
            tryCompare(menu,"visible",true)
            compare(menu.itemAt(2).text,"Remember display…")
            compare(menu.itemAt(2).enabled,true)
            compare(menu.itemAt(1).enabled,false)
            verify(!findChild(menu,"monitorTagsAction").enabled)
            menu.close()
            var saved=findChild(page,"savedDisplay_offline")
            verify(saved)
            verify(saved.text.indexOf("Offline display")>=0)
            verify(saved.text.indexOf("Offline — retained")>=0)
        }
    }
}
