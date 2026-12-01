.pragma library
function shuffle(a) {
    for (var i=a.length-1;i>0;i--) { var j=Math.floor(Math.random()*(i+1)); var t=a[i];a[i]=a[j];a[j]=t; }
    return a;
}
function reconcile(s, files) {
    var known = s.seen.concat(s.queue);
    s.seen = s.seen.filter(function(x){return files.indexOf(x)>=0;});
    s.queue = s.queue.filter(function(x){return files.indexOf(x)>=0;});
    files.forEach(function(x){if(known.indexOf(x)<0){s.queue.splice(Math.floor(Math.random()*(s.queue.length+1)),0,x);}});
    if(files.indexOf(s.current)<0) s.current="";
    return s;
}
function next(s, files) {
    reconcile(s,files);
    if(!files.length)return s;
    if(!s.queue.length){s.queue=shuffle(files.slice());s.seen=[];if(s.queue.length>1 && s.queue[0]===s.current){var t=s.queue[0];s.queue[0]=s.queue[1];s.queue[1]=t;}}
    s.current=s.queue.shift();s.seen.push(s.current);return s;
}
