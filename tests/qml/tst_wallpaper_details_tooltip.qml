import QtQuick
import QtTest
import "../../contents/ui" as UI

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
    TestCase {
        name:"WallpaperDetailsToolTip"
        when:windowShown
        function cleanup(){tip.close()}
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
