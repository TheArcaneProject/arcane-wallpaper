.pragma library

function layout(members) {
    return JSON.stringify(Object.keys(members).sort())
}

function complete(row, columns) {
    var files = columns.map(function(id) { return row.members[id] })
    return columns.length >= 2 && layout(row.members) === JSON.stringify(columns.slice().sort())
        && files.every(function(url, i) { return !!url && files.indexOf(url) === i })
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
