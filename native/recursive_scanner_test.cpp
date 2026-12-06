#include "recursivescanner.h"
#include <QCoreApplication>
#include <QFile>
#include <QTemporaryDir>
#include <QDebug>

static bool writeFile(const QString &path)
{
    QFile file(path);
    return file.open(QIODevice::WriteOnly) && file.write("test") == 4;
}

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    QTemporaryDir temp;
    if (!temp.isValid()) return 1;
    const QString root = temp.path();
    if (!QDir(root).mkpath("Duo/Star Wars") || !QDir(root).mkpath("Solo")) return 2;
    if (!writeFile(root + "/21x9-root.PNG") ||
        !writeFile(root + "/Duo/Star Wars/16x9-Bella.png") ||
        !writeFile(root + "/Duo/Star Wars/21x9-Blossom.webp") ||
        !writeFile(root + "/Solo/16x9-other.JpEg") ||
        !writeFile(root + "/Solo/readme.txt")) return 3;
#ifdef Q_OS_UNIX
    if (!QFile::link(root, root + "/Solo/loop") ||
        !QFile::link(root + "/21x9-root.PNG", root + "/Solo/alias.png")) return 4;
#endif
    RecursiveScanner scanner;
    const QUrl source = QUrl::fromLocalFile(root);
    auto result = scanner.scan(source);
    if (!result.value("ok").toBool()) return 5;
    auto entries = result.value("entries").toList();
    if (entries.size() != 4) return 6;
    QSet<QString> names;
    for (const QVariant &item : entries) {
        const auto row = item.toMap();
        names.insert(QDir(root).relativeFilePath(row.value("url").toUrl().toLocalFile()));
        if (row.value("size").toLongLong() != 4 || !row.value("modified").toDateTime().isValid()) return 7;
    }
    if (!names.contains("21x9-root.PNG") ||
        !names.contains("Duo/Star Wars/16x9-Bella.png") ||
        !names.contains("Duo/Star Wars/21x9-Blossom.webp") ||
        !names.contains("Solo/16x9-other.JpEg")) return 8;
    if (!QFile::rename(root + "/Solo/16x9-other.JpEg", root + "/Solo/16x9-renamed.JpEg") ||
        !writeFile(root + "/Solo/21x9-added.avif") ||
        !QFile::remove(root + "/21x9-root.PNG")) return 9;
    entries = scanner.scan(source).value("entries").toList();
    if (entries.size() != 4) return 10;
    names.clear();
    for (const auto &item : entries)
        names.insert(QDir(root).relativeFilePath(item.toMap().value("url").toUrl().toLocalFile()));
    if (!names.contains("Solo/16x9-renamed.JpEg") || !names.contains("Solo/21x9-added.avif") ||
        names.contains("Solo/16x9-other.JpEg") || names.contains("21x9-root.PNG")) return 11;
    if (scanner.scan(QUrl::fromLocalFile(root + "/missing")).value("ok").toBool() ||
        scanner.scan(QUrl("https://example.com")).value("ok").toBool()) return 12;
    if (!QDir(root).mkdir("Empty")) return 13;
    result = scanner.scan(QUrl::fromLocalFile(root + "/Empty"));
    if (!result.value("ok").toBool() || !result.value("entries").toList().isEmpty()) return 14;
    qInfo() << "Recursive scanner checks passed";
    return 0;
}
