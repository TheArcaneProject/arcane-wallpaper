#pragma once

#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFileInfo>
#include <QObject>
#include <QSet>
#include <QUrl>
#include <QVariant>
#include <algorithm>

class RecursiveScanner : public QObject
{
    Q_OBJECT
public:
    explicit RecursiveScanner(QObject *parent = nullptr) : QObject(parent) {}

    Q_INVOKABLE QVariantMap scan(const QUrl &folder) const
    {
        if (!folder.isLocalFile())
            return failure(tr("Select a local wallpaper folder."));
        const QFileInfo root(folder.toLocalFile());
        if (!root.isDir() || !root.isReadable())
            return failure(tr("Wallpaper folder is missing or unreadable."));
        static const QSet<QString> formats = {
            QStringLiteral("png"), QStringLiteral("jpg"), QStringLiteral("jpeg"),
            QStringLiteral("webp"), QStringLiteral("bmp"), QStringLiteral("avif")
        };
        QVariantList entries;
        QDirIterator it(root.absoluteFilePath(), QDir::Files | QDir::Readable | QDir::NoSymLinks,
                        QDirIterator::Subdirectories);
        while (it.hasNext()) {
            it.next();
            const QFileInfo info = it.fileInfo();
            if (!formats.contains(info.suffix().toLower()))
                continue;
            entries.append(QVariantMap{
                {QStringLiteral("url"), QUrl::fromLocalFile(info.absoluteFilePath())},
                {QStringLiteral("size"), info.size()},
                {QStringLiteral("modified"), info.lastModified()}
            });
        }
        std::sort(entries.begin(), entries.end(), [](const QVariant &a, const QVariant &b) {
            return a.toMap().value(QStringLiteral("url")).toUrl().toString() <
                   b.toMap().value(QStringLiteral("url")).toUrl().toString();
        });
        return {{QStringLiteral("ok"), true}, {QStringLiteral("entries"), entries}};
    }

private:
    static QVariantMap failure(const QString &message)
    {
        return {{QStringLiteral("ok"), false}, {QStringLiteral("error"), message},
                {QStringLiteral("entries"), QVariantList()}};
    }
};
