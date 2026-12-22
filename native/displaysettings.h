#pragma once
#include <QVariant>
#include <QDir>
#include <QFileInfo>
#include <QUrl>

namespace DisplaySettings {
inline QString canonicalFolder(const QString &value) {
    const QUrl url(value);
    const QString path=value.startsWith("file:") ?
        (url.isLocalFile() && url.host().isEmpty()?url.toLocalFile():QString()) : value;
    if (!QDir::isAbsolutePath(path)) return {};
    const QFileInfo info(path);
    return info.isDir() && info.isReadable()?info.canonicalFilePath():QString();
}
inline QString tag(const QVariantMap &s,const char *key) {
    return s.value(key).toString().trimmed().toLower();
}
inline QString companion(const QVariantMap &s) {
    const auto explicitTag=tag(s,"companionTag");
    if (!explicitTag.isEmpty()) return explicitTag;
    const auto own=tag(s,"monitorTag");
    return own=="21x9"?"16x9":own=="16x9"?"21x9":QString();
}
inline bool sameGroup(const QVariantMap &a,const QVariantMap &b) {
    if (a.value("sourceMode").toInt()!=0 || b.value("sourceMode").toInt()!=0) return false;
    const auto folder=canonicalFolder(a.value("folder").toString());
    if (folder.isEmpty() || folder!=canonicalFolder(b.value("folder").toString())) return false;
    const auto x=tag(a,"monitorTag"),y=companion(a),u=tag(b,"monitorTag"),v=companion(b);
    return !x.isEmpty() && !y.isEmpty() && x!=y && ((x==u && y==v)||(x==v && y==u));
}
inline QString validatePair(const QVariantMap &a,const QVariantMap &b) {
    if (!sameGroup(a,b) || tag(a,"monitorTag")==tag(b,"monitorTag"))
        return QObject::tr("Choose two local displays with the same folder and complementary monitor tags.");
    if (a.value("recursive").toBool()!=b.value("recursive").toBool())
        return QObject::tr("Both displays must use the same subfolder scanning option.");
    return {};
}
inline QString validateSetMember(const QVariantMap &settings,bool ready,const QUrl &url) {
    if (settings.isEmpty() || settings.value("sourceMode").toInt()!=0 || !ready)
        return QObject::tr("Display is unavailable or its local source is not ready.");
    if (settings.value("linked").toBool())
        return QObject::tr("Disable legacy duo playback before activating a named set.");
    if (!url.isLocalFile() || !url.host().isEmpty() || url.hasQuery() || url.hasFragment() ||
        !QDir::isAbsolutePath(url.toLocalFile()))
        return QObject::tr("Invalid local wallpaper path.");
    const QFileInfo info(url.toLocalFile());
    if (!info.isFile() || !info.isReadable()) return QObject::tr("Wallpaper file is missing or unreadable.");
    return {};
}
inline QString validateEdit(const QVariantMap &old,const QVariantMap &patch) {
    if (old.isEmpty()) return QObject::tr("Display settings are unavailable.");
    if (old.value("linked").toBool()) return QObject::tr("Disable linked playback before changing individual settings.");
    // Tags describe a display independently of its fallback folder or interval.
    if (patch.size()==2 && patch.contains("monitorTag") && patch.contains("companionTag"))
        return {};
    if (old.value("sourceMode").toInt()!=0) return QObject::tr("Only local folder settings can be edited here.");
    if (patch.size()!=5 || !patch.contains("folder") || !patch.contains("monitorTag") ||
        !patch.contains("companionTag") || !patch.contains("recursive") ||
        (!patch.contains("minutes")&&!patch.contains("seconds")))
        return QObject::tr("Invalid settings request.");
    if (canonicalFolder(patch.value("folder").toString()).isEmpty())
        return QObject::tr("Choose an existing readable local wallpaper folder.");
    bool ok=false;
    const bool seconds=patch.contains("seconds");
    const int period=patch.value(seconds?"seconds":"minutes").toInt(&ok);
    if(!ok||(seconds?(period<5||period>86400):(period<1||period>1440)))
        return QObject::tr("Interval must be between 5 seconds and 24 hours.");
    return {};
}
}
