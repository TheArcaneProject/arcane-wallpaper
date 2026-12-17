#include "librarysources.h"
#include <QCoreApplication>
#include <QTemporaryDir>
#include <QFile>
#include <QDebug>
#include <QElapsedTimer>
#include <QThread>
#include <functional>
static bool write(const QString &path){QFile f(path);return f.open(QIODevice::WriteOnly)&&f.write("test")==4;}
static bool waitFor(const std::function<bool()> &condition){
    QElapsedTimer elapsed;elapsed.start();
    while(elapsed.elapsed()<5000){
        QCoreApplication::processEvents();
        if(condition())return true;
        QThread::msleep(10);
    }
    return false;
}
int main(int argc,char **argv){
    QCoreApplication app(argc,argv);
    QTemporaryDir temp;
    if(!temp.isValid())return 1;
    const auto root=temp.path(),sub=root+"/nested",other=root+"/missing";
    if(!QDir().mkpath(sub)||!write(root+"/root.PNG")||!write(sub+"/nested.webp")||!write(sub+"/readme.txt"))return 2;
    const QVariantMap flat{{"enabled",true},{"recursive",false}},recursive{{"enabled",true},{"recursive",true}},disabled{{"enabled",false},{"recursive",true}};
    auto result=LibrarySources::scan({{root,flat}});
    if(result.value("files").toStringList().size()!=1)return 3;
    result=LibrarySources::scan({{root,recursive},{sub,recursive},{other,recursive}});
    if(result.value("files").toStringList().size()!=2 || result.value("status").toMap().value(other).toString()!="unavailable")return 4;
    const auto details=result.value("details").toMap();
    const auto rootInfo=details.value(root).toMap(),subInfo=details.value(sub).toMap();
    if(rootInfo.value("count").toInt()!=2||rootInfo.value("bytes").toLongLong()!=8||
        rootInfo.value("subfolders").toInt()!=1||rootInfo.value("scannedAt").toLongLong()<=0)return 8;
    if(subInfo.value("count").toInt()!=1||subInfo.value("subfolders").toInt()!=0||
        result.value("uniqueBytes").toLongLong()!=8||details.contains(other))return 9;
    result=LibrarySources::scan({{root,disabled},{sub,flat}});
    if(result.value("files").toStringList().size()!=1 || result.value("status").toMap().value(root).toString()!="disabled")return 5;
    if(result.value("details").toMap().contains(root)||result.value("uniqueBytes").toLongLong()!=4)return 10;
    if(!QFile::remove(sub+"/nested.webp")||!LibrarySources::scan({{sub,flat}}).value("files").toStringList().isEmpty())return 6;
    if(LibrarySources::path(QUrl::fromLocalFile(root).toString())!=root||!LibrarySources::path("relative").isEmpty()||!LibrarySources::path("https://example.org").isEmpty())return 7;
    // Exercise live changes well inside the 30-second fallback interval.
    const auto empty=sub+"/empty";
    if(!QDir().mkpath(empty))return 11;
    LibrarySourceScanner scanner;
    LibrarySourceScanner otherScanner;
    if(scanner.sourceBrowserDirectory(root)!=QUrl::fromLocalFile(root)||
        !scanner.sourceBrowserDirectory(root+"/root.PNG").isEmpty()||
        !scanner.sourceBrowserDirectory("https://example.org").isEmpty()||
        !scanner.sourceBrowserDirectory(other).isEmpty()||
        !scanner.rememberSourceBrowserFolder(QUrl::fromLocalFile(sub))||
        otherScanner.sourceBrowserFolder()!=QUrl::fromLocalFile(sub)||
        scanner.rememberSourceBrowserFolder(QUrl::fromLocalFile(root+"/root.PNG")))return 22;
    scanner.setFolders({{root,recursive}});
    const auto url=[](const QString &p){return QUrl::fromLocalFile(p).toString();};
    if(!waitFor([&]{return !scanner.scanning()&&scanner.files().contains(url(root+"/root.PNG"));}))return 12;
    const auto first=root+"/21x9-test.png",second=empty+"/16x9-test.png",renamed=empty+"/16x9-renamed.png";
    if(!write(first)||!write(second))return 13;
    if(!waitFor([&]{return !scanner.scanning()&&scanner.files().contains(url(first))&&scanner.files().contains(url(second));}))return 14;
    if(!QFile::rename(second,renamed)||!QFile::remove(first))return 15;
    if(!waitFor([&]{return !scanner.scanning()&&!scanner.files().contains(url(first))&&!scanner.files().contains(url(second))&&scanner.files().contains(url(renamed));}))return 16;
    const auto fresh=sub+"/new-directory",newFile=fresh+"/new.webp";
    if(!QDir().mkpath(fresh)||!write(newFile))return 17;
    if(!waitFor([&]{return !scanner.scanning()&&scanner.files().contains(url(newFile));}))return 18;
    scanner.setFolders({{root,flat}});
    if(!waitFor([&]{return !scanner.scanning()&&scanner.files().size()==1;}))return 19;
    const auto next=root+"/new.png";
    if(!write(next)||!waitFor([&]{return !scanner.scanning()&&scanner.files().contains(url(next));}))return 20;
    const auto replaceable=root+"/Replaceable",old=replaceable+"/old.png",replacement=replaceable+"/new.png";
    if(!QDir().mkpath(replaceable)||!write(old))return 23;
    scanner.setFolders({{replaceable,recursive}});
    if(!waitFor([&]{return !scanner.scanning()&&scanner.files().contains(url(old));}))return 24;
    if(!QDir(replaceable).removeRecursively())return 25;
    if(!waitFor([&]{return !scanner.scanning()&&scanner.status().value(replaceable)=="unavailable"&&scanner.files().isEmpty();}))return 26;
    if(!QDir().mkpath(replaceable)||!write(replacement))return 27;
    if(!waitFor([&]{return !scanner.scanning()&&scanner.status().value(replaceable)=="ready"&&scanner.files()==QStringList{url(replacement)};}))return 28;
    scanner.setFolders({});
    if(!waitFor([&]{return !scanner.scanning()&&scanner.files().isEmpty();}))return 21;
    qInfo()<<"Library source checks passed";return 0;
}
