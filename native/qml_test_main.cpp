#include <QtQuickTest/quicktest.h>
#include <QQmlEngine>
#include <QQmlContext>
#include <QTemporaryDir>
#include <QDir>
#include <QFileInfo>
#include <QImage>
#include <QUrl>
#include <QVariant>
#include <QDebug>
#include <QStandardPaths>
#include <QFile>
#include <QSaveFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QUuid>

class Setup : public QObject {
    Q_OBJECT
public:
    QString root;
    QByteArray savedCatalogue;
    bool freshCatalogueActive=false, catalogueExisted=false;
    QString fixtureRecovery;
    QString configurationResultPath() const {return QDir(root).filePath("config/arcane/last-configuration-restore.json");}
    QString cataloguePath() const {return QDir(root).filePath("config/arcane/wallpaper-library.json");}
public slots:
    bool seedConfigurationResult(bool ok,bool reset){
        if(QFileInfo::exists(configurationResultPath()))return false;
        fixtureRecovery=QDir(root).filePath("config/arcane/backups/fixture-"+QUuid::createUuid().toString(QUuid::WithoutBraces)+".arcane-backup.json");
        if(!QDir().mkpath(QFileInfo(fixtureRecovery).absolutePath()))return false;
        QSaveFile archive(fixtureRecovery);
        const QByteArray payload("{}");
        if(!archive.open(QIODevice::WriteOnly)||archive.write(payload)!=payload.size()||!archive.commit())return false;
        const QJsonObject report{{"created",QUuid::createUuid().toString(QUuid::WithoutBraces)},
                                 {"recovery",fixtureRecovery},{"ok",ok},{"reset",reset},{"error",ok?QString():QStringLiteral("Fixture restore failure")}};
        QSaveFile file(configurationResultPath());
        const auto bytes=QJsonDocument(report).toJson();
        return file.open(QIODevice::WriteOnly)&&file.write(bytes)==bytes.size()&&file.commit();
    }
    bool configurationResultExists() const {return QFileInfo::exists(configurationResultPath());}
    bool configurationRecoveryExists() const {return !fixtureRecovery.isEmpty()&&QFileInfo::exists(fixtureRecovery);}
    bool beginFreshCatalogue(){
        if(freshCatalogueActive)return false;
        QFile file(cataloguePath());catalogueExisted=file.exists();savedCatalogue.clear();
        if(catalogueExisted){if(!file.open(QIODevice::ReadOnly))return false;savedCatalogue=file.readAll();file.close();if(!file.remove())return false;}
        freshCatalogueActive=true;return true;
    }
    bool restoreCatalogue(){
        if(!freshCatalogueActive)return true;
        if(catalogueExisted){
            QSaveFile file(cataloguePath());if(!file.open(QIODevice::WriteOnly)||file.write(savedCatalogue)!=savedCatalogue.size()||!file.commit())return false;
        }else if(QFile::exists(cataloguePath())&&!QFile::remove(cataloguePath()))return false;
        freshCatalogueActive=false;savedCatalogue.clear();return true;
    }
    void qmlEngineAvailable(QQmlEngine *engine) {
        const QString config = QDir(root).filePath("config");
        if (QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) != config)
            qFatal("Test configuration is not isolated");
        const QString duo = QDir(root).filePath("Duo");
        QVariantMap urls;
        auto fixture = [&](const QString &key, const QString &relative, int width, int height, QRgb color) {
            const QString path = QDir(duo).filePath(relative);
            if (!QDir().mkpath(QFileInfo(path).absolutePath())) qFatal("Cannot create fixture folder");
            QImage image(width, height, QImage::Format_RGB32);
            image.fill(color);
            if (!image.save(path)) qFatal("Cannot write fixture image");
            urls.insert(key, QUrl::fromLocalFile(path).toString(QUrl::FullyEncoded));
        };
        fixture("starWide", "StarWars/21x9-Blossom.png", 210, 90, qRgb(100,40,180));
        fixture("starRegular", "StarWars/16x9-Bella.png", 160, 90, qRgb(180,40,70));
        fixture("parkWide", "JurassicPark/21x9-Blossom.png", 210, 90, qRgb(20,100,50));
        fixture("parkRegular", "JurassicPark/16x9-Bella.png", 160, 90, qRgb(50,100,20));
        fixture("ambiguousWide", "Ambiguous/21x9-One.png", 210, 90, qRgb(10,40,90));
        fixture("ambiguousRegular", "Ambiguous/16x9-Two.png", 160, 90, qRgb(90,40,10));
        fixture("ambiguousDuplicate", "Ambiguous/16x9-Three.png", 160, 90, qRgb(90,80,10));
        // More than eight candidates exercises the bounded preview.
        for (int i=0; i<7; ++i)
            fixture(QString("extra%1").arg(i), QString("Ambiguous/untagged-%1.png").arg(i), 160, 90, qRgb(i,80,20));
        // Keep the spaced filename outside the Duo source-count fixtures.
        fixture("spaced", "../Sequence/With Spaces.png", 160, 90, qRgb(55,30,80));
        engine->rootContext()->setContextProperty("testCatalogueIsolation",this);
        engine->rootContext()->setContextProperty("testFixture",
            QVariantMap{{"folder",duo},{"config",config},{"urls",urls}});
    }
};

int main(int argc, char **argv) {
    QTemporaryDir temp;
    if (!temp.isValid()) return 1;
    // Set these before Qt creates its application or QML engine. Never use the live catalogue.
    for (const auto &entry : {qMakePair("XDG_CONFIG_HOME","config"),
                             qMakePair("XDG_DATA_HOME","data"),
                             qMakePair("XDG_CACHE_HOME","cache")}) {
        const QString path = QDir(temp.path()).filePath(QString::fromLatin1(entry.second));
        if (!QDir().mkpath(path) || !qputenv(entry.first,path.toUtf8())) return 2;
    }
    Setup setup;
    setup.root = temp.path();
    return quick_test_main_with_setup(argc,argv,"ArcaneWallpaper",nullptr,&setup);
}

#include "qml_test_main.moc"
