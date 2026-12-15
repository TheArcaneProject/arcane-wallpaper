#include <QtQuickTest/quicktest.h>
#include <QQmlEngine>
#include <QQmlContext>
#include <QTemporaryDir>
#include <QDir>
#include <QImage>
#include <QUrl>
#include <QVariant>
#include <QDebug>
#include <QStandardPaths>
#include <QJsonDocument>
#include <QFile>
#include <QFileInfo>
#include <sys/resource.h>

class Setup : public QObject {
    Q_OBJECT
public:
    QString root;
    QString fixtureRoot;
    Q_INVOKABLE qint64 peakRssKiB() const {
        struct rusage usage{};
        return getrusage(RUSAGE_SELF,&usage)==0 ? qint64(usage.ru_maxrss) : -1;
    }
public slots:
    void qmlEngineAvailable(QQmlEngine *engine) {
        const QString config = QDir(root).filePath("config");
        if (QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) != config)
            qFatal("Benchmark configuration is not isolated");
        QVariantList scenes;
        const QString manifest = qEnvironmentVariable("ARCANE_PERF_SCENES");
        if (!manifest.isEmpty()) {
            QFile file(manifest);
            if (!file.open(QIODevice::ReadOnly)) qFatal("Cannot read scene manifest");
            QJsonParseError error;
            const auto json = QJsonDocument::fromJson(file.readAll(), &error);
            if (error.error != QJsonParseError::NoError || !json.isArray())
                qFatal("Scene manifest must be a JSON array");
            for (const auto &entry : json.toVariant().toList()) {
                QVariantMap images;
                for (const auto &key : {QStringLiteral("normal"), QStringLiteral("wide")}) {
                    QFileInfo info(entry.toMap().value(key).toString());
                    if (!info.isAbsolute() || !info.isFile() || !info.isReadable())
                        qFatal("Manifest requires readable absolute image paths");
                    images.insert(key,QUrl::fromLocalFile(info.absoluteFilePath()).toString(QUrl::FullyEncoded));
                }
                scenes.append(images);
            }
        } else {
            // Deterministic, moderately textured, full desktop sized JPEGs.
            // Synthetic images are not a replacement for measuring real artwork.
            for (int n=0; n<12; ++n) {
                QVariantMap images;
                for (const auto &key : {QStringLiteral("normal"), QStringLiteral("wide")}) {
                    const int width = key=="wide" ? 3440 : 2560;
                    const QString path = QDir(fixtureRoot).filePath(QString("%1-%2.jpg").arg(n).arg(key));
                    // A warm process reuses the same fixture bytes, paths and mtimes.
                    if (QFileInfo(path).isFile()) {
                        images.insert(key,QUrl::fromLocalFile(path).toString(QUrl::FullyEncoded));
                        continue;
                    }
                    QImage image(width,1440,QImage::Format_RGB32);
                    if (image.isNull()) qFatal("Cannot allocate benchmark fixture");
                    quint32 random=quint32(n+1)*2654435761u+(key=="wide"?1u:0u);
                    for (int y=0;y<image.height();++y) {
                        auto *line=reinterpret_cast<QRgb *>(image.scanLine(y));
                        for (int x=0;x<width;++x) {
                            random=1664525u*random+1013904223u;
                            const int noise=int(random>>27);
                            line[x]=qRgb((x/16+n*19+noise)%256,(y/8+n*23+noise)%256,
                                         ((x+y)/24+n*31+noise)%256);
                        }
                    }
                    if (!image.save(path,"JPEG",92)) qFatal("Cannot write benchmark fixture");
                    images.insert(key,QUrl::fromLocalFile(path).toString(QUrl::FullyEncoded));
                }
                scenes.append(images);
            }
        }
        if (scenes.size()<8) qFatal("At least eight distinct scene pairs are required");
        // A larger library of distinct file identities for dense scrolling.
        // Use reduced copies of the same deterministic fixtures to bound CI
        // storage and setup time; this isolates thumbnail presentation cost.
        QVariantList dense;
        if(qEnvironmentVariableIntValue("ARCANE_PERF_DENSE")){
            const QString denseDir=QDir(fixtureRoot).filePath("dense");
            if(!QDir().mkpath(denseDir))qFatal("Cannot create dense fixtures");
            for(int i=0;i<360;++i){
                const QString path=QDir(denseDir).filePath(QString("%1.jpg").arg(i,4,10,QChar('0')));
                if(!QFileInfo(path).isFile()){
                    const auto scene=scenes.at((i/2)%scenes.size()).toMap();
                    QImage source(QUrl(scene.value(i%2?"wide":"normal").toString()).toLocalFile());
                    if(source.isNull())qFatal("Cannot read dense fixture source");
                    if(!source.scaled(640,640,Qt::KeepAspectRatio,Qt::SmoothTransformation).save(path,"JPEG",92))
                        qFatal("Cannot save dense fixture");
                }
                dense.append(QUrl::fromLocalFile(path).toString(QUrl::FullyEncoded));
            }
        }
        engine->rootContext()->setContextProperty("perfDenseUrls",dense);
        engine->rootContext()->setContextProperty("perfScenes",scenes);
        engine->rootContext()->setContextProperty("perfMetrics",this);
    }
};

int main(int argc,char **argv) {
    QTemporaryDir temp;
    if (!temp.isValid()) return 1;
    // The script supplies an isolated root for a cold/warm process pair.
    // Only the artwork and cache survive; catalogue data is per process.
    const QString sharedRoot=qEnvironmentVariable("ARCANE_PERF_ROOT",temp.path());
    if (!QDir().mkpath(sharedRoot)) return 2;
    for (const auto &entry : {qMakePair("XDG_CONFIG_HOME","config"),
                             qMakePair("XDG_DATA_HOME","data"),
                             qMakePair("XDG_CACHE_HOME","cache")}) {
        const QString path=QDir(entry.first==QByteArray("XDG_CACHE_HOME")?sharedRoot:temp.path()).filePath(QString::fromLatin1(entry.second));
        if (!QDir().mkpath(path)||!qputenv(entry.first,path.toUtf8())) return 2;
    }
    Setup setup;
    setup.root=temp.path();
    setup.fixtureRoot=sharedRoot;
    const int status=quick_test_main_with_setup(argc,argv,"ArcanePerformance",nullptr,&setup);
    struct rusage usage{};
    if (getrusage(RUSAGE_SELF,&usage)==0)
        qInfo().noquote()<<"ARCANE_PERF_PEAK_RSS_KIB"<<usage.ru_maxrss;
    return status;
}
#include "qml_test_main.moc"
