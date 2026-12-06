.pragma library
function folder(url) {
    var raw=String(url).slice(0,String(url).lastIndexOf("/"));
    try {return decodeURIComponent(raw.replace(/^file:\/\//,""));} catch(e) {return raw;}
}
function groupKey(url,mode,usage,assigned) {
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
function rows(urls,mode,columns,collapsed,usage,assigned,name,sort) {
    columns=Math.max(1,Math.floor(columns)||1);
    var buckets=Object.create(null);
    sortUrls(urls,sort,usage,name).forEach(function(u){
        var k=groupKey(u,mode,usage,assigned);
        if(!buckets[k])buckets[k]=[];
        buckets[k].push(u);
    });
    var result=[];
    Object.keys(buckets).sort(function(a,b){return a.localeCompare(b);}).forEach(function(k){
        var items=buckets[k];
        if(mode!==0)result.push({header:true,key:k,count:items.length,urls:[]});
        if(mode!==0 && collapsed.indexOf(k)>=0)return;
        for(var i=0;i<items.length;i+=columns)result.push({header:false,key:k,urls:items.slice(i,i+columns)});
    });
    return result;
}

 // Legacy preset indices migrate to their original approximate widths.
function thumbnailWidth(value) {
    if(value===0)return 180;
    if(value===1)return 240;
    if(value===2)return 320;
    if(typeof value!=="number" || !isFinite(value))return 240;
    return Math.max(80,Math.min(400,Math.round(value)));
}
function thumbnailMetrics(available,requested) {
    var width=Math.min(Math.max(1,available),thumbnailWidth(requested));
    return {width:width,columns:Math.max(1,Math.floor(available/width)),
        height:Math.ceil(width*0.57+(width<150?34:width<220?68:150))};
}
