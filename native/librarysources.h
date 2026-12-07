#pragma once
#include <QObject>
#include <QDirIterator>
#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QFutureWatcher>
#include <QSet>
#include <QTimer>
#include <QUrl>
#include <QVariant>
#include <QtConcurrent/QtConcurrentRun>

namespace LibrarySources {
inline QString path(const QString &value) {
    if (value.isEmpty()) return {};
    const QUrl url(value);
    const auto local=value.startsWith("file:")?
        (url.isLocalFile() && url.host().isEmpty() && !url.hasQuery() && !url.hasFragment()?url.toLocalFile():QString()):value;
    return QDir::isAbsolutePath(local)?QDir::cleanPath(local):QString();
}
inline QVariantMap scan(const QVariantMap &folders) {
    QSet<QString> files;
    QVariantMap status,details;
    qint64 uniqueBytes=0;
    static const QSet<QString> extensions{"png","jpg","jpeg","webp","bmp","avif"};
    for(auto it=folders.cbegin();it!=folders.cend();++it) {
        const auto options=it.value().toMap();
        if (!options.value("enabled").toBool()) {status.insert(it.key(),"disabled");continue;}
        const QFileInfo root(it.key());
        if (!root.isDir() || !root.isReadable()) {status.insert(it.key(),"unavailable");continue;}
        QSet<QString> sourceFiles,subfolders;
        qint64 bytes=0;
        QDirIterator entries(it.key(),QDir::Files|QDir::Readable|QDir::NoSymLinks,
            options.value("recursive").toBool()?QDirIterator::Subdirectories:QDirIterator::NoIteratorFlags);
        while(entries.hasNext()) {
            entries.next();
            const auto info=entries.fileInfo();
            if (extensions.contains(info.suffix().toLower())){
                const auto url=QUrl::fromLocalFile(QDir::cleanPath(info.absoluteFilePath())).toString();
                if(!files.contains(url))uniqueBytes+=info.size();
                files.insert(url);
                if(!sourceFiles.contains(url))bytes+=info.size();
                sourceFiles.insert(url);
                const auto dir=QDir::cleanPath(info.absolutePath());
                if(dir!=QDir::cleanPath(it.key()))subfolders.insert(dir);
            }
        }
        auto urls=sourceFiles.values();urls.sort(Qt::CaseInsensitive);
        details.insert(it.key(),QVariantMap{{"files",urls},{"count",urls.size()},
            {"subfolders",subfolders.size()},{"bytes",bytes},{"scannedAt",QDateTime::currentMSecsSinceEpoch()}});
        status.insert(it.key(),"ready");
    }
    auto urls=files.values();urls.sort(Qt::CaseInsensitive);
    return {{"files",urls},{"status",status},{"details",details},{"uniqueBytes",uniqueBytes}};
}
}

class LibrarySourceScanner : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap folders READ folders WRITE setFolders NOTIFY foldersChanged)
    Q_PROPERTY(QStringList files READ files NOTIFY changed)
    Q_PROPERTY(QVariantMap status READ status NOTIFY changed)
    Q_PROPERTY(bool scanning READ scanning NOTIFY changed)
    Q_PROPERTY(QVariantMap details READ details NOTIFY changed)
    Q_PROPERTY(qint64 uniqueBytes READ uniqueBytes NOTIFY changed)
public:
    explicit LibrarySourceScanner(QObject *parent=nullptr):QObject(parent) {
        timer_.setInterval(30000);
        connect(&timer_,&QTimer::timeout,this,&LibrarySourceScanner::rescan);
        connect(&watcher_,&QFutureWatcher<QVariantMap>::finished,this,[this]{
            running_=false;
            if (revision_==startedRevision_) {
                const auto result=watcher_.result();
                files_=result.value("files").toStringList();
                status_=result.value("status").toMap();
                details_=result.value("details").toMap();uniqueBytes_=result.value("uniqueBytes").toLongLong();
            }
            emit changed();
            if (revision_!=startedRevision_) rescan();
        });
    }
    QVariantMap folders() const {return folders_;}
    QStringList files() const {return files_;}
    QVariantMap status() const {return status_;}
    bool scanning() const {return running_;}
    QVariantMap details() const {return details_;}
    qint64 uniqueBytes() const {return uniqueBytes_;}
    void setFolders(const QVariantMap &folders) {
        if(folders_==folders)return;
        folders_=folders;++revision_;files_.clear();status_.clear();details_.clear();uniqueBytes_=0;
        emit foldersChanged();emit changed();
        if(folders_.isEmpty())timer_.stop();else timer_.start();
        rescan();
    }
    Q_INVOKABLE QString localPath(const QUrl &url) const {
        return url.isLocalFile() && url.host().isEmpty()?LibrarySources::path(url.toLocalFile()):QString();
    }
    Q_INVOKABLE void rescan() {
        if(running_ || folders_.isEmpty())return;
        const auto copy=folders_;startedRevision_=revision_;running_=true;emit changed();
        watcher_.setFuture(QtConcurrent::run([copy]{return LibrarySources::scan(copy);}));
    }
signals:
    void foldersChanged();
    void changed();
private:
    QVariantMap folders_,status_,details_;
    qint64 uniqueBytes_=0;
    QStringList files_;
    QTimer timer_;
    QFutureWatcher<QVariantMap> watcher_;
    quint64 revision_=0,startedRevision_=0;
    bool running_=false;
};
