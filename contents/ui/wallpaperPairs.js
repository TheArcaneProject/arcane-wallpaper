.pragma library

function decode(value) {
    try { return decodeURIComponent(value); } catch (e) { return value; }
}

function tagPosition(stem, tag) {
    var offset = 0;
    while (offset <= stem.length) {
        var index = stem.indexOf(tag, offset);
        if (index < 0) return -1;
        var end = index + tag.length;
        if ((index === 0 || !/[a-z0-9]/.test(stem.charAt(index - 1))) &&
            (end === stem.length || !/[a-z0-9]/.test(stem.charAt(end)))) return index;
        offset = index + 1;
    }
    return -1;
}

function directory(url) { return url.substring(0, url.lastIndexOf("/")); }
function filename(url) { return decode(url.substring(url.lastIndexOf("/") + 1)); }

function relativeDirectory(url, root) {
    var dir = decode(directory(url));
    root = decode(String(root || "")).replace(/\/+$/, "");
    if (dir === root) return ".";
    if (root && dir.indexOf(root + "/") === 0) return dir.substring(root.length + 1);
    return dir;
}

function detect(urls, firstTag, secondTag) {
    var a = String(firstTag || "").trim().toLowerCase();
    var b = String(secondTag || "").trim().toLowerCase();
    var pairs = [];
    var byUrl = Object.create(null);
    if (!a || !b || a === b) return {pairs: pairs, byUrl: byUrl};

    var folders = Object.create(null);
    var seen = Object.create(null);
    urls.forEach(function(url) {
        url = String(url);
        if (seen[url]) return;
        seen[url] = true;
        var stem = filename(url).replace(/\.[^.]*$/, "").toLowerCase();
        var ia = tagPosition(stem, a), ib = tagPosition(stem, b);
        if ((ia >= 0) === (ib >= 0)) return;
        var tag = ia >= 0 ? a : b;
        var index = ia >= 0 ? ia : ib;
        var remaining = stem.substring(0, index) + stem.substring(index + tag.length);
        if (tagPosition(remaining, tag) >= 0) return;
        var key = remaining.replace(/^[\s_.-]+|[\s_.-]+$/g, "");
        var dir = directory(url);
        if (!folders[dir]) folders[dir] = {a: [], b: []};
        folders[dir][ia >= 0 ? "a" : "b"].push({url: url, key: key});
    });

    function add(dir, left, right, method) {
        var p = {directory: dir, first: left.url, second: right.url, method: method};
        pairs.push(p);
        byUrl[left.url] = right.url;
        byUrl[right.url] = left.url;
    }

    Object.keys(folders).sort().forEach(function(dir) {
        var group = folders[dir];
        var leftKeys = Object.create(null), rightKeys = Object.create(null);
        group.a.forEach(function(row) { (leftKeys[row.key] || (leftKeys[row.key] = [])).push(row); });
        group.b.forEach(function(row) { (rightKeys[row.key] || (rightKeys[row.key] = [])).push(row); });
        Object.keys(leftKeys).sort().forEach(function(key) {
            if (leftKeys[key].length === 1 && rightKeys[key] && rightKeys[key].length === 1)
                add(dir, leftKeys[key][0], rightKeys[key][0], "filename");
        });
        // Only explicitly designated Duo directories may pair different titles.
        if (decode(dir).split("/").some(function(part) { return part.toLowerCase() === "duo"; }) &&
            group.a.length === 1 && group.b.length === 1 &&
            !byUrl[group.a[0].url] && !byUrl[group.b[0].url])
            add(dir, group.a[0], group.b[0], "folder");
    });
    return {pairs: pairs, byUrl: byUrl};
}
