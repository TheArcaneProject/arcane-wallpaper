#include "configurationbackup.h"
#include <QCoreApplication>
#include <QTemporaryDir>
#include <QDebug>

using namespace ConfigurationArchive;
int main(int argc,char **argv){
    QCoreApplication app(argc,argv);
    QTemporaryDir temp;
    if(!temp.isValid())return 1;
    const auto root=temp.path();
    QString error,recovery;
    const QByteArray plasma=
        "[Containments][1]\nwallpaperplugin=org.arcane.wallpaper\nlastScreen=0\n"
        "[Containments][1][Wallpaper][org.arcane.wallpaper][General]\nFolder=/art/original\nMinutes=5\n"
        "[Containments][2]\nwallpaperplugin=org.kde.image\n"
        "[Containments][2][Wallpaper][org.kde.image][General]\nImage=file:///other.png\n"
        "[Containments][3]\nwallpaperplugin=org.arcane.wallpaper\nlastScreen=1\n"
        "[Containments][3][Wallpaper][org.arcane.wallpaper][General]\nFolder=/art/right\n"
        "[General]\nsomething=other\n";
    if(!writeBytes(plasmaPath(root),plasma,error))return 2;
    WallpaperCatalogue catalogue(cataloguePath(root));
    const auto a=catalogue.createDisplay("Main","DP-1","main"),b=catalogue.createDisplay("Other","HDMI-1","other");
    if(a.isEmpty()||b.isEmpty()||!catalogue.setSetupCompleted(true))return 3;
    const auto u=QUrl::fromLocalFile("/art/original/one.png"),v=QUrl::fromLocalFile("/art/right/two.png");
    const auto scene=catalogue.saveSet("","Pair",{{a,u},{b,v}});
    if(scene.isEmpty())return 4;
    const auto collection=catalogue.saveCollectionOrdered("",{},"Ordered",{u,v},{},{},{},"custom",{v,u},{});
    if(collection.isEmpty())return 5;
    const auto multi=catalogue.saveCollection("",{},"Paired",{}, {scene});
    const QVariantMap superDraft{{"name","Mixed"},{"orderMode","custom"},{"members",QStringList{a,b}},
        {"children",QVariantList{QVariantMap{{"collectionId",collection},{"kind","single"},{"displayId",a}},
                                 QVariantMap{{"collectionId",multi},{"kind","multi"}}}},
        {"fallbacks",QVariantMap{{b,QVariantMap{{"policy","keep"}}}}}};
    const auto superId=catalogue.saveSuperSet("",{},superDraft);
    if(multi.isEmpty()||superId.isEmpty())return 40;
    const QJsonObject session={{"schemaVersion",1},{"groups",QJsonObject{}}};
    if(!writeBytes(sessionPath(root),json(session),error))return 6;
    QJsonObject archive;
    if(!capture(root,archive,error)){qWarning()<<error;return 7;}
    if(archive.value("wallpaperGroups").toObject().size()!=2||archive.value("activeContainments").toArray().size()!=2)return 8;
    if(!archive.value("catalogue").toObject().value("superSets").toObject().contains(superId))return 41;
    if(!catalogue.removeSuperSet(superId,catalogue.data().value("superSets").toMap().value(superId).toMap()))return 42;
    if(!catalogue.renameDisplay(a,"Changed")||!catalogue.setSetupCompleted(false))return 9;
    auto modified=plasma;modified.replace("/art/original","/art/changed");modified.replace("something=other","something=new");
    if(!writeBytes(plasmaPath(root),modified,error)||!QFile::remove(sessionPath(root)))return 10;
    if(!applyOffline(root,archive,recovery,error)){qWarning()<<error;return 11;}
    if(recovery.isEmpty()||!QFileInfo::exists(recovery)||!catalogue.reload()||
       catalogue.data().value("displays").toMap().value(a).toMap().value("label")!="Main"||
       !catalogue.data().value("setupCompleted").toBool())return 12;
    QJsonObject restored;
    if(!capture(root,restored,error)||restored.value("catalogue")!=archive.value("catalogue")||
       restored.value("playback")!=archive.value("playback")||restored.value("wallpaperGroups")!=archive.value("wallpaperGroups"))return 13;
    QByteArray actual;if(!readBytes(plasmaPath(root),actual,error)||!actual.contains("something=new")||
       !actual.contains("Image=file:///other.png")||actual.contains("/art/changed"))return 14;
    QJsonObject prior;if(!readObject(recovery,prior,error)||prior.value("catalogue").toObject().value("setupCompleted").toBool())return 15;
    auto invalid=archive;invalid.insert("machine","different");QString rejected;
    if(applyOffline(root,invalid,rejected,error)||!rejected.isEmpty())return 16;
    invalid=archive;auto groups=invalid.value("wallpaperGroups").toObject();groups.insert("[General]","injection=true\n");invalid.insert("wallpaperGroups",groups);
    if(applyOffline(root,invalid,rejected,error))return 17;
    invalid=archive;groups=invalid.value("wallpaperGroups").toObject();groups.insert(groups.keys().first(),"Folder=/art\n[General]\nBad=true\n");invalid.insert("wallpaperGroups",groups);
    if(applyOffline(root,invalid,rejected,error))return 18;
    invalid=archive;invalid.insert("activeContainments",QJsonArray{"999"});
    if(applyOffline(root,invalid,rejected,error))return 19;
    invalid=archive;invalid.insert("catalogue",QJsonObject{{"schemaVersion",99}});
    if(applyOffline(root,invalid,rejected,error))return 20;
    QByteArray unchanged;if(!readBytes(plasmaPath(root),unchanged,error)||unchanged!=actual)return 21;
    QJsonObject after;if(!capture(root,after,error)||after.value("catalogue")!=restored.value("catalogue"))return 22;
    // Lock contention and validation failures never replace an existing file.
    QLockFile lock(cataloguePath(root)+".lock");if(!lock.tryLock(0))return 23;
    if(applyOffline(root,archive,rejected,error))return 24;
    lock.unlock();
    // Exercise reset through the same offline write and rollback path.
    const auto artwork=QDir(root).filePath("artwork.png"),cache=QDir(root).filePath("preview-cache/preview.png");
    if(!writeBytes(artwork,"artwork",error)||!writeBytes(cache,"cache",error))return 25;
    QJsonObject reset;
    if(!resetTarget(root,reset,error)||!reset.value("reset").toBool())return 26;
    QString resetRecovery;
    if(!applyOffline(root,reset,resetRecovery,error)||!QFileInfo::exists(resetRecovery)||
       !resetRecovery.contains("before-reset-")||QFileInfo::exists(cataloguePath(root))||
       QFileInfo::exists(sessionPath(root)))return 27;
    QByteArray cleared;
    if(!readBytes(plasmaPath(root),cleared,error)||!splitPlasma(cleared).groups.isEmpty()||
       splitPlasma(cleared).active!=splitPlasma(actual).active||cleared!=splitPlasma(actual).other||
       !QFileInfo::exists(artwork)||!QFileInfo::exists(cache))return 28;
    QJsonObject fresh;
    if(!capture(root,fresh,error)||fresh.value("cataloguePresent").toBool()||
       fresh.value("catalogue").toObject().value("setupCompleted").toBool())return 29;
    QJsonObject recoveryArchive;
    if(!readObject(resetRecovery,recoveryArchive,error)||recoveryArchive.value("catalogue")!=archive.value("catalogue")||
       recoveryArchive.value("wallpaperGroups")!=archive.value("wallpaperGroups"))return 30;
    QString undoRecovery;
    if(!applyOffline(root,recoveryArchive,undoRecovery,error)||!capture(root,fresh,error)||
       fresh.value("catalogue")!=archive.value("catalogue")||fresh.value("playback")!=archive.value("playback"))return 31;
    // Acknowledgement removes the transient report, never the recovery archive.
    const QJsonObject report{{"created","fixture-result"},{"recovery",resetRecovery},{"ok",true}};
    if(!writeBytes(resultPath(root),json(report),error)||
       acknowledgeResult(root,"old-result",resetRecovery)||!QFileInfo::exists(resultPath(root))||
       !acknowledgeResult(root,"fixture-result",resetRecovery)||QFileInfo::exists(resultPath(root))||
       !QFileInfo::exists(resetRecovery))return 32;
    return 0;
}
