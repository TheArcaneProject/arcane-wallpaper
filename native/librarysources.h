#pragma once
#include <QObject>
#include <QDirIterator>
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
    QVariantMap status;
    static const QSet<QString> extensions{"png","jpg","jpeg","webp","bmp","avif"};
    for(auto it=folders.cbegin();it!=folders.cend();++it) {
        const auto options=it.value().toMap();
        if (!options.value("enabled").toBool()) {status.insert(it.key(),"disabled");continue;}
        const QFileInfo root(it.key());
        if (!root.isDir() || !root.isReadable()) {status.insert(it.key(),"unavailable");continue;}
        QDirIterator entries(it.key(),QDir::Files|QDir::Readable|QDir::NoSymLinks,
            options.value("recursive").toBool()?QDirIterator::Subdirectories:QDirIterator::NoIteratorFlags);
        while(entries.hasNext()) {
            entries.next();
            const auto info=entries.fileInfo();
            if (extensions.contains(info.suffix().toLower()))
                files.insert(QUrl::fromLocalFile(QDir::cleanPath(info.absoluteFilePath())).toString());
        }
        status.insert(it.key(),"ready");
    }
    auto urls=files.values();urls.sort(Qt::CaseInsensitive);
    return {{"files",urls},{"status",status}};
}
}

class LibrarySourceScanner : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap folders READ folders WRITE setFolders NOTIFY foldersChanged)
    Q_PROPERTY(QStringList files READ files NOTIFY changed)
    Q_PROPERTY(QVariantMap status READ status NOTIFY changed)
    Q_PROPERTY(bool scanning READ scanning NOTIFY changed)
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
            }
            emit changed();
            if (revision_!=startedRevision_) rescan();
        });
    }
    QVariantMap folders() const {return folders_;}
    QStringList files() const {return files_;}
    QVariantMap status() const {return status_;}
    bool scanning() const {return running_;}
    void setFolders(const QVariantMap &folders) {
        if(folders_==folders)return;
        folders_=folders;++revision_;files_.clear();status_.clear();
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
    QVariantMap folders_,status_;
    QStringList files_;
    QTimer timer_;
    QFutureWatcher<QVariantMap> watcher_;
    quint64 revision_=0,startedRevision_=0;
    bool running_=false;
};
