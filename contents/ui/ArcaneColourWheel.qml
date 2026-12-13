import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Arcane.Wallpaper.Native 1.0 as Native

ColumnLayout {
    id:picker
    property real hue:0.75
    property real saturation:0.42
    property real brightness:0.90
    readonly property color colour:Qt.hsva(hue,saturation,brightness,1)
    signal edited(color value)
    function setColour(value) {
        var c=Qt.color(value)
        if(c.hsvHue>=0)hue=c.hsvHue
        saturation=c.hsvSaturation
        brightness=c.hsvValue
    }
    function pick(x,y) {
        var dx=x-wheel.width/2,dy=y-wheel.height/2
        var distance=Math.sqrt(dx*dx+dy*dy)
        saturation=Math.min(1,distance/wheel.radius)
        if(distance>0.001)hue=(Math.atan2(dy,dx)/(2*Math.PI)+1)%1
        edited(colour)
    }
    spacing:6
    RowLayout {
        Layout.fillWidth:true
        spacing:12
        Item {
            id:wheel
            objectName:"colourWheel"
            Layout.preferredWidth:156;Layout.preferredHeight:156
            readonly property real radius:Math.min(width,height)/2-7
            activeFocusOnTab:true
            Accessible.role:Accessible.Slider
            Accessible.name:qsTr("Colour wheel. Left and right adjust hue, up and down adjust saturation.")
            Keys.onLeftPressed:{picker.hue=(picker.hue+0.99)%1;picker.edited(picker.colour)}
            Keys.onRightPressed:{picker.hue=(picker.hue+0.01)%1;picker.edited(picker.colour)}
            Keys.onUpPressed:{picker.saturation=Math.min(1,picker.saturation+0.025);picker.edited(picker.colour)}
            Keys.onDownPressed:{picker.saturation=Math.max(0,picker.saturation-0.025);picker.edited(picker.colour)}
            Canvas {
                anchors.fill:parent
                onWidthChanged:requestPaint()
                onHeightChanged:requestPaint()
                onPaint:{
                    var ctx=getContext("2d"),cx=width/2,cy=height/2,r=wheel.radius
                    ctx.clearRect(0,0,width,height)
                    if(r<=0)return
                    for(var i=0;i<360;i++){
                        var a=i*Math.PI/180,b=(i+1.15)*Math.PI/180
                        ctx.beginPath();ctx.moveTo(cx,cy);ctx.arc(cx,cy,r,a,b,false);ctx.closePath()
                        ctx.fillStyle=Qt.hsva((i+0.5)/360,1,1,1);ctx.fill()
                    }
                    var gradient=ctx.createRadialGradient(cx,cy,0,cx,cy,r)
                    gradient.addColorStop(0,"#ffffff");gradient.addColorStop(1,"#00ffffff")
                    ctx.beginPath();ctx.arc(cx,cy,r,0,2*Math.PI);ctx.fillStyle=gradient;ctx.fill()
                }
            }
            Rectangle {
                x:wheel.width/2+Math.cos(picker.hue*2*Math.PI)*picker.saturation*wheel.radius-width/2
                y:wheel.height/2+Math.sin(picker.hue*2*Math.PI)*picker.saturation*wheel.radius-height/2
                width:14;height:14;radius:7;color:picker.colour;border.width:2;border.color:"white"
                Rectangle {anchors.fill:parent;anchors.margins:-1;color:"transparent";radius:8;border.color:"#303030"}
            }
            Rectangle {anchors.fill:parent;radius:width/2;color:"transparent";border.width:wheel.activeFocus?2:0;border.color:Native.Appearance.colors.accent}
            MouseArea {
                anchors.fill:parent
                onPressed:function(mouse){wheel.forceActiveFocus();picker.pick(mouse.x,mouse.y)}
                onPositionChanged:function(mouse){if(pressed)picker.pick(mouse.x,mouse.y)}
            }
        }
        ColumnLayout {
            Layout.fillWidth:true
            QQC.Label {text:qsTr("Brightness");color:Native.Appearance.colors.muted}
            ArcaneSlider {
                objectName:"colourBrightness"
                Layout.fillWidth:true;from:0;to:1;stepSize:0.01
                value:picker.brightness
                onMoved:{picker.brightness=value;picker.edited(picker.colour)}
                Accessible.name:qsTr("Brightness")
            }
            Rectangle {
                Layout.fillWidth:true;Layout.preferredHeight:50;radius:7;color:picker.colour
                border.color:Native.Appearance.colors.border
            }
            QQC.Label {text:Math.round(picker.brightness*100)+"%";color:Native.Appearance.colors.muted;Layout.alignment:Qt.AlignHCenter}
        }
    }
}
