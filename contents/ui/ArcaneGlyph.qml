import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native

Canvas {
    id:root
    property string glyph:"library"
    property color color:Native.Appearance.colors.accent
    onGlyphChanged:requestPaint()
    onColorChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onPaint: {
        var c=getContext("2d")
        c.reset();c.clearRect(0,0,width,height)
        c.scale(width/24,height/24)
        c.strokeStyle=color;c.lineWidth=1.6;c.lineCap="round";c.lineJoin="round"
        function path(points,closed){
            c.beginPath();c.moveTo(points[0],points[1])
            for(var i=2;i<points.length;i+=2)c.lineTo(points[i],points[i+1])
            if(closed)c.closePath()
            c.stroke()
        }
        function circle(x,y,r){c.beginPath();c.arc(x,y,r,0,Math.PI*2);c.stroke()}
        switch(glyph){
        case "library":
            c.strokeRect(3,4,18,15);path([3,16,9,10,13,14,16,11,21,16]);circle(16,8,1.5);break
        case "sets":
            path([12,3,21,8,12,13,3,8],true);path([3,12,12,17,21,12]);path([3,16,12,21,21,16]);break
        case "playing":
            circle(12,12,9);path([10,8,16,12,10,16],true);break
        case "transport-play":
        case "transport-pause":
        case "transport-previous":
        case "transport-next":
            c.fillStyle=color
            function triangle(x1,y1,x2,y2,x3,y3){
                c.beginPath();c.moveTo(x1,y1);c.lineTo(x2,y2);c.lineTo(x3,y3);c.closePath();c.fill()
            }
            if(glyph==="transport-play")triangle(7,4,20,12,7,20)
            else if(glyph==="transport-pause"){c.fillRect(6,4,4,16);c.fillRect(14,4,4,16)}
            else if(glyph==="transport-previous"){c.fillRect(2,5,2.5,14);triangle(13,5,5,12,13,19);triangle(22,5,14,12,22,19)}
            else {c.fillRect(19.5,5,2.5,14);triangle(2,5,10,12,2,19);triangle(11,5,19,12,11,19)}
            break
        case "displays":
            c.strokeRect(2,4,20,13);path([12,17,12,21]);path([7,21,17,21]);break
        case "sources":
            path([3,19,3,5,10,5,13,8,21,8,19,19],true);path([3,10,22,10]);break
        case "artwork-add":
            c.lineWidth=1.7
            path([13,3,2,3,2,19,14,19]);path([2,15,7,10,11,14,14,11]);circle(10,6.5,1.3)
            path([19,11,19,21]);path([14,16,24-1,16]);break
        case "scene-add":
            c.lineWidth=1.7
            c.strokeRect(2,3,10,8);c.strokeRect(14,3,8,8)
            path([7,11,7,14]);path([4,14,10,14]);path([18,11,18,14]);path([15,14,21,14])
            path([12,15,12,23]);path([8,19,16,19]);break
        case "config-export":
        case "config-import":
            path([3,14,3,21,21,21,21,14]);path([12,3,12,16])
            if(glyph==="config-export")path([7,8,12,3,17,8])
            else path([7,11,12,16,17,11])
            break
        case "config-reset":
            path([6,7,12,3,18,7,18,21,6,21,6,7]);path([9,12,15,18]);path([15,12,9,18]);break
        case "folder-add":
            path([2,19,2,5,9,5,12,8,22,8,22,19],true);path([8,13,16,13]);path([12,9.5,12,16.5]);break
        case "shuffle":
            c.lineWidth=2
            path([2.5,6,6,6,17,18,21,18]);path([17,14,21,18,17,22]);
            path([2.5,18,6,18,10,13.5]);path([13,10,17,6,21,6]);path([17,2,21,6,17,10]);break
        case "name-order":
            c.lineWidth=1.8
            path([4,4,4,20]);path([1,17,4,20,7,17]);path([10,10,14,3,18,10]);path([11.5,8,16.5,8]);path([11,14,18,14,11,21,18,21]);break
        case "custom-order":
            c.lineWidth=1.8
            // Distinguish manually arranged order from a generic menu glyph.
            path([4,3,4,21]);path([1,6,4,3,7,6]);path([1,18,4,21,7,18]);
            path([10,6,21,6]);path([10,12,18,12]);path([10,18,21,18]);break
        case "refresh":
            c.beginPath();c.arc(12,12,8,-Math.PI/4,Math.PI*1.5);c.stroke();path([8,1,12,4,8,8]);break
        case "linked":
        case "unlinked":
            c.strokeRect(1,3,9,9);c.strokeRect(14,3,9,9);path([5.5,12,5.5,16]);path([18.5,12,18.5,16]);path([3,16,8,16]);path([16,16,21,16]);if(glyph==="linked")path([5.5,16,5.5,21,18.5,21,18.5,16]);break
        case "settings":
            var teeth=[];for(var i=0;i<32;i++){var angle=i*Math.PI/16,rr=(i%4===0||i%4===3)?8:10;teeth.push(12+rr*Math.cos(angle),12+rr*Math.sin(angle))}path(teeth,true);circle(12,12,3.5);break
        case "more":
            for(var dot=0;dot<3;dot++)circle(12,5+dot*7,0.9);break
        case "sidebar-close":
        case "sidebar-open":
            c.strokeRect(3,4,18,16);path([9,4,9,20]);
            if(glyph==="sidebar-close")path([16,8,12,12,16,16]);else path([12,8,16,12,12,16]);break
        case "gallery-small":
            for(var row=0;row<3;row++)for(var col=0;col<3;col++)c.strokeRect(3+col*7,3+row*7,4,4);break
        case "gallery-large":
            c.strokeRect(3,3,18,12);path([3,20,21,20]);break
        case "cancel":
            path([6,6,18,18]);path([18,6,6,18]);break
        case "apply":
            path([4,12,9,17,20,6]);break
        case "filter":
            path([3,5,21,5,14,13,14,19,10,21,10,13],true);break
        case "wizard":
            path([3,20,15,8,19,12,7,24],true);path([13,10,17,14]);path([6,2,6,8]);path([3,5,9,5]);path([18,1,18,7]);path([15,4,21,4]);path([21,16,21,22]);path([18,19,24,19]);break
        }
    }
}
