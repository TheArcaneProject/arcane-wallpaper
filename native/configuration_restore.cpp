#include "configurationbackup.h"
#include <QCoreApplication>
#include <QDebug>

static bool service(const QString &action,QString &error){
    QProcess process;
    process.start("systemctl",{"--user",action,"plasma-plasmashell.service"});
    if(!process.waitForStarted(5000)||!process.waitForFinished(60000)||process.exitStatus()!=QProcess::NormalExit||process.exitCode()!=0){
        error=QString::fromUtf8(process.readAllStandardError()).trimmed();
        if(error.isEmpty())error=QObject::tr("Plasma service operation failed: %1").arg(action);
        return false;
    }
    return true;
}
int main(int argc,char **argv){
    QCoreApplication app(argc,argv);
    const auto args=app.arguments();
    if(args.size()!=4)return 2;
    const auto root=args[1],stage=args[2],expected=args[3];
    const auto directory=QDir(root).filePath("arcane/backup-staging");
    if(!QDir::isAbsolutePath(root)||QFileInfo(stage).absolutePath()!=directory||QFileInfo(stage).isSymLink())return 2;
    QString error,recovery;QByteArray bytes;QJsonObject archive;
    bool ok=false,stopped=false;
    if(ConfigurationArchive::readBytes(stage,bytes,error)&&ConfigurationArchive::digest(bytes)==expected){
        const auto doc=QJsonDocument::fromJson(bytes);
        archive=doc.object();
        if(ConfigurationArchive::validate(archive,error)){
            stopped=service("stop",error);
            if(stopped)ok=ConfigurationArchive::applyOffline(root,archive,recovery,error);
        }
    }else if(error.isEmpty())error=QObject::tr("The reviewed backup changed.");
    // Record the outcome before Plasma starts, so the Sources page can read it.
    QString ignored;
    auto report=[&]{
        ConfigurationArchive::writeBytes(ConfigurationArchive::resultPath(root),
            ConfigurationArchive::json({{"ok",ok},{"error",error},{"recovery",recovery},{"reset",archive.value("reset").toBool()},
                {"created",QDateTime::currentDateTimeUtc().toString(Qt::ISODate)}}),ignored);
    };
    report();
    // A failed stop may nevertheless have stopped the service. Always ensure
    // it is started after attempting an offline restore.
    if(stopped||!archive.isEmpty()){
        QString restartError;
        if(!service("start",restartError)){ok=false;error+=QStringLiteral(" ")+restartError;report();}
    }
    QFile::remove(stage);
    if(!ok)qWarning()<<error<<recovery;
    return ok?0:1;
}
