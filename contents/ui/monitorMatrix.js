.pragma library

function layout(members) {
    return JSON.stringify(Object.keys(members).sort())
}

function complete(row, columns) {
    var files = columns.map(function(id) { return row.members[id] })
    return columns.length >= 2 && layout(row.members) === JSON.stringify(columns.slice().sort())
        && files.every(function(url, i) { return !!url && files.indexOf(url) === i })
}

// Prefer the layout with the most complete scenes, not the first name.
function initialColumns(rows,displays,preferred){
    var ids=displays.map(function(d){return d.id}),groups=Object.create(null);
    rows.forEach(function(row){
        var keys=Object.keys(row.members).sort();
        if(!keys.every(function(id){return ids.indexOf(id)>=0})||!complete(row,keys))return;
        var key=JSON.stringify(keys);
        if(!groups[key])groups[key]={ids:keys,count:0};
        groups[key].count++;
    });
    var preferredKey=JSON.stringify((preferred||[]).slice().sort());
    var layouts=Object.keys(groups).sort(function(a,b){
        return groups[b].count-groups[a].count ||
            Number(b===preferredKey)-Number(a===preferredKey) ||
            groups[b].ids.length-groups[a].ids.length || a.localeCompare(b);
    });
    if(layouts.length)return groups[layouts[0]].ids;
    var online=displays.filter(function(d){return d.available&&d.local!==false}).map(function(d){return d.id});
    return online.length>=2?online:ids;
}

function savedRow(id, record) {
    return {id:id, name:record.name, members:Object.assign({}, record.members), included:true}
}

// A saved mapping is stronger evidence than filenames, even for untagged files.
// Only reuse whole mappings inside the chosen scope. Never pull in outside files.
function folderRows(files, sets, canonical, propose) {
    var scope = Object.create(null), used = Object.create(null), seen = Object.create(null)
    var rows = [], unmatched = []
    files.forEach(function(url) { scope[canonical(url)] = url })
    Object.keys(sets).sort().forEach(function(id) {
        var m = sets[id].members
        var keys = Object.keys(m).sort()
        var urls = keys.map(function(k) { return canonical(m[k]) })
        var signature = JSON.stringify([keys, urls])
        if (keys.length < 2 || seen[signature] || !urls.every(function(u) { return !!scope[u] })) return
        seen[signature] = true
        urls.forEach(function(u) { used[u] = true })
        rows.push(savedRow(id, sets[id]))
    })
    propose(files.filter(function(u) { return !used[canonical(u)] })).forEach(function(p) {
        if (p.status === "review") unmatched = unmatched.concat(p.urls)
        else if (p.existingId) rows.push(savedRow(p.existingId, sets[p.existingId]))
        else rows.push({id:"", name:p.name, members:p.members, included:true})
    })
    rows.sort(function(a,b) { return a.name.localeCompare(b.name) })
    return {rows:rows, unmatched:unmatched}
}

// Keep the existing draft, including manual edits and exclusion choices.
function appendRows(existing, additions, canonical, restoreExplicit) {
    function signature(row) {
        var keys = Object.keys(row.members).sort()
        return JSON.stringify(keys.map(function(k){return [k,canonical(row.members[k])] }))
    }
    var seen = Object.create(null), ids = Object.create(null), result = existing.slice()
    existing.forEach(function(row,i){seen[signature(row)] = i+1;if(row.id)ids[row.id]=true})
    additions.forEach(function(row){
        var key=signature(row)
        if(seen[key]){
            var index=seen[key]-1
            if(restoreExplicit&&!result[index].included)result[index]=Object.assign({},result[index],{included:true})
            return
        }
        if(row.id && ids[row.id])return
        result.push(row)
        seen[key]=result.length;if(row.id)ids[row.id]=true
    })
    return result
}

// Context for the Library picker. A suggestion is not a change to membership.
function libraryContext(files, rows, columns, saved, canonical, folder) {
    var available = Object.create(null), included = Object.create(null), folders = Object.create(null)
    var result = Object.create(null)
    files.forEach(function(u){available[canonical(u)]=u})
    rows.forEach(function(row){
        Object.keys(row.members).forEach(function(k){
            var u=row.members[k]
            if(!u)return
            folders[folder(u)]=true
            if(row.included)included[canonical(u)]=true
        })
    })
    files.forEach(function(u){
        var key=canonical(u)
        result[key]={kind:included[key]?"included":folders[folder(u)]?"suggested":"other",scene:""}
    })
    var candidates=Object.keys(saved).map(function(id){return savedRow(id,saved[id])})
        .concat(rows.filter(function(row){return !row.included}))
    candidates.forEach(function(row){
        if(!complete(row,columns))return
        var urls=columns.map(function(k){return row.members[k]})
        var keys=urls.map(canonical)
        if(!keys.every(function(k){return !!available[k]&&!included[k]})||
            !urls.some(function(u){return folders[folder(u)]}))return
        keys.forEach(function(k){
            var entry=result[k]
            if(entry.ambiguous|| (entry.scene&&entry.scene!==row.name)){entry.scene="";entry.ambiguous=true}
            else entry.scene=row.name
            entry.kind="suggested"
        })
    })
    return result
}

function arrangement(groups, columns) {
    var key = JSON.stringify(columns.slice().sort())
    return Object.keys(groups).find(function(id) {
        return groups[id].enabled && JSON.stringify(groups[id].members.slice().sort()) === key
    }) || ""
}

function swap(rows, i, a, j, b) {
    if (!rows[i] || !rows[j] || rows[i].id || rows[j].id) return rows
    var next = JSON.parse(JSON.stringify(rows))
    var left = next[i].members, right = next[j].members, temp = left[a]
    if (right[b]) left[a] = right[b]
    else delete left[a]
    if (temp) right[b] = temp
    else delete right[b]
    return next
}

// Only bypass monitor selection when every row has the same layout.
function commonColumns(ids, sets) {
    if (!ids.length) return []
    var first = Object.keys((sets[ids[0]] || {}).members || {}).sort()
    var key = JSON.stringify(first)
    return first.length >= 2 && ids.every(function(id) {
        return layout((sets[id] || {}).members || {}) === key
    }) ? first : []
}

function intervalFor(groups, columns) {
    var key = JSON.stringify(columns.slice().sort())
    var id = arrangement(groups, columns) || Object.keys(groups).find(function(k) {
        return JSON.stringify(groups[k].members.slice().sort()) === key
    })
    var record = groups[id]
    return record ? (record.seconds || (record.minutes || 5) * 60) : 300
}

function playSet(control, groups, columns, id, seconds) {
    var active = arrangement(groups, columns)
    return active ? control.switchSynchronisedCollection(active, groups[active], id, seconds)
                  : control.startSynchronisedPlayback(columns, id, seconds)
}

// Physical geometry is presentation only. Never identify a display from its position.
// Unmatched/offline registrations retain their columns but have no invented geometry.
function visualColumns(displays, columns, screens) {
    return displays.filter(function(d){return columns.indexOf(d.id)>=0}).map(function(d){
        var matches=Array.prototype.filter.call(screens||[],function(s){return s.status==="matched"&&s.displayId===d.id})
        var s=matches.length===1?matches[0]:null
        var positioned=!!s&&[s.x,s.y,s.width,s.height].every(Number.isFinite)&&s.width>0&&s.height>0
        return Object.assign({},d,{positioned:positioned,x:positioned?s.x:0,y:positioned?s.y:0,
            width:positioned?s.width:d.width,height:positioned?s.height:d.height,primary:positioned&&!!s.primary})
    }).sort(function(a,b){
        if(a.positioned!==b.positioned)return a.positioned?-1:1
        if(a.positioned)return a.x-b.x||a.y-b.y||String(a.id).localeCompare(String(b.id))
        return columns.indexOf(a.id)-columns.indexOf(b.id)
    })
}
function desktopBounds(displays) {
    var known=displays.filter(function(d){return d.positioned})
    if(!known.length)return {x:0,y:0,width:1,height:1}
    var x=Math.min.apply(null,known.map(function(d){return d.x}))
    var y=Math.min.apply(null,known.map(function(d){return d.y}))
    return {x:x,y:y,width:Math.max.apply(null,known.map(function(d){return d.x+d.width}))-x,
        height:Math.max.apply(null,known.map(function(d){return d.y+d.height}))-y}
}

// Keep header and cell widths identical, with a neutral width for unknown geometry.
function displayWeight(d){return d.width>0&&d.height>0?Math.max(0.4,Math.min(4,d.width/d.height)):1.6}
function columnWidth(display,monitors,available){
    var total=monitors.reduce(function(s,d){return s+displayWeight(d)},0)
    return total>0?available*displayWeight(display)/total:0
}
// Zoom sets a common artwork height, not the width of the entire workspace.
function reviewGeometry(monitors,available,thumbnail,controls,gutter,spacing){
    var total=monitors.reduce(function(s,d){return s+displayWeight(d)},0)
    var chrome=controls+gutter+spacing*monitors.length
    var art=Math.max(0,Math.min(available-chrome,total*thumbnail))
    return {width:Math.min(available,chrome+art),artworkWidth:art,artworkHeight:total>0?art/total:0}
}

// Geometry for connected outputs, even before their persistent identities are registered.
function screenGeometry(screens){
    return Array.prototype.map.call(screens||[],function(s,i){
        var positioned=[s.x,s.y,s.width,s.height].every(Number.isFinite)&&s.width>0&&s.height>0;
        return Object.assign({},s,{id:String(s.connector||"screen")+"#"+String(s.number===undefined?i:s.number),sourceIndex:i,label:s.label||s.connector||String(i+1),positioned:positioned});
    });
}
