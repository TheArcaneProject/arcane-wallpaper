const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const ctx = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname, "../contents/ui/wallpaperPairs.js"), "utf8").replace(/^\.pragma library\s*/m, ""), ctx);
const root = "file:///walls";
const urls = [
    "/Test/21x9-Test.png", "/Test/16x9-Test.png",
    "/Test/21x9-Test2.png", "/Test/16x9-Test2.png",
    "/Test/nested/21x9-Test.png", "/Test/nested/16x9-Test.png",
    "/Duo/StarWars/21x9-Blossom.png", "/Duo/StarWars/16x9-Bella.png",
    "/Duo/MortalKombat/21x9-Bella.png", "/Duo/MortalKombat/16x9-Blossom.png",
    "/Duo/Incomplete/21x9-Blossom.png",
    "/Solo/21x9-Other.png", "/Solo/16x9-Unrelated.png",
    "/Duo/Ambiguous/21x9-A.png", "/Duo/Ambiguous/21x9-B.png", "/Duo/Ambiguous/16x9-C.png",
    "/Duplicate/21x9-same.png", "/Duplicate/21x9-same.jpg", "/Duplicate/16x9-same.png",
    "/Mixed/21x9-16x9-Both.png", "/Mixed/16x9-Both.png",
    "/Encoded/21X9%20Moon.png", "/Encoded/16x9%20moon.jpg",
    "/Custom/main-Sky.png", "/Custom/side-Sky.png",
    "/Cross1/21x9-Cross.png", "/Cross2/16x9-Cross.png",
    "/Invalid/121x9-Match.png", "/Invalid/16x9-Match.png"
].map(x => root+x);
const p = ctx.detect(urls, "21x9", "16x9");
assert.equal(p.pairs.length, 6);
for (const [a,b] of [[0,1],[2,3],[4,5],[6,7],[8,9],[21,22]]) {
    assert.equal(p.byUrl[urls[a]], urls[b]);
    assert.equal(p.byUrl[urls[b]], urls[a]);
}
for (let i of [10,11,12,13,14,15,16,17,18,19,20,25,26,27,28])
    assert.equal(p.byUrl[urls[i]], undefined);
assert.equal(ctx.detect(urls, "16x9", "21x9").byUrl[urls[0]], urls[1]);
assert.equal(ctx.detect(urls, "", "16x9").pairs.length, 0);
assert.equal(ctx.detect(urls, "21x9", "21x9").pairs.length, 0);
assert.equal(ctx.detect(urls.concat(urls[0]), "21x9", "16x9").pairs.length, 6);
assert.equal(ctx.detect(urls, "main", "side").byUrl[urls[23]], urls[24]);
assert.equal(ctx.relativeDirectory(urls[4],root), "Test/nested");
assert.equal(ctx.relativeDirectory(root+"/21x9-Root.png",root), ".");
assert.equal(ctx.relativeDirectory(root+"/Space%20Folder/21x9-A.png",root), "Space Folder");
console.log("Wallpaper pair detection tests passed");

const chapterNames=["01 - The Eve of the War","02-03 - Horsell Common and The Heat Ray","04 - An Evening Like Any Other"]
const chapterUrls=chapterNames.flatMap(title=>["21x9","16x9"].map(tag=>root+"/WotW/"+encodeURIComponent(title+" - "+tag+".png")))
const chapterPairs=ctx.detect(chapterUrls,"21x9","16x9")
assert.equal(chapterPairs.pairs.length,3)
for(let i=0;i<chapterUrls.length;i+=2)assert.equal(chapterPairs.byUrl[chapterUrls[i]],chapterUrls[i+1])
