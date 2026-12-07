#include "libraryimageinfo.h"
#include <QCoreApplication>
#include <QTemporaryDir>
#include <QImage>
#include <QDebug>
int main(int argc,char **argv) {
    QCoreApplication app(argc,argv);
    QTemporaryDir dir;
    if(!dir.isValid())return 1;
    const auto path=dir.filePath("Test image.png");
    QImage image(320,180,QImage::Format_RGB32);image.fill(Qt::black);
    if(!image.save(path))return 2;
    auto data=LibraryImageInfo::read(QUrl::fromLocalFile(path));
    if(data.value("width").toInt()!=320||data.value("height").toInt()!=180||data.value("format").toString()!="PNG"||data.value("bytes").toLongLong()<=0)return 3;
    if(LibraryImageInfo::read(QUrl::fromLocalFile(dir.filePath("missing.png"))).contains("width"))return 4;
    if(LibraryImageInfo::read(QUrl("https://example.org/image.png")).contains("width"))return 5;
    qInfo()<<"Library image information checks passed";return 0;
}
