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
const desktopOrder=ctx.physicalPlaybackTargets([{id:"right"},{id:"unknown"},{id:"draft:DP-1"},{id:"below"}],[
    {displayId:"right",status:"matched",uniqueConnector:true,x:2560,y:0},
    {connector:"DP-1",uniqueConnector:true,x:-880,y:0},
    {displayId:"below",status:"matched",uniqueConnector:true,x:2560,y:1440}
]);
assert.deepEqual(plain(desktopOrder.map(row=>row.id)),["draft:DP-1","right","below","unknown"]);
assert.deepEqual(plain(ctx.physicalPlaybackTargets(targets,[]).map(row=>row.id)),["a","draft:DP-1"]);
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

const e1={id:"a",available:true,local:true,ready:true,intervalSeconds:120,paused:false,playbackLabel:"Folder",monitorTag:"21x9"};
const e2={...e1,id:"b",intervalSeconds:240,paused:true};
const base=ctx.playbackBaseline(["a","b"],[e1,e2]);
const playPlan={playback:{mode:"independent",ids:["a","b"],seconds:600,baseline:base}};
const handoff=ctx.playbackHandoff(playPlan,{ok:true,displayIds:{}});
assert.equal(handoff.ok,true);
assert.equal(handoff.operations.length,2);
assert.equal(ctx.playbackHandoff(playPlan,{ok:false}).ok,false);
assert.equal(ctx.playbackHandoff({playback:{mode:"keep"}},{ok:true}).operations.length,0);
const draftPlan={playback:{mode:"sync",ids:["a","draft:DP-1"],seconds:300,baseline:base}};
assert.equal(ctx.playbackHandoff(draftPlan,{ok:true}).ok,false);
assert.equal(ctx.playbackHandoff(draftPlan,{ok:true,displayIds:{"draft:DP-1":"a"}}).ok,false);
const mapped=ctx.playbackHandoff(draftPlan,{ok:true,displayIds:{"draft:DP-1":"b"}});
assert.deepEqual(plain(mapped.operations[0].ids),["a","b"]);
const context={endpoints:[e1,e2],groups:{},sets:{pair:{members:{a:"x",b:"y"}}}};
assert.equal(ctx.handoffProblem(mapped.operations[0],context),"endpoint-review-required");
const sync=ctx.playbackHandoff({...playPlan,playback:{...playPlan.playback,mode:"sync"}},{ok:true});
assert.equal(ctx.handoffProblem(sync.operations[0],context),"");
assert.equal(ctx.handoffProblem(sync.operations[0],{...context,groups:{saved:{enabled:false,members:["a","b"]}}}),"saved-group-conflict");
assert.equal(ctx.handoffProblem(sync.operations[0],{...context,sets:{}}),"no-compatible-sets");
assert.equal(ctx.handoffProblem(sync.operations[0],{...context,endpoints:[e1,{...e2,paused:false}]}),"endpoint-changed");
assert.equal(ctx.handoffProblem(sync.operations[0],{...context,endpoints:[e1,{...e2,ready:false}]}),"");
assert.equal(ctx.handoffProblem(sync.operations[0],{...context,endpoints:[e1,{...e2,ready:false}],sets:{}}),"no-compatible-sets");
assert.equal(ctx.handoffProblem(sync.operations[0],{...context,endpoints:[e1,{...e2,ready:false,available:false}]}),"endpoint-unavailable");
// A freshly remembered local display has no legacy wallpaper source. The
// newly reviewed collection provides it; a missing baseline still requires consent.
const freshPlan={playback:{mode:"independent",ids:["draft:Virtual-1"],seconds:300,collectionId:"draft-set:single",baseline:{}}};
const freshHandoff=ctx.playbackHandoff(freshPlan,{ok:true,displayIds:{"draft:Virtual-1":"fresh"},collectionIds:{"draft-set:single":"all"}});
const freshEndpoint={...e1,id:"fresh",ready:false,playbackLabel:"Folder rotation",monitorTag:"",intervalSeconds:300};
const freshContext={endpoints:[freshEndpoint],groups:{},sets:{},snapshot:{collections:{all:{images:[],folders:{"/Nightshade":{enabled:true,recursive:true}}}}}};
assert.equal(ctx.handoffProblem(freshHandoff.operations[0],freshContext),"endpoint-review-required");
const freshRenewal=ctx.renewedOperations(freshHandoff,freshContext);
assert.equal(freshRenewal.length,1);
const confirmedFresh=ctx.acceptRenewal(freshHandoff,freshRenewal,freshContext);
assert.equal(ctx.handoffProblem(confirmedFresh.operations[0],freshContext),"");
assert.equal(ctx.freshEndpointRenewal(freshRenewal,freshContext),!freshEndpoint.paused);
assert.equal(ctx.freshEndpointRenewal(freshRenewal,{...freshContext,endpoints:[{...freshEndpoint,ready:true}]}),false);
assert.equal(ctx.handoffProblem({...confirmedFresh.operations[0],collectionId:""},freshContext),"endpoint-unavailable");
assert.equal(ctx.handoffProblem(confirmedFresh.operations[0],{...freshContext,snapshot:{collections:{}}}),"no-compatible-collection");
for(const patch of [{available:false},{local:false},{linked:true},{group:"existing"}])
    assert.equal(ctx.handoffProblem(confirmedFresh.operations[0],{...freshContext,endpoints:[{...freshEndpoint,...patch}]}),"endpoint-unavailable");
let firstStartCalls=0;
assert.equal(ctx.handoffComplete(ctx.attemptHandoff(confirmedFresh,()=>freshContext,op=>{firstStartCalls++;assert.equal(op.collectionId,"all");return {ok:true}})),true);
assert.equal(firstStartCalls,1);
let calls=[];
let attempted=ctx.attemptHandoff(handoff,()=>context,op=>{calls.push(op.ids[0]);return op.ids[0]==="a"?{ok:true}:{ok:false,error:"fixture"}});
assert.deepEqual(calls,["a","b"]);
assert.deepEqual(plain(attempted.operations.map(o=>o.status)),["applied","failed"]);
calls=[];
attempted=ctx.attemptHandoff(attempted,()=>({...context,endpoints:[{...e1,intervalSeconds:900},e2]}),op=>{calls.push(op.ids[0]);return {ok:true}});
assert.deepEqual(calls,["b"]);
assert.deepEqual(plain(attempted.operations.map(o=>o.status)),["applied","applied"]);
calls=[];
ctx.attemptHandoff(attempted,()=>context,()=>{calls.push("unexpected");return {ok:true}});
assert.deepEqual(calls,[]);

const expectedPlayback={displays:{a:{label:"A"}},sets:{},rotationGroups:{}};
const currentPlayback={snapshot:{...expectedPlayback,followWindowDisplay:false},endpoints:[e1],groups:{},sets:{}};
assert.equal(ctx.handoffContext(expectedPlayback,currentPlayback),currentPlayback);
assert.equal(ctx.handoffContext(expectedPlayback,{...currentPlayback,snapshot:{...expectedPlayback,sets:{other:{}}}}).error,"catalogue-conflict");
assert.equal(ctx.handoffContext(null,currentPlayback).error,"catalogue-conflict");
assert.equal(ctx.handoffComplete(null),false);
assert.equal(ctx.handoffComplete(handoff),false);
assert.equal(ctx.handoffComplete(attempted),true);
assert.equal(ctx.handoffComplete({ok:true,operations:[]}),true);
const started=ctx.attemptHandoff(sync,()=>context,()=>({ok:true,groupId:"new-group"}));
assert.equal(started.operations[0].groupId,"new-group");
assert.equal(ctx.handoffComplete(started),true);

const changedContext={...context,endpoints:[e1,{...e2,intervalSeconds:480}]};
const pending=ctx.attemptHandoff(handoff,()=>context,op=>op.ids[0]==="a"?{ok:true}:{ok:false,error:"fixture"});
const renewal=ctx.renewedOperations(pending,changedContext);
assert.equal(renewal.length,1);
assert.equal(renewal[0].index,1);
assert.equal(renewal[0].operation.baseline.b.intervalSeconds,480);
assert.equal(renewal[0].previous.b.intervalSeconds,240);
assert.equal(ctx.acceptRenewal(pending,renewal,context),null);
assert.equal(ctx.renewedOperations(pending,{error:"catalogue-conflict"}).length,0);
const accepted=ctx.acceptRenewal(pending,renewal,changedContext);
assert.equal(accepted.operations[0].status,"applied");
assert.equal(accepted.operations[1].baseline.b.intervalSeconds,480);
assert.equal(ctx.handoffProblem(accepted.operations[1],changedContext),"");
assert.equal(ctx.handoffProblem(accepted.operations[1],{error:"catalogue-conflict"}),"catalogue-conflict");

const setOnly=ctx.reviewPlan({...reviewState,collections:[{draftKey:"draft-set:1",name:"Landscapes",sceneRefs:[],images:["file:///a.png"]}]});
assert.equal(setOnly.collections.length,1);
assert.equal(ctx.catalogueEdits({...setOnly,names:{},changeFolders:false,registrations:[],companions:[]}),true);
assert.equal(ctx.catalogueConflicts(setOnly,{...setOnly.expected,collections:{external:{name:"Other"}}}).includes("collections"),true);

const mixedTargets=[{id:"a"},{id:"b"},{id:"draft:DP-3"}];
const mixedScenes=[{draftKey:"draft-scene:pair",members:{a:"x",b:"y"}}];
const mixedPools=[{draftKey:"draft-set:1",sceneRefs:["draft-scene:pair"],images:[]},
    {draftKey:"draft-set:2",sceneRefs:[],images:["z"]}];
const mixed={mode:"mixed",ids:[],seconds:300,operations:[
    {kind:"sync",ids:["a","b"],seconds:60,collectionId:"draft-set:1"},
    {kind:"independent",ids:["draft:DP-3"],seconds:900,collectionId:"draft-set:2"}]};
assert.equal(ctx.rotationValid(mixed,mixedTargets,{},mixedScenes,{},mixedPools),true);
assert.equal(ctx.rotationValid({...mixed,operations:[mixed.operations[0],{...mixed.operations[1],ids:["a"]}]},mixedTargets,{},mixedScenes,{},mixedPools),false);
assert.equal(ctx.rotationValid({...mixed,operations:[{...mixed.operations[0],collectionId:"draft-set:2"}]},mixedTargets,{},mixedScenes,{},mixedPools),false);
const mixedReview=ctx.reviewPlan({...reviewState,playback:mixed,companions:mixedScenes,collections:mixedPools,liveEndpoints:[e1,e2]});
assert.equal(mixedReview.playback.baseline.a.intervalSeconds,120);
const mixedResult={ok:true,displayIds:{"draft:DP-3":"c"},collectionIds:{"draft-set:1":"sync-pool","draft-set:2":"solo-pool"}};
const mixedHandoff=ctx.playbackHandoff(mixedReview,mixedResult);
assert.equal(mixedHandoff.ok,true);
assert.deepEqual(plain(mixedHandoff.operations.map(o=>[o.kind,o.ids,o.seconds,o.collectionId])),[
    ["sync",["a","b"],60,"sync-pool"],["independent",["c"],900,"solo-pool"]]);
assert.equal(ctx.playbackHandoff(mixedReview,{...mixedResult,collectionIds:{}}).ok,false);
assert.equal(ctx.playbackHandoff(mixedReview,{...mixedResult,displayIds:{"draft:DP-3":"a"}}).ok,false);
const selectedContext={...context,snapshot:{collections:{"sync-pool":{sets:["pair"]},"solo-pool":{images:["z"]}}}};
assert.equal(ctx.handoffProblem(mixedHandoff.operations[0],selectedContext),"");
assert.equal(ctx.handoffProblem(mixedHandoff.operations[0],{...selectedContext,snapshot:{collections:{}}}),"no-compatible-sets");

// A detached demo advances complete scenes atomically while independent
// tracks use their own interval; a paused session never advances.
const demoSync=ctx.previewTrack(["a","b"],60,false,[{a:"a1",b:"b1"},{a:"a2",b:"b2"},{a:"incomplete"}],"Pair");
const demoSolo=ctx.previewTrack(["c"],90,false,[{c:"c1"},{c:"c2"}],"Solo");
const demoPaused=ctx.previewTrack(["d"],5,true,[{d:"d1"},{d:"d2"}],"Paused");
const demo=[demoSync,demoSolo,demoPaused],demoBefore=JSON.stringify(demo);
assert.deepEqual(plain(ctx.previewMembers(demo,0)),{a:"a1",b:"b1",c:"c1",d:"d1"});
assert.equal(ctx.previewMove(demo,0,1),60);
assert.deepEqual(plain(ctx.previewMembers(demo,60)),{a:"a2",b:"b2",c:"c1",d:"d1"});
assert.equal(ctx.previewMove(demo,60,1),90);
assert.deepEqual(plain(ctx.previewMembers(demo,90)),{a:"a2",b:"b2",c:"c2",d:"d1"});
assert.equal(ctx.previewMove(demo,90,-1),60);
assert.equal(ctx.previewMove(demo,60,-1),0);
assert.equal(ctx.previewCountdown(demoSolo,60),30);
assert.equal(ctx.previewCountdown(demoPaused,60),0);
assert.equal(JSON.stringify(demo),demoBefore);
