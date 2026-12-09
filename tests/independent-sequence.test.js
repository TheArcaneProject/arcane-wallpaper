const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
function load(name){const c=vm.createContext({});vm.runInContext(fs.readFileSync(path.join(__dirname,"../contents/ui/"+name+".js"),"utf8").replace(/^\.pragma library\s*/,""),c);return c}
const S=load("collectionSequence"),I=load("independentPlayback"),Q=load("queueEditing"),R=load("rotation");
const plain=x=>JSON.parse(JSON.stringify(x));
const a="file:///a/01.png",b="file:///a/02.png",c="file:///a/03.png",d="file:///a/10.png",order=[c,a,b,d],mode="custom";
let state={folder:"collection:one",current:"",seen:[],queue:[]};
let played=[];
for(let i=0;i<9;i++){S.advanceRotation(state,order,mode);played.push(state.current)}
assert.deepEqual(played,[c,a,b,d,c,a,b,d,c]);
assert.deepEqual(plain(state.queue),[a,b,d]);
// Selecting an eligible image resets the remainder, not the saved order.
state.current=b;S.resetRemainder(state,order,mode);
assert.deepEqual(plain(state.queue),[d]);S.advanceRotation(state,order,mode);S.advanceRotation(state,order,mode);
assert.equal(state.current,c);
assert.deepEqual(plain(state.queue),[a,b,d]);
// Queue edit survives refresh/restart and wraps back to the permanent order.
let edit=Q.edit(state,[],c,order,"playNext",d,"",[a,b,d],c);
assert.ok(!edit.error);assert.equal(edit.rotation.sequenceKey,state.sequenceKey);
state=edit.rotation;S.reconcileRotation(state,order,mode);
assert.deepEqual(plain(state.queue),[d,a,b]);
let snap=I.snapshot(state,[b],[],c,true);
const stored=I.read(JSON.stringify({schemaVersion:1,sessions:{"collection:one":snap}}));
state=I.get(stored.sessions,"collection:one",null,false).rotation;
assert.equal(I.get(stored.sessions,"collection:one",null,false).paused,true);
assert.deepEqual(plain(state.queue),[d,a,b]);
assert.equal(Q.snapshot(state,[]).sequenceKey,state.sequenceKey);
played=[];for(let i=0;i<4;i++){S.advanceRotation(state,order,mode);played.push(state.current)}
assert.deepEqual(played,[d,a,b,c]);
// Skip every remaining item: next advance starts a fresh saved cycle.
state.queue=[];S.advanceRotation(state,order,mode);assert.equal(state.current,c);
// Saved sequence changes keep eligible anchor, replace temporary remainder.
S.reconcileRotation(state,[b,c,d,a],mode);
assert.equal(state.current,c);assert.deepEqual(plain(state.queue),[d,a]);
// A temporarily missing member is filtered and restored from saved order.
S.reconcileRotation(state,[b,c,a],mode);assert.deepEqual(plain(state.queue),[a]);
S.reconcileRotation(state,[b,c,d,a],mode);assert.deepEqual(plain(state.queue),[d,a]);
S.reconcileRotation(state,[b,d,a],mode);assert.equal(state.current,"");
S.advanceRotation(state,[b,d,a],mode);assert.equal(state.current,b);
// Other session starts independently; back/forward state remains separate.
let second=I.fresh("collection:two",false);
S.advanceRotation(second.rotation,order,mode);assert.equal(second.rotation.current,c);
assert.equal(state.current,b);
const history=I.snapshot(state,[a],[d],a,true);
assert.equal(history.display,a);assert.equal(history.rotation.current,b);
assert.deepEqual(plain(history.forward),[d]);
// Filename mode uses natural ordering, and shuffle returns to legacy rotation.
const natural=S.effectiveOrder([d,c,a,b],order,order,"filename");
assert.deepEqual(plain(natural),[a,b,c,d]);
S.reconcileRotation(state,natural,"filename");
assert.deepEqual(plain(state.queue),[c,d]);
S.leaveRotation(state,order);assert.equal(state.sequenceKey,undefined);
assert.equal(state.current,b);assert.deepEqual(plain(state.seen),[b]);
R.reconcile(state,order);assert.deepEqual(plain(state.queue).sort(),[a,c,d].sort());
assert.deepEqual(order,[c,a,b,d]);
console.log("Independent sequential rotation checks passed");
