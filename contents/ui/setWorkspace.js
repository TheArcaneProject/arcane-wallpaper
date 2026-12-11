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
