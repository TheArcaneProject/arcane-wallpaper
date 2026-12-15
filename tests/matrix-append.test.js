const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const sandbox = {};
vm.createContext(sandbox);
vm.runInContext(fs.readFileSync(path.join(__dirname,"../contents/ui/monitorMatrix.js"),"utf8").replace(/^\.pragma library\s*/,""),sandbox);
const canonical = u => String(u).toLowerCase();
test("append discoveries preserves existing rows, exclusions and order",()=>{
    const existing=[{id:"saved",name:"My edit",members:{wide:"A",small:"B"},included:false},
        {id:"",name:"Draft",members:{wide:"C",small:"D"},included:true}];
    const original=JSON.stringify(existing);
    const newRow={id:"next",name:"New scene",members:{wide:"E",small:"F"},included:true};
    const additions=[{id:"duplicate",members:{small:"b",wide:"a"},included:true},
        {id:"saved",members:{wide:"G",small:"H"},included:true},
        {id:"",members:{small:"d",wide:"c"},included:true},
        newRow,newRow];
    const result=sandbox.appendRows(existing,additions,canonical);
    assert.equal(JSON.stringify(existing),original);
    assert.equal(JSON.stringify(result),JSON.stringify(existing.concat([newRow])));
    assert.equal(result[0],existing[0]);
});
