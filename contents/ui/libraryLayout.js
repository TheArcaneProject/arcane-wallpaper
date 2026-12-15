.pragma library
function folder(url) {
    var raw=String(url).slice(0,String(url).lastIndexOf("/"));
    try {return decodeURIComponent(raw.replace(/^file:\/\//,""));} catch(e) {return raw;}
}
function groupKey(url,mode,usage,assigned,ratio) {
    if(mode===4)return ratio?ratio(url):"Unknown";
    if(mode===1)return folder(url);
    if(mode===2)return usage[url] && usage[url].favourite?"fav":"other";
    if(mode===3)return assigned(url)||"";
    return "";
}
function sortUrls(urls,sort,usage,name) {
    return urls.slice().sort(function(a,b){
        var x=usage[a]||{},y=usage[b]||{},n=0;
        if(sort===1)n=(y.views||0)-(x.views||0);
        if(sort===2)n=(x.views||0)-(y.views||0);
        if(sort===3)n=(y.seconds||0)-(x.seconds||0);
        return n || name(a).localeCompare(name(b)) || a.localeCompare(b);
    });
}
function sectionsFor(urls,mode,usage,assigned,name,sort,ratio,sectionSort) {
    var buckets=Object.create(null);
    sortUrls(urls,sort,usage,name).forEach(function(u){
        var k=groupKey(u,mode,usage,assigned,ratio);
        if(!buckets[k])buckets[k]=[];
        buckets[k].push(u);
    });
    return Object.keys(buckets).sort(function(a,b){
        var diff=sectionSort===1?buckets[a].length-buckets[b].length:sectionSort===2?buckets[b].length-buckets[a].length:0;
        return diff || (sectionSort===3?b.localeCompare(a):a.localeCompare(b));
    }).map(function(k){return {key:k,items:buckets[k]};});
}
function packRows(sections,mode,columns,collapsed,compact) {
    columns=Math.max(1,Math.floor(columns)||1);
    var result=[],pending=null;
    function flush(){if(pending){result.push(pending);pending=null;}}
    sections.forEach(function(section){
        var k=section.key,items=section.items,closed=mode!==0 && collapsed.indexOf(k)>=0;
        if(mode!==0 && compact && !closed && items.length<columns) {
            if(pending && pending.urls.length+items.length>columns)flush();
            if(!pending)pending={header:false,packed:true,groups:[],urls:[]};
            pending.groups.push({key:k,count:items.length,start:pending.urls.length});
            pending.urls=pending.urls.concat(items);
            return;
        }
        flush();
        if(mode!==0)result.push({header:true,key:k,count:items.length,urls:[]});
        if(closed)return;
        for(var i=0;i<items.length;i+=columns)result.push({header:false,key:k,urls:items.slice(i,i+columns)});
    });
    flush();
    return result;
}
function rows(urls,mode,columns,collapsed,usage,assigned,name,sort,ratio,sectionSort,compact) {
    return packRows(sectionsFor(urls,mode,usage,assigned,name,sort,ratio,sectionSort),mode,columns,collapsed,compact);
}

// Position artwork independently of its row to retain URL identity across zoom.
function galleryGeometry(rows,width,tileWidth,tileHeight,spacing) {
    var tiles=[],headers=[],y=0;
    rows.forEach(function(row){
        if(row.header){
            headers.push({entryKey:"header:"+row.key,groupKey:row.key,itemX:0,itemY:y,itemWidth:width,itemHeight:32,packedHeader:false,groupCount:row.count||0});
            y+=32+spacing;
            return;
        }
        if(row.packed)(row.groups||[]).forEach(function(group){
            headers.push({entryKey:"header:"+group.key,groupKey:group.key,itemX:group.start*tileWidth+4,itemY:y+2,itemWidth:Math.max(1,group.count*tileWidth-8),itemHeight:28,packedHeader:true,groupCount:group.count});
        });
        (row.urls||[]).forEach(function(url,index){
            tiles.push({entryKey:String(url),artworkUrl:String(url),itemX:index*tileWidth,itemY:y+(row.packed?32:0),itemWidth:tileWidth,itemHeight:tileHeight});
        });
        y+=(row.packed?32:0)+tileHeight+spacing;
    });
    return {tiles:tiles,headers:headers,height:Math.max(0,y-spacing)};
}
function viewportEntries(entries,top,bottom) {
    var lo=0,hi=entries.length;
    while(lo<hi){
        var mid=(lo+hi)>>1,e=entries[mid];
        if(e.itemY+e.itemHeight<=top)lo=mid+1;else hi=mid;
    }
    var result=[];
    for(var i=lo;i<entries.length&&entries[i].itemY<bottom;i++)result.push(entries[i]);
    return result;
}

// Geometry hit testing uses the same row extents as rubber-band selection.
function artworkAt(entries,x,y){
    var row=viewportEntries(entries,y,y+0.001);
    for(var i=0;i<row.length;i++){
        var e=row[i];
        if(x>=e.itemX&&x<e.itemX+e.itemWidth&&y>=e.itemY&&y<e.itemY+e.itemHeight)return e.artworkUrl;
    }
    return "";
}
// Bound extra ready images by a conservative decoded + texture estimate.
// This is separate from the on-disk preview budget and the active viewport.
function retainedGalleryTiles(edge){
    return Math.min(128,Math.floor(48*1024*1024/(8*Math.max(256,edge)*Math.max(256,edge))));
}

// Visible artwork gets first chance at the image provider's worker queue.
// Nearby artwork in the direction of travel is requested before trailing rows.
function prioritiseViewport(entries,top,bottom,direction){
    var visible=[],before=[],after=[];
    entries.forEach(function(e){
        if(e.itemY+e.itemHeight<=top)before.push(e);
        else if(e.itemY>=bottom)after.push(e);
        else visible.push(e);
    });
    // Preserve left-to-right order within each row, including when scrolling up.
    before.sort(function(a,b){return b.itemY-a.itemY||a.itemX-b.itemX;});
    return direction<0?visible.concat(before,after):visible.concat(after,before);
}
// Choose a prepared tier for the physical display pixels, not the source size.
// Hysteresis keeps near-boundary zoom adjustments from swapping tiers repeatedly.
function galleryPreviewEdge(width,dpr,previous){
    var physical=Math.max(1,width)*Math.max(1,dpr||1);
    if(previous===1024&&physical>460)return 1024;
    if(physical>512)return 1024;
    if(previous===512&&physical>220)return 512;
    return physical>256?512:256;
}

 // Legacy preset indices migrate to their original approximate widths.
function thumbnailWidth(value) {
    if(value===0)return 180;
    if(value===1)return 240;
    if(value===2)return 320;
    if(typeof value!=="number" || !isFinite(value))return 240;
    return Math.max(80,Math.min(400,Math.round(value)));
}
// Prefetch around two rows, with explicit bounds for large or dense galleries.
function galleryCacheBuffer(rowHeight,maximum) {
    return Math.min(maximum,Math.max(256,Math.ceil(rowHeight*2)));
}
function thumbnailMetrics(available,requested) {
    var width=Math.min(Math.max(1,available),thumbnailWidth(requested));
    return {width:width,columns:Math.max(1,Math.floor(available/width)),
        height:Math.ceil(width*0.57+(width<150?34:width<220?68:150))};
}

function navigationGroups(urls,mode,usage,assigned,ratio) {
    if(!mode)return [];
    var counts=Object.create(null);
    urls.forEach(function(u){var k=groupKey(u,mode,usage,assigned,ratio);counts[k]=(counts[k]||0)+1;});
    return Object.keys(counts).sort(function(a,b){return a.localeCompare(b);}).map(function(k){return {key:k,count:counts[k]};});
}
function navigationFilter(urls,mode,key,usage,assigned,ratio) {
    if(!mode || key===null || key===undefined)return urls.slice();
    return urls.filter(function(u){var group=groupKey(u,mode,usage,assigned,ratio);return group===key||(mode===1&&group.indexOf(key==="/"?"/":key+"/")===0);});
}
function shortFolder(key,keys) {
    var parts=key.split("/").filter(function(p){return p!=="";});
    if(!parts.length)return "/";
    var common=parts.slice();
    keys.forEach(function(k){
        var p=k.split("/").filter(function(s){return s!=="";});
        var n=0;while(n<common.length && n<p.length && common[n]===p[n])n++;
        common=common.slice(0,n);
    });
    return parts.slice(Math.min(parts.length-1,Math.max(0,common.length-1))).join("/");
}

function ratioCategory(w,h){
    if(!(w>0&&h>0))return "Unknown";
    var r=w/h,common=[[16,9],[21,9],[32,9],[16,10],[4,3],[3,2],[1,1],[9,16]],best=null,dist=Infinity;
    common.forEach(function(p){var d=Math.abs(Math.log(r/(p[0]/p[1])));if(d<dist){dist=d;best=p;}});
    if(dist<0.035)return best[0]+":"+best[1];
    return r<0.95?"Other portrait":r>2?"Other ultrawide":"Other landscape";
}
function exactRatio(w,h){if(!(w>0&&h>0))return "";var a=w,b=h;while(b){var t=a%b;a=b;b=t;}return (w/a)+":"+(h/a);}
// Fraction of source area lost with centred aspect-fill, independent of resolution.
function cropFraction(w,h,dw,dh){
    if(!(w>0&&h>0&&dw>0&&dh>0))return null;
    var image=w/h,display=dw/dh;
    return 1-Math.min(image/display,display/image);
}
function ratioLabel(w,h){
    if(!(w>0&&h>0))return "Unknown";
    var category=ratioCategory(w,h),exact=exactRatio(w,h);
    if(category===exact)return exact;
    var decimal=(w/h).toFixed(2)+":1";
    return (category.indexOf(":")>=0?"≈ "+category:category)+" ("+decimal+")";
}
function bestFit(w,h,displays,maxCrop){
    if(!(w>0&&h>0))return {names:[],ids:[],close:false};
    var scores=displays.filter(function(d){return d.available&&d.local&&d.width>0&&d.height>0;}).map(function(d){return {name:d.label,id:d.id,score:Math.abs(Math.log((w/h)/(d.width/d.height)))};}).sort(function(a,b){return a.score-b.score;});
    if(!scores.length)return {names:[],ids:[],close:false};
    var best=scores.filter(function(d){return d.score-scores[0].score<0.015;});
    return {names:best.map(function(d){return d.name;}),ids:best.map(function(d){return d.id;}),close:typeof maxCrop==="number"&&isFinite(maxCrop)?1-Math.exp(-scores[0].score)<=Math.max(0,Math.min(0.25,maxCrop))+1e-9:scores[0].score<0.05};
}

function relativeFolder(path,roots) {
    if(typeof path!=="string"||!path.length)return "";
    if(!Array.isArray(roots))return path;
    var matching=roots.filter(function(root){return path===root || path.indexOf(root==="/"?"/":root+"/")===0;}).sort(function(a,b){return b.length-a.length;});
    if(!matching.length)return path;
    var root=matching[0];
    return path===root?".":path.slice(root==="/"?1:root.length+1);
}
function escapeHtml(text) {
    return String(text).replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;").replace(/"/g,"&quot;").replace(/'/g,"&#39;");
}

// Structural folder parents are selectable recursively; expansion is independent.
function folderTreeRows(groups,roots,closed) {
    roots=Array.prototype.slice.call(roots||[]);
    closed=closed||[];
    var top=Object.create(null);
    function add(children,key,label) {
        if(!children[key])children[key]={key:key,label:label,count:0,children:Object.create(null)};
        return children[key];
    }
    groups.forEach(function(group){
        var path=group.key;
        var root=roots.filter(function(r){return path===r||path.indexOf(r==="/"?"/":r+"/")===0;}).sort(function(a,b){return b.length-a.length;})[0];
        if(!root){add(top,path,path||"/").count=group.count;return;}
        var rel=relativeFolder(path,[root]),children=top,node=null,full=root;
        if(roots.length>1||rel==="."){
            node=add(children,root,root.split("/").pop()||"/");
            children=node.children;
        }
        if(rel!==".")rel.split("/").filter(Boolean).forEach(function(part){
            full=(full==="/"?"/":full+"/")+part;
            node=add(children,full,part);
            children=node.children;
        });
        if(node)node.count=group.count;
    });
    // With one source and direct root images, keep the root entry separate;
    // other groups still appear at the top level instead of duplicating root.
    var rows=[];
    function total(node){return node.count+Object.keys(node.children).reduce(function(n,k){return n+total(node.children[k]);},0);}
    function walk(children,depth){
        Object.keys(children).sort(function(a,b){return children[a].label.localeCompare(children[b].label)||a.localeCompare(b);}).forEach(function(k){
            var node=children[k],branch=Object.keys(node.children).length>0,expanded=closed.indexOf(k)<0;
            rows.push({key:k,label:node.label,count:node.count,total:total(node),depth:depth,branch:branch,expanded:expanded});
            if(branch&&expanded)walk(node.children,depth+1);
        });
    }
    walk(top,0);
    return rows;
}
