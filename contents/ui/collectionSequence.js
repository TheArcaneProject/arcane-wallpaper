.pragma library
// Sequence entries are canonical, nonempty image URLs or saved-set IDs.
// This module is pure: the catalogue retains the saved order, while the
// runtime passes only currently eligible entries. Never persist a filtered
// order back over the collection merely because a display or file is absent.
function unique(items){
    var seen=Object.create(null);
    return (items||[]).filter(function(id){
        if(typeof id!=="string"||!id||seen[id])return false;
        seen[id]=true;return true;
    });
}
function filename(id){
    var s=String(id),part=s.slice(s.lastIndexOf("/")+1);
    try{return decodeURIComponent(part)}catch(e){return part}
}
function compareText(a,b){return a===b?0:a<b?-1:1}
function naturalCompare(a,b){
    var x=filename(a).toLowerCase().match(/\d+|\D+/g)||[];
    var y=filename(b).toLowerCase().match(/\d+|\D+/g)||[];
    for(var i=0;i<Math.min(x.length,y.length);i++){
        var p=x[i],q=y[i],cmp=0;
        if(/^\d+$/.test(p)&&/^\d+$/.test(q)){
            // Compare arbitrary-length integers without floating-point loss.
            var m=p.replace(/^0+(?=\d)/,""),n=q.replace(/^0+(?=\d)/,"");
            cmp=m.length-n.length||compareText(m,n);
        }else cmp=compareText(p,q);
        if(cmp)return cmp<0?-1:1;
    }
    return x.length-y.length||compareText(String(a),String(b));
}
function effectiveOrder(membership,preferred,eligible,mode){
    var allowed=Object.create(null),included=Object.create(null);
    unique(eligible).forEach(function(id){allowed[id]=true});
    var members=unique(membership).filter(function(id){return allowed[id]});
    if(mode==="filename")return members.sort(naturalCompare);
    var present=Object.create(null);
    members.forEach(function(id){present[id]=true});
    var ordered=unique(preferred).filter(function(id){
        if(!present[id])return false;
        included[id]=true;return true;
    });
    return ordered.concat(members.filter(function(id){return !included[id]}).sort(naturalCompare));
}
// The anchor is the current position in the saved order, not the transient
// displayed image after Previous. The queue only contains the remainder of
// the cycle; next cycle starts at position zero, without reshuffling.
function remaining(order,anchor){
    var ids=unique(order),i=ids.indexOf(anchor);
    return ids.slice(i+1);
}
function next(order,anchor){
    var ids=unique(order),tail=remaining(ids,anchor);
    return tail.length?tail[0]:ids.length?ids[0]:"";
}
// Edit the saved sequence, not an upcoming queue. Move a selected entry
// before another entry, or to the end if before is empty.
function move(order,id,before){
    var ids=unique(order),i=ids.indexOf(id);
    if(i<0||id===before||(before&&ids.indexOf(before)<0))return ids;
    ids.splice(i,1);
    ids.splice(before?ids.indexOf(before):ids.length,0,id);
    return ids;
}

// A saved order describes the whole cycle, while state.queue may contain
// temporary user edits. Preserve that remainder across refresh and restart
// as long as the effective order and mode are unchanged.
function rotationKey(order,mode){return JSON.stringify([mode,order]);}
function resetRemainder(state,order,mode){
    var at=order.indexOf(state.current);
    if(at<0)state.current="";
    state.queue=order.slice(at+1);
    state.seen=order.slice(0,at+1);
    state.sequenceKey=rotationKey(order,mode);
    return state;
}
function reconcileRotation(state,order,mode){
    if(state.sequenceKey!==rotationKey(order,mode)||
       (state.current&&order.indexOf(state.current)<0))
        return resetRemainder(state,order,mode);
    state.queue=unique(state.queue).filter(function(u){return order.indexOf(u)>=0&&u!==state.current});
    state.seen=unique(state.seen).filter(function(u){return order.indexOf(u)>=0});
    return state;
}
function advanceRotation(state,order,mode){
    reconcileRotation(state,order,mode);
    if(!order.length)return state;
    if(!state.queue.length){
        state.queue=order.slice();
        state.seen=[];
    }
    state.current=state.queue.shift();
    if(state.seen.indexOf(state.current)<0)state.seen.push(state.current);
    return state;
}
function leaveRotation(state,eligible){
    if(typeof state.sequenceKey!=="string")return state;
    delete state.sequenceKey;
    state.current=eligible.indexOf(state.current)>=0?state.current:"";
    state.seen=state.current?[state.current]:[];
    state.queue=[];
    return state;
}

// Reorder relative to a visible target, keeping every other entry intact.
function moveRelative(order,id,target,after){
    var ids=unique(order);
    if(id===target||ids.indexOf(id)<0||ids.indexOf(target)<0)return ids;
    ids.splice(ids.indexOf(id),1);
    ids.splice(ids.indexOf(target)+(after?1:0),0,id);
    return ids;
}
