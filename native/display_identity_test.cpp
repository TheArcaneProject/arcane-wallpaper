#include "displayidentity.h"
#include <QCoreApplication>
#include <QDebug>

int main(int argc,char **argv) {
    QCoreApplication app(argc,argv);
    using namespace DisplayIdentity;
    const QString a=hardwareKey("Vendor","Model","A123"), b=hardwareKey("Vendor","Model","B456");
    if (a.isEmpty() || a==b || a!=hardwareKey(" vendor ","MODEL","a123") ||
        !hardwareKey("Vendor","Model","000000").isEmpty()) return 1;
    auto live=[](const QString &port,const QString &hw) {return QVariantMap{{"connector",port},{"hardwareKey",hw}};};
    auto reg=[](const QString &port,const QString &hw) {return QVariantMap{{"connector",port},{"hardwareKey",hw},{"label","Saved"}};};
    QVariantMap registered{{"a",reg("DP-1",a)},{"b",reg("DP-2",b)},{"c",reg("HDMI-1","")}};
    auto row=[](const QVariantMap &result,int i) {return result.value("screens").toList().at(i).toMap();};
    auto status=[](const QVariantMap &result,const QString &id) {
        for (const auto &v:result.value("registered").toList())
            if (v.toMap().value("displayId").toString()==id) return v.toMap().value("status").toString();
        return QString();
    };
    auto r=match({live("DP-2",b),live("DP-1",a)},registered);
    if (row(r,0).value("displayId").toString()!="b" || row(r,1).value("displayId").toString()!="a") return 2;
    if (status(r,"c")!="offline") return 3;
    r=match({live("DP-9",a)},registered);
    if (row(r,0).value("displayId").toString()!="a" || status(r,"b")!="offline") return 4;
    r=match({live("DP-9",a),live("DP-8",a)},registered);
    if (row(r,0).value("status").toString()!="ambiguous" || !row(r,1).value("displayId").toString().isEmpty() || status(r,"a")!="ambiguous") return 5;
    r=match({live("HDMI-1","")},registered);
    if (row(r,0).value("candidateId").toString()!="c" || !row(r,0).value("displayId").toString().isEmpty()) return 6;
    r=match({live("DP-1",hardwareKey("Vendor","New","C789"))},registered);
    if (row(r,0).value("status").toString()!="ambiguous" || !row(r,0).value("displayId").toString().isEmpty()) return 7;
    r=match({live("DP-1","")},registered);
    if (row(r,0).value("status").toString()!="ambiguous" || !row(r,0).value("displayId").toString().isEmpty()) return 8;
    r=match({live("HDMI-9","")},registered);
    if (row(r,0).value("status").toString()!="unverified") return 9;
    r=match({live("DP-1",a),live("DP-2",b)},registered);
    if (status(r,"a")!="connected" || status(r,"b")!="connected") return 10;
    r=match({},registered);
    if (status(r,"a")!="offline" || status(r,"b")!="offline" || r.value("registered").toList().size()!=3) return 11;
    qInfo()<<"Display identity checks passed";
    return 0;
}
