const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const c=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,"../contents/ui/collectionSequence.js"),"utf8").replace(/^\.pragma library\s*/m,""),c);
const a="file:///wall/1.png",b="file:///wall/2.png",z="file:///wall/10.png",d="file:///wall/3.png",other="file:///other/1.png";
const plain=x=>JSON.parse(JSON.stringify(x)),order=(m,p,e,mode="custom")=>plain(c.effectiveOrder(m,p,e,mode));
assert.deepEqual(order([z,b,a],[z,a,b],[a,b,z]),[z,a,b]);
assert.deepEqual(order([z,b,a],[z,a,b],[a,b,z],"filename"),[a,b,z]);
assert.deepEqual(order([a,b,z,d],[z,a,b],[a,b,z,d]),[z,a,b,d]);
assert.deepEqual(order([a,b,z,d],[z,a,b],[a,b,d]),[a,b,d]);
assert.deepEqual(order([a,b,z,d],[z,a,b],[a,b,z,d]),[z,a,b,d]);
assert.deepEqual(order([a,a,b,z],[z,z,b,other],[a,b,z,other]),[z,b,a]);
assert.deepEqual(order([a,b,z],[b,a,z],[]),[]);
assert.deepEqual(order([a,b,z],[b,a,z],[a,b]),[b,a]);
assert.equal(c.next([z,a,b],""),z);
assert.equal(c.next([z,a,b],z),a);
assert.equal(c.next([z,a,b],a),b);
assert.equal(c.next([z,a,b],b),z);
assert.equal(c.next([z],z),z);
assert.equal(c.next([],a),"");
assert.equal(c.next([z,b],a),z);
assert.deepEqual(plain(c.remaining([z,a,b],a)),[b]);
assert.deepEqual(plain(c.remaining([z,a,b],b)),[]);
assert.deepEqual(plain(c.move([z,a,b],z,b)),[a,z,b]);
assert.deepEqual(plain(c.move([z,a,b],z,"")),[a,b,z]);
assert.deepEqual(plain(c.move([z,a,b],b,b)),[z,a,b]);
assert.deepEqual(plain(c.move([z,a,b],b,other)),[z,a,b]);
assert.ok(c.naturalCompare("file:///x/999999999999999999999.png","file:///x/1000000000000000000000.png")<0);
let anchor="",played=[];
for(let i=0;i<7;i++){anchor=c.next([z,a,b],anchor);played.push(anchor)}
assert.deepEqual(played,[z,a,b,z,a,b,z]);
console.log("Collection sequence foundation passed (23 checks)");

assert.deepEqual(plain(c.moveRelative(["a","b","c","d"],"a","c",true)),["b","c","a","d"]);
assert.deepEqual(plain(c.moveRelative(["a","b","c","d"],"d","b",false)),["a","d","b","c"]);
assert.deepEqual(plain(c.moveRelative(["a","b"],"a","b",false)),["a","b"]);
assert.deepEqual(plain(c.moveRelative(["a","b"],"a","missing",true)),["a","b"]);

const chapterFiles=["01 - The Eve of the War - 21x9.png","02-03 - Horsell Common - 21x9.png","04 - Evening - 21x9.png","10 - Dead London - 21x9.png"].map(n=>"file:///wall/"+encodeURIComponent(n))
assert.deepEqual(order(chapterFiles.slice().reverse(),[],chapterFiles,"filename"),chapterFiles)
