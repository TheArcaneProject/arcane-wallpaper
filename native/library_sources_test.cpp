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
    result=LibrarySources::scan({{root,disabled},{sub,flat}});
    if(result.value("files").toStringList().size()!=1 || result.value("status").toMap().value(root).toString()!="disabled")return 5;
    if(!QFile::remove(sub+"/nested.webp")||!LibrarySources::scan({{sub,flat}}).value("files").toStringList().isEmpty())return 6;
    if(LibrarySources::path(QUrl::fromLocalFile(root).toString())!=root||!LibrarySources::path("relative").isEmpty()||!LibrarySources::path("https://example.org").isEmpty())return 7;
    qInfo()<<"Library source checks passed";return 0;
}
