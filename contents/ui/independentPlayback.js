.pragma library
// Per-wallpaper-instance, per-source session snapshots. No connectivity or timer state.
function strings(value) {
    return Array.isArray(value) && value.every(function(v){return typeof v==="string";});
}
function unique(values) {
    var seen=Object.create(null);
    return values.filter(function(v){if(!v||seen[v])return false;seen[v]=true;return true;});
}
function valid(record,key) {
    return !!record && typeof record==="object" && !!record.rotation &&
        record.rotation.folder===key && typeof record.rotation.current==="string" &&
        strings(record.rotation.queue) && strings(record.rotation.seen) &&
        strings(record.back) && strings(record.forward) &&
        typeof record.display==="string" && typeof record.paused==="boolean";
}
function read(raw) {
    try {
        var doc=JSON.parse(raw||"{}");
        if(doc&&typeof doc==="object"&&!Array.isArray(doc)&&Object.keys(doc).length===0)
            return {schemaVersion:1,sessions:{}};
        if(!doc||doc.schemaVersion!==1||!doc.sessions||typeof doc.sessions!=="object"||Array.isArray(doc.sessions))return null;
        return doc;
    } catch(e){return null;}
}
function snapshot(rotation,back,forward,display,paused) {
    var saved={folder:rotation.folder,current:rotation.current||"",seen:unique(rotation.seen),queue:unique(rotation.queue)};
    if(typeof rotation.sequenceKey==="string")saved.sequenceKey=rotation.sequenceKey;
    return {rotation:saved,back:back.slice(-200),forward:forward.slice(-200),display:display||"",paused:!!paused};
}
function fresh(key,paused) {
    return snapshot({folder:key,current:"",seen:[],queue:[]},[],[],"",paused);
}
// Only a successfully read catalogue is evidence that a saved set was deleted.
// Unbound but existing sets, ordinary folders and unavailable mounts survive.
function isDeletedCollection(key,collections) {
    return typeof key==="string"&&key.indexOf("collection:")===0&&key.length>11&&
        !!collections&&typeof collections==="object"&&!Array.isArray(collections)&&
        !Object.prototype.hasOwnProperty.call(collections,key.slice(11));
}
function pruneDeletedCollections(sessions,collections) {
    var stale=Object.keys(sessions).filter(function(key){return isDeletedCollection(key,collections);});
    if(!stale.length)return sessions;
    var next=Object.assign({},sessions);
    stale.forEach(function(key){delete next[key];});
    return next;
}
function get(sessions,key,legacy,paused) {
    var saved=Object.prototype.hasOwnProperty.call(sessions,key)?sessions[key]:null;
    if(!valid(saved,key))saved=valid(legacy,key)?legacy:null;
    return saved?snapshot(saved.rotation,saved.back,saved.forward,saved.display,saved.paused):fresh(key,paused);
}
// The rotation anchor and displayed item are distinct after Previous. Do not
// replace the anchor with the displayed item, or forward navigation changes.
function reconcile(record,eligible) {
    var allowed=function(u){return eligible.indexOf(u)>=0;};
    var next=snapshot(record.rotation,record.back,record.forward,record.display,record.paused);
    next.rotation.seen=next.rotation.seen.filter(allowed);
    next.rotation.queue=next.rotation.queue.filter(allowed);
    if(!allowed(next.rotation.current))next.rotation.current="";
    next.back=next.back.filter(allowed);
    next.forward=next.forward.filter(allowed);
    if(!allowed(next.display))next.display="";
    return next;
}
