#include "previewcache.h"
#include <QCoreApplication>
#include <QTemporaryDir>
#include <QDebug>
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
    qInfo()<<"Persistent preview cache checks passed";
    return 0;
}
