#pragma once
#include <QVariant>
#include <QHash>
#include <QSet>
#include <QCryptographicHash>
#include <QJsonArray>
#include <QJsonDocument>

namespace DisplayIdentity {
inline QString hardwareKey(const QString &manufacturer, const QString &model, const QString &serial) {
    const QString s=serial.trimmed().toLower();
    // Common absent / placeholder EDID serials are not a physical identity.
    if (s.isEmpty() || s=="unknown" || s=="none" || s=="n/a" || s=="default" ||
        s=="0" || s=="12345678" || s=="ffffffff" ||
        QString(s.size(), QChar('0'))==s) return {};
    const QJsonArray parts{manufacturer.trimmed().toLower(),model.trimmed().toLower(),s};
    return "screen-v1:" + QString::fromLatin1(QCryptographicHash::hash(
        QJsonDocument(parts).toJson(QJsonDocument::Compact),QCryptographicHash::Sha256).toHex());
}

// Pure matching; live descriptors retain their original order. No registration
// is removed or written by discovery. Connector candidates need confirmation.
inline QVariantMap match(const QVariantList &live, const QVariantMap &registered) {
    QHash<QString,int> liveHardware, liveConnector, regHardware, regConnector;
    for (const auto &v:live) {
        const auto row=v.toMap();
        const auto hw=row.value("hardwareKey").toString(), port=row.value("connector").toString();
        if (!hw.isEmpty()) ++liveHardware[hw];
        if (!port.isEmpty()) ++liveConnector[port];
    }
    for (const auto &v:registered) {
        const auto row=v.toMap();
        const auto hw=row.value("hardwareKey").toString(), port=row.value("connector").toString();
        if (!hw.isEmpty()) ++regHardware[hw];
        if (!port.isEmpty()) ++regConnector[port];
    }
    QVariantList screens, saved;
    QSet<QString> matched, uncertain;
    for (const auto &v:live) {
        auto row=v.toMap();
        const auto hw=row.value("hardwareKey").toString(), port=row.value("connector").toString();
        QString id, candidate, status="new";
        QStringList candidates;
        if (!hw.isEmpty() && liveHardware.value(hw)==1 && regHardware.value(hw)==1) {
            for (auto it=registered.cbegin(); it!=registered.cend(); ++it)
                if (it.value().toMap().value("hardwareKey").toString()==hw) { id=it.key(); break; }
            status="matched"; matched.insert(id);
        } else {
            for (auto it=registered.cbegin(); it!=registered.cend(); ++it) {
                const auto old=it.value().toMap();
                const QString oldHw=old.value("hardwareKey").toString();
                if ((!hw.isEmpty() && hw==oldHw) ||
                    (!port.isEmpty() && port==old.value("connector").toString())) {
                    candidates.append(it.key());
                    uncertain.insert(it.key());
                }
            }
            if (!candidates.isEmpty() || (!hw.isEmpty() && liveHardware.value(hw)>1) ||
                (!port.isEmpty() && liveConnector.value(port)>1)) status="ambiguous";
            else if (hw.isEmpty()) status="unverified";
            if (candidates.size()==1 && liveConnector.value(port)==1 && regConnector.value(port)==1) {
                const auto old=registered.value(candidates.first()).toMap();
                if (old.value("connector").toString()==port && old.value("hardwareKey").toString().isEmpty())
                    candidate=candidates.first();
            }
        }
        row.insert("displayId",id);
        row.insert("candidateId",candidate);
        row.insert("candidateIds",candidates);
        row.insert("status",status);
        row.insert("label",id.isEmpty()?QString():registered.value(id).toMap().value("label").toString());
        row.insert("uniqueHardware",!hw.isEmpty() && liveHardware.value(hw)==1);
        screens.append(row);
    }
    for (auto it=registered.cbegin(); it!=registered.cend(); ++it) {
        auto row=it.value().toMap();
        row.insert("displayId",it.key());
        row.insert("status",matched.contains(it.key())?"connected":uncertain.contains(it.key())?"ambiguous":"offline");
        saved.append(row);
    }
    return {{"screens",screens},{"registered",saved}};
}
}
