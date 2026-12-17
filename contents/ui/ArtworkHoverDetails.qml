import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native
import "artworkDetails.js" as Details

// One delayed popup per hovered artwork, not one live popup per preview.
// Hover only: never steal mouse clicks, drag/drop, or scrolling.
Item {
    id:root
    property string artworkUrl:""
    property var engine:null
    property var detailsFor:null
    property var extraMetadata:({})
    property bool suspended:false
    property var scrollGuard:null
    property color accent:Native.Appearance.colors.accent
    // Some previews sit below click/drag overlays. Use the actual top-level
    // input surface's hover coordinates instead of competing for hover events.
    property Item hoverSource:null
    property point hoverPosition:Qt.point(0,0)
    property bool hoverSourceActive:false
    property real hoverRevision:0
    readonly property bool pointerInside:{
        if(!hoverSource)return hover.hovered
        var revision=hoverRevision,geometry=[x,y,width,height]
        if(!hoverSourceActive||!visible)return false
        var p=mapFromItem(hoverSource,hoverPosition.x,hoverPosition.y)
        return p.x>=0&&p.y>=0&&p.x<width&&p.y<height
    }
    readonly property bool wantsDetails:visible&&pointerInside&&!suspended&&!!artworkUrl&&
        (!scrollGuard||scrollGuard.allows(root,hoverSource?mapFromItem(hoverSource,hoverPosition.x,hoverPosition.y):hover.point.position))
    readonly property bool popupActive:popup.active
    function restart(){
        delayTimer.stop()
        popup.active=false
        if(wantsDetails)delayTimer.restart()
    }
    onWantsDetailsChanged:restart()
    onArtworkUrlChanged:restart()
    HoverHandler {id:hover;enabled:!root.hoverSource;blocking:false;acceptedDevices:PointerDevice.Mouse|PointerDevice.TouchPad}
    Timer {id:delayTimer;interval:650;onTriggered:if(root.wantsDetails)popup.active=true}
    Loader {
        id:popup
        active:false
        sourceComponent:Component {
            Item {
                Native.LibraryImageIndex {id:readHeader}
                readonly property var known:Object.assign({},root.extraMetadata||{},(root.engine&&root.engine.libraryImageMetadata||{})[root.artworkUrl]||{})
                readonly property var extra:Object.assign({},known,readHeader.details[root.artworkUrl]||{})
                Component.onCompleted:{
                    if(!known.width&&root.artworkUrl.indexOf("file:")===0)readHeader.request([root.artworkUrl])
                }
                WallpaperDetailsToolTip {
                    objectName:"artworkHoverPopup"
                    parent:root
                    visible:root.wantsDetails
                    delay:0
                    accent:root.accent
                    details:root.detailsFor?root.detailsFor(root.artworkUrl,extra):
                        Details.describe(root.engine,root.artworkUrl,extra,{indexing:readHeader.indexing})
                }
            }
        }
    }
}
