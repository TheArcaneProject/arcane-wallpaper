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

// Dedicated folders with different numbered titles are valid scenes even
// when the displays have not been given custom filename tags.
const library = [
    ["01 - The Professors", "01-Professor Blossom - Potions Classroom", "02-Professor Belladonna - Defence Against the Dark Arts"],
    ["02 - Hogwarts After Dark", "03-Moonlit Broomstick Race", "04-Hogwarts by Moonlight"],
    ["03 - The Moonbound Twins", "05-The Moonlit Transformation", "06-The Nightshade Transformation"],
    ["04 - Children of the Moon", "07-The Children of the Moon", "08-The Forest Never Sleeps"],
    ["05 - The Whomping Willow", "09-A Lesson in Applied Herbology", "10-Defence Against the Dark Tree"],
    ["06 - Polyjuice Problems", "11-Experimental Brewing", "12-I Drank It"],
    ["07 - The Restricted Section", "13-Secrets Between the Pages", "14-Forbidden Knowledge"],
    ["08 - Gringotts", "15-A Sensible Investment", "16-A Matter of Persuasion"],
    ["09 - Christmas Shopping", "17-Christmas in Diagon Alley", "18-Christmas in Knockturn Alley"],
    ["10 - The Dark Wizard Incursion", "19-The Unwelcome Visitors", "20-Defence Against the Dark Arts"]
].map(([folder,wide,regular])=>({
    folder, a:"file:///wall/Hogwarts/"+encodeURIComponent(folder)+"/"+encodeURIComponent(wide+"-21x9.png"),
    b:"file:///wall/Hogwarts/"+encodeURIComponent(folder)+"/"+encodeURIComponent(regular+"-16x9.png")
}))
const layoutContext=vm.createContext({})
vm.runInContext(fs.readFileSync(__dirname+"/../contents/ui/libraryLayout.js","utf8").replace(/^\.pragma library/m,""),layoutContext)
const untaggedScreens=[
    {id:"a",width:3440,height:1440,available:true,local:true},
    {id:"b",width:2560,height:1440,available:true,local:true}
]
const hogwarts=library.flatMap(row=>[row.a,row.b])
const imageDetails={}
library.forEach((row,i)=>{
    imageDetails[row.a]={width:3360,height:1440}
    // Synthetic off-ratio dimensions exercise the no-custom-tag failure.
    imageDetails[row.b]=i===5||i===8?{width:1536,height:1024}:{width:2560,height:1440}
})
function hogwartsRows(files=hogwarts, displays=untaggedScreens, assigned=()=>[], existing={},collections={}){
    return m.folderRows(files,existing,u=>u,urls=>m.bulkProposals(urls,displays,existing,assigned,imageDetails,layoutContext.bestFit,u=>u),collections)
}
const hogwartsResult=hogwartsRows(hogwarts.slice().reverse())
assert.equal(hogwartsResult.rows.length,10)
assert.equal(hogwartsResult.unmatched.length,0)
assert.deepEqual(Array.from(hogwartsResult.rows,r=>r.name),library.map(r=>r.folder))
for(const row of library){
    const scene=hogwartsResult.rows.find(r=>r.name===row.folder)
    assert.ok(scene, row.folder)
    assert.equal(scene.members.a,row.a)
    assert.equal(scene.members.b,row.b)
}
const polyjuice=library[5],christmas=library[8]
const taggedScreens=untaggedScreens.map((d,i)=>({...d,monitorTag:i===0?"21x9":"16x9"}))
assert.equal(hogwartsRows(hogwarts,taggedScreens).rows.length,10)
assert.equal(hogwartsRows([polyjuice.a,christmas.b]).rows.length,0)
assert.equal(hogwartsRows([polyjuice.a,polyjuice.b,polyjuice.b.replace("I%20Drank%20It","Duplicate")]).rows.length,0)
assert.equal(hogwartsRows([polyjuice.a,polyjuice.b],untaggedScreens,u=>u===polyjuice.a?["b"]:[]).rows.length,0)
assert.equal(hogwartsRows([polyjuice.a,polyjuice.b],untaggedScreens,u=>u===polyjuice.a?["a","b"]:[]).rows.length,0)
assert.equal(hogwartsRows([polyjuice.a,polyjuice.b],untaggedScreens.concat({...untaggedScreens[0],id:"c"})).rows.length,0)
const stored={saved:{name:"My saved scene",members:{a:polyjuice.b,b:polyjuice.a}}}
assert.equal(hogwartsRows([polyjuice.a,polyjuice.b],untaggedScreens,()=>[],stored).rows[0].id,"saved")
console.log("Hogwarts dedicated-folder and ambiguous-assignment regressions passed")


// Recreate the exported catalogue shape: all ten scenes still exist after
// deleting the parent set; two were manually named during earlier repair.
const legacy=Object.fromEntries(library.map((row,i)=>["old"+i,{
    name:i===5?"Scene 9":i===8?"Scene 10":row.folder,
    members:{a:row.a,b:row.b}
}]))
const before=JSON.stringify(legacy)
const rebuilt=hogwartsRows(hogwarts.slice().reverse(),untaggedScreens,()=>[],legacy)
assert.deepEqual(Array.from(rebuilt.rows,r=>r.name),library.map(r=>r.folder))
assert.equal(rebuilt.unmatched.length,0)
assert.deepEqual(Array.from(rebuilt.rows,r=>r.recoveryId),library.map((_,i)=>"old"+i))
assert.equal(rebuilt.rows[5].id,"")
assert.equal(rebuilt.rows[8].id,"")
assert.equal(rebuilt.rows[0].id,"old0")
assert.equal(JSON.stringify(legacy),before)
const sharedLegacy=hogwartsRows(hogwarts,untaggedScreens,()=>[],legacy,{other:{sets:["old5","old8"]}})
assert.equal(sharedLegacy.rows.find(r=>r.id==="old5").recoveryId,undefined)
assert.equal(sharedLegacy.rows.find(r=>r.id==="old8").recoveryId,undefined)
assert.equal(sharedLegacy.rows.find(r=>r.id==="old5").name,"Scene 9")
const ambiguousLegacy={...legacy,duplicate:{name:"Another name",members:legacy.old5.members}}
assert.ok(!hogwartsRows(hogwarts,untaggedScreens,()=>[],ambiguousLegacy).rows.some(r=>r.recoveryId==="old5"||r.recoveryId==="duplicate"))
assert.ok(m.compareSceneNames("2 - Second","10 - Tenth")<0)
assert.ok(m.compareSceneNames("Chapter 09","Chapter 10")<0)
console.log("Legacy catalogue recovery and natural scene ordering regressions passed")
