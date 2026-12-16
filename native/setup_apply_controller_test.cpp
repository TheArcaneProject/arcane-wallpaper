#include "setupapplycontroller.h"
#include <QCoreApplication>
#include <QTemporaryDir>
#include <QEventLoop>
#include <QTimer>
#include <QDebug>

int main(int argc,char **argv){
    QCoreApplication app(argc,argv);
    QTemporaryDir dir;
    if(!dir.isValid())return 1;
    const auto path=dir.filePath("catalogue.json");
    const auto folder=dir.filePath("wallpapers");
    if(!QDir().mkpath(folder))return 2;
    auto fixture=[&](const QString &name){
        QFile file(QDir(folder).filePath(name));
        if(!file.open(QIODevice::WriteOnly)||file.write("fixture")!=7)return QUrl{};
        return QUrl::fromLocalFile(file.fileName());
    };
    const auto image=fixture("A space.png"),other=fixture("B.png");
    if(image.isEmpty()||other.isEmpty())return 3;
    WallpaperCatalogue catalogue(path);
    const auto hw=DisplayIdentity::hardwareKey("Vendor","Wide","ABC");
    const auto id=catalogue.createDisplay("Original","DP-1",hw);
    if(id.isEmpty())return 4;
    const QVariantMap first{{"connector","DP-1"},{"manufacturer","Vendor"},{"model","Wide"},{"hardwareKey",hw}};
    const QVariantMap second{{"connector","DP-2"},{"manufacturer","Vendor"},{"model","Normal"},
        {"hardwareKey",DisplayIdentity::hardwareKey("Vendor","Normal","DEF")}};
    QVariantList screens{first,second};
    int reads=0;
    SetupApplyController controller(path,[&]{++reads;return screens;});
    auto bytes=[&]{QFile f(path);return f.open(QIODevice::ReadOnly)?f.readAll():QByteArray{};};
    SetupApplyController::Request request;
    request.expected=catalogue.data();
    request.names={{id,"Renamed"}};
    request.changeFolders=true;
    request.folders={{folder,QVariantMap{{"enabled",true},{"recursive",true}}}};
    request.reviewedFiles={image.toString(QUrl::FullyEncoded),other.toString()};
    QVariantMap registration=second;
    registration.insert("label","Second");registration.insert("bindToPort",false);registration.insert("portKey","");
    request.registrations={registration};
    request.companions={QVariantMap{{"name","Pair"},{"draftKey","draft-scene:pair"},{"members",QVariantMap{{id,image},{"draft:DP-2",other}}}}};
    request.collections={
        QVariantMap{{"draftKey","draft-set:1"},{"name","Linked pair"},{"sceneRefs",QVariantList{"draft-scene:pair"}},
            {"folder",folder},{"tags",QVariantMap{{id,"21x9"},{"draft:DP-2","16x9"}}},
            {"seen",QVariantList{image,other}}},
        QVariantMap{{"draftKey","draft-set:2"},{"name","Solo pool"},{"images",QVariantList{image}},{"orderMode","filename"}},
        QVariantMap{{"draftKey","draft-set:single"},{"name","All wallpapers"},{"folders",request.folders},{"orderMode","filename"}}
    };
    auto run=[&](const SetupApplyController::Request &r,bool cancel=false){
        QVariantMap result;
        QEventLoop loop;
        QTimer watchdog;watchdog.setSingleShot(true);
        QObject::connect(&watchdog,&QTimer::timeout,&loop,&QEventLoop::quit);
        const auto connection=QObject::connect(&controller,&SetupApplyController::finished,&loop,
            [&](const QVariantMap &value){result=value;loop.quit();});
        if(!controller.start(r)||controller.start(r)){QObject::disconnect(connection);return QVariantMap{};}
        if(cancel)controller.cancel();
        watchdog.start(8000);loop.exec();QObject::disconnect(connection);
        return result;
    };
    const auto before=bytes();
    auto fails=[&](const SetupApplyController::Request &r,bool cancel=false){
        const auto result=run(r,cancel);
        return result.contains("ok")&&!result.value("ok").toBool()&&!result.contains("displayIds")&&
            !controller.busy()&&bytes()==before;
    };
    if(!fails(request,true)||reads!=0)return 5;
    auto changed=request;changed.reviewedFiles.removeLast();
    if(!fails(changed)||reads!=0)return 6;
    changed=request;changed.folders.insert(dir.filePath("missing"),QVariantMap{{"enabled",true},{"recursive",true}});
    if(!fails(changed)||reads!=0)return 7;
    changed=request;
    changed.companions={QVariantMap{{"name","Outside"},{"members",QVariantMap{{id,image},{"draft:DP-2",QUrl::fromLocalFile(dir.filePath("outside.png"))}}}}};
    if(!fails(changed)||reads!=0)return 8;
    screens={second};
    if(!fails(request)||reads!=1)return 9;
    screens={first,second};
    auto stale=request;stale.expected.insert("displays",QVariantMap{});
    if(!fails(stale)||reads!=2)return 10;
    // A UI review must be approved synchronously after the rescan; a
    // delayed approval, denial, or cancellation cannot write the catalogue.
    const QVariantMap plan{{"expected",request.expected},{"names",request.names},{"folders",request.folders},
        {"changeFolders",request.changeFolders},{"registrations",request.registrations},
        {"companions",request.companions},{"collections",request.collections},{"reviewedFiles",request.reviewedFiles}};
    auto runReviewed=[&](int mode,const QVariantMap &review){
        QVariantMap result;
        QEventLoop loop;
        QTimer watchdog;watchdog.setSingleShot(true);
        QObject::connect(&watchdog,&QTimer::timeout,&loop,&QEventLoop::quit);
        const auto done=QObject::connect(&controller,&SetupApplyController::finished,&loop,
            [&](const QVariantMap &value){result=value;loop.quit();});
        const auto prepared=QObject::connect(&controller,&SetupApplyController::prepared,&loop,[&]{
            if(mode!=0)controller.approvePrepared();
            if(mode==2)controller.cancel();
        });
        if(controller.approvePrepared()||!controller.prepareReview(review)||controller.approvePrepared()){
            QObject::disconnect(done);QObject::disconnect(prepared);return QVariantMap{};
        }
        watchdog.start(8000);loop.exec();QObject::disconnect(done);QObject::disconnect(prepared);
        return result;
    };
    const auto denied=runReviewed(0,plan);
    if(!denied.contains("ok")||denied.value("ok").toBool()||bytes()!=before||reads!=2||
        controller.approvePrepared())return 13;
    const auto cancelled=runReviewed(2,plan);
    if(!cancelled.contains("ok")||cancelled.value("ok").toBool()||bytes()!=before||reads!=2)return 14;
    auto missingRef=plan;
    auto invalid=request.collections;
    auto invalidRow=invalid.first().toMap();
    invalidRow.insert("sceneRefs",QVariantList{"draft-scene:unknown"});
    invalid[0]=invalidRow;missingRef.insert("collections",invalid);
    if(runReviewed(1,missingRef).value("ok").toBool()||bytes()!=before)return 18;
    auto missingSeen=plan;
    invalid=request.collections;invalidRow=invalid.first().toMap();
    invalidRow.insert("seen",QVariantList{image});
    invalid[0]=invalidRow;missingSeen.insert("collections",invalid);
    if(runReviewed(1,missingSeen).value("ok").toBool()||bytes()!=before)return 19;
    auto wrongSingleFolder=plan;
    invalid=request.collections;invalidRow=invalid.last().toMap();
    invalidRow.insert("folders",QVariantMap{{dir.filePath("unreviewed"),QVariantMap{{"enabled",true},{"recursive",true}}}});
    invalid[invalid.size()-1]=invalidRow;wrongSingleFolder.insert("collections",invalid);
    if(runReviewed(1,wrongSingleFolder).value("ok").toBool()||bytes()!=before)return 21;
    const auto result=runReviewed(1,plan);
    const auto mapped=result.value("displayIds").toMap().value("draft:DP-2").toString();
    const auto sets=result.value("setIds").toStringList();
    if(!result.value("ok").toBool()||mapped.isEmpty()||sets.size()!=1||reads!=4||!catalogue.reload())return 11;
    const auto saved=catalogue.data();
    if(saved.value("setupCompleted").toBool()||saved.value("libraryFolders").toMap()!=request.folders||
        saved.value("displays").toMap().value(id).toMap().value("label").toString()!="Renamed"||
        saved.value("sets").toMap().value(sets.first()).toMap().value("members").toMap().value(mapped).toString()!=other.toString(QUrl::FullyEncoded))return 12;
    if(!result.value("catalogueSaved").toBool()||result.value("snapshot").toMap()!=saved)return 15;
    const auto setMap=result.value("collectionIds").toMap();
    const auto linked=saved.value("collections").toMap().value(setMap.value("draft-set:1").toString()).toMap();
    const auto solo=saved.value("collections").toMap().value(setMap.value("draft-set:2").toString()).toMap();
    const auto rule=linked.value("monitorFolder").toMap();
    const auto all=saved.value("collections").toMap().value(setMap.value("draft-set:single").toString()).toMap();
    if(all.value("folders").toMap()!=request.folders||all.value("orderMode").toString()!="filename"||
       !all.value("images").toList().isEmpty()||solo.value("orderMode").toString()!="filename")return 22;
    if(setMap.size()!=3||linked.value("sets").toStringList()!=sets||
        rule.value("path").toString()!=folder||rule.value("tags").toMap().value(mapped).toString()!="16x9"||
        rule.value("seen").toList().size()!=2||solo.value("images").toList().size()!=1||
        result.value("sceneIds").toMap().value("draft-scene:pair").toString()!=sets.first())return 20;
    auto noEdits=plan;
    noEdits.insert("expected",saved);noEdits.insert("names",QVariantMap{});
    noEdits.insert("changeFolders",false);noEdits.insert("registrations",QVariantList{});
    noEdits.insert("companions",QVariantList{});noEdits.insert("collections",QVariantList{});
    noEdits.insert("playback",QVariantMap{{"mode","independent"}});
    const auto committed=bytes();
    const auto noWrite=runReviewed(1,noEdits);
    if(!noWrite.value("ok").toBool()||noWrite.value("catalogueSaved").toBool()||
        noWrite.value("snapshot").toMap()!=saved||bytes()!=committed)return 16;
    auto oldNoEdits=noEdits;oldNoEdits.insert("expected",request.expected);
    if(runReviewed(1,oldNoEdits).value("ok").toBool()||bytes()!=committed)return 17;
    qInfo()<<"Setup Apply controller checks passed";
    return 0;
}
