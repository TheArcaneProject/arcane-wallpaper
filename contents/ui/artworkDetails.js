.pragma library
.import "libraryLayout.js" as Layout
.import "companionDiscovery.js" as Companions

// Shared information model. A hover uses existing metadata first; an optional
// one-image header read supplies dimensions for files outside the Library.
function describe(engine,url,extra,context){
    url=String(url||"");context=context||{};engine=engine||{}
    var metadata=context.metadata||engine.libraryImageMetadata||{}
    var m=Object.assign({},extra||{},metadata[url]||{})
    var rows=[]
    function row(label,value){if(value)rows.push({label:label,value:String(value)})}
    var displays=context.displays||(typeof engine.centralDisplays==="function"?engine.centralDisplays():[])
    var local=context.local!==undefined?context.local:engine.sourceMode===undefined||engine.sourceMode===0
    if(m.width>0&&m.height>0){
        row(qsTr("Resolution"),m.width+" × "+m.height+" px")
        row(qsTr("Aspect ratio"),Layout.ratioLabel(m.width,m.height))
        row(qsTr("Format"),m.format)
        if(m.bytes>0)row(qsTr("File size"),(m.bytes/1048576).toFixed(2)+" MiB")
        var fit=Layout.bestFit(m.width,m.height,displays)
        if(fit.names.length)row(fit.close?qsTr("Recommended display"):qsTr("Closest display (may crop)"),fit.names.join(", "))
    }else if(local)row(qsTr("Resolution"),context.indexing||engine.libraryImageIndexing?qsTr("Reading dimensions…"):qsTr("Unavailable"))
    if(typeof engine.assignmentLabel==="function")row(qsTr("Assigned"),engine.assignmentLabel(url))
    row(qsTr("Showing on"),context.showing)
    if(typeof engine.companionFor==="function"){
        var companion=engine.companionFor(url)
        if(companion)row(qsTr("Companion"),Companions.filename(companion))
    }
    row(qsTr("Relationship"),context.relation)
    var sets=context.sets||(typeof engine.savedWallpaperSets==="function"?engine.savedWallpaperSets():{})||{}
    var saved=Object.keys(sets).filter(function(id){
        var members=sets[id].members||{}
        return Object.keys(members).some(function(d){return Companions.key(members[d])===Companions.key(url)})
    }).map(function(id){return sets[id].name})
    if(saved.length)row(qsTr("Saved scenes"),saved.join(", "))
    if(local)row(qsTr("Folder"),context.folder!==undefined?context.folder:Layout.folder(url))
    return {heading:Companions.filename(url),rows:rows}
}
