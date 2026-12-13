.pragma library
// Classification is a view, never a migration. Hybrid and empty legacy
// records are visible in both categories so neither kind of data is hidden.
function matches(record,mode){
    var single=(record.images||[]).length>0||Object.keys(record.folders||{}).length>0;
    var multi=(record.sets||[]).length>0;
    return (!single&&!multi)||(mode==="multi"?multi:single);
}
function visibleSets(records,mode){
    return Object.keys(records).filter(function(id){return matches(records[id],mode)})
        .map(function(id){return {id:id,label:records[id].name}})
        .sort(function(a,b){return a.label.localeCompare(b.label)||a.id.localeCompare(b.id)});
}

// Keep the confirmation independent of the workspace's periodic refresh.
function deletionLinks(id,groups,bindings){
    var linked={}
    Object.keys(groups).forEach(function(key){
        if(groups[key].collectionId===id)linked[key]=groups[key]
    })
    return {groups:JSON.parse(JSON.stringify(linked)),
            displays:Object.keys(bindings).filter(function(key){return bindings[key]===id})}
}

// One entry per saved record; category is presentation only, never persisted.
function sidebarSets(records){
    var rank={single:0,multi:1,mixed:2};
    return Object.keys(records).map(function(id){
        var r=records[id],single=(r.images||[]).length>0||Object.keys(r.folders||{}).length>0,multi=(r.sets||[]).length>0;
        return {id:id,label:r.name,category:single&&!multi?"single":multi&&!single?"multi":"mixed"};
    }).sort(function(a,b){return rank[a.category]-rank[b.category]||a.label.localeCompare(b.label)||a.id.localeCompare(b.id)});
}
