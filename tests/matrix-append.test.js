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

test("suggestions distinguish included artwork, missing saved pairs and unrelated folders",()=>{
    const files=["/night/a-wide","/night/a-small","/night/b-wide","/night/b-small","/night/extra","/else/other"];
    const existing=[{id:"a",name:"A",members:{wide:files[0],small:files[1]},included:true}];
    const saved={b:{name:"B",members:{wide:files[2],small:files[3]}}};
    const info=sandbox.libraryContext(files,existing,["wide","small"],saved,canonical,u=>u.slice(0,u.lastIndexOf("/")));
    assert.equal(info[files[0]].kind,"included");
    assert.equal(info[files[1]].kind,"included");
    assert.equal(info[files[2]].kind,"suggested");
    assert.equal(info[files[2]].scene,"B");
    assert.equal(info[files[3]].scene,"B");
    assert.equal(info[files[4]].kind,"suggested");
    assert.equal(info[files[4]].scene,"");
    assert.equal(info[files[5]].kind,"other");
});
test("explicit addition restores a previously excluded scene without duplication",()=>{
    const excluded={id:"a",name:"A",members:{wide:"W",small:"S"},included:false};
    const other={id:"b",name:"B",members:{wide:"X",small:"Y"},included:false};
    const result=sandbox.appendRows([excluded,other],[{...excluded,included:true}],canonical,true);
    assert.equal(result.length,2);
    assert.equal(result[0].included,true);
    assert.equal(result[1].included,false);
    assert.equal(excluded.included,false);
});
