.pragma library

// Match a literal filename tag, ignoring case and requiring token boundaries.
function matches(url, tag) {
    tag = String(tag || "").trim().toLowerCase();
    if (!tag) return true;
    var name = String(url).split("/").pop();
    try { name = decodeURIComponent(name); } catch (e) {}
    name = name.replace(/\.[^.]*$/, "").toLowerCase();
    var offset = 0;
    while (offset <= name.length) {
        var index = name.indexOf(tag, offset);
        if (index < 0) return false;
        var end = index + tag.length;
        if ((index === 0 || !/[a-z0-9]/.test(name.charAt(index - 1))) &&
            (end === name.length || !/[a-z0-9]/.test(name.charAt(end))))
            return true;
        offset = index + 1;
    }
    return false;
}

function filter(files, tag) {
    return files.filter(function(url) { return matches(url, tag); });
}
