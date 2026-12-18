const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const context = vm.createContext({});
const source = fs.readFileSync(path.join(__dirname, "../contents/ui/monitorTags.js"), "utf8");
vm.runInContext(source.replace(/^\.pragma library\s*/m, ""), context);
const cases = [
    ["file:///walls/Blossom-21x9.png", "21x9", true],
    ["file:///walls/21X9_Blossom.jpg", " 21x9 ", true],
    ["file:///walls/Blossom%2021x9.webp", "21x9", true],
    ["file:///walls/Bella-16x9.png", "21x9", false],
    ["file:///walls/Blossom-121x9.png", "21x9", false],
    ["file:///walls/Blossom-21x90.png", "21x9", false],
    ["file:///walls/21x9/untagged.png", "21x9", false],
    ["file:///walls/untagged.png", "", true],
    ["file:///walls/untagged.png", "   ", true],
    ["file:///walls/Bella-ultrawide.png", "ultrawide", true],
    ["file:///walls/Bella-16x9.png", "16x9", true],
    ["file:///walls/Bella.21x9.png", "21x9", true],
    ["file:///walls/Bella-21x9.png", "png", false],
    ["file:///walls/Bella-A+B.png", "a+b", true],
    ["file:///walls/Blossom-21x9%ZZ.png", "21x9", true]
];
for (const [url, tag, expected] of cases)
    assert.equal(context.matches(url, tag), expected, url + " / " + tag);
assert.deepEqual(Array.from(context.filter(cases.slice(0, 4).map(c => c[0]), "21x9")), cases.slice(0, 3).map(c => c[0]));
console.log("Monitor tag tests passed (16 checks)");

assert.equal(context.matches("file:///walls/02-03%20-%20Horsell%20Common%20-%2021x9.png","21x9"),true)
assert.equal(context.matches("file:///walls/02-03%20-%20Horsell%20Common%20-%2016x9.png","21x9"),false)
