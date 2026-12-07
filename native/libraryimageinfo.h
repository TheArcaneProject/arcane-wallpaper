#pragma once
#include <QObject>
#include <QUrl>
#include <QFileInfo>
#include <QImageReader>
#include <QImageIOHandler>
#include <QFutureWatcher>
#include <QStringList>
#include <QVariant>
#include <QtConcurrent/QtConcurrentRun>
namespace LibraryImageInfo {
inline QVariantMap read(const QUrl &url) {
    QVariantMap result;
    if(!url.isLocalFile() || !url.host().isEmpty() || url.hasQuery() || url.hasFragment())return result;
    const QFileInfo file(url.toLocalFile());
    if(!file.isFile() || !file.isReadable())return result;
    QImageReader reader(file.absoluteFilePath());
    auto size=reader.size();
    if(!size.isValid() || size.isEmpty())return result;
    if(reader.transformation().testFlag(QImageIOHandler::TransformationRotate90))size.transpose();
    result.insert("width",size.width());result.insert("height",size.height());
    result.insert("bytes",file.size());result.insert("format",QString::fromLatin1(reader.format()).toUpper());
    return result;
}
inline QVariantMap index(const QStringList &urls) {
    QVariantMap out;
    for(const auto &url:urls)out.insert(url,read(QUrl(url)));
    return out;
}
}
class LibraryImageIndex : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap details READ details NOTIFY changed)
    Q_PROPERTY(bool indexing READ indexing NOTIFY changed)
public:
    explicit LibraryImageIndex(QObject *parent=nullptr):QObject(parent) {
        connect(&watcher_,&QFutureWatcher<QVariantMap>::finished,this,[this]{
            running_=false;
            if(started_==requested_){details_=watcher_.result();emit changed();}
            else start();
        });
    }
    QVariantMap details()const{return details_;}
    bool indexing()const{return running_;}
    Q_INVOKABLE void request(QStringList urls) {
        urls.removeDuplicates();urls.sort();
        if(requested_==urls)return;
        requested_=urls;
        if(!running_)start();
    }
    Q_INVOKABLE void refresh(){if(!running_)start();}
signals:
    void changed();
private:
    QStringList requested_,started_;
    QVariantMap details_;
    QFutureWatcher<QVariantMap> watcher_;
    bool running_=false;
    void start(){
        started_=requested_;
        if(started_.isEmpty()){details_.clear();emit changed();return;}
        running_=true;emit changed();
        const auto copy=started_;
        watcher_.setFuture(QtConcurrent::run([copy]{return LibraryImageInfo::index(copy);}));
    }
};
