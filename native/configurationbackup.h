#pragma once
#include "wallpapercatalogue.h"
#include "supersetlive.h"
#include <QCryptographicHash>
#include <QDateTime>
#include <QProcess>
#include <QSysInfo>
#include <QStandardPaths>

// Configuration archives contain data only, never images or executable scripts.
// The Plasma portion is restricted to this plugin's containment groups.
namespace ConfigurationArchive {
inline QString machine(){
    return QString::fromLatin1(QCryptographicHash::hash(QSysInfo::machineUniqueId(),QCryptographicHash::Sha256).toHex());
}
inline QString cataloguePath(const QString &root){return QDir(root).filePath("arcane/wallpaper-library.json");}
inline QString plasmaPath(const QString &root){return QDir(root).filePath("plasma-org.kde.plasma.desktop-appletsrc");}
inline QString sessionPath(const QString &root){return cataloguePath(root)+".playback.json";}
inline QString resultPath(const QString &root){return QDir(root).filePath("arcane/last-configuration-restore.json");}
inline const QRegularExpression &groupPattern(){
    static const QRegularExpression pattern(R"(^\[Containments\]\[([0-9]+)\]\[Wallpaper\]\[org\.arcane\.wallpaper\](?:\[[^\[\]\r\n$]+\])*$)");
    return pattern;
}
inline bool readBytes(const QString &path,QByteArray &bytes,QString &error){
    QFile f(path);
    if(!f.open(QIODevice::ReadOnly)){error=f.errorString();return false;}
    if(f.size()>64*1024*1024){error=QObject::tr("Configuration file is too large.");return false;}
    bytes=f.readAll();return true;
}
inline bool writeBytes(const QString &path,const QByteArray &bytes,QString &error){
    if(!QDir().mkpath(QFileInfo(path).absolutePath())){error=QObject::tr("Cannot create configuration directory.");return false;}
    QSaveFile f(path);f.setDirectWriteFallback(false);
    if(!f.open(QIODevice::WriteOnly)){error=f.errorString();return false;}
    if(f.write(bytes)!=bytes.size()){error=f.errorString();f.cancelWriting();return false;}
    if(!f.commit()){error=f.errorString();return false;}
    return true;
}
inline QByteArray json(const QJsonObject &object){return QJsonDocument(object).toJson(QJsonDocument::Indented);}
inline bool readObject(const QString &path,QJsonObject &object,QString &error){
    QByteArray bytes;if(!readBytes(path,bytes,error))return false;
    QJsonParseError parse;const auto doc=QJsonDocument::fromJson(bytes,&parse);
    if(parse.error!=QJsonParseError::NoError||!doc.isObject()){error=QObject::tr("Invalid configuration JSON.");return false;}
    object=doc.object();return true;
}
struct PlasmaParts {
    QByteArray other;
    QJsonObject groups;
    QStringList active;
    QSet<QString> containments;
};
inline PlasmaParts splitPlasma(const QByteArray &bytes){
    PlasmaParts p;QString group,containment;bool arcane=false;
    const QRegularExpression parent(R"(^\[Containments\]\[([0-9]+)\]$)");
    // Keep original line endings, including the non-Arcane configuration.
    int start=0;
    while(start<bytes.size()){
        int end=bytes.indexOf('\n',start);if(end<0)end=bytes.size()-1;
        const auto line=bytes.mid(start,end-start+1);start=end+1;
        const QString clean=QString::fromUtf8(line).trimmed();
        if(clean.startsWith('[')){
            group=clean;arcane=groupPattern().match(group).hasMatch();
            const auto match=parent.match(group);containment=match.hasMatch()?match.captured(1):QString();
            if(!containment.isEmpty())p.containments.insert(containment);
            if(arcane)p.groups.insert(group,QString());
        }else if(!containment.isEmpty()&&clean=="wallpaperplugin=org.arcane.wallpaper"){
            p.active.append(containment);
        }
        if(arcane){
            if(!clean.startsWith('['))p.groups.insert(group,p.groups.value(group).toString()+QString::fromUtf8(line));
        }else p.other.append(line);
    }
    p.active.removeDuplicates();p.active.sort();
    return p;
}
inline bool validSessions(const QJsonValue &value){
    if(value.isNull())return true;
    if(!value.isObject())return false;
    const auto doc=value.toObject();
    if(doc.value("schemaVersion")!=QJsonValue(1)||!doc.value("groups").isObject())return false;
    if(doc.contains("superSet")&&(!doc.value("superSet").isObject()||
        !SuperSetLive::validSession(doc.value("superSet").toObject())))return false;
    const auto groups=doc.value("groups").toObject();
    for(auto it=groups.begin();it!=groups.end();++it){
        if(!it.value().isObject())return false;
        const auto row=it.value().toObject(),state=row.value("state").toObject();
        if(!row.value("members").isArray()||!row.value("collectionId").isString()||!row.value("state").isObject()||
           !state.value("current").isString()||!state.value("paused").isBool())return false;
        for(const auto &member:row.value("members").toArray())if(!member.isString())return false;
        for(const auto &key:{"queue","seen","back","forward"}){
            if(!state.value(key).isArray())return false;
            for(const auto &entry:state.value(key).toArray())if(!entry.isString())return false;
        }
    }
    return true;
}
inline bool validate(const QJsonObject &archive,QString &error){
    auto fail=[&](const QString &message){error=message;return false;};
    if(archive.value("format").toString()!="org.arcane.wallpaper.configuration"||archive.value("version")!=QJsonValue(1))
        return fail(QObject::tr("Unsupported Arcane configuration backup."));
    if(!archive.value("machine").isString()||archive.value("machine").toString()!=machine())
        return fail(QObject::tr("This backup belongs to a different computer. Display migration is not supported."));
    if(!archive.value("created").isString()||!QDateTime::fromString(archive.value("created").toString(),Qt::ISODate).isValid()||
       !archive.value("cataloguePresent").isBool()||!archive.value("catalogue").isObject()||
       !WallpaperCatalogue::validateDocument(archive.value("catalogue").toObject())||
       !validSessions(archive.value("playback")))
        return fail(QObject::tr("Invalid catalogue or playback data. Nothing was changed."));
    if(!archive.value("activeContainments").isArray()||!archive.value("wallpaperGroups").isObject())
        return fail(QObject::tr("Invalid Plasma wallpaper configuration."));
    QSet<QString> active;
    for(const auto &id:archive.value("activeContainments").toArray()){
        if(!id.isString()||!QRegularExpression("^[0-9]+$").match(id.toString()).hasMatch()||active.contains(id.toString()))
            return fail(QObject::tr("Invalid display containment identifier."));
        active.insert(id.toString());
    }
    if(active.isEmpty())return fail(QObject::tr("No Arcane wallpaper containments were found."));
    const auto groups=archive.value("wallpaperGroups").toObject();
    for(auto it=groups.begin();it!=groups.end();++it){
        if(!groupPattern().match(it.key()).hasMatch()||!it.value().isString())
            return fail(QObject::tr("Backup includes a non-Arcane configuration group."));
        const auto body=it.value().toString();
        if(body.contains(QChar(0)))return fail(QObject::tr("Invalid configuration text."));
        for(const auto &line:body.split('\n')){
            const auto trimmed=line.trimmed();
            if(trimmed.startsWith('[')||trimmed.section('=',0,0).contains("[$"))
                return fail(QObject::tr("Unsafe configuration entry in backup."));
        }
    }
    return true;
}
inline bool compatible(const QJsonObject &archive,const PlasmaParts &parts,QString &error){
    QStringList expected;
    for(const auto &id:archive.value("activeContainments").toArray())expected.append(id.toString());
    expected.sort();
    if(expected!=parts.active){error=QObject::tr("The current Plasma wallpaper layout differs from this backup. Restore requires the same Arcane containments.");return false;}
    const auto groups=archive.value("wallpaperGroups").toObject();
    for(auto it=groups.begin();it!=groups.end();++it){
        if(!parts.containments.contains(groupPattern().match(it.key()).captured(1))){
            error=QObject::tr("A saved wallpaper containment no longer exists.");return false;
        }
    }
    return true;
}
inline bool capture(const QString &root,QJsonObject &archive,QString &error){
    WallpaperCatalogue catalogue(cataloguePath(root));
    if(!catalogue.error().isEmpty()){error=catalogue.error();return false;}
    QByteArray plasma;if(!readBytes(plasmaPath(root),plasma,error))return false;
    const auto parts=splitPlasma(plasma);
    QJsonValue sessions(QJsonValue::Null);
    if(QFileInfo::exists(sessionPath(root))){
        QJsonObject doc;if(!readObject(sessionPath(root),doc,error))return false;sessions=doc;
    }
    archive={{"format","org.arcane.wallpaper.configuration"},{"version",1},
        {"created",QDateTime::currentDateTimeUtc().toString(Qt::ISODate)},{"machine",machine()},
        {"cataloguePresent",QFileInfo::exists(cataloguePath(root))},
        {"catalogue",QJsonObject::fromVariantMap(catalogue.data())},{"playback",sessions},
        {"activeContainments",QJsonArray::fromStringList(parts.active)},{"wallpaperGroups",parts.groups}};
    return validate(archive,error)&&compatible(archive,parts,error);
}
// A reset uses the same validated archive and containment scope as restore.
// The catalogue payload is validated but not installed when cataloguePresent is false.
inline bool resetTarget(const QString &root,QJsonObject &archive,QString &error){
    if(!capture(root,archive,error))return false;
    archive.insert("cataloguePresent",false);
    archive.insert("playback",QJsonValue(QJsonValue::Null));
    archive.insert("wallpaperGroups",QJsonObject{});
    archive.insert("reset",true);
    return validate(archive,error);
}
inline QByteArray mergePlasma(const PlasmaParts &parts,const QJsonObject &groups){
    auto bytes=parts.other;
    if(!bytes.isEmpty()&&!bytes.endsWith('\n'))bytes.append('\n');
    for(auto it=groups.begin();it!=groups.end();++it){
        bytes.append(it.key().toUtf8());bytes.append('\n');bytes.append(it.value().toString().toUtf8());
        if(!bytes.endsWith('\n'))bytes.append('\n');
    }
    return bytes;
}
struct Original {QString path;bool exists=false;QByteArray bytes;};
inline bool restoreOriginal(const Original &file,QString &error){
    if(file.exists)return writeBytes(file.path,file.bytes,error);
    if(!QFileInfo::exists(file.path)||QFile::remove(file.path))return true;
    error=QObject::tr("Cannot remove %1.").arg(file.path);return false;
}
inline bool applyOffline(const QString &root,const QJsonObject &archive,QString &recovery,QString &error){
    if(!validate(archive,error))return false;
    if(!QDir().mkpath(QFileInfo(cataloguePath(root)).absolutePath())){error=QObject::tr("Cannot create catalogue directory.");return false;}
    QLockFile lock(cataloguePath(root)+".lock");
    if(!lock.tryLock(0)){error=QObject::tr("The wallpaper catalogue is busy.");return false;}
    QList<Original> originals;
    for(const auto &path:{cataloguePath(root),sessionPath(root),plasmaPath(root)}){
        Original file;file.path=path;file.exists=QFileInfo::exists(path);
        if(file.exists&&!readBytes(path,file.bytes,error))return false;
        originals.append(file);
    }
    if(!originals[2].exists){error=QObject::tr("Plasma desktop configuration is missing.");return false;}
    const auto parts=splitPlasma(originals[2].bytes);
    if(!compatible(archive,parts,error))return false;
    QJsonObject previous;
    if(!capture(root,previous,error))return false;
    const auto backup=QDir(root).filePath(QString("arcane/backups/")+(archive.value("reset").toBool()?"before-reset-":"before-import-")+QUuid::createUuid().toString(QUuid::WithoutBraces)+".arcane-backup.json");
    if(!writeBytes(backup,json(previous),error))return false;
    QFile::setPermissions(backup,QFileDevice::ReadOwner|QFileDevice::WriteOwner);
    recovery=backup;
    auto apply=[&](const QString &path,bool exists,const QByteArray &bytes){
        return restoreOriginal(Original{path,exists,bytes},error);
    };
    if(apply(cataloguePath(root),archive.value("cataloguePresent").toBool(),json(archive.value("catalogue").toObject()))&&
       apply(sessionPath(root),!archive.value("playback").isNull(),json(archive.value("playback").toObject()))&&
       apply(plasmaPath(root),true,mergePlasma(parts,archive.value("wallpaperGroups").toObject())))return true;
    const auto reason=error;QStringList failures;
    for(const auto &file:originals){QString why;if(!restoreOriginal(file,why))failures.append(why);}
    error=failures.isEmpty()?QObject::tr("Restore failed; original settings reinstated: %1").arg(reason):
        QObject::tr("Restore failed and rollback was incomplete: %1. Recovery backup: %2").arg(failures.join("; "),recovery);
    return false;
}
// Acknowledge only the report the user actually saw. Recovery archives
// are never removed here, and a newer report must not be dismissed.
inline bool acknowledgeResult(const QString &root,const QString &created,const QString &recovery){
    QJsonObject result;QString error;
    const auto path=resultPath(root);
    if(!QFileInfo::exists(path))return true;
    if(!readObject(path,result,error)||result.value("created").toString()!=created||
       result.value("recovery").toString()!=recovery)return false;
    return QFile::remove(path);
}
inline QString digest(const QByteArray &bytes){return QString::fromLatin1(QCryptographicHash::hash(bytes,QCryptographicHash::Sha256).toHex());}
}

class ConfigurationBackup: public QObject {
    Q_OBJECT
public:
    explicit ConfigurationBackup(QObject *parent=nullptr):QObject(parent){}
    Q_INVOKABLE QVariantMap exportTo(const QUrl &url){
        const auto path=localArchive(url);
        if(path.isEmpty())return failure(tr("Choose a local .arcane-backup.json file."));
        QString error;QJsonObject archive;
        if(!ConfigurationArchive::capture(root(),archive,error)||!ConfigurationArchive::writeBytes(path,ConfigurationArchive::json(archive),error))return failure(error);
        QFile::setPermissions(path,QFileDevice::ReadOwner|QFileDevice::WriteOwner);
        return {{"ok",true},{"path",path}};
    }
    Q_INVOKABLE QVariantMap inspect(const QUrl &url){
        QString error;QByteArray bytes;QJsonObject archive;
        if(!readReview(url,bytes,archive,error))return failure(error);
        const auto cat=archive.value("catalogue").toObject();
        return {{"ok",true},{"digest",ConfigurationArchive::digest(bytes)},{"created",archive.value("created").toString()},
            {"displays",cat.value("displays").toObject().size()},{"sets",cat.value("collections").toObject().size()},
            {"scenes",cat.value("sets").toObject().size()},{"folders",cat.value("libraryFolders").toObject().size()}};
    }
    Q_INVOKABLE QVariantMap lastResult(){
        QJsonObject result;QString error;
        if(!ConfigurationArchive::readObject(ConfigurationArchive::resultPath(root()),result,error))return {};
        auto row=result.toVariantMap();
        const auto recovery=result.value("recovery").toString();
        if(!recovery.isEmpty())row.insert("recoveryFolder",QUrl::fromLocalFile(QFileInfo(recovery).absolutePath()));
        return row;
    }
    Q_INVOKABLE bool acknowledgeResult(const QString &created,const QString &recovery){return ConfigurationArchive::acknowledgeResult(root(),created,recovery);}
    Q_INVOKABLE QVariantMap startImport(const QUrl &url,const QString &reviewedDigest){
        QByteArray bytes;QJsonObject archive;QString error;
        if(!readReview(url,bytes,archive,error))return failure(error);
        if(ConfigurationArchive::digest(bytes)!=reviewedDigest)return failure(tr("The backup changed after review. Select it again."));
        return launchArchive(bytes,reviewedDigest);
    }
    Q_INVOKABLE QVariantMap startReset(){
        QString error;QJsonObject archive;
        if(!ConfigurationArchive::resetTarget(root(),archive,error))return failure(error);
        const auto bytes=ConfigurationArchive::json(archive);
        return launchArchive(bytes,ConfigurationArchive::digest(bytes));
    }
private:
    QVariantMap launchArchive(const QByteArray &bytes,const QString &reviewedDigest){
        QString error;
        const auto stage=QDir(root()).filePath("arcane/backup-staging/"+QUuid::createUuid().toString(QUuid::WithoutBraces)+".arcane-backup.json");
        if(!ConfigurationArchive::writeBytes(stage,bytes,error))return failure(error);
        QFile::setPermissions(stage,QFileDevice::ReadOwner|QFileDevice::WriteOwner);
        const auto runner=QStandardPaths::findExecutable("systemd-run");
        const QString worker=QString::fromUtf8(ARCANE_CONFIG_RESTORE_HELPER);
        if(runner.isEmpty()||!QFileInfo(worker).isExecutable()){QFile::remove(stage);return failure(tr("Offline restore helper or systemd user service unavailable."));}
        QProcess launch;launch.start(runner,{"--user","--collect","--unit=arcane-wallpaper-restore","--property=Type=exec",
            worker,root(),stage,reviewedDigest});
        if(!launch.waitForStarted(3000)||!launch.waitForFinished(5000)||launch.exitStatus()!=QProcess::NormalExit||launch.exitCode()!=0){
            const auto message=QString::fromUtf8(launch.readAllStandardError()).trimmed();
            // Leave the immutable stage available if launch status is uncertain.
            return failure(message.isEmpty()?tr("Could not start the offline restore service."):message);
        }
        return {{"ok",true}};
    }
    static QString root(){return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);}
    static QVariantMap failure(const QString &error){return {{"ok",false},{"error",error}};}
    static QString localArchive(const QUrl &url){
        if(!url.isLocalFile()||!url.host().isEmpty()||url.hasQuery()||url.hasFragment())return {};
        const auto path=QDir::cleanPath(url.toLocalFile());
        return QDir::isAbsolutePath(path)&&path.endsWith(".arcane-backup.json")&&!QFileInfo(path).isSymLink()?path:QString();
    }
    static bool readReview(const QUrl &url,QByteArray &bytes,QJsonObject &archive,QString &error){
        const auto path=localArchive(url);
        if(path.isEmpty()){error=tr("Choose a local .arcane-backup.json file.");return false;}
        if(!ConfigurationArchive::readBytes(path,bytes,error))return false;
        QJsonParseError parse;const auto doc=QJsonDocument::fromJson(bytes,&parse);
        if(parse.error!=QJsonParseError::NoError||!doc.isObject()){error=tr("Invalid configuration backup JSON.");return false;}
        archive=doc.object();
        QByteArray plasma;
        return ConfigurationArchive::validate(archive,error)&&ConfigurationArchive::readBytes(ConfigurationArchive::plasmaPath(root()),plasma,error)&&
            ConfigurationArchive::compatible(archive,ConfigurationArchive::splitPlasma(plasma),error);
    }
};
