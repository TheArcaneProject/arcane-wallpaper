const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const ctx=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,"../contents/ui/setupDraft.js"),"utf8").replace(/^\.pragma library\s*/m,""),ctx);
const serial={connector:"DP-1",status:"new",uniqueConnector:true,uniqueHardware:true,hardwareKey:"serial",portKey:"port",candidateIds:[],manufacturer:"Maker",model:"Wide"};
const port={...serial,status:"unverified",uniqueHardware:false,hardwareKey:""};
assert.equal(ctx.registration(serial," ",false),null);
assert.equal(ctx.registration({...serial,status:"matched"},"New",true),null);
assert.equal(ctx.registration({...serial,status:"ambiguous"},"New",true),null);
assert.equal(ctx.registration({...serial,candidateIds:["saved"]},"New",true),null);
assert.equal(ctx.registration({...serial,uniqueConnector:false},"New",true),null);
const s=ctx.registration(serial," Wide ",false);
assert.equal(s.label,"Wide");
assert.equal(s.bindToPort,false);
assert.equal(s.portKey,"");
assert.equal(ctx.registration(port,"Port",false),null);
assert.equal(ctx.registration({...port,portKey:""},"Port",true),null);
const p=ctx.registration(port,"Port",true);
assert.equal(p.bindToPort,true);
assert.equal(p.hardwareKey,"");
assert.equal(ctx.current(s,[serial]),true);
assert.equal(ctx.current(s,[]),false);
assert.equal(ctx.current(s,[serial,serial]),false);
assert.equal(ctx.current(s,[{...serial,hardwareKey:"other"}]),false);
assert.equal(ctx.current(p,[{...port,portKey:"changed"}]),false);
assert.equal(ctx.current(p,[serial]),false);
assert.equal(ctx.current(p,[port]),true);
const issues=ctx.issues({"/a":{enabled:true},"/b":{enabled:false},"/c":{enabled:true},"/d":{enabled:true}},{"/a":"ready","/c":"unavailable"});
assert.deepEqual(JSON.parse(JSON.stringify(issues)),[{path:"/c",status:"unavailable"},{path:"/d",status:"pending"}]);
console.log("Setup registration and source validation checks passed");

const wide={...serial,width:3440,height:1440};
const newDraft=ctx.registration(wide,"New wide",false);
const mapping=ctx.companionDisplays([{id:"a",label:"Old",monitorTag:"16x9",available:true,local:true,width:2560,height:1440},{id:"b",available:false},{id:"c",available:true,local:false},{id:"d",available:true,local:true,linked:true}],{a:"Renamed"},[newDraft],[wide],()=> "21:9");
assert.equal(mapping.length,2);
assert.equal(mapping[0].label,"Renamed");
assert.equal(mapping[1].id,"draft:DP-1");
assert.equal(mapping[1].monitorTag,"21x9");
assert.equal(ctx.companionDisplays([],{},[newDraft],[],()=> "21:9").length,0);
const proposals=[{id:"a",status:"ready",name:"Pair",members:{a:"one",b:"two"}},{id:"b",status:"review"},{id:"c",status:"existing"}];
const plain=x=>JSON.parse(JSON.stringify(x));
assert.deepEqual(plain(ctx.approval(proposals,[],"b",true)),[]);
assert.deepEqual(plain(ctx.approval(proposals,[],"c",true)),[]);
assert.deepEqual(plain(ctx.approval(proposals,[],"a",true)),["a"]);
assert.deepEqual(plain(ctx.approval(proposals,["a"],"a",false)),[]);
assert.deepEqual(plain(ctx.chosen(proposals,["a","b","c"])),[{name:"Pair",members:{a:"one",b:"two"}}]);

const targets=ctx.playbackTargets([{id:"a"},{id:"b"},{id:"draft:DP-1"},{id:"c"}],[{id:"a",available:true,local:true},{id:"b",available:true,local:true,group:"existing"},{id:"c",available:true,local:true,linked:true}]);
assert.deepEqual(plain(targets.map(x=>x.id)),["a","draft:DP-1"]);
const saved={one:{members:{a:"1","draft:DP-1":"2"}},other:{members:{a:"1",b:"2"}}};
assert.equal(ctx.compatibleSets(["draft:DP-1","a"],saved,[]).length,1);
assert.equal(ctx.compatibleSets(["a"],saved,[]).length,0);
assert.equal(ctx.playbackValid("keep",[],0,[],{},[]),true);
assert.equal(ctx.playbackValid("independent",["a"],5,targets,{},[]),true);
assert.equal(ctx.playbackValid("independent",["b"],5,targets,{},[]),false);
assert.equal(ctx.playbackValid("independent",["a"],4,targets,{},[]),false);
assert.equal(ctx.playbackValid("independent",["a","a"],300,targets,{},[]),false);
assert.equal(ctx.playbackValid("sync",["a","draft:DP-1"],300,targets,{},[]),false);
assert.equal(ctx.playbackValid("sync",["a","draft:DP-1"],300,targets,saved,[]),true);
assert.equal(ctx.playbackValid("sync",["a","draft:DP-1"],300,targets,{},[saved.one]),true);

const reviewState={expected:{schemaVersion:1},registered:{a:{label:"Old"}},names:{a:"New"},
    sourceBaseline:{managed:false,folders:{"/a":{enabled:true,recursive:false}}},
    folders:{"/a":{recursive:false,enabled:true}},registrations:[],companions:[],
    files:["file:///b.png","file:///a.png"],playback:{mode:"keep",ids:[],seconds:300}};
const review=ctx.reviewPlan(reviewState);
assert.equal(review.changeFolders,false);
assert.deepEqual(plain(review.names),{a:"New"});
assert.deepEqual(plain(review.reviewedFiles),["file:///a.png","file:///b.png"]);
reviewState.names.a="Later";
assert.equal(review.names.a,"New");
const reviewContext={inventoryError:"",sourceReady:true,liveSources:review.sourceBaseline,
    screens:[{status:"matched",uniqueConnector:true,displayId:"a"}],companionDisplays:[],
    liveEndpoints:[],savedSets:{}};
assert.deepEqual(plain(ctx.reviewProblems(review,reviewContext)),[]);
assert.deepEqual(plain(ctx.reviewProblems(review,{...reviewContext,liveSources:{managed:true,folders:review.folders}})),["source-conflict"]);
assert.deepEqual(plain(ctx.reviewProblems(review,{...reviewContext,screens:[]})),["rename"]);
assert.deepEqual(plain(ctx.reviewProblems(review,{...reviewContext,sourceReady:false})),["sources"]);
const withPlayback={...review,playback:{mode:"independent",ids:["a"],seconds:300}};
assert.deepEqual(plain(ctx.reviewProblems(withPlayback,reviewContext)),["playback"]);
const withCompanion={...review,companions:[{name:"Pair",members:{a:"one",b:"two"}}]};
assert.deepEqual(plain(ctx.reviewProblems(withCompanion,reviewContext)),["companion"]);
assert.equal(ctx.same({b:1,a:2},{a:2,b:1}),true);
assert.equal(ctx.same([1,2],[2,1]),false);

const guardedReview={...review,expected:{displays:{a:{label:"Old"}},sets:{},assignments:{}}};
assert.equal(ctx.catalogueEdits(guardedReview),true);
assert.equal(ctx.catalogueEdits({...guardedReview,names:{}}),false);
assert.deepEqual(plain(ctx.catalogueConflicts(guardedReview,{...guardedReview.expected,followWindowDisplay:false})),[]);
assert.deepEqual(plain(ctx.catalogueConflicts(guardedReview,{...guardedReview.expected,libraryFolders:{}})),["libraryFolders"]);
assert.deepEqual(plain(ctx.catalogueConflicts({...guardedReview,playback:{mode:"sync"}},{...guardedReview.expected,rotationGroups:{}})),["rotationGroups"]);
assert.deepEqual(plain(ctx.finalReviewProblems(guardedReview,guardedReview,reviewContext,guardedReview.expected)),[]);
assert.deepEqual(plain(ctx.finalReviewProblems(guardedReview,{...guardedReview,names:{}},reviewContext,guardedReview.expected)),["review-changed"]);
