.pragma library

// Registration drafts never allocate persistent IDs or replace existing records.
// Ambiguous existing identities must be resolved by the established Displays UI.
function registration(row,label,portConsent) {
    label=String(label||"").trim()
    if(!row||!label||!row.uniqueConnector||!row.connector)return null
    if(row.status!=="new"&&row.status!=="unverified")return null
    if((row.candidateIds||[]).length)return null
    var serial=!!row.uniqueHardware&&!!row.hardwareKey
    if(!serial&&(!row.portKey||portConsent!==true))return null
    return {connector:row.connector,label:label,manufacturer:row.manufacturer||"",model:row.model||"",
        hardwareKey:serial?row.hardwareKey:"",portKey:serial?"":row.portKey,bindToPort:!serial}
}
function current(draft,rows) {
    var matches=rows.filter(function(row){return row.connector===draft.connector})
    if(matches.length!==1)return false
    var check=registration(matches[0],draft.label,draft.bindToPort)
    return !!check&&["connector","manufacturer","model","hardwareKey","portKey","bindToPort"].every(function(k){return check[k]===draft[k]})
}
function issues(folders,status) {
    return Object.keys(folders||{}).sort().filter(function(path){return folders[path].enabled&&status[path]!=="ready"}).map(function(path){
        return {path:path,status:status[path]||"pending"}
    })
}

// Existing local endpoints retain their configured tags. New screens use only
// a recognised aspect category as a provisional tag, never relationship evidence.
function companionDisplays(live,names,registrations,discovered,ratioCategory) {
    var out=live.filter(function(r){return r.available&&r.local&&!r.linked&&r.id}).map(function(r){
        return {id:r.id,label:names[r.id]||r.label,monitorTag:r.monitorTag||"",width:r.width,height:r.height,available:true,local:true}
    })
    registrations.forEach(function(r){
        if(!current(r,discovered))return
        var screen=discovered.find(function(s){return s.connector===r.connector})
        var width=screen.estimatedPixelWidth||screen.width,height=screen.estimatedPixelHeight||screen.height
        var category=ratioCategory(width,height)
        out.push({id:"draft:"+r.connector,label:r.label,monitorTag:/^\d+:\d+$/.test(category)?category.replace(":","x"):"",width:width,height:height,available:true,local:true})
    })
    return out.sort(function(a,b){return a.id.localeCompare(b.id)})
}
function chosen(proposals,approved) {
    return proposals.filter(function(p){return p.status==="ready"&&approved.indexOf(p.id)>=0}).map(function(p){return {name:p.name,members:p.members}})
}
function approval(proposals,approved,id,checked) {
    if(!checked)return approved.filter(function(k){return k!==id})
    if(approved.indexOf(id)>=0||!proposals.some(function(p){return p.id===id&&p.status==="ready"}))return approved.slice()
    return approved.concat([id])
}

// Only explicit, eligible selections can change playback. Existing groups are
// managed separately; a wizard must not silently dismantle a running group.
function playbackTargets(displays,live) {
    return displays.filter(function(row){
        if(row.id.indexOf("draft:")===0)return true
        var endpoint=live.find(function(d){return d.id===row.id})
        return !!endpoint&&endpoint.available&&endpoint.local&&!endpoint.linked&&!endpoint.group
    })
}
function compatibleSets(ids,saved,drafts) {
    if(ids.length<2||new Set(ids).size!==ids.length)return []
    var signature=JSON.stringify(ids.slice().sort())
    return Object.keys(saved||{}).map(function(id){return saved[id]}).concat(drafts||[]).filter(function(s){
        return JSON.stringify(Object.keys(s.members||{}).sort())===signature
    })
}
function playbackValid(mode,ids,seconds,targets,saved,drafts) {
    if(mode==="keep")return true
    if(mode!=="independent"&&mode!=="sync")return false
    if(!Number.isInteger(seconds)||seconds<5||seconds>86400||!ids.length||new Set(ids).size!==ids.length)return false
    if(!ids.every(function(id){return targets.some(function(row){return row.id===id})}))return false
    return mode==="independent"||compatibleSets(ids,saved,drafts).length>0
}
