#include "rotationruntime.h"
#include <QCoreApplication>
#include <QTemporaryDir>
#include <QDebug>
int main(int argc,char **argv){
    QCoreApplication app(argc,argv);QTemporaryDir dir;
    if(!dir.isValid())return 1;
    const auto path=dir.filePath("library.json");
    WallpaperCatalogue catalogue(path);
    const auto a=catalogue.createDisplay("A","DP-1","a"),b=catalogue.createDisplay("B","DP-2","b");
    const auto file=dir.filePath("a.png");QFile f(file);
    if(!f.open(QIODevice::WriteOnly)||f.write("fixture")<0)return 2;f.close();
    const auto url=QUrl::fromLocalFile(file);
    const auto first=catalogue.saveSet("","One",{{a,url},{b,url}});
    const auto second=catalogue.saveSet("","Two",{{a,url},{b,url}});
    const auto group=catalogue.saveRotationGroup("",{},"Group",{a,b},5);
    if(first.isEmpty()||second.isEmpty()||group.isEmpty())return 3;
    RotationRuntime runtime(path);
    auto record=[&]{return runtime.records().value(group).toMap();};
    if(!runtime.groupFor(a).isEmpty()||!runtime.setEnabled(group,record(),true).isEmpty())return 4;
    if(runtime.groupFor(a)!=group||runtime.state(group,a).value("count").toInt()!=2||runtime.state(group,a).value("url").toString()!=url.toString())return 5;
    const auto current=runtime.state(group).value("current").toString();
    if(!runtime.command(group,"next").isEmpty()||runtime.state(group).value("current").toString()==current)return 6;
    if(!runtime.command(group,"previous").isEmpty()||runtime.state(group).value("current").toString()!=current)return 7;
    if(!runtime.command(group,"pause").isEmpty()||!runtime.state(group).value("paused").toBool())return 8;
    if(!runtime.command(group,"select",second).isEmpty()||runtime.state(group).value("current").toString()!=second)return 9;
    if(!catalogue.reload()||catalogue.saveRotationGroup(group,record(),"Changed membership",{a,b,"unknown"},5)!="")return 10;
    if(!QFile::remove(file))return 11;runtime.refresh();
    if(runtime.state(group).value("count").toInt()!=0||runtime.state(group).value("timerRunning").toBool())return 12;
    if(!runtime.setEnabled(group,record(),false).isEmpty()||!runtime.groupFor(a).isEmpty())return 13;
    if(runtime.setEnabled(group,record(),true).isEmpty())return 14;
    qInfo()<<"Rotation runtime checks passed";return 0;
}
