#pragma once
#include <QVariant>
#include <QHash>
#include <algorithm>

namespace DisplayOrdering {
// Match KScreen metadata to live Qt outputs by unique connector only.
// No change to hardware fingerprints or saved display IDs.
inline QVariantList apply(const QVariantList &live,const QVariantList &outputs) {
    QHash<QString,int> liveCount, outputCount;
    QHash<QString,QVariantMap> byConnector;
    for (const auto &v:live) ++liveCount[v.toMap().value("connector").toString()];
    for (const auto &v:outputs) {
        const auto row=v.toMap();
        const auto name=row.value("connector").toString();
        ++outputCount[name]; byConnector.insert(name,row);
    }
    QVariantList rows;
    for (const auto &v:live) {
        auto row=v.toMap();
        const auto name=row.value("connector").toString();
        row.insert("primary",false);
        row.insert("priorityKnown",false);
        row.insert("numberSource","qt");
        row.insert("outputUuid",QString());
        row.insert("priority",0);
        if (!name.isEmpty() && liveCount.value(name)==1 && outputCount.value(name)==1) {
            const auto output=byConnector.value(name);
            const int priority=output.value("priority").toInt();
            row.insert("number",output.value("number"));
            row.insert("numberSource","kscreen");
            row.insert("priority",priority);
            row.insert("priorityKnown",priority>0);
            row.insert("primary",priority==1);
            row.insert("outputUuid",output.value("outputUuid").toString());
        }
        rows.append(row);
    }
    std::stable_sort(rows.begin(),rows.end(),[](const QVariant &a,const QVariant &b) {
        const auto x=a.toMap(), y=b.toMap();
        const bool kx=x.value("numberSource").toString()=="kscreen", ky=y.value("numberSource").toString()=="kscreen";
        if (kx!=ky) return kx;
        return x.value("number").toInt()<y.value("number").toInt();
    });
    return rows;
}
}
