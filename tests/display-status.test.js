const assert=require("node:assert/strict");
const fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const ctx=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,"../contents/ui/displayStatus.js"),"utf8").replace(/^\.pragma library\s*/m,""),ctx);
const state=(linked,linkedStatus)=>({available:true,linked,linkedStatus});
const linked=state(true,"linked"), off=state(false,"waiting"), waiting=state(true,"waiting");
for(const [enabled,states,want] of [
    [true,[linked,linked],"linked"],
    [true,[linked,off],"applying"],
    [true,[linked,waiting],"waiting"],
    [true,[linked,state(true,"empty")],"empty"],
    [true,[linked,state(true,"unavailable")],"unavailable"],
    [true,[linked,null],"disconnected"],
    [true,[linked,{available:false}],"disconnected"],
    [false,[off,off],"independent"],
    [false,[linked,off],"applying"],
    [false,[],"disconnected"]
]) assert.equal(ctx.playbackStatus(enabled,states),want);
console.log("Display status tests passed (10 checks)");
