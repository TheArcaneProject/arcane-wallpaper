.pragma library

// Derive acknowledgement from live endpoints, not the success of dispatch.
function playbackStatus(enabled, states) {
    if (!states.length || states.some(function(s) { return !s || !s.available; }))
        return "disconnected";
    if (!enabled)
        return states.every(function(s) { return !s.linked; }) ? "independent" : "applying";
    if (states.some(function(s) { return s.linked && s.linkedStatus === "unavailable"; }))
        return "unavailable";
    if (states.every(function(s) { return s.linked && s.linkedStatus === "linked"; }))
        return "linked";
    if (states.every(function(s) { return s.linked; })) {
        if (states.some(function(s) { return s.linkedStatus === "empty"; })) return "empty";
        return "waiting";
    }
    return "applying";
}
