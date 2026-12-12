const assert = require("node:assert/strict"), fs = require("node:fs"), vm = require("node:vm")
const m = vm.createContext({})
for (const file of ["companionDiscovery","monitorMatrix"])
    vm.runInContext(fs.readFileSync(__dirname+"/../contents/ui/"+file+".js","utf8").replace(/^\.pragma library/m,""),m)
const screens = [{id:"a",monitorTag:"21x9"},{id:"b",monitorTag:"16x9"}]
const saved = {one:{name:"Saved",members:{b:"/b",a:"/a"}},partial:{name:"Outside",members:{a:"/x",b:"/outside"}}}
const result = m.folderRows(["/a","/b","/x","/21x9-Rose.jpg","/16x9-Rose.jpg","/other"],saved,u=>u,
    files=>m.bulkProposals(files,screens,saved,()=>[],{},()=>({close:false}),u=>u))
assert.equal(result.rows.length,2)
assert.equal(result.rows[1].id,"one")
assert.deepEqual(Array.from(result.unmatched),["/other","/x"])
assert.ok(m.complete(result.rows[0],["b","a"]))
assert.ok(!m.complete(result.rows[0],["a","b","c"]))
assert.ok(!m.complete({members:{a:"x",b:"x"}},["a","b"]))
assert.equal(m.swap(result.rows,0,"a",1,"b"),result.rows)
const swapped = m.swap(result.rows,0,"a",0,"b")
assert.equal(swapped[0].members.a,"/16x9-Rose.jpg")
assert.equal(result.rows[0].members.a,"/21x9-Rose.jpg")
const groups = {off:{enabled:false,members:["a","b"]},live:{enabled:true,members:["b","a"]}}
assert.equal(m.arrangement(groups,["a","b"]),"live")
assert.equal(m.arrangement(groups,["a","c"]),"")
