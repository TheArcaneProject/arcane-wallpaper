#include "previewcache.h"
#include <QCoreApplication>
#include <QTemporaryDir>
#include <QDebug>
#include <QElapsedTimer>
#include <QThread>
int main(int argc,char **argv){
    QCoreApplication app(argc,argv);
    QTemporaryDir temp;
    if(!temp.isValid())return 1;
    const auto original=temp.filePath("original.png"),dir=temp.filePath("cache");
    QImage image(3440,1440,QImage::Format_RGB32);
    image.fill(Qt::darkMagenta);
    if(!image.save(original))return 2;
    auto url=QUrl::fromLocalFile(original);
    const auto key=ArcanePreviews::fingerprint(url);
    const qint64 budget=100*1024*1024;
    if(key.isEmpty()||!ArcanePreviews::ensure(url,dir,budget))return 3;
    for(int n:ArcanePreviews::tiers){
        const auto file=ArcanePreviews::path(dir,key,n);
        QImage preview(file);
        if(preview.isNull()||preview.width()!=n||qAbs(preview.height()-qRound(n*1440.0/3440))>1)return 4;
    }
    auto file=ArcanePreviews::path(dir,key,512);
    auto before=QFileInfo(file).lastModified();
    if(!ArcanePreviews::ensure(url,dir,budget)||QFileInfo(file).lastModified()!=before)return 5;
    if(ArcanePreviews::load(url,512,dir,budget).width()!=512)return 6;
    QFile damaged(file);if(!damaged.open(QIODevice::WriteOnly|QIODevice::Truncate)||damaged.write("bad")!=3)return 7;damaged.close();
    if(ArcanePreviews::load(url,512,dir,budget).width()!=512)return 8;
    QImage changed(160,90,QImage::Format_ARGB32);changed.fill(Qt::transparent);
    if(!changed.save(original)||ArcanePreviews::fingerprint(url)==key)return 9;
    auto small=ArcanePreviews::load(url,2048,dir,budget);
    if(small.size()!=changed.size()||!small.hasAlphaChannel()||qAlpha(small.pixel(0,0))!=0)return 10;
    if(!ArcanePreviews::load(QUrl("https://example.org/a.png"),256,dir,budget).isNull())return 11;
    ArcanePreviews::trim(dir,0);
    if(!QDir(dir).entryList({"*.preview"},QDir::Files).isEmpty()||!QFileInfo::exists(original))return 12;
    // Foreground cache misses write only the requested tier. Full prewarm
    // completes the remaining tiers without replacing that ready file.
    const auto coldDir=temp.filePath("cold");
    const auto changedKey=ArcanePreviews::fingerprint(url);
    if(ArcanePreviews::load(url,256,coldDir,budget).isNull())return 13;
    const auto coldFile=ArcanePreviews::path(coldDir,changedKey,256);
    if(!ArcanePreviews::present(coldFile)||QDir(coldDir).entryList({"*.preview"},QDir::Files).size()!=1)return 14;
    const auto coldTime=QFileInfo(coldFile).lastModified();
    if(!ArcanePreviews::ensure(url,coldDir,budget)||QDir(coldDir).entryList({"*.preview"},QDir::Files).size()!=4||
        QFileInfo(coldFile).lastModified()!=coldTime)return 15;
    // A locked fingerprint simulates another process preparing the source.
    const auto busyDir=temp.filePath("busy");
    if(!QDir().mkpath(busyDir))return 16;
    QLockFile busy(QDir(busyDir).filePath(changedKey+".lock"));
    if(!busy.tryLock(0))return 17;
    if(ArcanePreviews::load(url,512,busyDir,budget).size()!=changed.size())return 18;
    if(!QDir(busyDir).entryList({"*.preview"},QDir::Files).isEmpty())return 19;
    busy.unlock();
    if(ArcanePreviews::load(url,512,busyDir,budget).isNull()||
        !ArcanePreviews::present(ArcanePreviews::path(busyDir,changedKey,512)))return 20;
    // Same URL, same library membership: existing tile bindings must still
    // receive a new provider URL after an external edit.
    PreviewCache cache;
    const auto oldSource=cache.sourceFor(url,512);
    const auto revision=cache.revision();
    QImage replacement(320,180,QImage::Format_RGB32);replacement.fill(Qt::green);
    if(!replacement.save(original))return 21;
    QElapsedTimer wait;wait.start();
    while(cache.revision()==revision&&wait.elapsed()<5000){
        QCoreApplication::processEvents();QThread::msleep(10);
    }
    if(cache.revision()==revision||cache.sourceFor(url,512)==oldSource)return 22;
    const auto stable=cache.revision();wait.restart();
    while(wait.elapsed()<2200){QCoreApplication::processEvents();QThread::msleep(10);}
    if(cache.revision()!=stable)return 23;
    qInfo()<<"Persistent preview cache checks passed";
    return 0;
}
