.pragma library
function choose(current,url,mode) {
    var next=current.slice(),i=next.indexOf(url);
    if(mode==="context")return i>=0?next:[url];
    if(mode==="toggle"){if(i>=0)next.splice(i,1);else next.push(url);return next;}
    return [url];
}
function keep(current,available) {return current.filter(function(u){return available.indexOf(u)>=0;});}
function focus(current,preferred) {return current.indexOf(preferred)>=0?preferred:current.length?current[current.length-1]:"";}
function missing(selected,members) {
    var used=Object.keys(members).map(function(id){return members[id];});
    return selected.filter(function(u){return used.indexOf(u)<0;});
}
