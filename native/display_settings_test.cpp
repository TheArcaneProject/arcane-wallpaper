#include "displaysettings.h"
#include <QCoreApplication>
#include <QTemporaryDir>
#include <QDebug>
#include <QFile>

int main(int argc,char **argv) {
    QCoreApplication app(argc,argv);
    QTemporaryDir dir,other;
    if (!dir.isValid() || !other.isValid()) return 1;
    QVariantMap a{{"sourceMode",0},{"folder",dir.path()},{"monitorTag","21x9"},{"companionTag",""},
                  {"recursive",true},{"minutes",5},{"linked",false}};
    auto b=a;b.insert("monitorTag","16x9");b.insert("folder",QUrl::fromLocalFile(dir.path()).toString());
    if (!DisplaySettings::validatePair(a,b).isEmpty()) return 2;
    if (DisplaySettings::validatePair(a,a).isEmpty()) return 3;
    b.insert("recursive",false);
    if (DisplaySettings::validatePair(a,b).isEmpty()) return 4;
    b.insert("recursive",true);b.insert("folder",other.path());
    if (DisplaySettings::validatePair(a,b).isEmpty()) return 5;
    b.insert("folder",dir.path());b.insert("sourceMode",1);
    if (DisplaySettings::validatePair(a,b).isEmpty()) return 6;
    b.insert("sourceMode",0);b.insert("monitorTag","right");b.insert("companionTag","left");
    auto custom=a;custom.insert("monitorTag","left");custom.insert("companionTag","right");
    if (!DisplaySettings::validatePair(custom,b).isEmpty()) return 7;
    auto patch=a;patch.remove("sourceMode");patch.remove("linked");
    if (!DisplaySettings::validateEdit(a,patch).isEmpty()) return 8;
    a.insert("linked",true);
    if (DisplaySettings::validateEdit(a,patch).isEmpty()) return 9;
    a.insert("linked",false);patch.insert("minutes",0);
    if (DisplaySettings::validateEdit(a,patch).isEmpty()) return 10;
    patch.insert("minutes",5);patch.insert("folder","https://example.org");
    if (DisplaySettings::validateEdit(a,patch).isEmpty()) return 11;
    QFile image(dir.filePath("A wallpaper.png"));
    if (!image.open(QIODevice::WriteOnly)) return 12;
    image.write("test");image.close();
    const auto url=QUrl::fromLocalFile(image.fileName());
    if (!DisplaySettings::validateSetMember(a,true,url).isEmpty()) return 13;
    if (DisplaySettings::validateSetMember(a,false,url).isEmpty()) return 14;
    if (DisplaySettings::validateSetMember(a,true,QUrl("https://example.org/test.png")).isEmpty()) return 15;
    if (DisplaySettings::validateSetMember(a,true,QUrl::fromLocalFile(dir.filePath("missing.png"))).isEmpty()) return 16;
    a.insert("linked",true);
    if (DisplaySettings::validateSetMember(a,true,url).isEmpty()) return 17;
    a.insert("linked",false);a.insert("sourceMode",1);
    if (DisplaySettings::validateSetMember(a,true,url).isEmpty()) return 18;
    if (DisplaySettings::validateSetMember({},true,url).isEmpty()) return 19;
    a.insert("sourceMode",0);patch.insert("folder",dir.path());patch.remove("minutes");patch.insert("seconds",5);
    if(!DisplaySettings::validateEdit(a,patch).isEmpty())return 20;
    patch.insert("seconds",4);if(DisplaySettings::validateEdit(a,patch).isEmpty())return 21;
    patch.insert("seconds",86400);if(!DisplaySettings::validateEdit(a,patch).isEmpty())return 22;
    patch.insert("seconds",86401);if(DisplaySettings::validateEdit(a,patch).isEmpty())return 23;
    const QVariantMap tags{{"monitorTag","21x9"},{"companionTag","16x9"}};
    auto noFolder=a;noFolder.insert("folder",QString());
    if(!DisplaySettings::validateEdit(noFolder,tags).isEmpty())return 24;
    noFolder.insert("folder",dir.filePath("offline"));
    if(!DisplaySettings::validateEdit(noFolder,tags).isEmpty())return 25;
    if(!DisplaySettings::validateEdit(noFolder,{{"monitorTag",""},{"companionTag",""}}).isEmpty())return 26;
    noFolder.insert("sourceMode",1);
    if(!DisplaySettings::validateEdit(noFolder,tags).isEmpty())return 27;
    noFolder.insert("linked",true);
    if(DisplaySettings::validateEdit(noFolder,tags).isEmpty())return 28;
    if(DisplaySettings::validateEdit({},tags).isEmpty())return 29;
    noFolder.insert("linked",false);noFolder.insert("sourceMode",0);
    auto invalid=tags;invalid.insert("seconds",5);
    if(DisplaySettings::validateEdit(noFolder,invalid).isEmpty())return 30;
    if(DisplaySettings::validateEdit(noFolder,{{"monitorTag","21x9"}}).isEmpty())return 31;
    qInfo()<<"Display settings checks passed";
    return 0;
}
