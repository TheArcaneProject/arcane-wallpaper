const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const c=vm.createContext({}),l=vm.createContext({});
for(const [ctx,file] of [[c,"companionDiscovery.js"],[l,"libraryLayout.js"]])vm.runInContext(fs.readFileSync(path.join(__dirname,"../contents/ui/"+file),"utf8").replace(/^\.pragma library\s*/m,""),ctx);
const a="file:///wall/Duo/StarWars/21x9-Blossom.png",b="file:///wall/Duo/StarWars/16x9-Bella.png",third="file:///wall/Duo/StarWars/32x9-Nyx.png",other="file:///wall/Duo/Other/16x9-Bella.png";
const displays=[{id:"a",label:"Ultrawide",monitorTag:"21x9",width:3440,height:1440,available:true,local:true},{id:"b",label:"Other",monitorTag:"16x9",width:2560,height:1440,available:true,local:true},{id:"c",label:"Third",monitorTag:"32x9",width:5120,height:1440,available:true,local:true}];
const plain=x=>JSON.parse(JSON.stringify(x)),find=(u,p,s={})=>plain(c.discover(u,p,s,displays));
assert.deepEqual(find(a,[a,b,third,other]).urls,[b,third]);
assert.equal(find(a,[a,b,third]).kind,"detected");
assert.equal(find(a,[a,b]).name,"StarWars");
assert.equal(find(a,[a,b],{s:{name:"Confirmed",members:{a,b}}}).kind,"saved");
assert.deepEqual(find(a,[a,b],{s:{name:"Confirmed",members:{a,other}}}).urls,[]);
const rootA="file:///wall/21x9-Test.png",rootB="file:///wall/16x9-Test.png",rootC="file:///wall/16x9-Other.png";
assert.deepEqual(find(rootA,[rootA,rootB,rootC]).urls,[rootB]);
assert.equal(find(rootC,[rootA,rootB,rootC]).kind,"suggested");
assert.equal(find(rootA,[rootA,rootC,...Array.from({length:10},(_,i)=>"file:///wall/x"+i+".png")]).kind,"detected");
assert.equal(find(rootA,[rootA,rootC,"file:///wall/16x9-Other2.png",...Array.from({length:10},(_,i)=>"file:///wall/x"+i+".png")]).kind,"");
assert.deepEqual(plain(c.draftMembers([a,b,third],displays,()=>[],{},l.bestFit)),{a,b,c:third});
assert.deepEqual(plain(c.draftMembers([a,b],displays,u=>u===a?["b"]:[],{},l.bestFit)),{});
assert.deepEqual(plain(c.draftMembers(["unlabelled"],displays,()=>[],{unlabelled:{width:3440,height:1440}},l.bestFit)),{a:"unlabelled"});
console.log("Companion discovery tests passed (11 checks)");

const bulk=(urls,s={},assigned=()=>[])=>plain(c.bulkProposals(urls,displays,s,assigned,{},l.bestFit,u=>u));
let rows=bulk([a,b,third,a,other]);
assert.equal(rows.filter(r=>r.status==="ready").length,1);
assert.equal(rows.filter(r=>r.status==="review").length,1);
assert.deepEqual(rows.find(r=>r.status==="ready").members,{a,b,c:third});
assert.equal(bulk([a,b],{saved:{name:"Existing",members:{a,b}}})[0].status,"existing");
assert.equal(bulk([a,b],{saved:{name:"My Custom Name",members:{a,b}}})[0].name,"My Custom Name");
assert.equal(bulk([a,b],{saved:{name:"Existing",members:{b,a}}})[0].existingId,"saved");
assert.equal(bulk([rootA,rootB,rootC]).find(r=>r.status==="ready").evidence,"stem");
assert.equal(bulk([rootA,rootC])[0].status,"ready");
assert.equal(bulk([a,b,"file:///wall/Duo/StarWars/16x9-duplicate.png"]).every(r=>r.status==="review"),true);
assert.equal(bulk([a,b],{},()=>["a","b"])[0].status,"review");
assert.equal(bulk([a])[0].status,"review");
assert.equal(bulk([a,b,rootA,rootB]).filter(r=>r.status==="ready").length,2);
assert.equal(bulk([a,b],{},u=>u===a?["b"]:[])[0].status,"review");
console.log("Bulk companion proposal checks passed");

const borderline="file:///wall/Unlabelled.png",meta={[borderline]:{width:1870,height:841}};
assert.deepEqual(plain(c.draftMembers([borderline],displays,()=>[],meta,l.bestFit)),{});
assert.deepEqual(plain(c.draftMembers([borderline],displays,()=>[],meta,(w,h,d)=>l.bestFit(w,h,d,0.10))),{a:borderline});
assert.deepEqual(plain(c.draftMembers([borderline],displays,()=>["b"],meta,(w,h,d)=>l.bestFit(w,h,d,0.10))),{b:borderline});
assert.deepEqual(plain(c.draftMembers([borderline],displays,()=>["a","b"],meta,(w,h,d)=>l.bestFit(w,h,d,0.20))),{});
assert.deepEqual(plain(c.draftMembers([borderline],displays.concat([{...displays[0],id:"d"}]),()=>[],meta,(w,h,d)=>l.bestFit(w,h,d,0.10))),{});
console.log("Reviewed draft suggestions preserve explicit assignments and ambiguity checks");

// An untagged extra must not prevent a unique tagged folder pair.
const extra="file:///wall/Duo/StarWars/reference.png";
const withExtra=bulk([a,b,extra]);
assert.deepEqual(withExtra.find(r=>r.status==="ready").members,{a,b});
assert.deepEqual(withExtra.find(r=>r.status==="review").urls,[extra]);
assert.ok(bulk([a,b,extra,"file:///wall/Duo/StarWars/16x9-other.png"]).every(r=>r.status==="review"));

const moonA="file:///wall/Nightshade/01%20-%20Moonlit%20-%2021x9.png",moonB="file:///wall/Nightshade/01%20-%20MOONLIT%20-%2016x9.png"
assert.equal(bulk([moonA,moonB])[0].name,"01 - MOONLIT")
assert.equal(find(moonA,[moonA,moonB]).name,"01 - Moonlit")
const forestA="file:///wall/Forest%20Lake/21x9-Lake.png",forestB="file:///wall/Forest%20Lake/16x9-Forest.png"
assert.equal(bulk([forestA,forestB])[0].name,"Forest Lake")
assert.equal(find(forestA,[forestA,forestB]).kind,"detected")
assert.ok(bulk([forestA,forestB,"file:///wall/Forest%20Lake/16x9-Other.png"]).every(r=>r.status==="review"))
assert.equal(bulk([moonA,moonB, "file:///wall/Nightshade/21x9-Lake.png","file:///wall/Nightshade/16x9-Forest.png"]).filter(r=>r.status==="ready").length,1)

const unpaired="file:///wall/Nightshade/32x9-Unrelated.png"
assert.equal(find(unpaired,[moonA,moonB,unpaired]).kind,"suggested")

const chapters=["01 - The Eve of the War","02-03 - Horsell Common and The Heat Ray","04 - An Evening Like Any Other"]
const chapterUrls=chapters.flatMap(title=>["16x9","21x9"].map(tag=>"file:///wall/WotW/"+encodeURIComponent(title+" - "+tag+".png")))
const chapterRows=bulk(chapterUrls)
assert.equal(chapterRows.length,3)
assert.ok(chapterRows.every(r=>r.status==="ready"))
assert.deepEqual(chapterRows.map(r=>r.name),chapters)
for(let i=0;i<chapters.length;i++){
    const regular=chapterUrls[2*i],wide=chapterUrls[2*i+1]
    assert.deepEqual(find(wide,chapterUrls).urls,[regular])
    assert.deepEqual(chapterRows[i].members,{a:wide,b:regular})
    assert.deepEqual(plain(c.galleryCaption(wide,displays)),{title:chapters[i],tag:"21:9"})
}
assert.deepEqual(plain(c.galleryCaption(rootA,displays)),{title:"Test",tag:"21:9"})
assert.deepEqual(plain(c.galleryCaption("file:///wall/Untitled.png",displays)),{title:"Untitled.png",tag:""})
assert.deepEqual(plain(c.galleryCaption("file:///wall/16x9-21x9-Test.png",displays)),{title:"16x9-21x9-Test.png",tag:""})
assert.deepEqual(plain(c.galleryCaption("file:///wall/21x9.png",displays)),{title:"21x9.png",tag:""})
assert.deepEqual(plain(c.galleryCaption("file:///wall/Main-Sky.png",[{monitorTag:"main"}])),{title:"Main-Sky.png",tag:""})
assert.deepEqual(plain(c.galleryCaption("file:///wall/32x9-Sky.png",displays)),{title:"Sky",tag:"32:9"})

// Numeric format tags can identify a display without configured tags, even
// when the actual image ratio differs from the intended display format.
const noTags=displays.slice(0,2).map(d=>({...d,monitorTag:""}))
const offRatio={[a]:{width:1536,height:1024},[b]:{width:3360,height:1440}}
assert.deepEqual(plain(c.draftMembers([a,b],noTags,()=>[],offRatio,l.bestFit)),{a,b})
assert.deepEqual(plain(c.draftMembers([a,b],noTags,()=>[],{},l.bestFit)),{a,b})
assert.deepEqual(plain(c.draftMembers([a,b],noTags,u=>u===a?["b"]:["a"],offRatio,l.bestFit)),{a:b,b:a})
assert.deepEqual(plain(c.draftMembers([a,b],noTags.map((d,i)=>({...d,monitorTag:i===0?"16x9":"21x9"})),()=>[],offRatio,l.bestFit)),{a:b,b:a})
assert.deepEqual(plain(c.draftMembers([a,b],noTags.concat({...noTags[0],id:"duplicate"}),()=>[],{},l.bestFit)),{b})
assert.deepEqual(plain(c.draftMembers([a,b],noTags.map(d=>({...d,available:false})),()=>[],{},l.bestFit)),{})
assert.deepEqual(plain(c.draftMembers([a,b],noTags.map(d=>({...d,local:false})),()=>[],{},l.bestFit)),{})
