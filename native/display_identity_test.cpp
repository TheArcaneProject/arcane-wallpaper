#include "displayidentity.h"
#include "displayordering.h"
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
    const auto pk=portKey("DP-1","WAM","UG34");
    if (pk.isEmpty() || pk!=portKey("DP-1","wam","ug34") ||
        pk==portKey("DP-2","WAM","UG34") || !portKey("DP-1","WAM","").isEmpty()) return 12;
    const QVariantMap manual{{"m",QVariantMap{{"connector","DP-1"},{"hardwareKey",""},{"portKey",pk},{"label","Main"}}}};
    auto panel=[](const QString &port,const QString &model) {
        return QVariantMap{{"connector",port},{"manufacturer","WAM"},{"model",model},{"hardwareKey",""}};
    };
    r=match({panel("DP-1","UG34")},manual);
    if (row(r,0).value("displayId").toString()!="m" || row(r,0).value("matchMethod").toString()!="port" ||
        status(r,"m")!="connected") return 13;
    r=match({},manual);
    if (status(r,"m")!="offline") return 14;
    r=match({panel("DP-1","Different")},manual);
    if (!row(r,0).value("displayId").toString().isEmpty() || status(r,"m")!="ambiguous") return 15;
    r=match({panel("DP-2","UG34")},manual);
    if (!row(r,0).value("displayId").toString().isEmpty() || status(r,"m")!="offline") return 16;
    r=match({panel("DP-1","UG34"),panel("DP-1","UG34")},manual);
    if (!row(r,0).value("displayId").toString().isEmpty()) return 17;
    auto mixed=manual;
    mixed.insert("serial",reg("DP-2",a));
    auto withSerial=panel("DP-1","UG34");withSerial.insert("hardwareKey",a);
    r=match({withSerial},mixed);
    if (row(r,0).value("status").toString()!="ambiguous" || !row(r,0).value("displayId").toString().isEmpty()) return 18;
    const QVariantList qtRows{
        QVariantMap{{"connector","HDMI-A-1"},{"number",1},{"primary",true},{"hardwareKey","hdmi"}},
        QVariantMap{{"connector","DP-1"},{"number",2},{"primary",false},{"hardwareKey","dp"}}};
    const QVariantList kdeRows{
        QVariantMap{{"connector","DP-1"},{"number",1},{"priority",1},{"outputUuid","uuid-dp"}},
        QVariantMap{{"connector","HDMI-A-1"},{"number",2},{"priority",2},{"outputUuid","uuid-hdmi"}}};
    auto ordered=DisplayOrdering::apply(qtRows,kdeRows);
    if (ordered[0].toMap().value("connector").toString()!="DP-1" ||
        !ordered[0].toMap().value("primary").toBool() || ordered[1].toMap().value("primary").toBool() ||
        ordered[0].toMap().value("hardwareKey").toString()!="dp" ||
        ordered[0].toMap().value("outputUuid").toString()!="uuid-dp") return 19;
    ordered=DisplayOrdering::apply(qtRows,{});
    if (ordered[0].toMap().value("primary").toBool() || ordered[0].toMap().value("priorityKnown").toBool()) return 20;
    auto duplicate=kdeRows;duplicate.append(kdeRows[0]);
    ordered=DisplayOrdering::apply(qtRows,duplicate);
    if (ordered[1].toMap().value("priorityKnown").toBool()) return 21;
    qInfo()<<"Display identity checks passed";
    return 0;
}
