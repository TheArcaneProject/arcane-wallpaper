#include "librarysources.h"
#include <QCoreApplication>
#include <QTemporaryDir>
#include <QFile>
#include <QDebug>
static bool write(const QString &path){QFile f(path);return f.open(QIODevice::WriteOnly)&&f.write("test")==4;}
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
    qInfo()<<"Library source checks passed";return 0;
}
