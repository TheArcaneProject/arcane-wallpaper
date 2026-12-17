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
// Visual selection order follows verified physical desktop geometry. This
// does not change canonical ID ordering used in the transactional review.
function physicalPlaybackTargets(targets,screens) {
    function screenFor(row){
        return (screens||[]).find(function(screen){
            return row.id.indexOf("draft:")===0?screen.connector===row.id.slice(6)&&screen.uniqueConnector:
                screen.displayId===row.id&&screen.status==="matched"&&screen.uniqueConnector;
        });
    }
    function positioned(screen){return screen&&Number.isFinite(screen.x)&&Number.isFinite(screen.y);}
    return targets.map(function(row,index){return {row:row,index:index,screen:screenFor(row)};})
        .sort(function(a,b){
            var av=!!positioned(a.screen),bv=!!positioned(b.screen);
            if(av!==bv)return av?-1:1;
            if(av)return a.screen.x-b.screen.x||a.screen.y-b.screen.y||a.index-b.index;
            return a.index-b.index;
        }).map(function(entry){return entry.row;});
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

// Deterministic comparison for JSON-compatible snapshots (object key order
// is not an edit). Arrays retain order, except the explicitly sorted file list.
function stable(value) {
    if(value===null||typeof value!=="object")return JSON.stringify(value)
    if(Array.isArray(value))return "["+value.map(stable).join(",")+"]"
    return "{"+Object.keys(value).sort().map(function(k){return JSON.stringify(k)+":"+stable(value[k])}).join(",")+"}"
}
function same(a,b){return stable(a)===stable(b)}
// A rotation draft contains disjoint operations. The old single-mode
// representation is retained for existing callers and recovery tests.
function rotationOperations(p){
    if(p.mode==="mixed")return p.operations||[]
    if(p.mode==="keep")return []
    return [{kind:p.mode,ids:p.ids,seconds:p.seconds,collectionId:p.collectionId||""}]
}
function rotationValid(p,targets,saved,drafts,collections,collectionDrafts){
    var ops=rotationOperations(p),used=[]
    if(p.mode==="keep")return true
    if(!ops.length)return false
    for(var i=0;i<ops.length;i++){
        var op=ops[i]
        if(!playbackValid(op.kind,op.ids,op.seconds,targets,saved,drafts))return false
        if(op.ids.some(function(id){return used.indexOf(id)>=0}))return false
        used=used.concat(op.ids)
        if(op.collectionId){
            if(op.kind==="sync"){
                var pool=rotationCollectionScenes(op.collectionId,saved,drafts,collections,collectionDrafts)
                if(!compatibleSets(op.ids,{},pool).length)return false
            }else if(!independentCollection(op.collectionId,collections,collectionDrafts))return false
        }
    }
    return true
}
function independentCollection(id,collections,collectionDrafts){
    var row=(collections||{})[id]||(collectionDrafts||[]).find(function(r){return r.draftKey===id})
    return !!row&&((row.images||[]).length>0||Object.keys(row.folders||{}).some(function(path){return row.folders[path].enabled}))
}
function rotationCollectionScenes(id,saved,drafts,collections,collectionDrafts){
    var row=(collections||{})[id],refs=row?row.sets||[]:[]
    if(!row){
        row=(collectionDrafts||[]).find(function(r){return r.draftKey===id})
        refs=row?row.sceneRefs||[]:[]
    }
    return refs.map(function(key){return (saved||{})[key]||(drafts||[]).find(function(s){return s.draftKey===key})}).filter(function(s){return !!s})
}
function reviewPlan(state) {
    var names={}
    Object.keys(state.names||{}).forEach(function(id){
        if(state.registered[id]&&state.names[id]!==state.registered[id].label)names[id]=state.names[id]
    })
    var plan={expected:state.expected,names:names,folders:state.folders,
        changeFolders:!same(state.folders,state.sourceBaseline.folders),
        sourceBaseline:state.sourceBaseline,registrations:state.registrations,
        companions:state.companions,collections:state.collections||[],reviewedFiles:Array.prototype.slice.call(state.files||[]).sort(),
        playback:{mode:state.playback.mode,ids:state.playback.ids.slice().sort(),seconds:state.playback.seconds,
            baseline:playbackBaseline(state.playback.ids,state.liveEndpoints||[])}} 
    if(state.playback.collectionId)plan.playback.collectionId=state.playback.collectionId
    if(state.playback.mode==="mixed"){
        plan.playback.operations=rotationOperations(state.playback).map(function(op){
            return {kind:op.kind,ids:op.ids.slice().sort(),seconds:op.seconds,collectionId:op.collectionId||""}
        })
        plan.playback.baseline=playbackBaseline(plan.playback.operations.reduce(function(ids,op){return ids.concat(op.ids)},[]),state.liveEndpoints||[])
    }
    return JSON.parse(JSON.stringify(plan))
}
// A fresh UI preflight complements, but never replaces, native locked
// validation. No changes to a source or endpoint are made here.
function reviewProblems(plan,context) {
    var problems=[]
    if(context.inventoryError)problems.push("inventory")
    if(!context.sourceReady)problems.push("sources")
    if(!same(plan.sourceBaseline,context.liveSources))problems.push("source-conflict")
    if(plan.registrations.some(function(row){return !current(row,context.screens)}))problems.push("registration")
    if(Object.keys(plan.names).some(function(id){
        return !String(plan.names[id]||"").trim()||context.screens.filter(function(row){
            return row.status==="matched"&&row.uniqueConnector&&row.displayId===id
        }).length!==1
    }))problems.push("rename")
    var companions=context.companionDisplays
    if(plan.companions.some(function(set){return Object.keys(set.members||{}).some(function(id){
        return companions.filter(function(row){return row.id===id}).length!==1
    })}))problems.push("companion")
    if(!rotationValid(plan.playback,playbackTargets(companions,context.liveEndpoints),context.savedSets,plan.companions,
        (plan.expected||{}).collections,plan.collections))problems.push("playback")
    return problems
}

// Check fields whose reviewed meaning depends on the catalogue. Do not
// reject unrelated preference/statistics edits. The native transaction
// repeats its own checks under the lock; this check also covers playback.
function catalogueConflicts(plan,latest) {
    var expected=plan.expected||{},fields=["displays","libraryFolders"]
    if(plan.companions.length||(plan.collections||[]).length||plan.playback.mode!=="keep")fields.push("sets","assignments")
    if((plan.collections||[]).length)fields.push("collections")
    if(plan.playback.mode!=="keep")fields.push("rotationGroups","displayCollections","collections")
    return fields.filter(function(key){return !same(expected[key],latest[key])})
}
function catalogueEdits(plan) {
    return Object.keys(plan.names).length>0||plan.changeFolders||plan.registrations.length>0||plan.companions.length>0||(plan.collections||[]).length>0
}
function finalReviewProblems(plan,current,context,latest) {
    var problems=reviewProblems(plan,context)
    if(!same(plan,current))problems.push("review-changed")
    if(catalogueConflicts(plan,latest).length)problems.push("catalogue-conflict")
    return problems
}

// Playback changes are a distinct phase after catalogue commit. Capture only
// stable endpoint settings, never a changing wallpaper, queue or countdown.
function playbackBaseline(ids,endpoints) {
    var out={}
    ids.forEach(function(id){
        var rows=endpoints.filter(function(row){return row.id===id})
        if(rows.length!==1)return
        var r=rows[0]
        out[id]={intervalSeconds:r.intervalSeconds,paused:r.paused,
            playbackLabel:r.playbackLabel||"",monitorTag:r.monitorTag||""}
    })
    return out
}
function reservedGroup(ids,groups) {
    return Object.keys(groups||{}).some(function(key){
        return (groups[key].members||[]).some(function(id){return ids.indexOf(id)>=0})
    })
}
// Convert temporary connector IDs only using the successful transaction's
// returned mappings. A missing or duplicate mapping fails the entire plan.
function playbackHandoff(plan,result) {
    if(!result||!result.ok)return {ok:false,error:"catalogue-not-saved",operations:[]}
    var p=plan.playback
    if(p.mode==="keep")return {ok:true,operations:[]}
    if(!["independent","sync","mixed"].includes(p.mode))return {ok:false,error:"invalid-playback",operations:[]}
    var requested=rotationOperations(p),ops=[],used=[],mapped=result.displayIds||{}
    if(!requested.length)return {ok:false,error:"invalid-playback",operations:[]}
    for(var j=0;j<requested.length;j++){
        var row=requested[j],ids=[],baseline={}
        if(!["independent","sync"].includes(row.kind)||!Number.isInteger(row.seconds)||row.seconds<5||row.seconds>86400||
            !row.ids.length||new Set(row.ids).size!==row.ids.length||(row.kind==="sync"&&row.ids.length<2))
            return {ok:false,error:"invalid-playback",operations:[]}
        var collection=row.collectionId||""
        if(collection.indexOf("draft-set:")===0){
            collection=(result.collectionIds||{})[collection]
            if(!collection)return {ok:false,error:"collection-mapping",operations:[]}
        }
        for(var i=0;i<row.ids.length;i++){
            var old=row.ids[i],id=old.indexOf("draft:")===0?mapped[old]:old
            if(!id||used.indexOf(id)>=0)return {ok:false,error:"display-mapping",operations:[]}
            used.push(id);ids.push(id)
            if(p.baseline&&p.baseline[old])baseline[id]=p.baseline[old]
        }
        if(row.kind==="sync")ops.push({kind:"sync",ids:ids.slice().sort(),seconds:row.seconds,collectionId:collection,baseline:baseline,status:"pending"})
        else ids.forEach(function(id){
            var expected={};if(baseline[id])expected[id]=baseline[id]
            ops.push({kind:"independent",ids:[id],seconds:row.seconds,collectionId:collection,baseline:expected,status:"pending"})
        })
    }
    return JSON.parse(JSON.stringify({ok:true,operations:ops}))
}
// All operations are checked against fresh state before a write. An already
// successful operation is terminal: retry must not overwrite later changes.
function handoffProblem(op,context) {
    if(context.error)return context.error==="catalogue-conflict"?"catalogue-conflict":"inventory"
    for(var i=0;i<op.ids.length;i++){
        var id=op.ids[i],rows=context.endpoints.filter(function(r){return r.id===id})
        if(rows.length!==1)return "endpoint-unavailable"
        var row=rows[0]
        // A reviewed independent set or synchronised scene supplies its own
        // wallpaper pool. The previous source may be empty on first run.
        if(!row.available||!row.local||row.linked||row.group||
            (!row.ready&&op.kind!=="sync"&&!(op.kind==="independent"&&op.collectionId)))return "endpoint-unavailable"
        if(!op.baseline[id])return "endpoint-review-required"
        if(!same(op.baseline[id],playbackBaseline([id],rows)[id]))return "endpoint-changed"
    }
    if(op.kind==="independent"&&op.collectionId&&!independentCollection(op.collectionId,(context.snapshot||{}).collections,[]))
        return "no-compatible-collection"
    if(op.kind==="sync"){
        if(reservedGroup(op.ids,context.groups))return "saved-group-conflict"
        var eligible=op.collectionId?rotationCollectionScenes(op.collectionId,context.sets,[],(context.snapshot||{}).collections,[]):null
        if(!compatibleSets(op.ids,eligible?{}:context.sets,eligible||[]).length)return "no-compatible-sets"
    }
    return ""
}
// Adapter contract: read() returns fresh endpoints/groups/sets and write(op)
// performs a guarded operation, returning {ok,error}. No implicit retries.
// The native adapter must repeat guards at the actual mutation boundary.
function attemptHandoff(handoff,read,write) {
    if(!handoff.ok)return handoff
    var next=JSON.parse(JSON.stringify(handoff))
    next.operations.forEach(function(op){
        if(op.status==="applied")return
        var issue=handoffProblem(op,read())
        if(issue){op.status="blocked";op.error=issue;return}
        var result=write(op)
        op.status=result&&result.ok?"applied":"failed"
        op.error=op.status==="applied"?"":String(result&&result.error||"playback-failed")
        if(op.status==="applied"&&result.groupId)op.groupId=result.groupId
    })
    return next
}

// Only the snapshot returned by the verified native operation is eligible
// for handoff. Never silently adopt an externally changed catalogue.
function handoffContext(expected,current) {
    if(!current||current.error)return {error:current&&current.error||"inventory"}
    if(!expected||!current.snapshot)return {error:"catalogue-conflict"}
    var fields=["displays","libraryFolders","sets","assignments","rotationGroups","displayCollections","collections"]
    if(fields.some(function(k){return !same(expected[k],current.snapshot[k])}))return {error:"catalogue-conflict"}
    return current
}
function handoffComplete(plan) {
    return !!plan&&plan.ok&&plan.operations.every(function(op){return op.status==="applied"})
}

// Renew consent only for pending operations with eligible, unique live
// endpoints. Never adopt a changed catalogue, or renew successful operations.
function renewedOperations(handoff,context) {
    if(!handoff||!handoff.ok||context.error)return []
    var candidates=[]
    handoff.operations.forEach(function(op,i){
        if(op.status==="applied")return
        var next=JSON.parse(JSON.stringify(op))
        next.baseline=playbackBaseline(op.ids,context.endpoints||[])
        if(!handoffProblem(next,context)){
            candidates.push({index:i,operation:next,previous:op.baseline,
                labels:op.ids.map(function(id){var r=context.endpoints.find(function(row){return row.id===id});return r.label||id})})
        }
    })
    return candidates
}
function freshEndpointRenewal(reviewed,context) {
    if(!reviewed.length||context.error)return false
    return reviewed.every(function(row){
        var missing=false
        return row.operation.ids.every(function(id){
            var endpoint=(context.endpoints||[]).find(function(e){return e.id===id})
            if(!endpoint)return false
            if(row.previous[id])return same(row.previous[id],row.operation.baseline[id])
            missing=true
            return !endpoint.ready&&!endpoint.current&&!endpoint.paused&&!endpoint.group&&!endpoint.linked&&
                !((context.snapshot||{}).displayCollections||{})[id]
        })&&missing
    })
}
function acceptRenewal(handoff,reviewed,context) {
    if(!reviewed.length||!same(reviewed,renewedOperations(handoff,context)))return null
    var next=JSON.parse(JSON.stringify(handoff))
    reviewed.forEach(function(row){next.operations[row.index]=row.operation})
    return next
}

// Review demonstration: immutable frames and a private virtual clock. No
// timers, queues, endpoint commands or catalogue writes are accessible here.
function previewTrack(ids,seconds,paused,frames,label){
    var seen=[],unique=[]
    ;(frames||[]).forEach(function(frame){
        var next={}
        ids.forEach(function(id){if(frame&&frame[id])next[id]=String(frame[id])})
        if(Object.keys(next).length!==ids.length)return
        var signature=stable(next)
        if(seen.indexOf(signature)<0){seen.push(signature);unique.push(next)}
    })
    return {ids:ids.slice(),seconds:Math.max(5,Number(seconds)||300),paused:!!paused,frames:unique,label:label||""}
}
function previewFrame(track,seconds){
    if(!track.frames.length)return {}
    var index=track.paused?0:Math.floor(Math.max(0,seconds)/track.seconds)%track.frames.length
    return track.frames[index]
}
function previewMembers(tracks,seconds){
    var result={}
    tracks.forEach(function(track){
        var frame=previewFrame(track,seconds)
        Object.keys(frame).forEach(function(id){result[id]=frame[id]})
    })
    return result
}
function previewMove(tracks,seconds,direction){
    var times=tracks.filter(function(t){return !t.paused&&t.frames.length>1}).map(function(t){
        return direction>0?(Math.floor(seconds/t.seconds)+1)*t.seconds:
            Math.max(0,(Math.ceil(seconds/t.seconds)-1)*t.seconds)
    })
    if(!times.length)return seconds
    return direction>0?Math.min.apply(null,times):Math.max.apply(null,times)
}
function previewCountdown(track,seconds){
    return track.paused||track.frames.length<2?0:Math.ceil(track.seconds-(Math.max(0,seconds)%track.seconds))
}
