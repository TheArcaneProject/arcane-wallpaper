#include "wallpapercatalogue.h"
#include <QCoreApplication>
#include <QTemporaryDir>
#include <QDebug>

int main(int argc,char **argv) {
    QCoreApplication app(argc,argv);
    QTemporaryDir dir;
    if (!dir.isValid()) return 1;
    const QString path=dir.filePath("arcane/wallpaper-library.json");
    WallpaperCatalogue a(path), b(path);
    if (QFileInfo::exists(path) || a.data().value("schemaVersion").toInt()!=1 || !a.error().isEmpty()) return 2;
    {
        const auto invitationPath=dir.filePath("manual-setup.json");
        WallpaperCatalogue first(invitationPath);
        if(first.data().value("setupInvitationDismissed").toBool()||
           first.data().value("setupCompleted").toBool()||!first.dismissSetupInvitation())return 210;
        WallpaperCatalogue reopened(invitationPath);
        if(!reopened.data().value("setupInvitationDismissed").toBool()||
           reopened.data().value("setupCompleted").toBool()||!reopened.error().isEmpty())return 211;
        if(!reopened.setSetupCompleted(true)||!first.reload()||
           !first.data().value("setupInvitationDismissed").toBool())return 212;
    }
    const QString d1=a.createDisplay("Main","DP-1","hardware1");
    const QString d2=b.createDisplay("Right","DP-2","hardware2");
    const QString d3=a.createDisplay("Upper","HDMI-1","hardware3");
    const QString d4=b.createDisplay("Aux","HDMI-2","");
    if (d1.isEmpty() || d2.isEmpty() || d3.isEmpty() || d4.isEmpty()) return 3;
    if (!a.reload() || a.data().value("displays").toMap().size()!=4) return 4;
    if (!a.createDisplay("Duplicate","DP-3","hardware1").isEmpty()) return 5;
    if (!a.updateDisplay(d1,"Ultrawide","DP-3","hardware1")) return 6;
    const QUrl image=QUrl::fromLocalFile(dir.filePath("A space.png"));
    const QUrl other=QUrl::fromLocalFile(dir.filePath("Other.png"));
    const QString key=image.toString(QUrl::FullyEncoded);
    if (!a.assignMany({QVariant::fromValue(image),QVariant::fromValue(other)},{d1,d2,d2})) return 7;
    if (a.assignmentIds(image)!=QStringList{d1,d2} ||
        a.assignmentIds(QUrl(image.toString(QUrl::FullyEncoded)))!=QStringList{d1,d2} ||
        !a.assignmentIds(QUrl("https://example.org/image.png")).isEmpty()) return 26;
    int updates=0;
    QObject::connect(&a,&WallpaperCatalogue::changed,[&updates]{++updates;});
    if (!a.reload() || updates!=0) return 27;
    if (!b.reload() || b.data().value("assignments").toMap().value(key).toList().size()!=2) return 8;
    if (a.assignMany({QVariant::fromValue(image),QVariant::fromValue(QUrl("https://example.org/image.png"))},{d3})) return 9;
    if (a.assign(image,{"unknown"})) return 10;
    if (!a.reload() || a.data().value("assignments").toMap().value(key).toList().size()!=2) return 11;
    const QString set=a.saveSet("","Star Wars",{{d1,image},{d2,other},{d3,image},{d4,other}});
    if (set.isEmpty()) return 12;
    if (!b.reload() || b.data().value("sets").toMap().value(set).toMap().value("members").toMap().size()!=4) return 13;
    if (!b.saveSet("","Incomplete",{{d1,image}}).isEmpty()) return 14;
    if (!a.assign(image,{}) || !b.setSetupCompleted(true)) return 15;
    WallpaperCatalogue restored(path);
    if (!restored.error().isEmpty() || !restored.data().value("setupCompleted").toBool()
        || restored.data().value("assignments").toMap().contains(key)
        || !restored.data().value("sets").toMap().contains(set)) return 16;
    if (!restored.removeSet(set) || !a.reload() || !a.data().value("sets").toMap().isEmpty()) return 17;
    const auto manual=a.rememberDisplay("","Ultrawide","DP-5","WAM","UG34","",true);
    if (manual.isEmpty() || !a.rememberDisplay("","Duplicate","DP-5","WAM","UG34","",true).isEmpty()) return 20;
    if (!a.assign(image,{manual}) || !a.renameDisplay(manual,"Main")) return 21;
    if (a.rememberDisplay(manual,"Main","DP-6","WAM","UG34","",true)!=manual) return 22;
    if (!b.reload() || b.data().value("assignments").toMap().value(key).toList().first().toString()!=manual) return 23;
    auto record=b.data().value("displays").toMap().value(manual).toMap();
    if (record.value("portKey").toString()!=DisplayIdentity::portKey("DP-6","WAM","UG34") ||
        record.value("label").toString()!="Main") return 24;
    if (!a.rememberDisplay("","Unknown","DP-9","","","",true).isEmpty()) return 25;
    if (!a.saveLibraryPreferences(1,2,80) || !b.reload() ||
        b.data().value("libraryPreferences").toMap().value("thumbnail").toInt()!=80) return 28;
    if (a.saveLibraryPreferences(1,2,79) || a.saveLibraryPreferences(1,2,401)) return 29;
    if (!a.saveLibraryPreferences(1,2,400) || !b.reload() ||
        b.data().value("libraryPreferences").toMap().value("thumbnail").toInt()!=400) return 30;
    const QVariantMap folders{{dir.path(),QVariantMap{{"enabled",true},{"recursive",true}}}};
    if (!a.saveLibraryFolders(false,{},folders) || !b.reload() ||
        b.data().value("libraryFolders").toMap()!=folders) return 31;
    if (a.saveLibraryFolders(false,{},{})) return 32;
    if (!b.saveLibraryFolders(true,folders,{}) || !a.reload() ||
        !a.data().contains("libraryFolders") || !a.data().value("libraryFolders").toMap().isEmpty()) return 33;
    if (a.saveLibraryFolders(true,{},QVariantMap{{"relative",QVariantMap{{"enabled",true},{"recursive",true}}}})) return 34;
    const auto g=a.saveRotationGroup("",{},"Main group",{d2,d1},5);
    if(g.isEmpty()||!b.reload())return 35;
    const auto original=b.data().value("rotationGroups").toMap().value(g).toMap();
    if(original.value("name").toString()!="Main group"||original.value("minutes").toInt()!=5||
        original.value("enabled").toBool()||original.value("members").toList().size()!=2)return 36;
    if(!a.saveRotationGroup("",{},"Overlap",{d1,d3},5).isEmpty()||
        !a.saveRotationGroup("",{},"Duplicate",{d3,d3},5).isEmpty()||
        !a.saveRotationGroup("",{},"Unknown",{d3,"unknown"},5).isEmpty()||
        !a.saveRotationGroup("",{},"Invalid interval",{d3,d4},0).isEmpty())return 37;
    const auto second=a.saveRotationGroup("",{},"Separate",{d3,d4},10);
    if(second.isEmpty())return 38;
    if(a.saveRotationGroup(g,original,"Renamed",{d1,d2},15)!=g)return 39;
    if(!b.saveRotationGroup(g,original,"Stale",{d1,d2},20).isEmpty()||b.removeRotationGroup(g,original))return 40;
    WallpaperCatalogue groupsRestored(path);
    const auto groupMap=groupsRestored.data().value("rotationGroups").toMap();
    if(!groupsRestored.error().isEmpty()||groupMap.size()!=2||
        groupMap.value(g).toMap().value("minutes").toInt()!=15)return 41;
    if(!groupsRestored.removeRotationGroup(g,groupMap.value(g).toMap())||
        !a.reload()||a.data().value("rotationGroups").toMap().contains(g)||
        !a.data().value("displays").toMap().contains(d1))return 42;
    if(!a.saveLibrarySidebarWidth(340)||a.saveLibrarySidebarWidth(100)||!a.saveLibraryPreferences(4,0,196)||!b.reload()||b.data().value("libraryPreferences").toMap().value("sidebarWidth").toInt()!=340)return 43;
    if(!a.saveLibrarySidebarOpen(false)||!a.saveLibrarySidebarWidth(320)||!b.reload()||
       b.data().value("libraryPreferences").toMap().value("sidebarOpen",true).toBool()||
       b.data().value("libraryPreferences").toMap().value("sidebarWidth").toInt()!=320)return 201;
    if(!a.saveLibrarySidebarOpen(true)||!b.reload()||!b.data().value("libraryPreferences").toMap().value("sidebarOpen",false).toBool())return 202;
    if(!a.saveSetsSidebar(false,280)||a.saveSetsSidebar(true,100)||!b.reload())return 203;
    const auto sidebarPrefs=b.data().value("libraryPreferences").toMap();
    if(sidebarPrefs.value("setsSidebarOpen",true).toBool()||sidebarPrefs.value("setsSidebarWidth").toInt()!=280||
       !sidebarPrefs.value("sidebarOpen").toBool()||sidebarPrefs.value("sidebarWidth").toInt()!=320)return 204;
    if(!a.saveSetsSidebar(true,0)||!b.reload()||!b.data().value("libraryPreferences").toMap().value("setsSidebarOpen").toBool())return 205;
    if(!a.saveLibrarySectionOptions(true,2,true)||a.saveLibrarySectionOptions(true,4,true)||!a.saveLibraryPreferences(1,0,196)||!b.reload()||b.data().value("libraryPreferences").toMap().value("sectionSort").toInt()!=2||!b.data().value("libraryPreferences").toMap().value("compactSections").toBool())return 44;
    const auto collectionSet=a.saveSet("","Collection fixture",{{d1,image},{d2,other}});
    const auto collection=a.saveCollection("",{},"WoW",{image,other,image},{collectionSet,collectionSet});
    if(collectionSet.isEmpty()||collection.isEmpty()||!b.reload())return 45;
    const auto savedCollection=b.data().value("collections").toMap().value(collection).toMap();
    if(savedCollection.value("name").toString()!="WoW"||savedCollection.value("images").toStringList().size()!=2||
        savedCollection.value("sets").toStringList()!=QStringList{collectionSet})return 46;
    if(a.saveCollection("",{},"Shared",{image},{}).isEmpty())return 47;
    if(!a.saveCollection("",{},"Remote",{QUrl("https://example.org/image.png")},{}).isEmpty()||
        !a.saveCollection("",{},"Missing set",{image},{"unknown"}).isEmpty()||
        !a.saveCollection("",{}," ",{image},{}).isEmpty())return 48;
    if(a.saveCollection(collection,savedCollection,"Renamed",{other},{collectionSet})!=collection)return 49;
    if(!b.saveCollection(collection,savedCollection,"Stale",{image},{}).isEmpty()||
        b.removeCollection(collection,savedCollection))return 50;
    if(!a.removeSet(collectionSet)||!b.reload())return 51;
    const auto cleaned=b.data().value("collections").toMap().value(collection).toMap();
    if(!cleaned.value("sets").toStringList().isEmpty()||cleaned.value("images").toStringList().size()!=1)return 52;
    if(!b.removeCollection(collection,cleaned)||!a.reload()||
        a.data().value("collections").toMap().contains(collection)||
        a.data().value("collections").toMap().size()!=1)return 53;
    const auto localCollection=a.saveCollection("",{},"Playback",{image,other},{});
    if(localCollection.isEmpty()||!a.setDisplayCollection(d1,"",localCollection)||!b.reload())return 54;
    if(b.displayCollection(d1,{}).value("id").toString()!=localCollection||
        !b.displayCollection(d1,{}).value("urls").toStringList().isEmpty())return 55;
    QFile fixture(image.toLocalFile());
    if(!fixture.open(QIODevice::WriteOnly)||fixture.write("fixture")<0)return 56;
    fixture.close();
    if(b.displayCollection(d1,{key}).value("urls").toStringList()!=QStringList{key})return 57;
    if(a.setDisplayCollection(d1,"",localCollection)||a.setDisplayCollection("unknown","",localCollection)||
        a.setDisplayCollection(d2,"","unknown"))return 58;
    if(!a.setDisplayCollection(d2,"",localCollection)||!a.setDisplayCollection(d1,localCollection,""))return 59;
    const auto playbackRecord=a.data().value("collections").toMap().value(localCollection).toMap();
    if(!a.removeCollection(localCollection,playbackRecord)||!b.reload()||!b.displayCollection(d2,{}).isEmpty())return 60;
    if(!a.saveFollowWindowDisplay(false)||!b.reload()||b.data().value("followWindowDisplay").toBool())return 61;
    if(!a.saveFollowWindowDisplay(true)||!b.reload()||!b.data().value("followWindowDisplay").toBool())return 62;
    const auto dynamic=a.saveCollectionSources("",{},"Dynamic",{}, {},folders,{});
    if(dynamic.isEmpty()||!a.setDisplayCollection(d1,"",dynamic)||!b.reload())return 63;
    auto pending=b.displayCollection(d1,{});
    if(pending.value("ready").toBool()||pending.value("waiting").toStringList()!=QStringList{dir.path()})return 64;
    QVariantMap readyStatus{{dir.path(),"ready"}},missingStatus{{dir.path(),"unavailable"}};
    auto found=b.displayCollectionWithFolders(d1,{key},{key,key},readyStatus);
    if(!found.value("ready").toBool()||found.value("urls").toStringList()!=QStringList{key}||
        found.value("dynamic").toStringList()!=QStringList{key})return 65;
    if(b.displayCollectionWithFolders(d1,{key},{key},missingStatus).value("ready").toBool())return 66;
    auto dynamicRecord=b.data().value("collections").toMap().value(dynamic).toMap();
    if(a.saveCollectionSources(dynamic,dynamicRecord,"Hybrid",{image},{},folders,{image,image})!=dynamic||!b.reload())return 67;
    auto excluded=b.displayCollectionWithFolders(d1,{key},{key},readyStatus);
    if(!excluded.value("members").toStringList().isEmpty()||!excluded.value("urls").toStringList().isEmpty())return 68;
    if(!a.saveCollectionSources(dynamic,dynamicRecord,"Stale",{}, {},folders,{}).isEmpty())return 69;
    dynamicRecord=b.data().value("collections").toMap().value(dynamic).toMap();
    if(a.saveCollection(dynamic,dynamicRecord,"Hybrid renamed",{image},{})!=dynamic||!b.reload())return 70;
    dynamicRecord=b.data().value("collections").toMap().value(dynamic).toMap();
    if(dynamicRecord.value("folders").toMap()!=folders||dynamicRecord.value("excludedImages").toStringList()!=QStringList{key})return 71;
    if(a.saveCollectionSources(dynamic,dynamicRecord,"Hybrid",{image},{},folders,{})!=dynamic||!b.reload())return 72;
    found=b.displayCollectionWithFolders(d1,{key},{key},readyStatus);
    if(found.value("members").toStringList()!=QStringList{key}||found.value("urls").toStringList()!=QStringList{key})return 73;
    if(!a.saveCollectionSources("",{},"Bad",{}, {},{{"relative",QVariantMap{{"enabled",true},{"recursive",false}}}},{}).isEmpty())return 74;
    if(!a.saveCollectionSources("",{},"Bad exclusion",{}, {},folders,{QUrl("https://example.org/image.png")}).isEmpty())return 75;
    QFile secondFixture(other.toLocalFile());
    if(!secondFixture.open(QIODevice::WriteOnly)||secondFixture.write("fixture")<0)return 76;
    secondFixture.close();
    const QVariantMap firstDraft{{"name","Batch one"},{"members",QVariantMap{{d1,image},{d2,other}}}};
    const QVariantMap secondDraft{{"name","Batch two"},{"members",QVariantMap{{d1,other},{d2,image}}}};
    const auto beforeBatch=a.data().value("sets").toMap().size();
    if(!a.saveCompanionBatch({firstDraft,firstDraft},dynamic).isEmpty()||!a.reload()||
        a.data().value("sets").toMap().size()!=beforeBatch)return 77;
    const auto created=a.saveCompanionBatch({firstDraft,secondDraft},dynamic);
    if(created.size()!=2||!b.reload()||b.data().value("sets").toMap().size()!=beforeBatch+2)return 78;
    const auto destination=b.data().value("collections").toMap().value(dynamic).toMap();
    if(destination.value("sets").toStringList()!=created||destination.value("folders").toMap()!=folders)return 79;
    if(!a.saveCompanionBatch({firstDraft},"").isEmpty()||
        !a.saveCompanionBatch({secondDraft},"missing").isEmpty())return 80;
    const QVariantMap missingDraft{{"name","Missing"},{"members",QVariantMap{{d1,image},{d2,QUrl::fromLocalFile(dir.filePath("missing.png"))}}}};
    if(!a.saveCompanionBatch({missingDraft},"").isEmpty()||!a.reload()||
        a.data().value("sets").toMap().size()!=beforeBatch+2)return 81;
    // Wizard setup edits are one transaction: failed validation never saves
    // an earlier rename, and unrelated writes survive a successful commit.
    if(!a.reload())return 82;
    const auto setupSnapshot=a.data();
    const QVariantMap setupFolders{{dir.path(),QVariantMap{{"enabled",true},{"recursive",false}}}};
    auto catalogueBytes=[&](){
        QFile f(path);if(!f.open(QIODevice::ReadOnly))return QByteArray{};
        return f.readAll();
    };
    const auto setupBefore=catalogueBytes();
    if(setupBefore.isEmpty()||
        a.saveSetupEdits(setupSnapshot,{{d1,"Wizard name"}},true,
            {{"relative",QVariantMap{{"enabled",true},{"recursive",true}}}})||
        catalogueBytes()!=setupBefore)return 83;
    if(a.saveSetupEdits(setupSnapshot,{{"unknown","Bad"}},true,setupFolders)||
        catalogueBytes()!=setupBefore)return 84;
    if(!b.saveFollowWindowDisplay(false)||
        !a.saveSetupEdits(setupSnapshot,{{d1,"Wizard name"}},true,setupFolders)||
        !b.reload())return 85;
    const auto setupAfter=b.data();
    if(setupAfter.value("displays").toMap().value(d1).toMap().value("label").toString()!="Wizard name"||
        setupAfter.value("libraryFolders").toMap()!=setupFolders||
        setupAfter.value("followWindowDisplay").toBool()||
        setupAfter.value("sets")!=setupSnapshot.value("sets")||
        setupAfter.value("assignments")!=setupSnapshot.value("assignments")||
        setupAfter.value("collections")!=setupSnapshot.value("collections")||
        setupAfter.value("setupCompleted")!=setupSnapshot.value("setupCompleted"))return 86;
    const auto afterBytes=catalogueBytes();
    if(a.saveSetupEdits(setupSnapshot,{{d1,"Stale"}},false,{})||
        a.saveSetupEdits(setupAfter,{},false,{})||catalogueBytes()!=afterBytes)return 87;
    // A fresh legacy catalogue must stay in legacy mode on rename-only edits;
    // an explicit empty folder map switches to managed mode.
    const QString legacyPath=dir.filePath("wizard-legacy.json");
    WallpaperCatalogue legacy(legacyPath),legacyWriter(legacyPath);
    const auto legacyId=legacy.createDisplay("Legacy","DP-1","legacy");
    if(legacyId.isEmpty()||!legacy.saveSetupEdits(legacy.data(),{{legacyId,"Renamed"}},false,{})||
        legacy.data().contains("libraryFolders"))return 88;
    const auto legacySnapshot=legacy.data();
    if(!legacyWriter.saveLibraryFolders(false,{},{})||
        legacy.saveSetupEdits(legacySnapshot,{{legacyId,"Stale"}},false,{})||
        !legacy.reload()||!legacy.data().contains("libraryFolders"))return 89;
    // New registration fixtures: serial identity and explicitly confirmed port.
    const QVariantMap serialScreen{{"connector","DP-8"},{"manufacturer","Vendor"},{"model","Wide"},
        {"hardwareKey",DisplayIdentity::hardwareKey("Vendor","Wide","XYZ8")}};
    const QVariantMap portScreen{{"connector","HDMI-8"},{"manufacturer","Vendor"},{"model","Normal"},{"hardwareKey",""}};
    QVariantMap serialDraft=serialScreen;
    serialDraft.insert("label","New wide");serialDraft.insert("bindToPort",false);serialDraft.insert("portKey","");
    QVariantMap portDraft=portScreen;
    portDraft.insert("label","New normal");portDraft.insert("bindToPort",true);
    portDraft.insert("portKey",DisplayIdentity::portKey("HDMI-8","Vendor","Normal"));
    const QVariantList liveScreens{serialScreen,portScreen};
    const auto registrationSnapshot=a.data();
    const auto registrationBytes=catalogueBytes();
    auto rejected=[&](const QVariantList &drafts,const QVariantList &live){
        const auto result=a.saveSetupTransaction(registrationSnapshot,{{d1,"Must not save"}},true,
            setupFolders,drafts,live);
        return !result.value("ok").toBool()&&!result.contains("displayIds")&&catalogueBytes()==registrationBytes;
    };
    auto changedScreen=serialScreen;changedScreen.insert("hardwareKey","changed");
    auto missingConsent=portDraft;missingConsent.insert("bindToPort",false);
    auto movedPort=portScreen;movedPort.insert("connector","HDMI-9");
    auto sameConnector=serialScreen;sameConnector.insert("connector","DP-3");
    auto oldConnector=serialDraft;oldConnector.insert("connector","DP-3");
    if(!rejected({serialDraft,portDraft},{serialScreen,movedPort})||
        !rejected({serialDraft},{changedScreen})||
        !rejected({serialDraft},{serialScreen,serialScreen})||
        !rejected({serialDraft,serialDraft},liveScreens)||
        !rejected({missingConsent},liveScreens)||
        !rejected({oldConnector},{sameConnector}))return 90;
    const auto registrationResult=a.saveSetupTransaction(registrationSnapshot,{},false,{},
        {serialDraft,portDraft},liveScreens);
    const auto mapped=registrationResult.value("displayIds").toMap();
    const auto serialId=mapped.value("draft:DP-8").toString(),portId=mapped.value("draft:HDMI-8").toString();
    if(!registrationResult.value("ok").toBool()||mapped.size()!=2||serialId.isEmpty()||
        portId.isEmpty()||serialId==portId||!b.reload())return 91;
    const auto registeredAfter=b.data().value("displays").toMap();
    if(registeredAfter.size()!=registrationSnapshot.value("displays").toMap().size()+2||
        registeredAfter.value(serialId).toMap().value("hardwareKey")!=serialScreen.value("hardwareKey")||
        registeredAfter.value(portId).toMap().value("portKey")!=portDraft.value("portKey")||
        registeredAfter.value(d1)!=registrationSnapshot.value("displays").toMap().value(d1)||
        b.data().value("assignments")!=registrationSnapshot.value("assignments"))return 92;
    const auto committedBytes=catalogueBytes();
    if(a.saveSetupTransaction(registrationSnapshot,{},false,{}, {serialDraft},liveScreens).value("ok").toBool()||
        a.saveSetupTransaction(a.data(),{},false,{}, {serialDraft},liveScreens).value("ok").toBool()||
        catalogueBytes()!=committedBytes)return 93;
    // A companion set can refer to a display registered in the same commit.
    // Failures after staging a registration or a valid set must save nothing.
    const QVariantMap thirdScreen{{"connector","DP-10"},{"manufacturer","Vendor"},{"model","Third"},
        {"hardwareKey",DisplayIdentity::hardwareKey("Vendor","Third","XYZ10")}};
    QVariantMap thirdDraft=thirdScreen;
    thirdDraft.insert("label","New third");thirdDraft.insert("bindToPort",false);thirdDraft.insert("portKey","");
    const QVariantList threeScreens{serialScreen,portScreen,thirdScreen};
    const auto companionSnapshot=a.data();
    const auto companionBytes=catalogueBytes();
    const QVariantMap wizardSet{{"name","Wizard pair"},{"members",QVariantMap{{serialId,image},{"draft:DP-10",other}}}};
    const QVariantMap badSet{{"name","Unreadable"},{"members",QVariantMap{{serialId,image},{"draft:DP-10",QUrl::fromLocalFile(dir.filePath("missing.png"))}}}};
    const QVariantMap duplicateImages{{"name","Duplicate image"},{"members",QVariantMap{{serialId,image},{"draft:DP-10",image}}}};
    const QVariantMap unknownMember{{"name","Unknown"},{"members",QVariantMap{{serialId,image},{"draft:DP-99",other}}}};
    auto rejectCompanions=[&](const QVariantList &sets,const QVariantList &live){
        const auto result=a.saveSetupTransaction(companionSnapshot,{{d1,"Do not save"}},true,
            folders,{thirdDraft},live,sets);
        return !result.value("ok").toBool()&&!result.contains("displayIds")&&
            !result.contains("setIds")&&catalogueBytes()==companionBytes;
    };
    if(!rejectCompanions({wizardSet,badSet},threeScreens)||
        !rejectCompanions({wizardSet,wizardSet},threeScreens)||
        !rejectCompanions({duplicateImages},threeScreens)||
        !rejectCompanions({unknownMember},threeScreens)||
        !rejectCompanions({wizardSet},{portScreen,thirdScreen})||
        !rejectCompanions({wizardSet},{serialScreen,serialScreen,thirdScreen}))return 94;
    const auto wizardResult=a.saveSetupTransaction(companionSnapshot,{{d1,"Wizard final"}},true,
        folders,{thirdDraft},threeScreens,{wizardSet});
    const auto newId=wizardResult.value("displayIds").toMap().value("draft:DP-10").toString();
    const auto newSets=wizardResult.value("setIds").toStringList();
    if(!wizardResult.value("ok").toBool()||newId.isEmpty()||newSets.size()!=1||!b.reload())return 95;
    const auto finalSetup=b.data();
    const auto newMembers=finalSetup.value("sets").toMap().value(newSets.first()).toMap().value("members").toMap();
    if(newMembers.size()!=2||newMembers.value(serialId).toString()!=key||
        newMembers.value(newId).toString()!=other.toString(QUrl::FullyEncoded)||
        finalSetup.value("displays").toMap().value(d1).toMap().value("label").toString()!="Wizard final"||
        finalSetup.value("libraryFolders").toMap()!=folders||
        finalSetup.value("sets").toMap().size()!=companionSnapshot.value("sets").toMap().size()+1||
        finalSetup.value("assignments")!=companionSnapshot.value("assignments")||
        finalSetup.value("collections")!=companionSnapshot.value("collections")||
        finalSetup.value("rotationGroups")!=companionSnapshot.value("rotationGroups"))return 96;
    const QVariantMap existingPair{{"name","Existing pair"},{"members",QVariantMap{{serialId,image},{newId,other}}}};
    const QVariantMap alternativePair{{"name","Alternative"},{"members",QVariantMap{{serialId,other},{newId,image}}}};
    if(a.saveSetupTransaction(finalSetup,{},false,{}, {},threeScreens,{existingPair}).value("ok").toBool())return 97;
    if(!b.assign(other,{serialId}))return 98;
    const auto afterAssignment=catalogueBytes();
    if(a.saveSetupTransaction(finalSetup,{},false,{}, {},threeScreens,{alternativePair}).value("ok").toBool()||
        catalogueBytes()!=afterAssignment||!a.reload())return 99;
    const auto beforeSetConflict=a.data();
    if(b.saveSet("","Concurrent",{{serialId,image},{portId,other}}).isEmpty())return 100;
    const auto afterSetConflict=catalogueBytes();
    if(a.saveSetupTransaction(beforeSetConflict,{},false,{}, {},threeScreens,{alternativePair}).value("ok").toBool()||
        catalogueBytes()!=afterSetConflict||!a.reload())return 101;
    const auto setsOnly=a.saveSetupTransaction(a.data(),{},false,{}, {},threeScreens,{alternativePair});
    if(!setsOnly.value("ok").toBool()||setsOnly.value("setIds").toStringList().size()!=1||
        !setsOnly.value("displayIds").toMap().isEmpty())return 102;
    // Optional sequence preferences are independent of membership and survive
    // legacy saves, restart, unavailable files, and optimistic conflicts.
    const auto savedId=setsOnly.value("setIds").toStringList().first();
    const auto missing=QUrl::fromLocalFile(dir.filePath("temporarily missing.png"));
    const auto missingKey=missing.toString(QUrl::FullyEncoded);
    const auto sequenceId=a.saveCollectionOrdered("",{},"Sequence",{image,other},{savedId},folders,{},
        "custom",{other,image,other,missing},{savedId,savedId});
    if(sequenceId.isEmpty()||!b.reload())return 103;
    auto sequence=b.data().value("collections").toMap().value(sequenceId).toMap();
    const QVariantList ordered{other.toString(QUrl::FullyEncoded),key,missingKey};
    if(sequence.value("orderMode").toString()!="custom"||sequence.value("imageOrder").toList()!=ordered||
        sequence.value("setOrder").toList()!=QVariantList{savedId})return 104;
    if(a.saveCollection(sequenceId,sequence,"Sequence renamed",{image,other},{savedId})!=sequenceId||!b.reload())return 105;
    const auto renamed=b.data().value("collections").toMap().value(sequenceId).toMap();
    if(renamed.value("imageOrder").toList()!=ordered||renamed.value("orderMode").toString()!="custom")return 106;
    const auto beforeRejectedSequence=catalogueBytes();
    if(!a.saveCollectionOrdered(sequenceId,sequence,"Stale",{image},{},folders,{},"filename",{image},{}).isEmpty()||
        !a.saveCollectionOrdered(sequenceId,renamed,"Bad mode",{image},{},folders,{},"invalid",{image},{}).isEmpty()||
        !a.saveCollectionOrdered(sequenceId,renamed,"Bad URL",{image},{},folders,{},"custom",{QUrl("https://example.org/a.png")},{}).isEmpty()||
        catalogueBytes()!=beforeRejectedSequence)return 107;
    if(!a.removeSet(savedId)||!b.reload())return 108;
    const auto afterRemoval=b.data().value("collections").toMap().value(sequenceId).toMap();
    if(afterRemoval.contains("setOrder")||!afterRemoval.value("sets").toList().isEmpty()||
        afterRemoval.value("imageOrder").toList()!=ordered)return 109;
    if(a.saveCollectionOrdered(sequenceId,afterRemoval,"Manual",{image},{},{},{},"filename",{other,image,missing},{})!=sequenceId||!b.reload())return 110;
    WallpaperCatalogue reopened(path);
    const auto finalSequence=reopened.data().value("collections").toMap().value(sequenceId).toMap();
    if(!reopened.error().isEmpty()||finalSequence.value("imageOrder").toList()!=QVariantList{key}||
        finalSequence.value("orderMode").toString()!="filename")return 111;
    // Publication exposes mode and maps canonical saved sequence identities
    // to the exact eligible URL spellings without mutating the catalogue.
    WallpaperCatalogue sequenceStore(dir.filePath("sequence-library.json"));
    const auto orderedDisplay=sequenceStore.createDisplay("Sequence display","DP-20","sequence-fixture");
    const auto orderedCollection=sequenceStore.saveCollectionOrdered("",{},"Playback order",{image,other,missing},{},{},{},
        "custom",{other,missing,image},{});
    if(orderedDisplay.isEmpty()||orderedCollection.isEmpty()||
        !sequenceStore.setDisplayCollection(orderedDisplay,"",orderedCollection))return 112;
    const auto prettyImage=image.toString();
    const auto otherKey=other.toString(QUrl::FullyEncoded);
    const auto stateOrder=sequenceStore.displayCollection(orderedDisplay,{prettyImage,otherKey});
    if(stateOrder.value("orderMode").toString()!="custom"||
        stateOrder.value("imageOrder").toStringList()!=QStringList{otherKey,prettyImage})return 113;
    const auto unchangedOrder=sequenceStore.data().value("collections").toMap().value(orderedCollection).toMap();
    if(unchangedOrder.value("imageOrder").toStringList()!=QStringList{otherKey,missingKey,key})return 114;
    if(sequenceStore.saveCollectionOrdered(orderedCollection,unchangedOrder,"Filename",{image,other,missing},{},{},{},
        "filename",{other,missing,image},{})!=orderedCollection||
        sequenceStore.displayCollection(orderedDisplay,{}).value("orderMode").toString()!="filename")return 115;
    // Matrix transactions use an isolated catalogue and real readable fixture files.
    WallpaperCatalogue matrix(dir.filePath("matrix-library.json")), matrixPeer(dir.filePath("matrix-library.json"));
    const auto m1=matrix.createDisplay("Left","DP-1","matrix-left");
    const auto m2=matrix.createDisplay("Right","DP-2","matrix-right");
    const auto m3=matrix.createDisplay("Extra","DP-3","matrix-extra");
    const auto ma=QUrl::fromLocalFile(dir.filePath("matrix-a.png"));
    const auto mb=QUrl::fromLocalFile(dir.filePath("matrix-b.png"));
    const auto mc=QUrl::fromLocalFile(dir.filePath("matrix-c.png"));
    for(const auto &url:{ma,mb,mc}){
        QFile f(url.toLocalFile());if(!f.open(QIODevice::WriteOnly)||f.write("fixture")!=7)return 116;
    }
    auto matrixRow=[](const QString &id,const QString &name,const QVariantMap &members){
        return QVariantMap{{"id",id},{"name",name},{"members",members}};
    };
    const QVariantMap pairA{{m1,ma},{m2,mb}}, pairB{{m1,mb},{m2,mc}};
    const auto matrixId=matrix.saveMonitorMatrix("",{} ,{},"Matrix",{m1,m2},
        {matrixRow("","Opening",pairA),matrixRow("","Closing",pairB)},"custom");
    if(matrixId.isEmpty()||!matrixPeer.reload())return 117;
    auto matrixRecord=[&](){return matrix.data().value("collections").toMap().value(matrixId).toMap();};
    auto matrixRows=[&](){return matrix.data().value("sets").toMap();};
    const auto firstRecord=matrixRecord(),firstRows=matrixRows();
    const auto ids=firstRecord.value("sets").toStringList();
    if(ids.size()!=2||firstRecord.value("setOrder").toStringList()!=ids||
        firstRecord.value("orderMode").toString()!="custom"||firstRows.size()!=2)return 118;
    // Add independent membership to this hybrid record; matrix save must preserve it.
    if(matrix.saveCollectionOrdered(matrixId,firstRecord,"Matrix",{ma},ids,folders,{},"custom",{ma}, {ids[0],ids[1]})!=matrixId)return 119;
    const auto hybrid=matrixRecord();
    const auto reversed=QVariantList{matrixRow(ids[1],"Closing",pairB),matrixRow(ids[0],"Opening",pairA)};
    if(matrix.saveMonitorMatrix(matrixId,hybrid,firstRows,"Matrix",{m1,m2},reversed,"custom")!=matrixId)return 120;
    const auto reordered=matrixRecord();
    const QStringList reverseIds{ids[1],ids[0]};
    if(reordered.value("setOrder").toStringList()!=reverseIds||matrixRows()!=firstRows||
        reordered.value("images")!=hybrid.value("images")||reordered.value("folders")!=hybrid.value("folders")||
        reordered.value("imageOrder")!=hybrid.value("imageOrder"))return 121;
    auto matrixRejected=[&](const QVariantMap &expected,const QVariantMap &snap,const QVariantList &drafts,const QStringList &cols){
        const auto before=matrix.data();
        if(!matrix.saveMonitorMatrix(matrixId,expected,snap,"Matrix",cols,drafts,"custom").isEmpty()||
            !matrix.reload()||matrix.data()!=before)return false;
        return true;
    };
    if(!matrixRejected(hybrid,firstRows,reversed,{m1,m2})||
        !matrixRejected(reordered,firstRows,{matrixRow("","Valid",pairA),matrixRow("","Incomplete",{{m1,ma}})},{m1,m2})||
        !matrixRejected(reordered,firstRows,{matrixRow("","Duplicate",{{m1,ma},{m2,ma}})},{m1,m2})||
        !matrixRejected(reordered,firstRows,reversed,{m1,m1})||
        !matrixRejected(reordered,firstRows,reversed,{m1,"unknown"}))return 122;
    const auto shared=matrix.saveCollection("",{},"Shared",{}, {ids[0]});
    if(shared.isEmpty()||!matrixRejected(reordered,firstRows,{matrixRow(ids[0],"Edited shared",pairB)},{m1,m2}))return 123;
    // An unchanged legacy row can be retained even when the selected column layout differs.
    if(matrix.saveMonitorMatrix(matrixId,reordered,firstRows,"Matrix",{m1,m2,m3},reversed,"custom")!=matrixId||
        matrixRows()!=firstRows)return 124;
    // An unshared row can change in place; a stale competing edit is matrixRejected.
    const auto beforeEdit=matrixRecord();
    if(matrix.saveMonitorMatrix(matrixId,beforeEdit,firstRows,"Matrix",{m1,m2},
        {matrixRow(ids[1],"Updated",pairB),matrixRow(ids[0],"Opening",pairA)},"custom")!=matrixId||
        matrixRows().value(ids[1]).toMap().value("name").toString()!="Updated")return 125;
    if(!matrixRejected(matrixRecord(),firstRows,reversed,{m1,m2}))return 126;
    // Remove unshared collection-owned rows, and protect a running group from an empty pool.
    if(!matrix.setDisplayCollection(m1,"",matrixId)||!matrix.setDisplayCollection(m2,"",matrixId))return 129;
    const auto group=matrix.startSynchronisedPlayback({m1,m2},matrixId,5);
    if(group.isEmpty()||!matrixRejected(matrixRecord(),matrixRows(),{},{m1,m2}))return 127;
    const auto beforeDetach=matrix.data();
    if(matrix.saveMonitorMatrix(matrixId,matrixRecord(),matrixRows(),"Matrix",{m1,m2},
        {matrixRow(ids[0],"Opening",pairA)},"custom")!=matrixId||!matrixPeer.reload()||
        matrixRows().size()!=1||matrixRows().contains(ids[1])||matrix.data().value("rotationGroups")!=beforeDetach.value("rotationGroups")||
        matrixPeer.data()!=matrix.data())return 128;
    // Renaming an active arrangement must preserve every other catalogue field.
    const auto beforeRename=matrix.data();
    auto renameGroups=beforeRename.value("rotationGroups").toMap();
    auto renameRecord=renameGroups.value(group).toMap();
    const auto oldName=renameRecord.value("name").toString();
    if(!matrix.renameArrangement(group,oldName,"Dual Monitor")||!matrixPeer.reload())return 301;
    renameRecord.insert("name","Dual Monitor");
    renameGroups.insert(group,renameRecord);
    auto expectedRename=beforeRename;
    expectedRename.insert("rotationGroups",renameGroups);
    if(matrix.data()!=expectedRename||matrixPeer.data()!=expectedRename)return 302;
    if(matrix.renameArrangement(group,oldName,"Stale name")||
       matrix.renameArrangement(group,"Dual Monitor","  ")||
       matrix.renameArrangement("missing","Dual Monitor","Unknown")||
       !matrix.reload()||matrix.data()!=expectedRename)return 303;
    // Expert controls are only a presentation preference, never a playback mutation.
    const auto beforeExpert=matrix.data();
    if(beforeExpert.value("expertControls",false).toBool())return 304;
    auto expectedExpert=beforeExpert;
    expectedExpert.insert("expertControls",true);
    if(!matrix.saveExpertControls(true)||!matrixPeer.reload()||
       matrixPeer.data()!=expectedExpert||matrix.data()!=expectedExpert)return 305;
    expectedExpert.insert("expertControls",false);
    if(!matrix.saveExpertControls(false)||!matrixPeer.reload()||
       matrixPeer.data()!=expectedExpert||matrix.data()!=expectedExpert)return 306;
    const auto syncBefore=matrix.data();
    auto expectedSync=syncBefore.value("rotationGroups").toMap().value(group).toMap();
    auto staleSync=expectedSync;
    staleSync.insert("seconds",40);
    if(matrix.setDisplayCollection(m2,matrixId,matrixId)||
       matrix.applyDisplayCollection(m2,matrixId,matrixId,group,staleSync)||
       matrix.applyDisplayCollection(m2,"",matrixId,group,expectedSync)||
       matrix.applyDisplayCollection(m3,"",matrixId,group,expectedSync)||
       matrix.applyDisplayCollection(m2,matrixId,shared,group,expectedSync)||
       !matrixPeer.reload()||matrixPeer.data()!=syncBefore)return 130;
    // The independent binding already exists, but synchronisation overrides it.
    if(!matrix.applyDisplayCollection(m2,matrixId,matrixId,group,expectedSync)||!matrixPeer.reload())return 131;
    expectedSync.insert("enabled",false);
    if(matrixPeer.data().value("rotationGroups").toMap().value(group).toMap()!=expectedSync||
       matrixPeer.data().value("displayCollections")!=syncBefore.value("displayCollections"))return 132;
    const auto solo=matrix.saveCollection("",{},"Solo",{mb},{});
    if(solo.isEmpty()||!matrix.setRotationGroupEnabled(group,expectedSync,true))return 133;
    expectedSync.insert("enabled",true);
    if(!matrix.applyDisplayCollection(m2,matrixId,solo,group,expectedSync)||!matrixPeer.reload())return 134;
    const auto soloBindings=matrixPeer.data().value("displayCollections").toMap();
    if(soloBindings.value(m1).toString()!=matrixId||soloBindings.value(m2).toString()!=solo)return 135;
    // Stopped arrangements still reference their set. A stale confirmation
    // must never detach a newly active group or clear a new display binding.
    const auto beforeDelete=matrix.data();
    const auto deleteRecord=matrixRecord();
    expectedSync.insert("enabled",false);
    if(matrix.removeCollection(matrixId,deleteRecord)||
       matrix.removeReviewedCollection(matrixId,deleteRecord,{}, {m1})||
       matrix.removeReviewedCollection(matrixId,deleteRecord,{{group,expectedSync}}, {})||
       !matrixPeer.reload()||matrixPeer.data()!=beforeDelete)return 136;
    if(!matrixPeer.setRotationGroupEnabled(group,expectedSync,true)||
       matrix.removeReviewedCollection(matrixId,deleteRecord,{{group,expectedSync}},{m1}))return 137;
    expectedSync.insert("enabled",true);
    if(!matrixPeer.setRotationGroupEnabled(group,expectedSync,false))return 138;
    expectedSync.insert("enabled",false);
    if(!matrix.removeReviewedCollection(matrixId,deleteRecord,{{group,expectedSync}},{m1})||
       !matrixPeer.reload())return 139;
    expectedSync.remove("collectionId");
    const auto afterDelete=matrixPeer.data();
    if(afterDelete.value("collections").toMap().contains(matrixId)||
       afterDelete.value("rotationGroups").toMap().value(group).toMap()!=expectedSync||
       afterDelete.value("sets")!=beforeDelete.value("sets")||
       afterDelete.value("displayCollections").toMap().contains(m1)||
       afterDelete.value("displayCollections").toMap().value(m2).toString()!=solo)return 140;
    const auto activeGroup=matrix.startSynchronisedPlayback({m1,m2},shared,10);
    const auto activeSource=matrix.data().value("collections").toMap().value(shared).toMap();
    auto activeSnapshot=matrix.data().value("rotationGroups").toMap().value(group).toMap();
    if(activeGroup!=group||!matrix.removeReviewedCollection(shared,activeSource,{{group,activeSnapshot}},{}))return 141;
    activeSnapshot.remove("collectionId");
    if(matrix.data().value("rotationGroups").toMap().value(group).toMap()!=activeSnapshot||
       !matrixRows().isEmpty())return 142;

    // Legacy records have no ownership evidence. Adopt only an explicitly
    // reviewed, unchanged and unreferenced scene, without creating duplicates.
    const auto legacyScene=matrix.saveSet("","Scene 9",pairA);
    const auto standaloneScene=matrix.saveSet("","Standalone",pairB);
    const auto recoverySnapshot=matrixRows();
    auto adoption=matrixRow(legacyScene,"06 - Polyjuice Problems",pairA);
    adoption.insert("adopt",true);
    auto staleAdoption=matrixRow(legacyScene,"Wrong members",pairB);
    staleAdoption.insert("adopt",true);
    if(!matrix.saveMonitorMatrix("",{},recoverySnapshot,"Invalid",{m1,m2},{staleAdoption},"filename").isEmpty()||
       matrixRows()!=recoverySnapshot)return 151;
    const auto legacyOwner=matrix.saveCollection("",{},"Legacy owner",{}, {legacyScene});
    if(legacyOwner.isEmpty()||
       !matrix.saveMonitorMatrix("",{},recoverySnapshot,"Invalid",{m1,m2},{adoption},"filename").isEmpty()||
       matrixRows()!=recoverySnapshot)return 152;
    const auto legacyRecord=matrix.data().value("collections").toMap().value(legacyOwner).toMap();
    if(!matrix.removeCollection(legacyOwner,legacyRecord)||matrixRows()!=recoverySnapshot)return 153;
    const auto recovered=matrix.saveMonitorMatrix("",{},recoverySnapshot,"Recovered",{m1,m2},
        {adoption,matrixRow(standaloneScene,"Standalone",pairB)},"filename");
    const auto recoveryRecord=matrix.data().value("collections").toMap().value(recovered).toMap();
    if(recovered.isEmpty()||matrixRows().size()!=2||
       recoveryRecord.value("sets").toStringList()!=QStringList{legacyScene,standaloneScene}||
       matrixRows().value(legacyScene).toMap().value("name").toString()!="06 - Polyjuice Problems"||
       !matrixRows().value(legacyScene).toMap().value("collectionOwned").toBool()||
       matrixRows().value(standaloneScene)!=recoverySnapshot.value(standaloneScene))return 154;
    if(!matrix.removeCollection(recovered,recoveryRecord)||!matrixPeer.reload()||
       matrixRows().contains(legacyScene)||matrixRows().value(standaloneScene)!=recoverySnapshot.value(standaloneScene)||
       matrixPeer.data()!=matrix.data()||!QFileInfo::exists(ma.toLocalFile())||!QFileInfo::exists(mb.toLocalFile()))return 155;
    // Super Sets have their own IDs and optimistic edits. Saving the profile
    // is independent of the normal collection binding or playback state.
    {
        const auto profilePath=dir.filePath("super-sets.json");
        WallpaperCatalogue profiles(profilePath),peer(profilePath);
        const auto left=profiles.createDisplay("Wide","DP-1","wide");
        const auto right=profiles.createDisplay("Standard","HDMI-1","standard");
        const auto pair=profiles.saveSet("","Pair",{{left,image},{right,other}});
        const auto story=profiles.saveCollection("",{},"Story",{}, {pair});
        const auto soloId=profiles.saveCollection("",{},"Solo",{other},{});
        const auto filler=profiles.saveCollection("",{},"Filler",{image},{});
        if(left.isEmpty()||right.isEmpty()||story.isEmpty()||soloId.isEmpty()||filler.isEmpty())return 230;
        const auto before=profiles.data();
        const QVariantList children{QVariantMap{{"collectionId",soloId},{"kind","single"},{"displayId",right}},
                                    QVariantMap{{"collectionId",story},{"kind","multi"}}};
        QVariantMap draft{{"name","  Mixed rotation  "},{"orderMode","custom"},
            {"members",QStringList{left,right}},{"children",children},
            {"fallbacks",QVariantMap{{left,QVariantMap{{"policy","set"},{"collectionId",filler}}}}}};
        const auto profile=profiles.saveSuperSet("",{},draft);
        if(profile.isEmpty()||!peer.reload())return 231;
        const auto stored=peer.data().value("superSets").toMap().value(profile).toMap();
        if(stored.value("name")!="Mixed rotation"||stored.value("children").toList()!=children)return 232;
        auto unchanged=peer.data();unchanged.remove("superSets");
        if(unchanged!=before)return 233;
        // Reject duplicate child IDs, nested profiles, unknown displays and
        // missing fallback collections without changing the persisted document.
        auto invalid=draft;
        auto duplicate=children;duplicate.append(children.first());invalid.insert("children",duplicate);
        if(!profiles.saveSuperSet("",{},invalid).isEmpty())return 234;
        invalid=draft;invalid.insert("children",QVariantList{QVariantMap{{"collectionId",profile},{"kind","multi"}}});
        if(!profiles.saveSuperSet("",{},invalid).isEmpty())return 235;
        invalid=draft;invalid.insert("members",QStringList{left,"unknown"});
        if(!profiles.saveSuperSet("",{},invalid).isEmpty())return 236;
        invalid=draft;invalid.insert("fallbacks",QVariantMap{{left,QVariantMap{{"policy","set"},{"collectionId","missing"}}}});
        if(!profiles.saveSuperSet("",{},invalid).isEmpty())return 237;
        invalid=draft;invalid.insert("orderMode","random");
        if(!profiles.saveSuperSet("",{},invalid).isEmpty()||!profiles.reload()||profiles.data()!=peer.data())return 238;
        // Archive validator rejects malformed optional profiles as well.
        auto corruptProfile=QJsonObject::fromVariantMap(profiles.data());
        corruptProfile.insert("superSets",QJsonObject{{profile,QJsonObject::fromVariantMap(invalid)}});
        if(WallpaperCatalogue::validateDocument(corruptProfile))return 239;
        // A referenced child or fallback cannot silently disappear, even via
        // the reviewed delete API. Editing the referenced child is allowed.
        const auto rows=profiles.data().value("collections").toMap();
        if(profiles.removeCollection(story,rows.value(story).toMap())||
            profiles.removeReviewedCollection(filler,rows.value(filler).toMap(),{},{}))return 240;
        if(profiles.saveCollection(soloId,rows.value(soloId).toMap(),"Renamed Solo",{other},{})!=soloId)return 241;
        auto revised=stored;revised.insert("orderMode","shuffle");
        if(peer.saveSuperSet(profile,stored,revised)!=profile||
            profiles.saveSuperSet(profile,stored,draft)!=""||profiles.removeSuperSet(profile,stored))return 242;
        if(!peer.reload())return 243;
        auto finalRecord=peer.data().value("superSets").toMap().value(profile).toMap();
        auto expectedAfter=peer.data();expectedAfter.remove("superSets");
        if(!peer.removeSuperSet(profile,finalRecord)||!profiles.reload()||profiles.data()!=expectedAfter)return 244;
        if(!profiles.removeCollection(story,profiles.data().value("collections").toMap().value(story).toMap()))return 245;
    }
    QLockFile lock(path+".lock");
    if (!lock.tryLock() || a.setSetupCompleted(false) ||
        a.saveSetupEdits(a.data(),{{d1,"Locked"}},false,{})) return 18;
    lock.unlock();
    auto corrupt=[&](const QByteArray &bytes) {
        QFile f(path);
        if (!f.open(QIODevice::WriteOnly|QIODevice::Truncate)) return false;
        if (f.write(bytes)!=bytes.size()) return false;
        f.close();
        if (a.reload() || a.setSetupCompleted(false)) return false;
        if (!f.open(QIODevice::ReadOnly)) return false;
        return f.readAll()==bytes;
    };
    if (!corrupt("{broken") || !corrupt("{\"schemaVersion\":99}")) return 19;
    qInfo()<<"Wallpaper catalogue checks passed";
    return 0;
}
