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

// A confirmed port binding is distinct from a physical serial identity.
// Never derive it from desktop position, resolution or enumeration order.
inline QString portKey(const QString &connector, const QString &manufacturer, const QString &model) {
    if (connector.trimmed().isEmpty() || model.trimmed().isEmpty()) return {};
    const QJsonArray parts{connector.trimmed(),manufacturer.trimmed().toLower(),model.trimmed().toLower()};
    return "port-v1:" + QString::fromLatin1(QCryptographicHash::hash(
        QJsonDocument(parts).toJson(QJsonDocument::Compact),QCryptographicHash::Sha256).toHex());
}

// Pure matching; no registration is removed or written by discovery.
// A port match is automatic only after explicit user confirmation.
inline QVariantMap match(const QVariantList &live, const QVariantMap &registered) {
    QHash<QString,int> liveHardware, liveConnector, regHardware, regConnector, regPort;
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
        const auto pk=row.value("portKey").toString();
        if (!pk.isEmpty()) ++regPort[pk];
    }
    QVariantList screens, saved;
    QSet<QString> matched, uncertain;
    for (const auto &v:live) {
        auto row=v.toMap();
        const auto hw=row.value("hardwareKey").toString(), port=row.value("connector").toString();
        const auto pk=portKey(port,row.value("manufacturer").toString(),row.value("model").toString());
        QString id, candidate, status="new", method;
        QStringList candidates, exact;
        for (auto it=registered.cbegin(); it!=registered.cend(); ++it) {
            const auto old=it.value().toMap();
            const bool serialMatch=!hw.isEmpty() && liveHardware.value(hw)==1 &&
                regHardware.value(hw)==1 && old.value("hardwareKey").toString()==hw;
            const bool portMatch=!pk.isEmpty() && liveConnector.value(port)==1 &&
                regPort.value(pk)==1 && old.value("portKey").toString()==pk;
            if (serialMatch || portMatch) {
                exact.append(it.key());
                method=serialMatch ? "serial" : "port";
            }
        }
        if (exact.size()==1) {
            id=exact.first(); status="matched"; matched.insert(id);
        } else {
            for (auto it=registered.cbegin(); it!=registered.cend(); ++it) {
                const auto old=it.value().toMap();
                const QString oldHw=old.value("hardwareKey").toString();
                if ((!hw.isEmpty() && hw==oldHw) ||
                    (!port.isEmpty() && port==old.value("connector").toString()) || exact.contains(it.key())) {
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
        row.insert("portKey",pk);
        row.insert("uniqueConnector",!port.isEmpty() && liveConnector.value(port)==1);
        row.insert("matchMethod",status=="matched"?method:QString());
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
