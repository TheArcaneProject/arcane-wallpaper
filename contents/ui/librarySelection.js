.pragma library
function choose(current,url,mode) {
    var next=current.slice(),i=next.indexOf(url);
    if(mode==="context")return i>=0?next:[url];
    if(mode==="toggle"){if(i>=0)next.splice(i,1);else next.push(url);return next;}
    return [url];
}
function keep(current,available) {return current.filter(function(u){return available.indexOf(u)>=0;});}
function focus(current,preferred) {return current.indexOf(preferred)>=0?preferred:current.length?current[current.length-1]:"";}
function missing(selected,members) {
    var used=Object.keys(members).map(function(id){return members[id];});
    return selected.filter(function(u){return used.indexOf(u)<0;});
}

function visibleOrder(rows) {
    var result=[];
    rows.forEach(function(row){if(!row.header)(row.urls||[]).forEach(function(u){result.push(u);});});
    return result;
}
function range(current,order,anchor,target,add) {
    var end=order.indexOf(target),start=order.indexOf(anchor);
    if(end<0)return current.slice();
    if(start<0)start=end;
    var chosen=order.slice(Math.min(start,end),Math.max(start,end)+1);
    if(!add)return chosen;
    var result=current.slice();
    chosen.forEach(function(u){if(result.indexOf(u)<0)result.push(u);});
    return result;
}

// The Add wallpapers picker is additive by design. Shift adds an inclusive
// visible range without discarding earlier picks (including filtered picks).
function pickerChoice(current,order,anchor,target,shift){
    if(order.indexOf(target)<0)return current.slice();
    return shift?range(current,order,anchor,target,true):choose(current,target,"toggle");
}

// Rectangle coordinates are in the viewport; each tile is represented once.
function rectangleSelection(tiles,rect,current,add) {
    var result=add?current.slice():[];
    tiles.forEach(function(tile){
        if(tile.x<rect.x+rect.width&&tile.x+tile.width>rect.x&&
           tile.y<rect.y+rect.height&&tile.y+tile.height>rect.y&&
           result.indexOf(tile.url)<0)result.push(tile.url);
    });
    return result;
}
