.pragma library
function unique(items){
    var seen=Object.create(null)
    return items.filter(function(id){if(!id||seen[id])return false;seen[id]=true;return true})
}
function order(state,forward,current,eligible){
    return unique(forward.slice().reverse().concat(state.queue).filter(function(id){return id!==current&&eligible.indexOf(id)>=0}))
}
function snapshot(state,forward){
    var saved={current:state.current,queue:state.queue.slice(),seen:state.seen.slice(),forward:forward.slice()};
    if(typeof state.sequenceKey==="string")saved.sequenceKey=state.sequenceKey;
    return saved
}
function fingerprint(state,forward,current,eligible){
    return JSON.stringify([state.folder,current,snapshot(state,forward),eligible.slice().sort()])
}
function edit(state,forward,current,eligible,action,id,relative,expected,expectedCurrent){
    var before=order(state,forward,current,eligible)
    if(JSON.stringify(before)!==JSON.stringify(expected)||current!==expectedCurrent)return {error:"stale"}
    if(before.indexOf(id)<0)return {error:"missing"}
    var next=before.filter(function(v){return v!==id})
    if(action==="playNext"||action==="playNow")next.unshift(id)
    else if(action==="moveBefore"||action==="moveAfter"){
        if(id===relative)return {unchanged:true}
        var at=next.indexOf(relative)
        if(at<0)return {error:"destination"}
        next.splice(at+(action==="moveAfter"?1:0),0,id)
    }else if(action!=="skip")return {error:"action"}
    if(JSON.stringify(next)===JSON.stringify(before)&&action!=="playNow")return {unchanged:true}
    // Previous may leave a separate rotation anchor; an explicit queue edit
    // establishes the displayed eligible wallpaper as the new anchor.
    var anchor=eligible.indexOf(current)>=0?current:state.current
    var seen=unique(state.seen.filter(function(v){return eligible.indexOf(v)>=0&&next.indexOf(v)<0}))
    if(action==="skip"&&seen.indexOf(id)<0)seen.push(id)
    if(anchor&&next.indexOf(anchor)<0&&seen.indexOf(anchor)<0)seen.push(anchor)
    var rotation={folder:state.folder,current:anchor,queue:next,seen:seen};
    if(typeof state.sequenceKey==="string")rotation.sequenceKey=state.sequenceKey;
    return {rotation:rotation,forward:[],playNow:action==="playNow"}
}
