.pragma library

// Explicit assignments replace automatic filename eligibility; an unknown
// screen must not receive an image reserved for a registered display.
function eligible(urls, displayId, idsFor, matchesTag) {
    return urls.filter(function(url) {
        var ids=idsFor(url);
        return ids.length ? !!displayId && ids.indexOf(displayId)>=0 : matchesTag(url);
    });
}

function commonIds(images, idsFor) {
    if (!images.length) return {mixed:false,ids:[]};
    var first=Array.prototype.slice.call(idsFor(images[0])).sort();
    var key=JSON.stringify(first);
    var mixed=images.some(function(url) {
        return JSON.stringify(Array.prototype.slice.call(idsFor(url)).sort())!==key;
    });
    return {mixed:mixed,ids:mixed?[]:first};
}
