.pragma library

// A live, usable wallpaper endpoint on a remembered display is evidence of
// manual configuration. A saved set or a registered but empty display is not.
function configured(rows) {
    return (rows||[]).some(function(row){
        return !!row.id&&row.available&&row.local&&row.ready&&!!row.current
    })
}

function offerSetup(data,error,local) {
    return !!local&&!error&&data.setupCompleted===false&&!data.setupInvitationDismissed
}

// Never silently rebind ambiguous or offline hardware. Only offer a new
// registration when the live connector has one usable local endpoint.
function newDisplays(resolved,endpoints) {
    return (resolved.screens||[]).filter(function(row){
        var endpoint=endpoints[row.connector]||{}
        return (row.status==="new"||row.status==="unverified")&&!row.displayId&&row.uniqueConnector&&
            (row.uniqueHardware||!!row.portKey)&&endpoint.available&&
            endpoint.sourceMode===0&&!endpoint.linked
    })
}

function sameDisplay(a,b) {
    return a.connector===b.connector&&a.hardwareKey===b.hardwareKey&&
        a.portKey===b.portKey&&a.uniqueHardware===b.uniqueHardware
}
