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
