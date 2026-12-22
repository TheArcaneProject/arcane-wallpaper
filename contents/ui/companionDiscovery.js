.pragma library
function key(u){try{return decodeURIComponent(String(u||""));}catch(e){return String(u||"");}}
function directory(u){var s=key(u);return s.slice(0,s.lastIndexOf("/"));}
function filename(u){var s=key(u);return s.slice(s.lastIndexOf("/")+1);}
function tagPosition(s,t){var offset=0;while(offset<=s.length){var i=s.indexOf(t,offset);if(i<0)return -1;var e=i+t.length;if((i===0||!/[a-z0-9]/.test(s.charAt(i-1)))&&(e===s.length||!/[a-z0-9]/.test(s.charAt(e))))return i;offset=i+1;}return -1;}
function knownTags(displays){var result=["21x9","16x9"];displays.forEach(function(d){var t=String(d.monitorTag||"").trim().toLowerCase();if(t&&result.indexOf(t)<0)result.push(t);});return result;}
function tagged(u,known){
    var original=filename(u).replace(/\.[^.]*$/,""),s=original.toLowerCase()
    var found=known.filter(function(t){return tagPosition(s,t)>=0;})
    if(found.length!==1)return null
    var t=found[0],i=tagPosition(s,t),rest=s.slice(0,i)+s.slice(i+t.length)
    if(tagPosition(rest,t)>=0)return null
    var left=original.slice(0,i).replace(/[\s_.-]+$/g,""),right=original.slice(i+t.length).replace(/^[\s_.-]+/g,"")
    var name=(left+(left&&right?" ":"")+right).trim()
    return {tag:t,stem:name.toLowerCase().replace(/\s+/g," "),name:name}
}
// Compact gallery captions are presentation only. Keep URL identity, actual
// filenames, assignment rules and filename sorting unchanged.
function galleryCaption(url,displays,originalName){
    var t=tagged(url,knownTags(displays||[]))
    if(!t||!t.name||!/^\d+x\d+$/.test(t.tag))
        return {title:originalName||filename(url),tag:""}
    return {title:t.name,tag:t.tag.replace("x",":")}
}
function discover(selected,urls,sets,displays){
    if(!selected)return {kind:"",urls:[],setIds:[],name:""};
    var chosen=key(selected),byKey=Object.create(null);
    urls.forEach(function(u){byKey[key(u)]=String(u);});
    var ids=[],confirmed=Object.create(null);
    Object.keys(sets||{}).forEach(function(id){var m=sets[id].members||{},values=Object.keys(m).map(function(d){return key(m[d]);});if(values.indexOf(chosen)<0)return;ids.push(id);values.forEach(function(k){if(k!==chosen&&byKey[k])confirmed[k]=byKey[k];});});
    if(ids.length)return {kind:"saved",urls:Object.keys(confirmed).map(function(k){return confirmed[k];}),setIds:ids,name:ids.length===1?sets[ids[0]].name:""};
    var folder=directory(selected),siblings=Object.keys(byKey).filter(function(k){return directory(byKey[k])===folder;}).map(function(k){return byKey[k];});
    var known=knownTags(displays),own=tagged(selected,known),name=folder.slice(folder.lastIndexOf("/")+1);
    function unique(list){var seen=Object.create(null);return list.every(function(u){var t=tagged(u,known);if(!t||seen[t.tag])return false;seen[t.tag]=true;return true;});}
    if(own){var matching=siblings.filter(function(u){var t=tagged(u,known);return t&&t.stem===own.stem;});if(matching.length>1&&unique(matching))return {kind:"detected",urls:matching.filter(function(u){return key(u)!==chosen;}),setIds:[],name:own.name||name};}
    var taggedSiblings=siblings.filter(function(u){return !!tagged(u,known)})
    // Different stems are safe only when the entire tagged folder has one
    // candidate per tag. Untagged references cannot become scene members.
    var stems=Object.create(null)
    taggedSiblings.forEach(function(u){var stem=tagged(u,known).stem;stems[stem]=(stems[stem]||0)+1})
    if(own&&taggedSiblings.length>1&&unique(taggedSiblings)&&!Object.keys(stems).some(function(stem){return stems[stem]>1}))return {kind:"detected",urls:taggedSiblings.filter(function(u){return key(u)!==chosen;}),setIds:[],name:name};
    if(siblings.length>1&&siblings.length<=8)return {kind:"suggested",urls:siblings.filter(function(u){return key(u)!==chosen;}),setIds:[],name:name};
    return {kind:"",urls:[],setIds:[],name:name};
}
function draftMembers(urls,displays,assignments,metadata,bestFit){
    var known=knownTags(displays),proposals=Object.create(null),out={};
    urls.forEach(function(u){
        var assigned=Array.prototype.slice.call(assignments(u)||[]),t=tagged(u,known),m=metadata[u]||{},matches=[];
        if(assigned.length)matches=assigned.length===1?displays.filter(function(d){return d.id===assigned[0];}):[];
        else if(t)matches=displays.filter(function(d){return t.tag===String(d.monitorTag||"").trim().toLowerCase();});
        if(!assigned.length&&!matches.length&&t){
            // Numeric filename tags express the intended display format even
            // when the monitor has no matching custom tag. Use the existing
            // close, unique aspect-fit rule on the nominal ratio first.
            var ratio=/^(\d+)x(\d+)$/.exec(t.tag)
            if(ratio){
                var nominal=bestFit(Number(ratio[1]),Number(ratio[2]),displays)
                if(nominal.close&&nominal.ids.length===1)
                    matches=displays.filter(function(d){return d.id===nominal.ids[0];})
            }
        }
        if(!assigned.length&&!matches.length){var fit=bestFit(m.width,m.height,displays);matches=fit.close&&fit.ids.length===1?displays.filter(function(d){return d.id===fit.ids[0];}):[];}
        if(matches.length!==1)return;
        var id=matches[0].id;(proposals[id]||(proposals[id]=[])).push(u);
    });
    Object.keys(proposals).forEach(function(id){if(proposals[id].length===1)out[id]=proposals[id][0];});return out;
}

// Bulk proposals are deliberately limited to the explicitly selected scope.
// Never use aspect ratio alone as evidence that images belong together.
function bulkProposals(urls,displays,sets,assignments,metadata,bestFit,canonical){
    var byFolder=Object.create(null),seen=Object.create(null),rows=[],known=knownTags(displays)
    function identity(u){return canonical?canonical(u):key(u)}
    function signature(m){return JSON.stringify(Object.keys(m).sort().map(function(d){return [d,identity(m[d])] }))}
    var existing=Object.create(null)
    Object.keys(sets||{}).sort().forEach(function(id){existing[signature(sets[id].members||{})]=id})
    urls.forEach(function(u){
        var k=identity(u);if(!k||seen[k])return
        seen[k]=true;var folder=directory(u)
        ;(byFolder[folder]||(byFolder[folder]=[])).push(String(u))
    })
    function proposal(list,folder,name,evidence,forceReview){
        var m=draftMembers(list,displays,assignments,metadata,bestFit)
        var complete=Object.keys(m).length===list.length&&list.length>=2
        var existingId=complete?existing[signature(m)]||"":""
        rows.push({id:JSON.stringify(list.map(identity).sort()),name:existingId?sets[existingId].name:name||"Wallpaper set",folder:folder,urls:list,
            members:m,evidence:evidence,suggestedName:name||"Wallpaper set",unambiguous:complete&&!forceReview,status:existingId?"existing":complete&&!forceReview?"ready":"review",existingId:existingId})
    }
    Object.keys(byFolder).sort().forEach(function(folder){
        var list=byFolder[folder].sort(),groups=Object.create(null),used=Object.create(null)
        var folderName=folder.slice(folder.lastIndexOf("/")+1)
        list.forEach(function(u){var t=tagged(u,known);if(t)(groups[t.stem]||(groups[t.stem]=[])).push(u)})
        Object.keys(groups).sort().forEach(function(stem){
            var g=groups[stem];if(g.length<2)return
            var tags=g.map(function(u){return tagged(u,known).tag})
            var duplicate=tags.some(function(t,i){return tags.indexOf(t)!==i})
            g.forEach(function(u){used[identity(u)]=true})
            proposal(g,folder,tagged(g[0],known).name||folderName,"stem",duplicate)
        })
        var remaining=list.filter(function(u){return !used[identity(u)]})
        // Any folder can represent one unambiguous tagged group. Never pair
        // leftovers when the folder already contains matching-stem groups.
        if(remaining.length===list.length&&remaining.length>1){
            // Untagged extras do not make an otherwise unique tagged scene
            // ambiguous. Duplicate monitor tags still require manual review.
            var taggedFiles=remaining.filter(function(u){return !!tagged(u,known)})
            var tags=taggedFiles.map(function(u){return tagged(u,known).tag})
            var unique=tags.every(function(t,i){return tags.indexOf(t)===i})
            if(taggedFiles.length>=2&&unique){
                proposal(taggedFiles,folder,folderName,"folder",false)
                var extras=remaining.filter(function(u){return taggedFiles.indexOf(u)<0})
                if(extras.length)proposal(extras,folder,folderName,"unmatched",true)
            }else proposal(remaining,folder,folderName,"folder",true)
        }else if(remaining.length){
            proposal(remaining,folder,folderName,"unmatched",true)
        }
    })
    return rows
}
