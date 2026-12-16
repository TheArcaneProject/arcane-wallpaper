const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const {test}=require("node:test");
const ctx=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,"../contents/ui/firstRun.js"),"utf8").replace(/^\.pragma library\s*/m,""),ctx);
const plain=x=>JSON.parse(JSON.stringify(x));
test("Only working local playback dismisses manual setup invitation",()=>{
    const row={id:"remembered",available:true,local:true,ready:true,current:"file:///Nightshade.png"};
    assert.equal(ctx.configured([row]),true);
    assert.equal(ctx.configured([]),false);
    for(const patch of [{id:""},{available:false},{local:false},{ready:false},{current:""}])
        assert.equal(ctx.configured([{...row,...patch}]),false);
    assert.equal(ctx.offerSetup({setupCompleted:false},"",true),true);
    assert.equal(ctx.offerSetup({setupCompleted:false,setupInvitationDismissed:true},"",true),false);
    assert.equal(ctx.offerSetup({setupCompleted:true},"",true),false);
    assert.equal(ctx.offerSetup({setupCompleted:false},"invalid",true),false);
    assert.equal(ctx.offerSetup({setupCompleted:false},"",false),false);
});
test("Clean VM display may be remembered without rebinding uncertain identities",()=>{
    const virtual={connector:"Virtual-1",status:"unverified",uniqueConnector:true,uniqueHardware:false,hardwareKey:"",portKey:"virtual-port",displayId:"",width:1191,height:809};
    const physical={connector:"DP-1",status:"new",uniqueConnector:true,uniqueHardware:true,hardwareKey:"serial",portKey:"dp-port",displayId:""};
    const endpoints={"Virtual-1":{available:true,sourceMode:0,linked:false},"DP-1":{available:true,sourceMode:0,linked:false}};
    assert.deepEqual(plain(ctx.newDisplays({screens:[virtual,physical]},endpoints)),[virtual,physical]);
    for(const patch of [{status:"ambiguous"},{status:"matched",displayId:"existing"},{uniqueConnector:false},{portKey:""}])
        assert.equal(ctx.newDisplays({screens:[{...virtual,...patch}]},endpoints).length,0);
    for(const patch of [{available:false},{sourceMode:1},{linked:true}])
        assert.equal(ctx.newDisplays({screens:[virtual]},{"Virtual-1":{...endpoints["Virtual-1"],...patch}}).length,0);
    assert.equal(ctx.sameDisplay(virtual,{...virtual,width:3426,height:1263}),true);
    assert.equal(ctx.sameDisplay(virtual,{...virtual,portKey:"different"}),false);
});
