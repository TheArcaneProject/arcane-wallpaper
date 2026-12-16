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
assert.deepEqual(Array.from(m.commonColumns(["one","partial"],saved)),["a","b"])
assert.equal(m.commonColumns(["one","missing"],saved).length,0)
assert.equal(m.commonColumns(["one","extra"],{...saved,extra:{members:{b:"1",c:"2"}}}).length,0)
const stopped={test:{enabled:false,members:["b","a"],seconds:10}}
assert.equal(m.intervalFor(stopped,["a","b"]),10)
assert.equal(m.intervalFor(stopped,["a","c"]),300)
const control={startSynchronisedPlayback:(cols,id,seconds)=>[cols,id,seconds],
               switchSynchronisedCollection:(group,record,id,seconds)=>[group,record,id,seconds]}
assert.deepEqual(m.playSet(control,stopped,["a","b"],"duo",10),[["a","b"],"duo",10])
assert.deepEqual(m.playSet(control,groups,["a","b"],"duo",10),["live",groups.live,"duo",10])

const physical=[{status:"matched",displayId:"b",x:0,y:0,width:2560,height:1440},{status:"matched",displayId:"a",x:-3440,y:-200,width:3440,height:1440,primary:true}]
const ordered=m.visualColumns([{id:"b"},{id:"a"},{id:"offline"}],["b","offline","a"],physical)
assert.deepEqual(Array.from(ordered,d=>d.id),["a","b","offline"])
assert.equal(ordered[0].primary,true)
assert.equal(ordered[2].positioned,false)
assert.equal(JSON.stringify(m.desktopBounds(ordered)),JSON.stringify({x:-3440,y:-200,width:6000,height:1640}))
const ambiguous=m.visualColumns([{id:"a"}],["a"],[physical[1],physical[1]])
assert.equal(ambiguous[0].positioned,false)
assert.equal(m.visualColumns([{id:"a"}],["a"],[{...physical[1],status:"ambiguous"}])[0].positioned,false)
assert.equal(m.desktopBounds([]).width,1)

const wide={width:3440,height:1440},normal={width:2560,height:1440},portrait={width:1080,height:1920};
assert.ok(m.columnWidth(wide,[wide,normal],600)>m.columnWidth(normal,[wide,normal],600))
assert.ok(Math.abs(m.columnWidth(wide,[wide,normal],600)+m.columnWidth(normal,[wide,normal],600)-600)<0.001)
assert.ok(m.columnWidth(portrait,[wide,portrait],600)<m.columnWidth(wide,[wide,portrait],600))
assert.ok(Number.isFinite(m.columnWidth({},[{}],600)))

const geo=m.screenGeometry([{connector:"DP-1",number:1,x:-3440,y:0,width:3440,height:1440},{connector:"HDMI-A-1",number:2,x:0,y:0,width:2560,height:1440},{connector:"unknown"}]);
assert.ok(geo[0].positioned&&geo[1].positioned&&!geo[2].positioned);
assert.strictEqual(m.desktopBounds(geo).width,6000);
assert.notStrictEqual(geo[0].id,geo[1].id);

const compactReview=m.reviewGeometry([wide,normal],3400,72,148,16,6)
const largeReview=m.reviewGeometry([wide,normal],3400,640,148,16,6)
assert.ok(compactReview.width<600)
assert.ok(largeReview.width>compactReview.width)
assert.equal(compactReview.artworkHeight,72)
assert.equal(largeReview.artworkHeight,640)
const narrowReview=m.reviewGeometry([wide,normal],650,640,148,16,6)
assert.equal(narrowReview.width,650)
assert.ok(narrowReview.artworkHeight<640)
assert.ok(Math.abs(m.columnWidth(wide,[wide,normal],narrowReview.artworkWidth)+m.columnWidth(normal,[wide,normal],narrowReview.artworkWidth)-narrowReview.artworkWidth)<0.001)

// Alphabetical order must not determine the default participating monitors.
const three=[{id:"a",available:true},{id:"b",available:true},{id:"c",available:true}];
const layouts=[{members:{a:"a",c:"c"}},{members:{a:"a1",b:"b1"}},{members:{a:"a2",b:"b2"}}];
assert.deepEqual(Array.from(m.initialColumns(layouts,three,[])),["a","b"]);
assert.deepEqual(Array.from(m.initialColumns(layouts.slice(0,2),three,["a","c"])),["a","c"]);
assert.deepEqual(Array.from(m.initialColumns([],three.map(d=>({...d,available:d.id!=="c"})),[])),["a","b"]);
assert.deepEqual(Array.from(m.initialColumns([{members:{a:"a",missing:"x"}}],three,[])),["a","b","c"]);
