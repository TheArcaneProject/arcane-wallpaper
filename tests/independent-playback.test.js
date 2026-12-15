const assert=require("node:assert/strict");
const fs=require("node:fs");
const vm=require("node:vm");
const path=require("node:path");
const ctx=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,"../contents/ui/independentPlayback.js"),"utf8").replace(/^\.pragma library\s*/,""),ctx);
const plain=x=>JSON.parse(JSON.stringify(x));
const key="collection:a",other="collection:b",folder="file:///wallpapers";
const rotation={folder:key,current:"c",queue:["d","e"],seen:["a","b","c"]};
const record=ctx.snapshot(rotation,["a"],["c"],"b",true);
const sessions={[key]:record};
const stored=ctx.read(JSON.stringify({schemaVersion:1,sessions}));
assert.equal(stored.schemaVersion,1);
assert.deepEqual(plain(ctx.get(stored.sessions,key,null,false)),plain(record));
assert.equal(ctx.get(stored.sessions,key,null,false).display,"b");
assert.equal(ctx.get(stored.sessions,key,null,false).rotation.current,"c");
assert.equal(ctx.get(stored.sessions,key,null,false).paused,true);
assert.deepEqual(plain(ctx.get(stored.sessions,other,null,false)),plain(ctx.fresh(other,false)));
assert.deepEqual(plain(ctx.get(stored.sessions,folder,null,true)),plain(ctx.fresh(folder,true)));
assert.deepEqual(plain(ctx.get({},key,record,false)),plain(record));
assert.equal(ctx.get({},other,record,false).display,"");
const changed=ctx.reconcile(record,["a","c","e","f"]);
assert.equal(changed.display,"");
assert.equal(changed.rotation.current,"c");
assert.deepEqual(plain(changed.rotation.queue),["e"]);
assert.deepEqual(plain(changed.rotation.seen),["a","c"]);
assert.deepEqual(plain(changed.back),["a"]);
assert.deepEqual(plain(changed.forward),["c"]);
assert.equal(changed.paused,true);
assert.deepEqual(plain(record.rotation.queue),["d","e"]);
assert.equal(ctx.reconcile(record,[]).rotation.current,"");
assert.equal(ctx.read("not json"),null);
assert.equal(ctx.read('{"schemaVersion":99,"sessions":{}}'),null);
assert.equal(ctx.read('{"schemaVersion":1,"sessions":[]}'),null);
assert.deepEqual(plain(ctx.read("{}")),{schemaVersion:1,sessions:{}});
assert.equal(ctx.get({[key]:{rotation:{folder:other}}},key,null,false).rotation.folder,key);
const copy=ctx.get(sessions,key,null,false);copy.rotation.queue.pop();copy.back.push("z");
assert.deepEqual(plain(record.rotation.queue),["d","e"]);
assert.deepEqual(plain(record.back),["a"]);
const unique=ctx.snapshot({folder:key,current:"a",seen:["a","a"],queue:["b","b",""]},[],[],"a",false);
assert.deepEqual(plain(unique.rotation.queue),["b"]);
assert.deepEqual(plain(unique.rotation.seen),["a"]);
assert.equal(ctx.snapshot(rotation,Array(220).fill("a"),Array(221).fill("b"),"b",true).back.length,200);
assert.equal(ctx.snapshot(rotation,Array(220).fill("a"),Array(221).fill("b"),"b",true).forward.length,200);
console.log("Independent playback session checks passed");

 // Synchronous batching: configuration is staged normally; nested actions
 // flush once and publish only the final state, including on exceptions.
const batchContext=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,"../contents/ui/playbackBatch.js"),"utf8").replace(/^\.pragma library\s*/,""),batchContext);
const batch=batchContext.create(), staged={current:"a"}, commits=[], publications=[];
function flush(pending){
    if(pending.configuration)commits.push({...staged});
    if(pending.library)publications.push({kind:"library",current:staged.current});
    else if(pending.snapshot)publications.push({kind:"snapshot",current:staged.current});
}
assert.equal(batchContext.defer(batch,"configuration"),false);
const result=batchContext.run(batch,()=>{
    staged.current="b";assert.equal(batchContext.defer(batch,"configuration"),true);
    batchContext.defer(batch,"snapshot");
    batchContext.run(batch,()=>{
        staged.current="c";batchContext.defer(batch,"configuration");
        batchContext.defer(batch,"library");
        assert.equal(commits.length,0);
    },flush);
    batchContext.defer(batch,"snapshot");
    assert.equal(publications.length,0);
    return "done";
},flush);
assert.equal(result,"done");
assert.deepEqual(commits,[{current:"c"}]);
assert.deepEqual(publications,[{kind:"library",current:"c"}]);
assert.equal(batch.depth,0);
assert.deepEqual(plain(batch.pending),{});
assert.throws(()=>batchContext.run(batch,()=>{
    staged.current="d";batchContext.defer(batch,"configuration");batchContext.defer(batch,"snapshot");
    throw Error("interrupted");
},flush),/interrupted/);
assert.deepEqual(commits,[{current:"c"},{current:"d"}]);
assert.deepEqual(publications,[{kind:"library",current:"c"},{kind:"snapshot",current:"d"}]);
assert.equal(batch.depth,0);
batchContext.run(batch,()=>{},()=>{throw Error("unexpected empty flush")});
const another=batchContext.create();
batchContext.run(batch,()=>{
    assert.equal(batchContext.defer(another,"configuration"),false);
},flush);
console.log("Synchronous playback batch checks passed");
