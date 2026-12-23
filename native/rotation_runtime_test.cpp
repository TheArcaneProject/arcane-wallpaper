#include "rotationruntime.h"
#include "supersetmodel.h"
#include <QCoreApplication>
#include <QTemporaryDir>
#include <QDebug>
#include <QElapsedTimer>
#include <QThread>
#include <cstdio>
static int failed(int code){
    std::fprintf(stderr,"Rotation runtime assertion failed: %d\n",code);
    std::fflush(stderr);
    return code;
}
int main(int argc,char **argv){
    QCoreApplication app(argc,argv);QTemporaryDir dir;
    if(!dir.isValid())return failed(1);
    const auto path=dir.filePath("library.json");
    WallpaperCatalogue catalogue(path);
    const auto a=catalogue.createDisplay("A","DP-1","a"),b=catalogue.createDisplay("B","DP-2","b");
    const auto file=dir.filePath("a.png");QFile f(file);
    if(!f.open(QIODevice::WriteOnly)||f.write("fixture")<0)return failed(2);f.close();
    const auto url=QUrl::fromLocalFile(file);
    const auto first=catalogue.saveSet("","One",{{a,url},{b,url}});
    const auto second=catalogue.saveSet("","Two",{{a,url},{b,url}});
    const auto group=catalogue.saveRotationGroup("",{},"Group",{a,b},5);
    if(first.isEmpty()||second.isEmpty()||group.isEmpty())return failed(3);
    RotationRuntime runtime(path);
    auto record=[&]{return runtime.records().value(group).toMap();};
    if(!runtime.groupFor(a).isEmpty()||!runtime.setEnabled(group,record(),true).isEmpty())return failed(4);
    if(runtime.groupFor(a)!=group||runtime.state(group,a).value("count").toInt()!=2||runtime.state(group,a).value("url").toString()!=url.toString())return failed(5);
    const auto current=runtime.state(group).value("current").toString();
    if(!runtime.command(group,"next").isEmpty()||runtime.state(group).value("current").toString()==current)return failed(6);
    if(!runtime.command(group,"previous").isEmpty()||runtime.state(group).value("current").toString()!=current)return failed(7);
    // saveRotationGroup is the legacy minutes-based creation API: 5 minutes,
    // not 5 seconds. Seeking must leave that configured duration unchanged.
    if(!runtime.seekRemaining(group,1250,current).isEmpty()||runtime.remaining(group)<0||
       runtime.remaining(group)>1250||runtime.state(group).value("interval").toInt()!=300000)return failed(141);
    if(runtime.seekRemaining(group,1000,"stale").isEmpty())return failed(142);
    if(!runtime.command(group,"pause").isEmpty()||!runtime.state(group).value("paused").toBool())return failed(8);
    if(!runtime.seekRemaining(group,1500,current).isEmpty()||runtime.remaining(group)!=1500||
       runtime.state(group).value("timerRunning").toBool())return failed(144);
    if(!runtime.command(group,"select",second).isEmpty()||runtime.state(group).value("current").toString()!=second)return failed(9);
    if(!catalogue.reload()||catalogue.saveRotationGroup(group,record(),"Changed membership",{a,b,"unknown"},5)!="")return failed(10);
    const auto c=catalogue.createDisplay("C","DP-3","c");
    const auto wrong=catalogue.saveSet("","Other members",{{a,url},{c,url}});
    const auto collection=catalogue.saveCollection("",{},"Selected sets",{url},{first,wrong});
    if(c.isEmpty()||wrong.isEmpty()||collection.isEmpty())return failed(15);
    if(catalogue.saveRotationGroupCollection(group,record(),"Group",{a,b},5,collection)!=group)return failed(16);
    runtime.refresh();
    if(runtime.state(group).value("count").toInt()!=1||runtime.state(group).value("current").toString()!=first||
        runtime.state(group).value("collectionName").toString()!="Selected sets"||
        runtime.command(group,"select",second).isEmpty())return failed(17);
    WallpaperCatalogue restored(path);
    if(restored.data().value("rotationGroups").toMap().value(group).toMap().value("collectionId").toString()!=collection)return failed(18);
    const auto collectionRecord=restored.data().value("collections").toMap().value(collection).toMap();
    if(restored.removeCollection(collection,collectionRecord))return failed(19);
    if(restored.saveCollection(collection,collectionRecord,"Selected sets",{url},{second})!=collection)return failed(20);
    runtime.refresh();
    if(runtime.state(group).value("count").toInt()!=1||runtime.state(group).value("current").toString()!=second)return failed(21);
    const auto updated=restored.data().value("collections").toMap().value(collection).toMap();
    if(restored.saveCollection(collection,updated,"Selected sets",{url},{})!=collection)return failed(22);
    runtime.refresh();
    if(runtime.state(group).value("count").toInt()!=0||runtime.state(group).value("timerRunning").toBool()||
       runtime.state(group).value("suspended").toBool())return failed(23);
    if(catalogue.saveRotationGroupCollection(group,record(),"Group",{a,b},5,"missing")!="")return failed(24);
    if(catalogue.saveRotationGroupCollection(group,record(),"Group",{a,b},5,"")!=group)return failed(25);
    runtime.refresh();
    if(runtime.state(group).value("count").toInt()!=2||!runtime.state(group).value("collectionId").toString().isEmpty())return failed(26);
    if(!restored.reload()||!restored.removeCollection(collection,restored.data().value("collections").toMap().value(collection).toMap()))return failed(27);
    const auto beforeInterval=runtime.state(group);
    if(!runtime.setInterval(group,5).isEmpty()||runtime.state(group).value("interval").toInt()!=5000||
        runtime.state(group).value("current")!=beforeInterval.value("current")||
        runtime.state(group).value("queue")!=beforeInterval.value("queue")||
        runtime.state(group).value("paused")!=beforeInterval.value("paused"))return failed(28);
    if(runtime.setInterval(group,4).isEmpty()||runtime.setInterval(group,86401).isEmpty())return failed(29);
    if(!restored.reload()||restored.data().value("rotationGroups").toMap().value(group).toMap().value("seconds").toInt()!=5)return failed(30);
    if(!runtime.setEnabled(group,record(),false).isEmpty())return failed(31);
    if(!runtime.startSynchronised({b,a},"",7).isEmpty()||runtime.groupFor(a)!=group||
        runtime.state(group).value("interval").toInt()!=7000||runtime.records().size()!=1)return failed(32);
    if(runtime.startSynchronised({a,c},"",5).isEmpty()||runtime.groupFor(a)!=group)return failed(33);
    if(runtime.startSynchronised({a,b},"missing",5).isEmpty()||runtime.state(group).value("interval").toInt()!=7000)return failed(34);
    if(!QFile::remove(file))return failed(11);runtime.refresh();
    if(runtime.state(group).value("count").toInt()!=0||runtime.state(group).value("timerRunning").toBool()||
       !runtime.state(group).value("suspended").toBool())return failed(12);
    if(!runtime.setEnabled(group,record(),false).isEmpty()||!runtime.groupFor(a).isEmpty())return failed(13);
    if(runtime.setEnabled(group,record(),true).isEmpty())return failed(14);
    // Exercise actual disk restoration across runtime lifetimes.
    if(!f.open(QIODevice::WriteOnly)||f.write("fixture")<0)return failed(35);
    f.close();
    QVariantMap saved;
    {
        RotationRuntime writer(path);
        if(!writer.startSynchronised({a,b},"",7).isEmpty()||
           !writer.command(group,"next").isEmpty()||
           !writer.command(group,"previous").isEmpty()||
           !writer.command(group,"pause").isEmpty())return failed(36);
        saved=writer.state(group);
        if(!saved.value("paused").toBool()||saved.value("upcoming").toStringList().isEmpty())return failed(37);
    }
    {
        RotationRuntime reader(path);
        const auto restoredState=reader.state(group);
        for(const auto &key:{"current","queue","history","upcoming","paused","interval"})
            if(saved.value(key)!=restoredState.value(key))return failed(38);
        if(restoredState.value("timerRunning").toBool())return failed(39);
        if(!reader.command(group,"next").isEmpty()||
           reader.state(group).value("current").toString()!=saved.value("upcoming").toStringList().first())return failed(40);
        if(!reader.setEnabled(group,reader.records().value(group).toMap(),false).isEmpty())return failed(41);
    }
    {
        RotationRuntime reader(path);
        if(!reader.groupFor(a).isEmpty()||!reader.startSynchronised({a,b},"",7).isEmpty()||
            reader.state(group).value("paused").toBool())return failed(42);
    }
    if(runtime.remaining("missing")!=-1)return failed(43);
    {
        RotationRuntime editor(path);
        // Use the active fixture runtime: a refresh on the original runtime
        // can overwrite the session written by the intervening restart tests.
        if(editor.seekRemaining("missing",1000,"").isEmpty())return failed(143);
        const auto state=editor.state(group);
        const auto upcoming=state.value("upcoming").toStringList();
        if(upcoming.isEmpty())return failed(44);
        if(!editor.editQueue(group,"skip",upcoming.first(),"",upcoming,state.value("current").toString()).isEmpty()||
           !editor.state(group).value("upcoming").toStringList().isEmpty())return failed(45);
        if(!editor.editQueue(group,"undo","","",{},state.value("current").toString()).isEmpty()||
           editor.state(group).value("upcoming").toStringList()!=upcoming)return failed(46);
    }
    // The wizard cannot reuse a saved arrangement, even when disabled.
    {
        RotationRuntime wizard(path);
        const auto expected=wizard.setupSnapshot();
        const auto before=wizard.records();
        if(wizard.startSetupSynchronised({a,b},12,expected).value("ok").toBool()||
            wizard.records()!=before)return failed(47);
        if(!wizard.setEnabled(group,wizard.records().value(group).toMap(),false).isEmpty())return failed(48);
        const auto disabled=wizard.setupSnapshot();
        if(wizard.startSetupSynchronised({a,b},12,disabled).value("ok").toBool()||
            wizard.records().value(group).toMap().value("enabled").toBool())return failed(49);
        if(!catalogue.reload()||!catalogue.removeRotationGroup(group,catalogue.data().value("rotationGroups").toMap().value(group).toMap()))return failed(50);
        wizard.refresh();
        const auto fresh=wizard.setupSnapshot();
        if(wizard.startSetupSynchronised({a,b},12,disabled).value("ok").toBool()||!wizard.records().isEmpty())return failed(51);
        const auto created=wizard.startSetupSynchronised({a,b},12,fresh);
        const auto id=created.value("groupId").toString();
        if(!created.value("ok").toBool()||id.isEmpty()||id==group||
            wizard.groupFor(a)!=id||wizard.state(id).value("interval").toInt()!=12000)return failed(52);
        if(wizard.startSetupSynchronised({a,b},15,fresh).value("ok").toBool()||
            wizard.state(id).value("interval").toInt()!=12000)return failed(53);
    }
    const QVariantMap namedSets{{"a",QVariantMap{{"name","Scene 10"}}},{"b",QVariantMap{{"name","Scene 2"}}},{"c",QVariantMap{{"name","Scene 1"}}}};
    const QVariantMap pool{{"a",true},{"b",true},{"c",true}};
    if(RotationRuntime::orderedSets({{"orderMode","filename"}},pool,namedSets)!=QStringList{"c","b","a"})return failed(54);
    if(RotationRuntime::orderedSets({{"orderMode","custom"},{"setOrder",QStringList{"a","missing"}}},pool,namedSets)!=QStringList{"a","c","b"})return failed(55);
    {
        RotationRuntime ordered(path);
        if(!catalogue.reload())return failed(56);
        const auto groupId=ordered.groupFor(a);
        const auto collectionId=catalogue.saveCollectionOrdered("",{},"Ordered",{},{first,second},{},{},
            "custom",{},{second,first});
        if(collectionId.isEmpty()||!ordered.startSynchronised({a,b},collectionId,12).isEmpty()||
           ordered.groupFor(a)!=groupId||ordered.state(groupId).value("orderMode").toString()!="custom")return failed(57);
        if(!ordered.command(groupId,"select",second).isEmpty()||
           !ordered.command(groupId,"next").isEmpty()||ordered.state(groupId).value("current").toString()!=first||
           !ordered.command(groupId,"next").isEmpty()||ordered.state(groupId).value("current").toString()!=second||
           ordered.command(groupId,"reshuffle").isEmpty())return failed(58);
        if(!ordered.command(groupId,"pause").isEmpty())return failed(59);
    }
    {
        RotationRuntime restoredOrdered(path);
        const auto id=restoredOrdered.groupFor(a);
        if(restoredOrdered.state(id).value("orderMode").toString()!="custom"||
           restoredOrdered.state(id).value("current").toString()!=second||
           !restoredOrdered.state(id).value("paused").toBool()||
           restoredOrdered.state(id).value("upcoming").toStringList()!=QStringList{first})return failed(60);
    }
    {
        RotationRuntime switching(path);
        if(!catalogue.reload())return failed(61);
        const auto id=switching.groupFor(a);
        const auto old=switching.records().value(id).toMap();
        const auto target=catalogue.saveCollectionOrdered("",{},"New order",{},{first},{},{},
            "custom",{},{first});
        const auto bad=catalogue.saveCollection("",{},"Wrong displays",{url},{wrong});
        if(target.isEmpty()||bad.isEmpty()||!catalogue.reload())return failed(62);
        const auto bindings=catalogue.data().value("displayCollections");
        if(switching.switchSynchronised(id,old,bad,12).isEmpty()||switching.records().value(id).toMap()!=old)return failed(63);
        if(!switching.switchSynchronised(id,old,target,12).isEmpty()||switching.groupFor(a)!=id||
           switching.groupFor(b)!=id||switching.state(id).value("collectionId").toString()!=target||
           switching.state(id).value("current").toString()!=first||
           !switching.state(id).value("paused").toBool()||
           switching.state(id).value("interval").toInt()!=12000)return failed(64);
        if(switching.switchSynchronised(id,old,"",12).isEmpty()||
           switching.state(id).value("collectionId").toString()!=target)return failed(65);
        if(!catalogue.reload()||catalogue.data().value("displayCollections")!=bindings)return failed(66);
        const auto updated=switching.records().value(id).toMap();
        if(!switching.switchSynchronised(id,updated,"",12).isEmpty()||
           switching.state(id).value("orderMode").toString()!="shuffle"||
           !switching.state(id).value("paused").toBool())return failed(67);
    }
    {
        const auto livePath=dir.filePath("live.json"),duo=dir.filePath("Duo"),nested=duo+"/New";
        if(!QDir().mkpath(nested))return failed(68);
        auto write=[](const QString &p){QFile f(p);return f.open(QIODevice::WriteOnly)&&f.write("fixture")==7;};
        const auto x=duo+"/21x9-initial.png",y=duo+"/16x9-initial.png";
        if(!write(x)||!write(y))return failed(69);
        WallpaperCatalogue cat(livePath);
        const auto left=cat.createDisplay("Left","DP-1","left"),right=cat.createDisplay("Right","DP-2","right");
        const auto initial=cat.saveSet("","Initial",{{left,QUrl::fromLocalFile(x)},{right,QUrl::fromLocalFile(y)}});
        const auto id=cat.saveCollection("",{},"Duo",{},{initial});
        const auto original=cat.data().value("collections").toMap().value(id).toMap();
        if(!cat.linkMonitorFolder(id,original,duo,{{left,"21x9"},{right,"16x9"}}))return failed(70);
        RotationRuntime live(livePath);
        if(!live.startSynchronised({left,right},id,60).isEmpty())return failed(71);
        const auto groupId=live.groupFor(left);
        if(!live.command(groupId,"pause").isEmpty())return failed(72);
        const auto current=live.state(groupId).value("current");
        if(!write(nested+"/21x9-new.png")||!write(nested+"/16x9-new.png")||!write(nested+"/21x9-orphan.png"))return failed(73);
        // The explicit folder fallback can identify a unique tagged pair
        // despite unrelated untagged extras, but never duplicate tags.
        const auto extraDir=dir.filePath("Ordinary Folder");
        if(!QDir().mkpath(extraDir))return failed(102);
        const auto wa=extraDir+"/21x9-Blossom.png",wb=extraDir+"/16x9-Bella.png",extra=extraDir+"/reference.png";
        if(!write(wa)||!write(wb)||!write(extra))return failed(103);
        const QVariantMap extraFolderRule{{"path",extraDir},{"tags",QVariantMap{{left,"21x9"},{right,"16x9"}}}};
        QStringList candidates{QUrl::fromLocalFile(wa).toString(),QUrl::fromLocalFile(wb).toString(),QUrl::fromLocalFile(extra).toString()};
        const auto matches=WallpaperCatalogue::monitorFolderRows(extraFolderRule,candidates);
        if(matches.size()!=1||matches.first().toMap().value("members").toMap().value(left).toString()!=QUrl( candidates.first()).toString(QUrl::FullyEncoded))return failed(104);
        const auto duplicate=extraDir+"/16x9-Other.png";
        if(!write(duplicate))return failed(105);
        candidates.append(QUrl::fromLocalFile(duplicate).toString());
        if(!WallpaperCatalogue::monitorFolderRows(extraFolderRule,candidates).isEmpty())return failed(106);
        const auto moonA=extraDir+"/01 - Moonlit - 21x9.png",moonB=extraDir+"/01 - Moonlit - 16x9.png";
        if(!write(moonA)||!write(moonB))return failed(119);
        const auto named=WallpaperCatalogue::monitorFolderRows(extraFolderRule,{QUrl::fromLocalFile(moonA).toString(),QUrl::fromLocalFile(moonB).toString()});
        if(named.size()!=1||named.first().toMap().value("name")!="01 - Moonlit")return failed(120);
        if(!QFile::remove(moonA)||!QFile::remove(moonB))return failed(121);
        // Remove these separate fixtures before the live scan completes.
        for(const auto &file:{wa,wb,extra,duplicate})if(!QFile::remove(file))return failed(107);
        QElapsedTimer elapsed;elapsed.start();
        while(elapsed.elapsed()<8000&&live.state(groupId).value("count").toInt()!=2){
            QCoreApplication::processEvents();QThread::msleep(10);
        }
        if(live.state(groupId).value("count").toInt()!=2||live.state(groupId).value("current")!=current||
           !live.state(groupId).value("paused").toBool()||live.state(groupId).value("interval").toInt()!=60000)return failed(74);
        if(!cat.reload())return failed(75);
        const auto linked=cat.data().value("collections").toMap().value(id).toMap();
        if(linked.value("sets").toStringList().size()!=2||!linked.value("sets").toStringList().contains(initial))return failed(76);
        if(!QFile::remove(nested+"/16x9-new.png"))return failed(77);
        live.refresh();
        if(live.state(groupId).value("count").toInt()!=1)return failed(78);
        // A reviewed but deliberately omitted pair must not be imported.
        const auto p=duo+"/21x9-excluded.png",r=duo+"/16x9-excluded.png";
        if(!write(p)||!write(r)||!cat.reload())return failed(79);
        const auto existing=cat.data().value("sets").toMap().value(initial).toMap();
        const QVariantList rows{QVariantMap{{"id",initial},{"name","Initial"},{"members",existing.value("members")}}};
        const auto fresh=cat.saveMonitorMatrixFromFolder("",{},{{initial,existing}},"Reviewed",{left,right},rows,
            "shuffle",duo,{{left,"21x9"},{right,"16x9"}},{QUrl::fromLocalFile(p),QUrl::fromLocalFile(r)});
        if(fresh.isEmpty())return failed(80);
        const auto rule=cat.data().value("collections").toMap().value(fresh).toMap().value("monitorFolder").toMap();
        if(!WallpaperCatalogue::monitorFolderRows(rule,{QUrl::fromLocalFile(p).toString(),QUrl::fromLocalFile(r).toString()}).isEmpty())return failed(81);
        // Replace the complete source directory while its linked set is active.
        if(!QDir(duo).removeRecursively())return failed(108);
        live.refresh();
        if(live.state(groupId).value("count").toInt()!=0||
           !live.state(groupId).value("current").toString().isEmpty()||
           !live.state(groupId,left).value("url").toString().isEmpty()||
           live.state(groupId).value("timerRunning").toBool())return failed(109);
        elapsed.restart();
        while(elapsed.elapsed()<1000){QCoreApplication::processEvents();QThread::msleep(10);}
        const auto replacementLeft=duo+"/21x9-replacement.png",replacementRight=duo+"/16x9-replacement.png";
        if(!QDir().mkpath(duo)||!write(replacementLeft)||!write(replacementRight))return failed(110);
        elapsed.restart();
        while(elapsed.elapsed()<8000&&live.state(groupId).value("count").toInt()!=1){
            QCoreApplication::processEvents();QThread::msleep(10);
        }
        if(live.groupFor(left)!=groupId||live.state(groupId).value("count").toInt()!=1||
           live.state(groupId,left).value("url").toString()!=QUrl::fromLocalFile(replacementLeft).toString()||
           live.state(groupId,right).value("url").toString()!=QUrl::fromLocalFile(replacementRight).toString()||
           !live.state(groupId).value("paused").toBool()||
           live.state(groupId).value("interval").toInt()!=60000)return failed(111);
    }
    {
        // Sequential setup operations must advance only the verified snapshot,
        // and selecting a named scene set must not include unrelated scenes.
        const auto mixedPath=dir.filePath("mixed-setup.json");
        WallpaperCatalogue cat(mixedPath);
        const auto left=cat.createDisplay("Left","DP-1","left"),right=cat.createDisplay("Right","DP-2","right"),
            soloDisplay=cat.createDisplay("Solo","DP-3","solo");
        const auto scene=cat.saveSet("","Scene",{{left,QUrl(url)},{right,QUrl(url)}});
        const auto pairPool=cat.saveCollection("",{},"Pair",{},{scene});
        const auto soloPool=cat.saveCollection("",{},"Solo",{url},{});
        if(left.isEmpty()||right.isEmpty()||soloDisplay.isEmpty()||scene.isEmpty()||pairPool.isEmpty()||soloPool.isEmpty())return failed(82);
        RotationRuntime mixed(mixedPath);
        const auto before=mixed.setupSnapshot();
        if(mixed.startSetupSynchronised({left,right},60,before,soloPool).value("ok").toBool())return failed(83);
        const auto started=mixed.startSetupSynchronised({left,right},60,before,pairPool);
        if(!started.value("ok").toBool()||started.value("snapshot").toMap().isEmpty())return failed(84);
        const auto groupId=started.value("groupId").toString();
        if(mixed.state(groupId).value("collectionId").toString()!=pairPool)return failed(85);
        if(mixed.bindSetupIndependent(soloDisplay,soloPool,before).value("ok").toBool()||
           mixed.bindSetupIndependent(left,soloPool,started.value("snapshot").toMap()).value("ok").toBool())return failed(86);
        const auto bound=mixed.bindSetupIndependent(soloDisplay,soloPool,started.value("snapshot").toMap());
        if(!bound.value("ok").toBool()||bound.value("snapshot").toMap().value("displayCollections").toMap().value(soloDisplay).toString()!=soloPool||
            mixed.groupFor(left)!=groupId||!mixed.groupFor(soloDisplay).isEmpty())return failed(87);
    }
    {
        // Distinct artwork per display and scene catches crossed assignments
        // that the same-file fixtures above cannot detect.
        const auto distinctPath=dir.filePath("distinct-scenes.json");
        WallpaperCatalogue cat(distinctPath);
        const QStringList members{cat.createDisplay("Ultrawide","DP-1","wide"),
            cat.createDisplay("Regular","HDMI-A-1","normal"),
            cat.createDisplay("Third","DP-2","third")};
        if(members.contains(QString()))return failed(88);
        QStringList sceneIds;
        QMap<QString,QVariantMap> expectedImages;
        for(int n=0;n<4;++n){
            QVariantMap images;
            for(int m=0;m<members.size();++m){
                const auto path=dir.filePath(QString("scene-%1-display-%2.png").arg(n).arg(m));
                QFile image(path);
                if(!image.open(QIODevice::WriteOnly)||image.write("fixture")!=7)return failed(89);
                image.close();
                images.insert(members.at(m),QUrl::fromLocalFile(path).toString());
            }
            const auto id=cat.saveSet("",QString("Scene %1").arg(n),images);
            if(id.isEmpty())return failed(90);
            sceneIds.append(id);expectedImages.insert(id,images);
        }
        QVariantList customOrder;
        for(const auto &sceneId:sceneIds)customOrder.append(sceneId);
        const auto pool=cat.saveCollectionOrdered("",{},"Distinct custom scenes",{},sceneIds,{},{},
            "custom",{},customOrder);
        if(pool.isEmpty())return failed(91);
        auto matches=[&](RotationRuntime &runtime,const QString &groupId,const QString &scene){
            const auto state=runtime.state(groupId);
            if(state.value("current").toString()!=scene||state.value("images").toMap()!=expectedImages.value(scene))return false;
            for(const auto &display:members){
                const auto perDisplay=runtime.state(groupId,display);
                if(runtime.groupFor(display)!=groupId||
                   perDisplay.value("url").toString()!=expectedImages.value(scene).value(display).toString())return false;
            }
            return true;
        };
        QString groupId;
        QVariantMap savedState;
        {
            RotationRuntime writer(distinctPath);
            if(!writer.startSynchronised(members,pool,600).isEmpty())return failed(92);
            groupId=writer.groupFor(members.first());
            if(groupId.isEmpty()||!writer.command(groupId,"select",sceneIds.at(0)).isEmpty())return failed(93);
            for(int i=0;i<sceneIds.size();++i){
                if(!matches(writer,groupId,sceneIds.at(i)))return failed(94);
                if(!writer.command(groupId,"next").isEmpty())return failed(95);
            }
            if(!matches(writer,groupId,sceneIds.first())||
               !writer.command(groupId,"next").isEmpty()||
               !writer.command(groupId,"next").isEmpty()||
               !writer.command(groupId,"previous").isEmpty()||
               !matches(writer,groupId,sceneIds.at(1)))return failed(96);
            if(!writer.command(groupId,"pause").isEmpty())return failed(97);
            savedState=writer.state(groupId);
        }
        {
            RotationRuntime reader(distinctPath);
            if(!matches(reader,groupId,sceneIds.at(1)))return failed(98);
            const auto state=reader.state(groupId);
            for(const auto &key:{"current","images","history","queue","upcoming","paused","interval","orderMode"})
                if(state.value(key)!=savedState.value(key))return failed(99);
            if(!state.value("paused").toBool()||state.value("timerRunning").toBool())return failed(100);
            if(!reader.command(groupId,"next").isEmpty()||
                !matches(reader,groupId,sceneIds.at(2)))return failed(101);
        }
    }
    {
        // A curated set must not acquire unrelated files after replacement.
        const auto root=dir.filePath("manual-source"),manualPath=dir.filePath("manual-replacement.json");
        if(!QDir().mkpath(root))return failed(112);
        auto write=[](const QString &p){QFile f(p);return f.open(QIODevice::WriteOnly)&&f.write("fixture")==7;};
        const auto x=root+"/old-left.png",y=root+"/old-right.png";
        if(!write(x)||!write(y))return failed(113);
        WallpaperCatalogue cat(manualPath);
        const auto a=cat.createDisplay("Left","DP-1","left"),b=cat.createDisplay("Right","DP-2","right");
        const auto scene=cat.saveSet("","Original",{{a,QUrl::fromLocalFile(x)},{b,QUrl::fromLocalFile(y)}});
        const auto pool=cat.saveCollection("",{},"Manual",{},{scene});
        RotationRuntime manual(manualPath);
        if(pool.isEmpty()||!manual.startSynchronised({a,b},pool,90).isEmpty())return failed(114);
        const auto group=manual.groupFor(a);
        if(!QDir(root).removeRecursively()||!QDir().mkpath(root)||!write(root+"/new-left.png")||!write(root+"/new-right.png"))return failed(115);
        manual.refresh();
        if(manual.state(group).value("count").toInt()!=0||manual.state(group).value("linkedSource").toBool()||
           !manual.state(group).value("suspended").toBool()||
           !manual.state(group).value("current").toString().isEmpty()||
           manual.state(group).value("timerRunning").toBool())return failed(116);
        if(!write(x)||!write(y))return failed(117);
        manual.refresh();
        if(manual.state(group).value("suspended").toBool()||manual.state(group).value("current").toString()!=scene||
           manual.state(group,a).value("url").toString()!=QUrl::fromLocalFile(x).toString()||
           manual.state(group).value("interval").toInt()!=90000||manual.state(group).value("count").toInt()!=1||
           !cat.reload()||cat.data().value("collections").toMap().value(pool).toMap().value("sets").toStringList()!=QStringList{scene})return failed(118);
    }
    {
        // Deleting an active collection removes only its owned scenes. The
        // fallback All Compatible Scenes pool and restored session must not
        // resurrect their current, upcoming, or history IDs.
        const auto cleanupPath=dir.filePath("owned-scenes.json");
        WallpaperCatalogue cat(cleanupPath);
        const auto left=cat.createDisplay("Left","DP-1","left"),right=cat.createDisplay("Right","DP-2","right");
        const auto x=QUrl::fromLocalFile(dir.filePath("owned-x.png")),y=QUrl::fromLocalFile(dir.filePath("owned-y.png"));
        for(const auto &image:{x,y}){QFile f(image.toLocalFile());if(!f.open(QIODevice::WriteOnly)||f.write("fixture")!=7)return failed(122);}
        const QVariantMap members{{left,x},{right,y}},reverse{{left,y},{right,x}};
        const auto standalone=cat.saveSet("","Standalone",members);
        const auto pool=cat.saveMonitorMatrix("",{},{},"Owned",{left,right},
            {QVariantMap{{"name","01 - First"},{"members",members}},QVariantMap{{"name","02 - Second"},{"members",reverse}}},"filename");
        if(standalone.isEmpty()||pool.isEmpty())return failed(123);
        const auto collection=cat.data().value("collections").toMap().value(pool).toMap();
        const auto refs=collection.value("sets").toStringList();
        if(refs.size()!=2)return failed(124);
        QString group;
        {
            RotationRuntime writer(cleanupPath);
            if(!writer.startSynchronised({left,right},pool,60).isEmpty())return failed(125);
            group=writer.groupFor(left);
            if(group.isEmpty()||!writer.command(group,"next").isEmpty()||!cat.reload())return failed(126);
            const auto reviewed=cat.data().value("rotationGroups").toMap().value(group).toMap();
            if(!cat.removeReviewedCollection(pool,collection,{{group,reviewed}},{}))return failed(127);
            writer.refresh();
            const auto state=writer.state(group);
            if(state.value("count").toInt()!=1||state.value("current").toString()!=standalone||
               !state.value("history").toStringList().isEmpty()||!state.value("upcoming").toStringList().isEmpty())return failed(128);
        }
        RotationRuntime reader(cleanupPath);
        const auto state=reader.state(group);
        if(state.value("count").toInt()!=1||state.value("current").toString()!=standalone||
           !state.value("history").toStringList().isEmpty()||!state.value("upcoming").toStringList().isEmpty())return failed(129);
    }
    // Resolve a real saved profile through the same scene eligibility and
    // natural ordering helpers used by live rotation. Single-display pools
    // are supplied by the independent eligibility resolver at the boundary.
    {
        WallpaperCatalogue cat(dir.filePath("super-model.json"));
        const auto wide=cat.createDisplay("Wide","DP-1","wide"),standard=cat.createDisplay("Standard","HDMI-1","standard");
        const auto x=QUrl::fromLocalFile(dir.filePath("03 - Story.png")),y=QUrl::fromLocalFile(dir.filePath("02 - Story.png"));
        for(const auto &image:{x,y}){QFile f(image.toLocalFile());if(!f.open(QIODevice::WriteOnly)||f.write("fixture")!=7)return failed(160);}
        const auto scene=cat.saveSet("","10 - Scene",{{wide,x},{standard,y}});
        const auto scene2=cat.saveSet("","02 - Scene",{{wide,y},{standard,x}});
        const auto narrative=cat.saveCollectionOrdered("",{},"Narrative",{}, {scene,scene2},{},{},"filename",{},{});
        const auto solo=cat.saveCollectionOrdered("",{},"Solo",{x,y},{},{},{},"custom",{x,y},{});
        const QVariantMap draft{{"name","Mixed"},{"orderMode","custom"},{"members",QStringList{wide,standard}},
            {"children",QVariantList{QVariantMap{{"collectionId",solo},{"kind","single"},{"displayId",standard}},
                                     QVariantMap{{"collectionId",narrative},{"kind","multi"}}}},
            {"fallbacks",QVariantMap{{wide,QVariantMap{{"policy","compatible"}}}}}};
        const auto id=cat.saveSuperSet("",{},draft);
        if(id.isEmpty())return failed(161);
        const auto profile=cat.data().value("superSets").toMap().value(id).toMap();
        const auto collections=cat.data().value("collections").toMap(),scenes=cat.data().value("sets").toMap();
        auto pool=RotationRuntime::eligible({{"members",QStringList{wide,standard}},{"collectionId",narrative}},scenes,collections);
        const QVariantMap multiPools{{narrative,pool}};
        const QVariantMap independent{{standard,QVariantMap{{solo,QStringList{y.toString(),x.toString()}}}}};
        SuperSetModel model;
        auto configure=[&](SuperSetModel &m,const QVariantMap &singles,const QVariantMap &multis){
            return m.configure(profile,collections,scenes,singles,multis,RotationRuntime::naturalCompare);
        };
        if(!configure(model,independent,multiPools))return failed(162);
        auto first=model.start();auto plan=model.currentPlan();
        if(!first||first->child!=solo.toStdString()||first->entry!=x.toString(QUrl::FullyEncoded).toStdString()||
           !plan||plan->at(wide.toStdString()).action!=SuperSetFrame::Action::AllCompatible||
           plan->at(standard.toStdString()).reference!=x.toString().toStdString())return failed(163);
        // Serialise the unfinished child, restore into a fresh model, then
        // proceed into a fully synchronised scene without reordering either queue.
        const auto saved=model.saveSession(id);
        const auto serialized=QJsonDocument(saved).toJson(QJsonDocument::Compact);
        SuperSetModel restored;
        if(!configure(restored,independent,multiPools)||!restored.restoreSession(id,QJsonDocument::fromJson(serialized).object())||
           restored.restoreSession("other",saved)||!(restored.current()==model.current()))return failed(164);
        auto broken=saved;broken.insert("remainingEntries",QJsonArray{1});
        if(restored.restoreSession(id,broken)||!(restored.current()==model.current()))return failed(165);
        auto next=restored.next();
        if(!next||next->entry!=y.toString(QUrl::FullyEncoded).toStdString())return failed(166);
        next=restored.next();plan=restored.currentPlan();
        if(!next||next->child!=narrative.toStdString()||next->entry!=scene2.toStdString()||!plan||
           plan->at(wide.toStdString()).action!=SuperSetFrame::Action::Primary||
           plan->at(standard.toStdString()).reference!=x.toString().toStdString())return failed(167);
        // A missing scene after refresh leaves the next complete scene
        // eligible, and no partial scene is ever sent to a display.
        pool.remove(scene2);
        if(!configure(restored,independent,{{narrative,pool}})||restored.currentPlan())return failed(168);
        next=restored.next();
        if(!next||next->entry!=scene.toStdString())return failed(169);
        next=restored.next();
        if(!next||next->child!=solo.toStdString()||next->entry!=x.toString(QUrl::FullyEncoded).toStdString())return failed(170);
        // Exercise the process-wide timer, ownership, fallback, restart and
        // conflict protection rather than only the timer-independent model.
        const auto originalBindings=cat.data().value("displayCollections");
        QString pausedFrame;
        {
            RotationRuntime live(cat.filePath());
            live.setSuperInputs({{wide,QVariantMap{{"compatible",QStringList{x.toString(),y.toString()}}}}});
            if(!live.startSynchronised({wide,standard},narrative,60).isEmpty())return failed(171);
            const auto overlap=live.groupFor(wide);
            if(overlap.isEmpty()||live.startSuperSet(id,profile,5).isEmpty())return failed(172);
            if(!live.setEnabled(overlap,live.records().value(overlap).toMap(),false).isEmpty()||
               !live.startSuperSet(id,profile,5).isEmpty())return failed(173);
            auto state=live.state(id);
            const auto firstFallback=live.state(id,wide).value("url").toString();
            if(live.groupFor(wide)!=id||live.groupFor(standard)!=id||state.value("childId")!=solo||
               firstFallback.isEmpty()||live.state(id,standard).value("url")!=x.toString()||
               !state.value("timerRunning").toBool())return failed(174);
            if(!live.command(id,"next").isEmpty()||live.state(id,wide).value("url")==firstFallback||
               live.state(id,standard).value("url")!=y.toString())return failed(175);
            if(!live.command(id,"next").isEmpty()||live.state(id).value("childId")!=narrative||
               live.state(id,wide).value("url")!=y.toString())return failed(176);
            if(!live.command(id,"previous").isEmpty()||live.state(id).value("childId")!=solo||
               !live.command(id,"pause").isEmpty())return failed(177);
            pausedFrame=live.state(id).value("current").toString();
            if(!live.state(id).value("paused").toBool()||live.state(id).value("timerRunning").toBool())return failed(178);
            if(!cat.reload()||cat.removeSuperSet(id,profile)||cat.saveSuperSet(id,profile,profile)!="")return failed(179);
            if(live.state(id).value("childCount").toInt()!=2)return failed(180);
        }
        {
            RotationRuntime live(cat.filePath());
            if(live.activeSuperSet()!=id||live.state(id).value("current")!=pausedFrame||
               !live.state(id).value("paused").toBool()||live.state(id).value("childId")!=solo)return failed(181);
            if(!live.command(id,"next").isEmpty()||live.state(id).value("childId")!=narrative||
               !live.command(id,"nextSet").isEmpty()||live.state(id).value("childId")!=solo)return failed(182);
            if(!live.stopSuperSet(id).isEmpty()||!live.groupFor(wide).isEmpty()||!live.groupFor(standard).isEmpty()||
               !cat.reload()||cat.data().value("displayCollections")!=originalBindings)return failed(183);
        }
        // An independently playing fallback is not owned by the Super Set
        // until the next complete scene; the previous binding remains intact.
        auto edited=profile;
        edited.insert("fallbacks",QVariantMap{{wide,QVariantMap{{"policy","independent"}}}});
        if(cat.saveSuperSet(id,profile,edited)!=id)return failed(184);
        {
            RotationRuntime live(cat.filePath());
            if(!live.startSuperSet(id,edited,5).isEmpty()||!live.groupFor(wide).isEmpty()||live.groupFor(standard)!=id)return failed(185);
            if(!live.command(id,"nextSet").isEmpty()||live.groupFor(wide)!=id||live.state(id,wide).value("url")!=y.toString()||
               !live.stopSuperSet(id).isEmpty())return failed(186);
        }
        if(!cat.reload())return failed(187);
        auto keep=edited;keep.insert("fallbacks",QVariantMap{{wide,QVariantMap{{"policy","keep"}}}});
        if(cat.saveSuperSet(id,edited,keep)!=id)return failed(188);
        {
            RotationRuntime live(cat.filePath());
            if(!live.startSuperSet(id,keep,5).isEmpty()||live.groupFor(wide)!=id||!live.state(id,wide).value("url").toString().isEmpty()||
               live.state(id,wide).value("count").toInt()==0||!live.stopSuperSet(id).isEmpty())return failed(189);
        }
        if(!cat.reload())return failed(190);
        auto fallback=keep;fallback.insert("fallbacks",QVariantMap{{wide,QVariantMap{{"policy","set"},{"collectionId",solo}}}});
        if(cat.saveSuperSet(id,keep,fallback)!=id)return failed(191);
        {
            RotationRuntime live(cat.filePath());
            if(!live.startSuperSet(id,fallback,5).isEmpty()||live.state(id,wide).value("url")!=x.toString()||
               !live.command(id,"next").isEmpty()||live.state(id,wide).value("url")!=y.toString()||
               !live.seekRemaining(id,30,live.state(id).value("current").toString()).isEmpty())return failed(192);
            // A real timer expiry advances the same schedule and synchronises
            // both displays; polling must not reset the sought deadline.
            live.refresh();
            QElapsedTimer wait;wait.start();
            while(live.state(id).value("childId")==solo&&wait.elapsed()<1500){
                QCoreApplication::processEvents();QThread::msleep(5);
            }
            if(live.state(id).value("childId")!=narrative||
               live.state(id,wide).value("url")!=y.toString()||!live.stopSuperSet(id).isEmpty())return failed(193);
        }
        // A reviewed start may stop an overlapping ordinary arrangement atomically;
        // an explicit normal playback request then exits the Catalogue.
        {
            RotationRuntime live(cat.filePath());
            if(!live.startSynchronised({wide,standard},narrative,60).isEmpty())return failed(194);
            const auto group=live.groupFor(wide);
            const QVariantMap reviewed{{group,live.records().value(group)}};
            const QVariantMap stale;
            if(live.startSuperSet(id,fallback,5,&stale).isEmpty()||live.groupFor(wide)!=group)return failed(195);
            if(!live.startSuperSet(id,fallback,5,&reviewed).isEmpty()||live.activeSuperSet()!=id||
               live.records().value(group).toMap().value("enabled").toBool())return failed(196);
            if(!live.startSynchronised({wide,standard},narrative,60).isEmpty()||!live.activeSuperSet().isEmpty()||
               live.groupFor(wide)!=group)return failed(197);
        }

    }
    // Folder-backed Catalogue: the first child must not be skipped while
    // discovery is pending. Exercise the real scanner and runtime, not a
    // manually supplied eligible pool.
    {
        WallpaperCatalogue cat(dir.filePath("folder-catalogue.json"));
        const auto wide=cat.createDisplay("Wide","DP-1","wide"),standard=cat.createDisplay("Standard","HDMI-1","standard");
        const auto folder=dir.filePath("folder-catalogue-art");
        if(!QDir().mkpath(folder))return failed(200);
        auto makeImage=[&](int number){
            const auto path=QDir(folder).filePath(QString::number(number)+".png");
            QFile file(path);if(!file.open(QIODevice::WriteOnly)||file.write("fixture")!=7)return QUrl{};
            return QUrl::fromLocalFile(path);
        };
        QList<QUrl> urls;
        for(int i=0;i<35;++i){const auto image=makeImage(i);if(image.isEmpty())return failed(201);urls.append(image);}
        const QVariantMap folders{{folder,QVariantMap{{"enabled",true},{"recursive",true}}}};
        const auto solo=cat.saveCollectionOrdered("",{},"WoW",{urls[0]}, {},folders,{urls[34]},"shuffle",{},{});
        const auto scene=cat.saveSet("","Scene",{{wide,urls[0]},{standard,urls[1]}});
        const auto multi=cat.saveCollectionOrdered("",{},"Story",{},{scene},{},{},"filename",{},{});
        const QVariantMap draft{{"name","Folder Catalogue"},{"orderMode","custom"},{"members",QStringList{wide,standard}},
            {"children",QVariantList{QVariantMap{{"collectionId",solo},{"kind","single"},{"displayId",standard}},
                                     QVariantMap{{"collectionId",multi},{"kind","multi"}}}},
            {"fallbacks",QVariantMap{{wide,QVariantMap{{"policy","compatible"}}}}}};
        const auto id=cat.saveSuperSet("",{},draft);
        if(id.isEmpty()||solo.isEmpty()||multi.isEmpty())return failed(202);
        const auto profile=cat.data().value("superSets").toMap().value(id).toMap();
        auto waitUntil=[](const std::function<bool()> &ready){
            QElapsedTimer timer;timer.start();
            while(!ready()&&timer.elapsed()<5000){QCoreApplication::processEvents();QThread::msleep(5);}
            return ready();
        };
        QString savedFrame;
        QSet<QString> played;
        {
            RotationRuntime live(cat.filePath());
            live.setSuperInputs({{wide,QVariantMap{{"compatible",QStringList{urls[0].toString(),urls[1].toString()}}}}});
            if(!live.startSuperSet(id,profile,60).isEmpty())return failed(203);
            if(!waitUntil([&]{return !live.state(id).value("waiting").toBool()&&live.state(id).value("entryCount").toInt()==34;}))return failed(204);
            auto state=live.state(id);
            if(state.value("childId")!=solo||state.value("upcoming").toStringList().size()!=33||
               state.value("entryPosition").toInt()!=1||state.value("childKind")!="single")return failed(205);
            if(!live.command(id,"pause").isEmpty())return failed(206);
            for(int i=0;i<6;++i){
                const auto frame=live.state(id).value("current").toString();
                if(played.contains(frame)||live.state(id).value("childId")!=solo)return failed(207);
                played.insert(frame);
                if(!live.command(id,"next").isEmpty())return failed(208);
            }
            savedFrame=live.state(id).value("current").toString();
        }
        {
            RotationRuntime live(cat.filePath());
            if(!waitUntil([&]{return !live.state(id).value("waiting").toBool()&&live.state(id).value("entryCount").toInt()==34;}))return failed(209);
            if(live.state(id).value("current")!=savedFrame||!live.state(id).value("paused").toBool()||
               live.state(id).value("entryPosition").toInt()!=7)return failed(210);
            // New file joins the unfinished cycle, a removed unplayed file
            // disappears, and the excluded file never enters the cycle.
            const auto added=makeImage(35);
            if(added.isEmpty()||!waitUntil([&]{return live.state(id).value("entryCount").toInt()==35;}))return failed(211);
            const auto current=live.state(id,standard).value("url").toString();
            QUrl removed;
            for(const auto &url:urls){
                // Do not invalidate the next scene while testing removal
                // from the current single-monitor set.
                if(url==urls[0]||url==urls[1]||url==urls[34]||url.toString()==current||
                   played.contains(solo+":"+url.toString(QUrl::FullyEncoded)))continue;
                removed=url;break;
            }
            if(removed.isEmpty()||!QFile::remove(removed.toLocalFile())||
               !waitUntil([&]{return live.state(id).value("entryCount").toInt()==34;}))return failed(212);
            for(int i=6;i<34;++i){
                const auto state=live.state(id);
                const auto frame=state.value("current").toString();
                if(state.value("childId")!=solo||played.contains(frame)||
                   frame.endsWith(urls[34].toString(QUrl::FullyEncoded))||frame.endsWith(removed.toString(QUrl::FullyEncoded)))return failed(213);
                played.insert(frame);
                if(!live.command(id,"next").isEmpty())return failed(214);
            }
            if(played.size()!=34||!played.contains(solo+":"+added.toString(QUrl::FullyEncoded))||
               live.state(id).value("childId")!=multi){
                qWarning()<<"Folder cycle transition"<<played.size()<<played.contains(solo+":"+added.toString(QUrl::FullyEncoded))
                          <<live.state(id).value("childId")<<multi;
                return failed(215);
            }
            if(!live.stopSuperSet(id).isEmpty())return failed(216);
        }
    }
    qInfo()<<"Rotation runtime checks passed";return 0;
}
