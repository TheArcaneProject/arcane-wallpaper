import QtQuick
import QtTest
import "../../contents/ui" as UI
import "../../contents/ui/artworkDetails.js" as Details

Item {
    id:host
    width:800;height:600
    UI.WallpaperDetailsToolTip {
        id:tip
        parent:host
        delay:0
        details:({heading:"<b>Artwork & friends.png",rows:[
            {label:"Resolution",value:"1916 × 821 px"},
            {label:"Aspect ratio",value:"≈ 21:9"},
            {label:"Format",value:"PNG"},
            {label:"File size",value:"3.05 MiB"},
            {label:"Recommended display",value:"Ultrawide"},
            {label:"Folder",value:"Artwork/LongFolderNameWithNoSpaces/PowerRangers/MoreArtwork/LongName"}
        ]})
    }
    UI.ArtworkHoverDetails {
        id:hoverDetails;x:30;y:30;width:180;height:130
        artworkUrl:"file:///tmp/Fancy%20Folder/First%20Image.png"
        detailsFor:function(url,extra){return Details.describe(null,url,{width:3440,height:1440,bytes:3145728,format:"PNG"},{displays:[]})}
    }
    Flickable {
        id:scroll; x:300;y:30;width:220;height:170;contentWidth:width;contentHeight:600;clip:true
        UI.ScrollTooltipGuard {id:guard;viewport:scroll}
        UI.ArtworkHoverDetails {
            id:scrollArtwork;x:10;y:10;width:150;height:100;scrollGuard:guard
            artworkUrl:"file:///tmp/Scrolling.png"
            detailsFor:function(url,extra){return Details.describe(null,url,{width:3440,height:1440},{displays:[]})}
        }
    }
    TestCase {
        name:"WallpaperDetailsToolTip"
        when:windowShown
        function cleanup(){tip.close()}
        function test_sharedHover(){
            mouseMove(host,450,350)
            verify(!hoverDetails.popupActive)
            mouseMove(hoverDetails,50,50)
            tryVerify(function(){return hoverDetails.popupActive})
            var popup=findChild(hoverDetails,"artworkHoverPopup")
            verify(popup)
            tryCompare(popup,"visible",true)
            compare(popup.details.heading,"First Image.png")
            verify(popup.text.indexOf("Resolution: 3440 × 1440 px")>=0)
            verify(popup.text.indexOf("File size: 3.00 MiB")>=0)
            verify(popup.text.indexOf("Fancy Folder")>=0)
            verify(popup.text.indexOf("%20")<0&&popup.text.indexOf("file:///")<0)
            hoverDetails.artworkUrl="file:///tmp/Second%20Image.png"
            tryVerify(function(){return hoverDetails.popupActive})
            popup=findChild(hoverDetails,"artworkHoverPopup")
            tryCompare(popup,"visible",true)
            compare(popup.details.heading,"Second Image.png")
            hoverDetails.suspended=true
            tryVerify(function(){return !hoverDetails.popupActive})
            mouseMove(host,450,350)
            hoverDetails.suspended=false
        }
        function test_scrollClosesArtworkTooltip(){
            scroll.contentY=0
            tryCompare(guard,"suspended",false)
            mouseMove(host,750,550)
            mouseMove(scrollArtwork,50,40)
            tryVerify(function(){return scrollArtwork.popupActive})
            scroll.contentY=220
            tryCompare(guard,"suspended",true)
            tryCompare(scrollArtwork,"popupActive",false)
            tryCompare(guard,"suspended",false,2000)
            verify(!guard.allows(scrollArtwork,Qt.point(50,40)))
            wait(750)
            verify(!scrollArtwork.popupActive)
            scroll.contentY=0
            tryCompare(guard,"suspended",false,2000)
            mouseMove(host,750,550)
            mouseMove(scrollArtwork,50,40)
            tryVerify(function(){return scrollArtwork.popupActive})
            mouseMove(host,750,550)
            tryCompare(scrollArtwork,"popupActive",false)
        }
        function test_plainTextAndRows(){
            tip.open()
            tryCompare(tip,"visible",true)
            var heading=findChild(tip.contentItem,"detailsHeading")
            verify(!!heading)
            compare(heading.text,"<b>Artwork & friends.png")
            compare(heading.textFormat,Text.PlainText)
            for(var i=0;i<tip.details.rows.length;i++){
                var row=tip.rowAt(i)
                verify(!!row)
                var label=findChild(row,"detailsLabel"),value=findChild(row,"detailsValue")
                verify(!!label&&!!value)
                compare(label.text,tip.details.rows[i].label)
                compare(value.text,tip.details.rows[i].value)
                compare(label.textFormat,Text.PlainText)
                compare(value.textFormat,Text.PlainText)
                tryVerify(function(){return label.width>0&&value.width>0&&value.x>=label.x+label.width})
            }
            verify(tip.text.indexOf("Resolution: 1916 × 821 px\nAspect ratio: ≈ 21:9")>=0)
            verify(tip.text.indexOf("&nbsp;")<0)
            var lastValue=findChild(tip.rowAt(5),"detailsValue")
            tryVerify(function(){return lastValue.lineCount>1})
        }
    }
}
