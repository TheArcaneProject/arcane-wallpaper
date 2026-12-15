.pragma library
// A synchronous, per-wallpaper transaction. Nested operations stage changes
// immediately, but request only one durable write and final UI publication.
// Never hold this transaction across an event-loop turn.
function create(){return {depth:0,pending:{}}}
function defer(batch,key){
    if(!batch.depth)return false
    batch.pending[key]=(batch.pending[key]||0)+1
    return true
}
function run(batch,operation,flush){
    batch.depth++
    try{return operation()}
    finally{
        batch.depth--
        if(!batch.depth){
            var pending=batch.pending
            batch.pending={}
            if(Object.keys(pending).length)flush(pending)
        }
    }
}
