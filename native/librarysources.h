#pragma once
#include <QObject>
#include <QDirIterator>
#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QFileSystemWatcher>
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
    QSet<QString> files, directories;
    QVariantMap status,details;
    qint64 uniqueBytes=0;
    static const QSet<QString> extensions{"png","jpg","jpeg","webp","bmp","avif"};
    for(auto it=folders.cbegin();it!=folders.cend();++it) {
        const auto options=it.value().toMap();
        if (!options.value("enabled").toBool()) {status.insert(it.key(),"disabled");continue;}
        const QFileInfo root(it.key());
        if (!root.isDir() || !root.isReadable()) {status.insert(it.key(),"unavailable");continue;}
        directories.insert(QDir::cleanPath(root.absoluteFilePath()));
        QSet<QString> sourceFiles,subfolders;
        qint64 bytes=0;
        QDirIterator entries(it.key(),QDir::Files|QDir::Dirs|QDir::NoDotAndDotDot|QDir::Readable|QDir::NoSymLinks,
            options.value("recursive").toBool()?QDirIterator::Subdirectories:QDirIterator::NoIteratorFlags);
        while(entries.hasNext()) {
            entries.next();
            const auto info=entries.fileInfo();
            if (info.isDir()) {
                if(options.value("recursive").toBool())directories.insert(QDir::cleanPath(info.absoluteFilePath()));
                continue;
            }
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
    return {{"files",urls},{"status",status},{"details",details},{"uniqueBytes",uniqueBytes},{"directories",directories.values()}};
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
        debounce_.setSingleShot(true);
        debounce_.setInterval(350);
        connect(&directoryWatcher_,&QFileSystemWatcher::directoryChanged,this,[this](const QString &){
            debounce_.start();
        });
        connect(&debounce_,&QTimer::timeout,this,&LibrarySourceScanner::rescan);
        connect(&timer_,&QTimer::timeout,this,&LibrarySourceScanner::rescan);
        connect(&watcher_,&QFutureWatcher<QVariantMap>::finished,this,[this]{
            running_=false;
            if (revision_==startedRevision_) {
                const auto result=watcher_.result();
                files_=result.value("files").toStringList();
                status_=result.value("status").toMap();
                details_=result.value("details").toMap();uniqueBytes_=result.value("uniqueBytes").toLongLong();
                // Scan discovers recursive directories, including empty ones. A second
                // scan closes the gap between discovery and installing new watches.
                if(updateWatches(result.value("directories").toStringList()))pending_=true;
            }
            emit changed();
            if (revision_!=startedRevision_ || pending_) rescan();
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
        debounce_.stop();pending_=false;
        QStringList roots;
        for(auto it=folders_.cbegin();it!=folders_.cend();++it){
            const QFileInfo root(it.key());
            if(it.value().toMap().value("enabled").toBool()&&root.isDir()&&root.isReadable())
                roots.append(QDir::cleanPath(root.absoluteFilePath()));
        }
        updateWatches(roots);
        emit foldersChanged();emit changed();
        if(folders_.isEmpty())timer_.stop();else timer_.start();
        rescan();
    }
    // Shared for the lifetime of Plasma, including recreated wizard pages.
    // Browsing never writes the catalogue or other user configuration.
    Q_INVOKABLE QUrl sourceBrowserFolder() const {return lastBrowserFolder();}
    Q_INVOKABLE QUrl sourceBrowserDirectory(const QString &value) const {
        const auto path=LibrarySources::path(value);
        const QFileInfo info(path);
        return !path.isEmpty()&&info.isDir()&&info.isReadable()?QUrl::fromLocalFile(path):QUrl{};
    }
    Q_INVOKABLE bool rememberSourceBrowserFolder(const QUrl &url) {
        const auto validated=sourceBrowserDirectory(url.toString());
        if(validated.isEmpty())return false;
        lastBrowserFolder()=validated;return true;
    }
    Q_INVOKABLE QUrl sourceBrowserHome() const {return QUrl::fromLocalFile(QDir::homePath());}
    Q_INVOKABLE QString localPath(const QUrl &url) const {
        return url.isLocalFile() && url.host().isEmpty()?LibrarySources::path(url.toLocalFile()):QString();
    }
    Q_INVOKABLE void rescan() {
        if(folders_.isEmpty()){pending_=false;return;}
        if(running_){pending_=true;return;}
        pending_=false;
        const auto copy=folders_;startedRevision_=revision_;running_=true;emit changed();
        watcher_.setFuture(QtConcurrent::run([copy]{return LibrarySources::scan(copy);}));
    }
signals:
    void foldersChanged();
    void changed();
private:
    static QUrl &lastBrowserFolder(){static QUrl value=QUrl::fromLocalFile(QDir::homePath());return value;}
    bool updateWatches(const QStringList &paths) {
        QSet<QString> desired(paths.cbegin(),paths.cend());
        // A watch on a deleted source disappears with its directory inode.
        // Retain the nearest existing parent to detect a recreated root.
        for(auto it=folders_.cbegin();it!=folders_.cend();++it){
            if(!it.value().toMap().value("enabled").toBool())continue;
            const auto root=LibrarySources::path(it.key());
            if(root.isEmpty())continue;
            QString parent=QFileInfo(root).absolutePath();
            while(!QFileInfo(parent).isDir()){
                const auto next=QFileInfo(parent).absolutePath();
                if(next==parent)break;
                parent=next;
            }
            if(QFileInfo(parent).isDir())desired.insert(QDir::cleanPath(parent));
        }
        const auto existing=directoryWatcher_.directories();
        const QSet<QString> current(existing.cbegin(),existing.cend());
        const auto removed=(current-desired).values();
        const auto added=(desired-current).values();
        if(!removed.isEmpty())directoryWatcher_.removePaths(removed);
        if(added.isEmpty())return false;
        // Unsupported filesystems or exhausted watch limits fall back to the timer.
        const auto failed=directoryWatcher_.addPaths(added);
        return failed.size()<added.size();
    }
    QVariantMap folders_,status_,details_;
    qint64 uniqueBytes_=0;
    QStringList files_;
    QTimer timer_,debounce_;
    QFileSystemWatcher directoryWatcher_;
    QFutureWatcher<QVariantMap> watcher_;
    quint64 revision_=0,startedRevision_=0;
    bool running_=false,pending_=false;
};
