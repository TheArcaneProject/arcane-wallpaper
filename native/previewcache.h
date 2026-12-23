#pragma once
#include <QObject>
#include <QUrl>
#include <QFileInfo>
#include <QFile>
#include <QDir>
#include <QDateTime>
#include <QCryptographicHash>
#include <QImageReader>
#include <QImageWriter>
#include <QColorSpace>
#include <QSaveFile>
#include <QStandardPaths>
#include <QSettings>
#include <QLockFile>
#include <QMutex>
#include <QMutexLocker>
#include <QSet>
#include <QHash>
#include <QTimer>
#include <QFutureWatcher>
#include <QtConcurrent/QtConcurrentRun>
#include <QThreadPool>
#include <QRunnable>
#include <QQuickImageProvider>
#include <QQuickTextureFactory>
#include <atomic>
#include <algorithm>

namespace ArcanePreviews {
inline const QList<int> tiers{256,512,1024,2048};
inline int tier(int edge) {
    for (int n:tiers) if(edge<=n)return n;
    return tiers.last();
}
inline QString directory() {
    return QDir(QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation)).filePath("arcane-wallpaper/previews-v1");
}
inline QString settingsPath() {
    return QDir(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation)).filePath("arcane-wallpaper/preview-cache.ini");
}
inline int budgetMiB() {
    QSettings s(settingsPath(),QSettings::IniFormat);
    return qBound(128,s.value("budgetMiB",2048).toInt(),16384);
}
inline QString fingerprint(const QUrl &url) {
    if(!url.isLocalFile()||!url.host().isEmpty()||url.hasQuery()||url.hasFragment())return {};
    QFileInfo f(url.toLocalFile());
    if(!f.isFile()||!f.isReadable())return {};
    const auto path=f.canonicalFilePath();
    if(path.isEmpty())return {};
    auto key=path.toUtf8()+'\0'+QByteArray::number(f.size())+'\0'+QByteArray::number(f.lastModified().toMSecsSinceEpoch());
    return QString::fromLatin1(QCryptographicHash::hash(key,QCryptographicHash::Sha256).toHex());
}
inline QString path(const QString &dir,const QString &key,int edge) {
    return QDir(dir).filePath(key+"-"+QString::number(tier(edge))+".preview");
}
inline bool present(const QString &file) {return QFileInfo(file).size()>0;}
inline QImage resized(const QImage &source,int edge) {
    if(qMax(source.width(),source.height())<=edge)return source;
    return source.scaled(edge,edge,Qt::KeepAspectRatio,Qt::SmoothTransformation);
}
inline bool write(const QString &file,const QImage &image) {
    QSaveFile output(file);
    if(!output.open(QIODevice::WriteOnly))return false;
    QImageWriter writer(&output,image.hasAlphaChannel()?"png":"jpeg");
    if(!image.hasAlphaChannel())writer.setQuality(92);
    return writer.write(image)&&output.commit();
}
// Cache files are expendable. Only touch files in the versioned cache directory.
inline void trim(const QString &dir,qint64 budget,const QString &protect={}) {
    QLockFile lock(QDir(dir).filePath("budget.lock"));
    if(!lock.tryLock(0))return;
    const auto entries=QDir(dir).entryInfoList({"*.preview"},QDir::Files|QDir::NoSymLinks,QDir::Time|QDir::Reversed);
    qint64 bytes=0;
    for(const auto &f:entries)bytes+=f.size();
    for(const auto &f:entries) {
        if(bytes<=budget)break;
        if(!protect.isEmpty()&&f.fileName().startsWith(protect+"-"))continue;
        if(QFile::remove(f.absoluteFilePath()))bytes-=f.size();
    }
}
inline void touch(const QString &file) {
    QFile f(file);
    if(f.open(QIODevice::ReadOnly))f.setFileTime(QDateTime::currentDateTimeUtc(),QFileDevice::FileModificationTime);
}
// Decode only the resolution needed for a foreground request; prewarming
// can use the largest tier to build the complete set in one pass.
inline QImage decode(const QUrl &url,int edge) {
    QImageReader reader(url.toLocalFile());
    reader.setAutoTransform(true);
    const auto size=reader.size();
    if(size.isValid()&&qMax(size.width(),size.height())>edge&&reader.supportsOption(QImageIOHandler::ScaledSize))
        reader.setScaledSize(size.scaled(edge,edge,Qt::KeepAspectRatio));
    auto image=reader.read();
    if(!image.isNull()&&image.colorSpace().isValid()&&image.colorSpace()!=QColorSpace(QColorSpace::SRgb))
        image.convertToColorSpace(QColorSpace(QColorSpace::SRgb));
    return resized(image,edge);
}
// The fingerprint lock also coordinates separate Plasma engines/processes.
// Decode the original once, generate all tiers atomically, never enlarge originals.
inline bool ensure(const QUrl &url,const QString &dir,qint64 budget) {
    const auto key=fingerprint(url);
    if(key.isEmpty()||!QDir().mkpath(dir))return false;
    auto complete=[&]{for(int n:tiers)if(!present(path(dir,key,n)))return false;return true;};
    if(complete())return true;
    QLockFile lock(QDir(dir).filePath(key+".lock"));
    if(!lock.tryLock(10000))return false;
    if(complete())return true;
    auto image=decode(url,tiers.last());
    if(image.isNull()||fingerprint(url)!=key)return false;
    // Opaque photos are compressed; preserve true transparency in PNG.
    bool ok=true;
    for(int n:tiers) {
        const auto file=path(dir,key,n);
        if(!present(file)&&!write(file,resized(image,n)))ok=false;
    }
    trim(dir,budget,key);
    return ok;
}
inline QImage load(const QUrl &url,int edge,const QString &dir,qint64 budget) {
    const auto key=fingerprint(url);
    if(key.isEmpty())return {};
    edge=tier(edge);
    const auto file=path(dir,key,edge);
    auto cached=[&] {
        QImage result(file);
        if(!result.isNull())touch(file);
        return result;
    };
    if(present(file)) {
        auto result=cached();
        if(!result.isNull())return result;
    }
    if(!QDir().mkpath(dir))return decode(url,edge);
    QLockFile lock(QDir(dir).filePath(key+".lock"));
    // A prewarm or another Plasma process must never make a visible tile
    // wait for all four resolutions. Read any newly published tier, otherwise
    // decode the requested resolution without competing for the cache write.
    if(!lock.tryLock(0)) {
        if(present(file)) {
            auto result=cached();
            if(!result.isNull())return result;
        }
        return decode(url,edge);
    }
    if(present(file)) {
        auto result=cached();
        if(!result.isNull())return result;
        QFile::remove(file);
    }
    auto result=decode(url,edge);
    if(!result.isNull()&&fingerprint(url)==key&&write(file,result))
        trim(dir,budget,key);
    return result;
}
struct Workers {
    QMutex mutex;
    QSet<QString> queued;
    QThreadPool pool;
    QThreadPool prewarm;
    Workers(){pool.setMaxThreadCount(2);prewarm.setMaxThreadCount(1);}
    ~Workers(){prewarm.waitForDone();pool.waitForDone();}
};
inline Workers &workers(){static Workers w;return w;}
inline qint64 budgetBytes(){return qint64(budgetMiB())*1024*1024;}
inline void prepare(const QStringList &urls) {
    auto &w=workers();
    for(const auto &s:urls) {
        const QUrl url(s);
        if(!url.isLocalFile())continue;
        const auto id=url.toString(QUrl::FullyEncoded);
        {
            QMutexLocker guard(&w.mutex);
            if(w.queued.contains(id))continue;
            w.queued.insert(id);
        }
        w.prewarm.start(QRunnable::create([url,id]{
            ensure(url,directory(),budgetBytes());
            auto &state=workers();
            QMutexLocker guard(&state.mutex);state.queued.remove(id);
        }),-1);
    }
}
}
class PreviewCache : public QObject {
    Q_OBJECT
    Q_PROPERTY(int budgetMiB READ budgetMiB WRITE setBudgetMiB NOTIFY budgetChanged)
    Q_PROPERTY(int revision READ revision NOTIFY revisionChanged)
public:
    explicit PreviewCache(QObject *parent=nullptr):QObject(parent){
        // Revalidate requested previews independent of folder membership.
        // An in-place edit normally leaves the scanner's URL list unchanged.
        // Limit the tracked working set so large libraries stay bounded.
        validation_.setInterval(2000);
        connect(&validation_,&QTimer::timeout,this,&PreviewCache::validateRequested);
        connect(&fingerprints_,&QFutureWatcher<QHash<QString,QString>>::finished,this,[this]{
            bool changed=false;
            const auto result=fingerprints_.result();
            for(auto it=result.cbegin();it!=result.cend();++it){
                auto current=requested_.find(it.key());
                if(current!=requested_.end()&&current.value()!=it.value()){
                    current.value()=it.value();changed=true;
                }
            }
            if(changed){++revision_;emit revisionChanged();}
        });
    }
    int budgetMiB()const{return ArcanePreviews::budgetMiB();}
    void setBudgetMiB(int value){
        value=qBound(128,value,16384);
        if(value==budgetMiB())return;
        QDir().mkpath(QFileInfo(ArcanePreviews::settingsPath()).absolutePath());
        QSettings s(ArcanePreviews::settingsPath(),QSettings::IniFormat);
        s.setValue("budgetMiB",value);s.sync();emit budgetChanged();
        ArcanePreviews::workers().prewarm.start(QRunnable::create([]{ArcanePreviews::trim(ArcanePreviews::directory(),ArcanePreviews::budgetBytes());}),-1);
    }
    int revision()const{return revision_;}
    Q_INVOKABLE QUrl sourceFor(const QUrl &url,int edge) {
        if(url.isEmpty()||!url.isLocalFile())return url;
        const auto key=ArcanePreviews::fingerprint(url);
        const auto identity=url.toString(QUrl::FullyEncoded);
        if(!requested_.contains(identity)){
            if(requested_.size()>=1024)requested_.remove(requested_.begin().key());
            requested_.insert(identity,key);
        }
        if(!validation_.isActive())validation_.start();
        if(key.isEmpty())return url;
        const auto encoded=url.toEncoded().toBase64(QByteArray::Base64UrlEncoding|QByteArray::OmitTrailingEquals);
        return QUrl("image://arcane-preview/"+QString::number(ArcanePreviews::tier(edge))+"/"+key+"/"+QString::fromLatin1(encoded));
    }
    Q_INVOKABLE void prepare(QStringList urls) {
        urls.removeDuplicates();urls.sort();
        if(urls==last_)return;
        last_=urls;ArcanePreviews::prepare(urls);++revision_;emit revisionChanged();
    }
    Q_INVOKABLE void refresh(){
        ArcanePreviews::prepare(last_);++revision_;emit revisionChanged();
    }
signals:
    void budgetChanged();
    void revisionChanged();
private:
    void validateRequested(){
        if(fingerprints_.isRunning()||requested_.isEmpty())return;
        const auto keys=requested_.keys();
        fingerprints_.setFuture(QtConcurrent::run([keys]{
            QHash<QString,QString> result;
            for(const auto &key:keys)result.insert(key,ArcanePreviews::fingerprint(QUrl(key)));
            return result;
        }));
    }
    QStringList last_;
    QHash<QString,QString> requested_;
    QTimer validation_;
    QFutureWatcher<QHash<QString,QString>> fingerprints_;
    int revision_=0;
};
class ArcanePreviewResponse : public QQuickImageResponse {
public:
    ArcanePreviewResponse(const QUrl &url,int edge) {
        ArcanePreviews::workers().pool.start(QRunnable::create([this,url,edge]{
            if(!cancelled_.load())image_=ArcanePreviews::load(url,edge,ArcanePreviews::directory(),ArcanePreviews::budgetBytes());
            emit finished();
        }),1);
    }
    QQuickTextureFactory *textureFactory()const override {return QQuickTextureFactory::textureFactoryForImage(image_);}
    QString errorString()const override {return image_.isNull()?QStringLiteral("Preview unavailable"):QString();}
    void cancel() override {cancelled_.store(true);}
private:
    QImage image_;
    std::atomic_bool cancelled_{false};
};
class ArcanePreviewProvider : public QQuickAsyncImageProvider {
public:
    QQuickImageResponse *requestImageResponse(const QString &id,const QSize &)override {
        const auto parts=id.split('/');
        const int edge=parts.value(0).toInt();
        const auto bytes=QByteArray::fromBase64(parts.value(2).toLatin1(),QByteArray::Base64UrlEncoding);
        return new ArcanePreviewResponse(QUrl::fromEncoded(bytes),ArcanePreviews::tier(edge));
    }
};
