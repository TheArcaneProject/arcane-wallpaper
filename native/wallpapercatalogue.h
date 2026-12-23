#pragma once
#include <QObject>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLockFile>
#include <QSaveFile>
#include <QSet>
#include <QHash>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QUrl>
#include <QVariant>
#include <QUuid>
#include <functional>
#include <algorithm>
#include <QMap>
#include "displayidentity.h"

class WallpaperCatalogue : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString filePath READ filePath CONSTANT)
    Q_PROPERTY(QVariantMap data READ data NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)
public:
    explicit WallpaperCatalogue(QObject *parent = nullptr)
        : WallpaperCatalogue(QDir(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation))
            .filePath("arcane/wallpaper-library.json"), parent) {}
    // Explicit path is available to native tests, not to QML.
    explicit WallpaperCatalogue(const QString &path, QObject *parent = nullptr)
        : QObject(parent), path_(path) { reload(); }
    QString filePath() const { return path_; }
    QVariantMap data() const { return data_.toVariantMap(); }
    QString error() const { return error_; }
    static bool validateDocument(const QJsonObject &document){return valid(document);}

    Q_INVOKABLE bool reload() {
        QJsonObject fresh;
        QString message;
        if (!read(fresh, message)) return fail(message);
        const bool updated=data_!=fresh || !error_.isEmpty();
        data_=fresh;error_.clear();
        if (updated) emit changed();
        return true;
    }

    // Display IDs are opaque UUIDs, independent of connector, label or resolution.
    Q_INVOKABLE QString createDisplay(const QString &label, const QString &connector,
                                      const QString &hardwareKey) {
        if (label.trimmed().isEmpty()) { fail(tr("Display label cannot be empty.")); return {}; }
        const QString id = QUuid::createUuid().toString(QUuid::WithoutBraces);
        const bool ok = mutate([&](QJsonObject &doc, QString &message) {
            auto displays = doc.value("displays").toObject();
            if (!hardwareKey.isEmpty()) {
                for (const auto &v : displays)
                    if (v.toObject().value("hardwareKey").toString() == hardwareKey) {
                        message = tr("Hardware identity is already registered."); return false;
                    }
            }
            displays.insert(id, QJsonObject{{"label",label.trimmed()},{"connector",connector},{"hardwareKey",hardwareKey}});
            doc.insert("displays", displays); return true;
        });
        return ok ? id : QString();
    }

    Q_INVOKABLE bool updateDisplay(const QString &id, const QString &label,
                                   const QString &connector, const QString &hardwareKey) {
        return mutate([&](QJsonObject &doc, QString &message) {
            auto displays = doc.value("displays").toObject();
            if (!displays.contains(id) || label.trimmed().isEmpty()) {
                message = tr("Unknown display or empty label."); return false;
            }
            for (auto it=displays.begin(); it!=displays.end(); ++it)
                if (it.key()!=id && !hardwareKey.isEmpty() &&
                    it.value().toObject().value("hardwareKey").toString()==hardwareKey) {
                    message = tr("Hardware identity is already registered."); return false;
                }
            auto record=displays.value(id).toObject();
            // Explicit legacy API changes identity; do not retain a stale port key.
            record.remove("portKey"); record.remove("manufacturer"); record.remove("model");
            record.insert("label",label.trimmed()); record.insert("connector",connector);
            record.insert("hardwareKey",hardwareKey);
            displays.insert(id,record);
            doc.insert("displays",displays); return true;
        });
    }

    // The UI must obtain explicit consent before calling this for a port binding.
    // Rebinding preserves the display UUID and all assignments/set membership.
    Q_INVOKABLE QString rememberDisplay(const QString &id, const QString &label,
                                        const QString &connector, const QString &manufacturer,
                                        const QString &model, const QString &hardwareKey,
                                        bool bindToPort) {
        if (label.trimmed().isEmpty()) { fail(tr("Display label cannot be empty.")); return {}; }
        const QString pk=bindToPort?DisplayIdentity::portKey(connector,manufacturer,model):QString();
        const QString hw=bindToPort?QString():hardwareKey;
        if ((bindToPort && pk.isEmpty()) || (!bindToPort && hw.isEmpty())) {
            fail(tr("No usable identity for this display.")); return {};
        }
        const QString key=id.isEmpty()?QUuid::createUuid().toString(QUuid::WithoutBraces):id;
        const bool ok=mutate([&](QJsonObject &doc,QString &message) {
            auto displays=doc.value("displays").toObject();
            if (!id.isEmpty() && !displays.contains(id)) {message=tr("Unknown display.");return false;}
            for (auto it=displays.begin();it!=displays.end();++it) {
                if (it.key()==key) continue;
                const auto old=it.value().toObject();
                if ((!hw.isEmpty() && old.value("hardwareKey").toString()==hw) ||
                    (!pk.isEmpty() && old.value("portKey").toString()==pk)) {
                    message=tr("This identity is already registered. Choose the existing registration.");return false;
                }
            }
            displays.insert(key,QJsonObject{{"label",label.trimmed()},{"connector",connector},
                {"hardwareKey",hw},{"manufacturer",manufacturer},{"model",model},{"portKey",pk}});
            doc.insert("displays",displays);return true;
        });
        return ok?key:QString();
    }

    Q_INVOKABLE bool renameDisplay(const QString &id,const QString &label) {
        return mutate([&](QJsonObject &doc,QString &message) {
            auto displays=doc.value("displays").toObject();
            if (!displays.contains(id) || label.trimmed().isEmpty()) {message=tr("Unknown display or empty label.");return false;}
            auto record=displays.value(id).toObject();record.insert("label",label.trimmed());
            displays.insert(id,record);doc.insert("displays",displays);return true;
        });
    }

    // Use precisely the same canonical URL key for lookup and mutation.
    Q_INVOKABLE QStringList assignmentIds(const QUrl &image) const {
        QStringList ids;
        const auto values=data_.value("assignments").toObject().value(imageKey(image)).toArray();
        for (const auto &value:values) ids.append(value.toString());
        return ids;
    }

    // The presence of libraryFolders distinguishes managed mode from legacy
    // discovery. An empty managed map intentionally means an empty library.
    Q_INVOKABLE bool saveLibraryFolders(bool hadFolders,const QVariantMap &expected,const QVariantMap &folders) {
        return mutate([&](QJsonObject &doc,QString &message) {
            if(doc.contains("libraryFolders")!=hadFolders ||
                doc.value("libraryFolders").toObject().toVariantMap()!=expected) {
                message=tr("Library folders changed elsewhere. Reopen the manager.");return false;
            }
            const auto next=QJsonObject::fromVariantMap(folders);
            if(!validFolders(next)) {message=tr("Invalid local library folder configuration.");return false;}
            doc.insert("libraryFolders",next);return true;
        });
    }
    // The native catalogue snapshot is distinct from the legacy source draft.
    Q_INVOKABLE bool saveSetupEdits(const QVariantMap &expected,const QVariantMap &names,
                                   bool changeFolders,const QVariantMap &folders) {
        return saveSetupTransaction(expected,names,changeFolders,folders,{},{}).value("ok").toBool();
    }

    // Native only for now: the future Apply controller must collect fresh raw
    // screen identities, not pass the wizard's cached resolved rows. Match
    // again under the catalogue lock. Never publish IDs from a failed commit.
    QVariantMap saveSetupTransaction(const QVariantMap &expected,const QVariantMap &names,
                                     bool changeFolders,const QVariantMap &folders,
                                     const QVariantList &registrations,const QVariantList &liveScreens,
                                     const QVariantList &companionDrafts = {},bool guardPlayback=false,
                                     const QVariantList &collectionDrafts = {}) {
        if(names.isEmpty()&&!changeFolders&&registrations.isEmpty()&&companionDrafts.isEmpty()&&collectionDrafts.isEmpty()){
            fail(tr("No setup edits to save."));
            return {{"ok",false},{"error",error_}};
        }
        const auto snapshot=QJsonObject::fromVariantMap(expected);
        QVariantMap ids, sceneIds, collectionIds;
        QStringList created;
        const bool ok=mutate([&](QJsonObject &doc,QString &message){
            if(!valid(snapshot)||doc.value("displays")!=snapshot.value("displays")||
                doc.value("libraryFolders")!=snapshot.value("libraryFolders")){
                message=tr("Display or source configuration changed elsewhere. Review setup again.");return false;
            }
            if(guardPlayback&&!setupPlaybackSnapshotMatches(expected,doc.toVariantMap())){
                message=tr("Playback configuration changed elsewhere. Review setup again.");return false;
            }
            if((!companionDrafts.isEmpty()||!collectionDrafts.isEmpty())&&(doc.value("sets")!=snapshot.value("sets")||
                doc.value("assignments")!=snapshot.value("assignments"))){
                message=tr("Wallpaper sets or assignments changed elsewhere. Review setup again.");return false;
            }
            if(!collectionDrafts.isEmpty()&&doc.value("collections")!=snapshot.value("collections")){
                message=tr("Saved sets changed elsewhere. Review setup again.");return false;
            }
            auto displays=doc.value("displays").toObject();
            for(auto it=names.cbegin();it!=names.cend();++it){
                const auto label=it.value().toString().trimmed();
                if(!displays.contains(it.key())||label.isEmpty()){
                    message=tr("Unknown display or empty label.");return false;
                }
                auto record=displays.value(it.key()).toObject();
                record.insert("label",label);
                displays.insert(it.key(),record);
            }
            for(const auto &value:registrations){
                const auto draft=value.toMap();
                const auto connector=draft.value("connector").toString();
                const auto label=draft.value("label").toString().trimmed();
                const auto temporaryId=QString("draft:")+connector;
                const auto resolved=DisplayIdentity::match(liveScreens,displays.toVariantMap()).value("screens").toList();
                QVariantMap screen;
                int count=0;
                for(const auto &candidate:resolved){
                    const auto row=candidate.toMap();
                    if(row.value("connector").toString()==connector){screen=row;++count;}
                }
                const auto status=screen.value("status").toString();
                const bool uniqueHardware=screen.value("uniqueHardware").toBool();
                const bool bindToPort=draft.value("bindToPort").toBool();
                const auto hardware=uniqueHardware?screen.value("hardwareKey").toString():QString();
                const auto port=uniqueHardware?QString():screen.value("portKey").toString();
                if(count!=1||connector.isEmpty()||label.isEmpty()||ids.contains(temporaryId)||
                    !screen.value("uniqueConnector").toBool()||(status!="new"&&status!="unverified")||
                    !screen.value("candidateIds").toStringList().isEmpty()||
                    draft.value("manufacturer").toString()!=screen.value("manufacturer").toString()||
                    draft.value("model").toString()!=screen.value("model").toString()||
                    bindToPort==uniqueHardware||(!uniqueHardware&&port.isEmpty())||
                    (uniqueHardware&&hardware.isEmpty())||
                    draft.value("hardwareKey").toString()!=hardware||
                    draft.value("portKey").toString()!=port){
                    message=tr("A proposed display registration is no longer safe. Review display identities again.");
                    return false;
                }
                const auto id=QUuid::createUuid().toString(QUuid::WithoutBraces);
                displays.insert(id,QJsonObject{{"label",label},{"connector",connector},
                    {"manufacturer",screen.value("manufacturer").toString()},
                    {"model",screen.value("model").toString()},{"hardwareKey",hardware},{"portKey",port}});
                ids.insert(temporaryId,id);
            }
            if(changeFolders){
                const auto next=QJsonObject::fromVariantMap(folders);
                if(!validFolders(next)){
                    message=tr("Invalid local library folder configuration.");return false;
                }
                doc.insert("libraryFolders",next);
            }
            doc.insert("displays",displays);
            if(!companionDrafts.isEmpty()){
                // Only uniquely matched, currently connected identities are
                // eligible. A physical screen must not resolve twice.
                QHash<QString,int> matches;
                const auto resolved=DisplayIdentity::match(liveScreens,displays.toVariantMap()).value("screens").toList();
                for(const auto &candidate:resolved){
                    const auto row=candidate.toMap();
                    if(row.value("status").toString()=="matched"&&row.value("uniqueConnector").toBool())
                        ++matches[row.value("displayId").toString()];
                }
                auto sets=doc.value("sets").toObject();
                for(const auto &value:companionDrafts){
                    const auto draft=value.toMap();
                    const auto members=draft.value("members").toMap();
                    QVariantMap remapped;
                    for(auto it=members.cbegin();it!=members.cend();++it){
                        const auto id=it.key().startsWith("draft:")?ids.value(it.key()).toString():it.key();
                        if(id.isEmpty()||matches.value(id)!=1||remapped.contains(id)){
                            message=tr("A proposed companion display is no longer uniquely connected. Review setup again.");return false;
                        }
                        remapped.insert(id,it.value());
                    }
                    if(!appendCompanionSet(sets,displays,draft.value("name").toString(),remapped,created,message))
                        return false;
                    const auto draftKey=draft.value("draftKey").toString();
                    if(!draftKey.isEmpty()){
                        if(!draftKey.startsWith("draft-scene:")||sceneIds.contains(draftKey)){
                            message=tr("Invalid or duplicate scene draft reference.");return false;
                        }
                        sceneIds.insert(draftKey,created.last());
                    }
                }
                doc.insert("sets",sets);
            }
            if(!collectionDrafts.isEmpty()){
                auto sets=doc.value("sets").toObject();
                auto collections=doc.value("collections").toObject();
                for(const auto &value:collectionDrafts){
                    const auto draft=value.toMap();
                    const auto key=draft.value("draftKey").toString(),name=draft.value("name").toString().trimmed();
                    if(!key.startsWith("draft-set:")||collectionIds.contains(key)||name.isEmpty()){
                        message=tr("Invalid or duplicate set draft.");return false;
                    }
                    QJsonArray refs,images;
                    for(const auto &ref:draft.value("sceneRefs").toList()){
                        const auto old=ref.toString(),id=old.startsWith("draft-scene:")?sceneIds.value(old).toString():old;
                        if(id.isEmpty()||!sets.contains(id)||refs.contains(id)){
                            message=tr("A selected scene is missing or duplicated.");return false;
                        }
                        refs.append(id);
                        if(created.contains(id)){
                            auto scene=sets.value(id).toObject();
                            scene.insert("collectionOwned",true);sets.insert(id,scene);
                        }
                    }
                    for(const auto &value:draft.value("images").toList()){
                        const auto url=imageKey(value.toUrl());
                        const QFileInfo file(QUrl(url).toLocalFile());
                        if(url.isEmpty()||images.contains(url)||!file.isFile()||!file.isReadable()){
                            message=tr("A selected wallpaper is unavailable or duplicated.");return false;
                        }
                        images.append(url);
                    }
                    const auto folder=draft.value("folder").toString();
                    const auto singleFolders=QJsonObject::fromVariantMap(draft.value("folders").toMap());
                    const auto order=draft.value("orderMode","shuffle").toString();
                    if(!validFolders(singleFolders)||(order!="shuffle"&&order!="filename")||
                       (!singleFolders.isEmpty()&&(!folder.isEmpty()||!refs.isEmpty()))){
                        message=tr("Invalid single-monitor set draft.");return false;
                    }
                    for(auto it=singleFolders.begin();it!=singleFolders.end();++it){
                        const auto source=folders.value(it.key()).toMap();
                        if(!source.value("enabled").toBool()||QJsonObject::fromVariantMap(source)!=it.value().toObject()){
                            message=tr("A linked wallpaper source changed.");return false;
                        }
                    }
                    if(refs.isEmpty()&&images.isEmpty()&&folder.isEmpty()&&singleFolders.isEmpty()){
                        message=tr("Choose wallpapers, scenes or a linked folder for the set.");return false;
                    }
                    QJsonObject record{{"name",name},{"images",images},{"sets",refs}};
                    if(!singleFolders.isEmpty())record.insert("folders",singleFolders);
                    if(order!="shuffle")record.insert("orderMode",order);
                    if(!folder.isEmpty()){
                        const auto source=folders.value(folder).toMap();
                        const QFileInfo info(folder);
                        if(!source.value("enabled").toBool()||!source.value("recursive").toBool()||!info.isDir()||!info.isReadable()){
                            message=tr("Linked folders must be readable recursive library sources.");return false;
                        }
                        QJsonObject tags;
                        const auto draftTags=draft.value("tags").toMap();
                        for(auto it=draftTags.cbegin();it!=draftTags.cend();++it){
                            const auto id=it.key().startsWith("draft:")?ids.value(it.key()).toString():it.key();
                            if(id.isEmpty()||tags.contains(id)){
                                message=tr("A linked folder display could not be resolved.");return false;
                            }
                            tags.insert(id,it.value().toString().trimmed().toLower());
                        }
                        QJsonArray seen;
                        for(const auto &value:draft.value("seen").toList()){
                            const auto url=imageKey(value.toUrl());
                            if(url.isEmpty()){message=tr("Invalid linked folder image.");return false;}
                            if(!seen.contains(url))seen.append(url);
                        }
                        QJsonObject rule{{"path",folder},{"tags",tags},{"seen",seen}};
                        if(!validMonitorFolder(rule,displays)||!images.isEmpty()){
                            message=tr("Choose distinct monitor tags for a linked scene set.");return false;
                        }
                        for(const auto &ref:refs){
                            if(sets.value(ref.toString()).toObject().value("members").toObject().keys()!=tags.keys()){
                                message=tr("Every scene in a linked set must use its selected displays.");return false;
                            }
                        }
                        rememberMonitorImages(rule,refs,sets);
                        record.insert("monitorFolder",rule);
                    }
                    const auto id=QUuid::createUuid().toString(QUuid::WithoutBraces);
                    collections.insert(id,record);collectionIds.insert(key,id);
                }
                doc.insert("collections",collections);doc.insert("sets",sets);
            }
            return true;
        });
        if(!ok)return {{"ok",false},{"error",error_}};
        return {{"ok",true},{"displayIds",ids},{"setIds",created},{"sceneIds",sceneIds},{"collectionIds",collectionIds},{"catalogueSaved",true},{"snapshot",data()}};
    }
    Q_INVOKABLE bool saveExpertControls(bool enabled){
        return mutate([&](QJsonObject &doc,QString &){doc.insert("expertControls",enabled);return true;});
    }
    Q_INVOKABLE bool saveFollowWindowDisplay(bool enabled){
        return mutate([&](QJsonObject &doc,QString &){doc.insert("followWindowDisplay",enabled);return true;});
    }

    Q_INVOKABLE bool saveLibraryPreferences(int grouping,int sorting,int thumbnail) {
        if (grouping<0 || grouping>4 || sorting<0 || sorting>3 || (thumbnail<80 || thumbnail>400))
            return fail(tr("Invalid library preferences."));
        return mutate([&](QJsonObject &doc,QString &) {
            auto preferences=doc.value("libraryPreferences").toObject();
            preferences.insert("grouping",grouping);preferences.insert("sorting",sorting);preferences.insert("thumbnail",thumbnail);
            doc.insert("libraryPreferences",preferences);
            return true;
        });
    }

    Q_INVOKABLE bool saveLibrarySidebarWidth(int width) {
        if(width<140||width>640)return fail(tr("Invalid sidebar width."));
        return mutate([&](QJsonObject &doc,QString &){
            auto p=doc.value("libraryPreferences").toObject();
            if(p.isEmpty())p=QJsonObject{{"grouping",4},{"sorting",0},{"thumbnail",240}};
            p.insert("sidebarWidth",width);doc.insert("libraryPreferences",p);return true;
        });
    }

    Q_INVOKABLE bool saveLibrarySidebarOpen(bool open) {
        return mutate([&](QJsonObject &doc,QString &){
            auto p=doc.value("libraryPreferences").toObject();
            if(p.isEmpty())p=QJsonObject{{"grouping",4},{"sorting",0},{"thumbnail",240}};
            p.insert("sidebarOpen",open);doc.insert("libraryPreferences",p);return true;
        });
    }

    Q_INVOKABLE bool savePlaybackSidebar(bool open,int width) {
        if(width!=0&&(width<260||width>1000))return fail(tr("Invalid playback sidebar width."));
        return mutate([&](QJsonObject &doc,QString &){
            auto p=doc.value("libraryPreferences").toObject();
            if(p.isEmpty())p=QJsonObject{{"grouping",4},{"sorting",0},{"thumbnail",240}};
            p.insert("playbackSidebarOpen",open);p.insert("playbackSidebarWidth",width);
            doc.insert("libraryPreferences",p);return true;
        });
    }
    Q_INVOKABLE bool saveSetsSidebar(bool open,int width) {
        if(width!=0&&(width<160||width>640))return fail(tr("Invalid Sets sidebar width."));
        return mutate([&](QJsonObject &doc,QString &){
            auto p=doc.value("libraryPreferences").toObject();
            if(p.isEmpty())p=QJsonObject{{"grouping",4},{"sorting",0},{"thumbnail",240}};
            p.insert("setsSidebarOpen",open);p.insert("setsSidebarWidth",width);
            doc.insert("libraryPreferences",p);return true;
        });
    }

    Q_INVOKABLE bool saveLibrarySectionOptions(bool sections,int sort,bool compact) {
        if(sort<0||sort>3)return fail(tr("Invalid section sorting."));
        return mutate([&](QJsonObject &doc,QString &){
            auto p=doc.value("libraryPreferences").toObject();
            if(p.isEmpty())p=QJsonObject{{"grouping",4},{"sorting",0},{"thumbnail",240}};
            p.insert("sections",sections);p.insert("sectionSort",sort);p.insert("compactSections",compact);
            doc.insert("libraryPreferences",p);return true;
        });
    }

    // An empty list clears the explicit assignment. It does not delete the image.
    Q_INVOKABLE bool assign(const QUrl &image, const QStringList &displayIds) {
        return assignMany(QVariantList{QVariant::fromValue(image)}, displayIds);
    }

    // One transaction for bulk assignment; invalid input changes nothing.
    Q_INVOKABLE bool assignMany(const QVariantList &images, const QStringList &displayIds) {
        if (images.isEmpty()) return fail(tr("No images selected."));
        return mutate([&](QJsonObject &doc, QString &message) {
            const auto displays = doc.value("displays").toObject();
            QJsonArray ids;
            for (const auto &id : displayIds) {
                if (!displays.contains(id)) { message = tr("Unknown display ID."); return false; }
                if (!ids.contains(id)) ids.append(id);
            }
            auto assignments = doc.value("assignments").toObject();
            for (const auto &image : images) {
                const QString key = imageKey(image.toUrl());
                if (key.isEmpty()) { message = tr("Select an absolute local image path."); return false; }
                if (ids.isEmpty()) assignments.remove(key); else assignments.insert(key,ids);
            }
            doc.insert("assignments",assignments); return true;
        });
    }

    // Set membership is separate from solo eligibility; one image per display,
    // arbitrary group size, independent of filenames and folder layout.
    Q_INVOKABLE QString saveSet(const QString &id, const QString &name, const QVariantMap &members) {
        if (name.trimmed().isEmpty() || members.size()<2) {
            fail(tr("A wallpaper set needs a name and at least two displays.")); return {};
        }
        const QString key = id.isEmpty() ? QUuid::createUuid().toString(QUuid::WithoutBraces) : id;
        const bool ok = mutate([&](QJsonObject &doc, QString &message) {
            auto sets = doc.value("sets").toObject();
            if (!id.isEmpty() && !sets.contains(id)) { message = tr("Unknown wallpaper set."); return false; }
            const auto displays = doc.value("displays").toObject();
            QJsonObject map;
            for (auto it=members.cbegin(); it!=members.cend(); ++it) {
                const QString image = imageKey(it.value().toUrl());
                if (!displays.contains(it.key()) || image.isEmpty()) {
                    message = tr("Invalid display or image in wallpaper set."); return false;
                }
                map.insert(it.key(),image);
            }
            auto record=sets.value(key).toObject();
            record.insert("name",name.trimmed());record.insert("members",map);
            sets.insert(key,record);
            doc.insert("sets",sets); return true;
        });
        return ok ? key : QString();
    }

    // One locked, atomic catalogue mutation for the entire approved batch.
    // Compare canonical display->image membership, not names or filenames.
    Q_INVOKABLE QStringList saveCompanionBatch(const QVariantList &drafts,const QString &collectionId) {
        if(drafts.isEmpty()){fail(tr("Approve at least one companion set."));return {};}
        QStringList created;
        const bool ok=mutate([&](QJsonObject &doc,QString &message){
            auto sets=doc.value("sets").toObject();
            auto collections=doc.value("collections").toObject();
            if(!collectionId.isEmpty()&&!collections.contains(collectionId)){
                message=tr("Destination collection no longer exists.");return false;
            }
            const auto displays=doc.value("displays").toObject();
            for(const auto &draft:drafts){
                const auto row=draft.toMap();
                if(!appendCompanionSet(sets,displays,row.value("name").toString(),
                    row.value("members").toMap(),created,message))return false;
            }
            if(!collectionId.isEmpty()){
                auto record=collections.value(collectionId).toObject();
                auto refs=record.value("sets").toArray();
                for(const auto &id:created){
                    refs.append(id);
                    auto scene=sets.value(id).toObject();
                    scene.insert("collectionOwned",true);sets.insert(id,scene);
                }
                record.insert("sets",refs);collections.insert(collectionId,record);
                doc.insert("collections",collections);
            }
            doc.insert("sets",sets);return true;
        });
        return ok?created:QStringList{};
    }
    Q_INVOKABLE bool removeSet(const QString &id) {
        return mutate([&](QJsonObject &doc, QString &message) {
            auto sets = doc.value("sets").toObject();
            if (!sets.contains(id)) { message = tr("Unknown wallpaper set."); return false; }
            sets.remove(id); doc.insert("sets",sets);
            // Collections reference stable set IDs, not copies of membership.
            if(doc.contains("collections")){
                auto collections=doc.value("collections").toObject();
                for(auto it=collections.begin();it!=collections.end();++it){
                    auto row=it.value().toObject();auto refs=row.value("sets").toArray();
                    for(int i=refs.size()-1;i>=0;--i)if(refs.at(i).toString()==id)refs.removeAt(i);
                    row.insert("sets",refs);
                    if(row.contains("setOrder")){
                        auto order=row.value("setOrder").toArray();
                        for(int i=order.size()-1;i>=0;--i)if(order.at(i).toString()==id)order.removeAt(i);
                        if(order.isEmpty())row.remove("setOrder");else row.insert("setOrder",order);
                    }
                    it.value()=row;
                }
                doc.insert("collections",collections);
            }
            return true;
        });
    }

    // A collection is a named pool of individual images and/or saved sets.
    // It has no display membership, timer or playback state of its own.
    Q_INVOKABLE QString saveCollection(const QString &id,const QVariantMap &expected,
            const QString &name,const QVariantList &images,const QStringList &setIds) {
        return saveCollectionSources(id,expected,name,images,setIds,expected.value("folders").toMap(),expected.value("excludedImages").toList());
    }
    Q_INVOKABLE QString saveCollectionSources(const QString &id,const QVariantMap &expected,
            const QString &name,const QVariantList &images,const QStringList &setIds,
            const QVariantMap &folders,const QVariantList &excludedImages) {
        return saveCollectionOrdered(id,expected,name,images,setIds,folders,excludedImages,
            expected.value("orderMode","shuffle").toString(),expected.value("imageOrder").toList(),expected.value("setOrder").toList());
    }
    // A sequence is a collection preference, never a playback session or membership source.
    Q_INVOKABLE QString saveCollectionOrdered(const QString &id,const QVariantMap &expected,
            const QString &name,const QVariantList &images,const QStringList &setIds,
            const QVariantMap &folders,const QVariantList &excludedImages,const QString &mode,
            const QVariantList &imageOrder,const QVariantList &setOrder) {
        if(name.trimmed().isEmpty()){fail(tr("Enter a collection name."));return {};}
        if(mode!="shuffle"&&mode!="custom"&&mode!="filename"){fail(tr("Invalid collection order mode."));return {};}
        const auto key=id.isEmpty()?QUuid::createUuid().toString(QUuid::WithoutBraces):id;
        const bool ok=mutate([&](QJsonObject &doc,QString &message){
            auto collections=doc.value("collections").toObject();
            if(!id.isEmpty()&&(!collections.contains(id)||collections.value(id).toObject()!=QJsonObject::fromVariantMap(expected))){
                message=tr("Collection changed elsewhere. Reload before saving.");return false;
            }
            QJsonArray urls,refs;
            for(const auto &image:images){
                const auto url=imageKey(image.toUrl());
                if(url.isEmpty()){message=tr("Collection images must be absolute local image paths.");return false;}
                if(!urls.contains(url))urls.append(url);
            }
            auto sets=doc.value("sets").toObject();
            const auto oldRefs=collections.value(key).toObject().value("sets").toArray();
            for(const auto &set:setIds){
                if(!sets.contains(set)){message=tr("A selected wallpaper set no longer exists.");return false;}
                if(!refs.contains(set))refs.append(set);
            }
            const auto sources=QJsonObject::fromVariantMap(folders);
            if(!validFolders(sources)){message=tr("Invalid collection folders.");return false;}
            QJsonArray excluded;
            for(const auto &image:excludedImages){
                const auto url=imageKey(image.toUrl());
                if(url.isEmpty()){message=tr("Invalid excluded image path.");return false;}
                if(!excluded.contains(url))excluded.append(url);
            }
            QJsonObject record{{"name",name.trimmed()},{"images",urls},{"sets",refs}};
            if(expected.contains("monitorFolder")){
                auto rule=QJsonObject::fromVariantMap(expected.value("monitorFolder").toMap());
                rememberMonitorImages(rule,refs,sets);
                record.insert("monitorFolder",rule);
            }
            if(!sources.isEmpty())record.insert("folders",sources);
            if(!excluded.isEmpty())record.insert("excludedImages",excluded);
            QJsonArray orderedImages,orderedSets;
            for(const auto &entry:imageOrder){
                const auto url=imageKey(entry.toUrl());
                if(url.isEmpty()){message=tr("Invalid image in collection sequence.");return false;}
                // Folder-backed entries can disappear temporarily. Never add them to membership.
                if(excluded.contains(url)||(sources.isEmpty()&&!urls.contains(url)))continue;
                if(!orderedImages.contains(url))orderedImages.append(url);
            }
            for(const auto &entry:setOrder){
                const auto set=entry.toString();
                if(refs.contains(set)&&!orderedSets.contains(set))orderedSets.append(set);
            }
            if(mode!="shuffle")record.insert("orderMode",mode);
            if(!orderedImages.isEmpty())record.insert("imageOrder",orderedImages);
            if(!orderedSets.isEmpty())record.insert("setOrder",orderedSets);
            collections.insert(key,record);
            pruneCollectionScenes(sets,collections,oldRefs);
            doc.insert("collections",collections);doc.insert("sets",sets);return true;
        });
        return ok?key:QString();
    }
    // Matrix save: one locked transaction for row records, collection membership and order.
    // Existing rows retain their IDs; only explicitly collection-owned, unreferenced rows are pruned.
    // Unchanged legacy rows can have different membership or unavailable files.
    Q_INVOKABLE QString saveMonitorMatrix(const QString &id,const QVariantMap &expected,
            const QVariantMap &expectedRows,const QString &name,QStringList columns,
            const QVariantList &rows,const QString &mode) {
        return saveMonitorMatrixImpl(id,expected,expectedRows,name,columns,rows,mode,{}, {}, {});
    }
    Q_INVOKABLE QString saveMonitorMatrixFromFolder(const QString &id,const QVariantMap &expected,
            const QVariantMap &expectedRows,const QString &name,QStringList columns,
            const QVariantList &rows,const QString &mode,const QString &folder,const QVariantMap &tags,const QVariantList &ignored) {
        return saveMonitorMatrixImpl(id,expected,expectedRows,name,columns,rows,mode,folder,tags,ignored);
    }
    QString saveMonitorMatrixImpl(const QString &id,const QVariantMap &expected,
            const QVariantMap &expectedRows,const QString &name,QStringList columns,
            const QVariantList &rows,const QString &mode,const QString &folder,const QVariantMap &tags,const QVariantList &ignored) {
        if(name.trimmed().isEmpty() || (mode!="shuffle"&&mode!="custom"&&mode!="filename")){
            fail(tr("Enter a set name and valid playback order."));return {};
        }
        const int count=columns.size();columns.removeDuplicates();columns.sort();
        if(count<2||columns.size()!=count){fail(tr("Choose at least two distinct displays."));return {};}
        const auto key=id.isEmpty()?QUuid::createUuid().toString(QUuid::WithoutBraces):id;
        const bool ok=mutate([&](QJsonObject &doc,QString &message){
            auto collections=doc.value("collections").toObject();
            auto sets=doc.value("sets").toObject();
            const auto displays=doc.value("displays").toObject();
            if(!id.isEmpty()&&(!collections.contains(id)||collections.value(id).toObject()!=QJsonObject::fromVariantMap(expected))){
                message=tr("Set changed elsewhere. Reload before saving.");return false;
            }
            for(const auto &column:columns)if(!displays.contains(column)){
                message=tr("Unknown registered display.");return false;
            }
            auto record=collections.value(key).toObject();
            const auto oldRefs=record.value("sets").toArray();
            auto matchesSnapshot=[&](const QString &rowId){
                return sets.contains(rowId)&&expectedRows.contains(rowId)&&
                    sets.value(rowId).toObject()==QJsonObject::fromVariantMap(expectedRows.value(rowId).toMap());
            };
            for(const auto &ref:oldRefs)if(!matchesSnapshot(ref.toString())){
                message=tr("A saved monitor row changed elsewhere. Reload before saving.");return false;
            }
            QJsonArray refs;
            for(const auto &entry:rows){
                const auto row=entry.toMap();
                auto rowId=row.value("id").toString();
                const auto label=row.value("name").toString().trimmed();
                const auto members=row.value("members").toMap();
                if(!rowId.isEmpty()&&(!matchesSnapshot(rowId)||refs.contains(rowId))){
                    message=tr("A monitor row changed elsewhere or was selected twice.");return false;
                }
                QJsonObject map;
                for(auto it=members.cbegin();it!=members.cend();++it){
                    const auto url=imageKey(it.value().toUrl());
                    if(!displays.contains(it.key())||url.isEmpty()){
                        message=tr("Invalid display or image in monitor row.");return false;
                    }
                    map.insert(it.key(),url);
                }
                const auto previous=sets.value(rowId).toObject();
                const bool adopt=row.value("adopt").toBool();
                if(adopt){
                    if(rowId.isEmpty()||previous.value("collectionOwned").toBool()||
                       previous.value("members").toObject()!=map){
                        message=tr("The scene to reuse has changed. Review the set again.");return false;
                    }
                    for(const auto &value:collections)
                        if(value.toObject().value("sets").toArray().contains(rowId)){
                            message=tr("The scene now belongs to another set. Review the set again.");return false;
                        }
                }
                const bool unchanged=!rowId.isEmpty()&&previous.value("name").toString()==label&&
                    previous.value("members").toObject()==map;
                if(!unchanged||adopt){
                    if(label.isEmpty()||map.keys()!=columns){
                        message=tr("Complete every display cell before saving a new or edited row.");return false;
                    }
                    QSet<QString> used;
                    for(const auto &value:map){
                        const auto url=value.toString();
                        const QFileInfo file(QUrl(url).toLocalFile());
                        if(used.contains(url)||!file.isFile()||!file.isReadable()){
                            message=tr("New or edited rows need distinct readable images.");return false;
                        }
                        used.insert(url);
                    }
                    const bool newlyCreated=rowId.isEmpty();
                    if(!rowId.isEmpty()){
                        for(auto it=collections.begin();it!=collections.end();++it)
                            if(it.key()!=key&&it.value().toObject().value("sets").toArray().contains(rowId)){
                                message=tr("This monitor row is shared with another set. Add a new row instead.");return false;
                            }
                    }else rowId=QUuid::createUuid().toString(QUuid::WithoutBraces);
                    auto updated=previous;
                    updated.insert("name",label);updated.insert("members",map);
                    if(newlyCreated||adopt)updated.insert("collectionOwned",true);
                    sets.insert(rowId,updated);
                }
                refs.append(rowId);
            }
            // Don't remove the final playable row from an enabled arrangement
            // bound to this collection. Other groups and solo bindings are untouched.
            for(const auto &value:doc.value("rotationGroups").toObject()){
                const auto group=value.toObject();
                if(!group.value("enabled").toBool()||group.value("collectionId").toString()!=key)continue;
                QStringList members;
                for(const auto &member:group.value("members").toArray())members.append(member.toString());
                members.sort();
                bool playable=false;
                for(const auto &ref:refs){
                    const auto map=sets.value(ref.toString()).toObject().value("members").toObject();
                    if(map.keys()!=members)continue;
                    bool readable=true;
                    for(const auto &image:map){
                        const QFileInfo file(QUrl(image.toString()).toLocalFile());
                        if(!file.isFile()||!file.isReadable()){readable=false;break;}
                    }
                    if(readable){playable=true;break;}
                }
                if(!playable){message=tr("This change would leave an active arrangement without a playable row.");return false;}
            }
            record.insert("name",name.trimmed());
            if(!record.contains("images"))record.insert("images",QJsonArray{});
            record.insert("sets",refs);
            if(mode=="shuffle")record.remove("orderMode");else record.insert("orderMode",mode);
            if(refs.isEmpty())record.remove("setOrder");else record.insert("setOrder",refs);
            if(!folder.isEmpty()){
                QJsonArray seen;
                for(const auto &entry:ignored){const auto url=imageKey(entry.toUrl());if(!url.isEmpty()&&!seen.contains(url))seen.append(url);}
                QJsonObject rule{{"path",folder},{"tags",QJsonObject::fromVariantMap(tags)},{"seen",seen}};
                if(!validMonitorFolder(rule,displays)||tags.keys()!=columns){
                    message=tr("Choose a distinct monitor tag for each display before linking a folder.");return false;
                }
                record.insert("monitorFolder",rule);
            }
            if(record.contains("monitorFolder")){
                auto rule=record.value("monitorFolder").toObject();
                rememberMonitorImages(rule,refs,sets);record.insert("monitorFolder",rule);
            }
            collections.insert(key,record);
            pruneCollectionScenes(sets,collections,oldRefs);
            doc.insert("sets",sets);doc.insert("collections",collections);return true;
        });
        return ok?key:QString();
    }

    // An explicit link is separate from single-monitor folder membership.
    // Keep existing rows and their identities, including manually corrected mappings.
    Q_INVOKABLE bool linkMonitorFolder(const QString &id,const QVariantMap &expected,
            const QString &folder,const QVariantMap &tags){
        return mutate([&](QJsonObject &doc,QString &message){
            auto collections=doc.value("collections").toObject();
            auto record=collections.value(id).toObject();
            if(record.isEmpty()||record!=QJsonObject::fromVariantMap(expected)){
                message=tr("Set changed elsewhere. Reload before linking.");return false;
            }
            if(folder.isEmpty())record.remove("monitorFolder");
            else{
                auto rule=record.value("monitorFolder").toObject();
                const auto tagObject=QJsonObject::fromVariantMap(tags);
                if(rule.value("path").toString()!=folder||rule.value("tags").toObject()!=tagObject)
                    rule=QJsonObject{{"path",folder},{"tags",tagObject},{"seen",QJsonArray{}}};
                if(!validMonitorFolder(rule,doc.value("displays").toObject())){
                    message=tr("Choose a distinct monitor tag for each display before linking a folder.");return false;
                }
                rememberMonitorImages(rule,record.value("sets").toArray(),doc.value("sets").toObject());
                record.insert("monitorFolder",rule);
            }
            collections.insert(id,record);doc.insert("collections",collections);return true;
        });
    }

    // Only pair uniquely tagged images in the same directory. Matching stems
    // take precedence; the existing Duo/Sets convention permits one otherwise
    // unambiguous complete group in a dedicated directory.
    static QVariantList monitorFolderRows(const QVariantMap &rule,const QStringList &files){
        const auto tags=rule.value("tags").toMap();
        if(tags.size()<2)return {};
        QMap<QString,QString> byTag;
        for(auto it=tags.cbegin();it!=tags.cend();++it)byTag.insert(it.value().toString().trimmed().toLower(),it.key());
        const auto root=QDir::cleanPath(rule.value("path").toString());
        const auto seenList=rule.value("seen").toStringList();
        const QSet<QString> seen(seenList.cbegin(),seenList.cend());
        QMap<QString,QStringList> byFolder;
        for(const auto &value:files){
            const auto url=imageKey(QUrl(value));
            if(url.isEmpty())continue;
            const QFileInfo info(QUrl(url).toLocalFile());
            const auto folder=QDir::cleanPath(info.absolutePath());
            if(folder!=root&&!folder.startsWith(root.endsWith('/')?root:root+"/"))continue;
            if(!info.isFile()||!info.isReadable())continue;
            auto &list=byFolder[folder];if(!list.contains(url))list.append(url);
        }
        auto identify=[&](const QString &url){
            const auto original=QFileInfo(QUrl(url).toLocalFile()).completeBaseName();
            const auto base=original.toLower();
            QString tag,stem;
            for(auto it=byTag.cbegin();it!=byTag.cend();++it){
                const QRegularExpression pattern("(?<![a-z0-9])"+QRegularExpression::escape(it.key())+"(?![a-z0-9])");
                auto matches=pattern.globalMatch(base);
                if(!matches.hasNext())continue;
                const auto match=matches.next();
                if(!tag.isEmpty()||matches.hasNext())return QPair<QString,QString>{};
                tag=it.key();
                auto left=original.left(match.capturedStart()),right=original.mid(match.capturedEnd());
                left.remove(QRegularExpression("[\\s_.-]+$"));
                right.remove(QRegularExpression("^[\\s_.-]+"));
                stem=(left+(left.isEmpty()||right.isEmpty()?QString():QString(" "))+right).trimmed();
            }
            return qMakePair(tag,stem);
        };
        QVariantList rows;
        for(auto f=byFolder.cbegin();f!=byFolder.cend();++f){
            QMap<QString,QStringList> stems;
            for(const auto &url:f.value()){const auto info=identify(url);if(!info.first.isEmpty())stems[info.second.toLower().simplified()].append(url);}
            auto append=[&](const QStringList &urls,QString name){
                if(urls.size()!=tags.size())return;
                QVariantMap members;
                for(const auto &url:urls){
                    const auto tag=identify(url).first,display=byTag.value(tag);
                    if(display.isEmpty()||members.contains(display)||seen.contains(url))return;
                    members.insert(display,url);
                }
                rows.append(QVariantMap{{"name",name.trimmed().isEmpty()?QFileInfo(f.key()).fileName():name.trimmed()},{"members",members}});
            };
            bool hasStemGroup=false;
            for(auto it=stems.cbegin();it!=stems.cend();++it)if(it.value().size()>1){
                hasStemGroup=true;append(it.value(),identify(it.value().first()).second);
            }
            if(!hasStemGroup){
                // Match the review editor: ignore unrelated untagged extras,
                // but do not choose between duplicate monitor tags.
                QStringList taggedFiles;
                for(const auto &url:f.value())if(!identify(url).first.isEmpty())taggedFiles.append(url);
                append(taggedFiles,QFileInfo(f.key()).fileName());
            }
        }
        return rows;
    }

    // Re-read under the catalogue lock; never overwrite concurrent edits.
    bool importMonitorFolderRows(const QString &id,const QVariantMap &expectedRule,const QStringList &files){
        if(monitorFolderRows(expectedRule,files).isEmpty())return false;
        bool added=false;
        const bool ok=mutate([&](QJsonObject &doc,QString &message){
            auto collections=doc.value("collections").toObject(),sets=doc.value("sets").toObject();
            auto record=collections.value(id).toObject();
            auto rule=record.value("monitorFolder").toObject();
            if(rule!=QJsonObject::fromVariantMap(expectedRule)){
                message=tr("Monitor folder link changed elsewhere.");return false;
            }
            auto refs=record.value("sets").toArray();
            rememberMonitorImages(rule,refs,sets);
            auto order=record.value("setOrder").toArray();
            for(const auto &entry:monitorFolderRows(rule.toVariantMap(),files)){
                auto row=QJsonObject::fromVariantMap(entry.toMap());
                const auto members=row.value("members").toObject();
                QString key;
                for(auto it=sets.constBegin();it!=sets.constEnd();++it)
                    if(it.value().toObject().value("members").toObject()==members){key=it.key();break;}
                if(key.isEmpty()){
                    key=QUuid::createUuid().toString(QUuid::WithoutBraces);
                    row.insert("collectionOwned",true);sets.insert(key,row);
                }
                if(!refs.contains(key)){refs.append(key);if(record.contains("setOrder"))order.append(key);added=true;}
            }
            rememberMonitorImages(rule,refs,sets);
            record.insert("monitorFolder",rule);record.insert("sets",refs);
            if(record.contains("setOrder"))record.insert("setOrder",order);
            collections.insert(id,record);doc.insert("collections",collections);doc.insert("sets",sets);return true;
        });
        return ok&&added;
    }

    // Catalogues reference existing collections, not their current artwork.
    // Display IDs are persistent registry identities; disconnected displays
    // remain valid. No normal playback binding is changed by these operations.
    Q_INVOKABLE QString saveSuperSet(const QString &id,const QVariantMap &expected,
                                      const QVariantMap &draft){
        const auto key=id.isEmpty()?QUuid::createUuid().toString(QUuid::WithoutBraces):id;
        const bool ok=mutate([&](QJsonObject &doc,QString &message){
            if(!id.isEmpty()&&doc.value("activeSuperSet").toObject().value("id").toString()==id){
                message=tr("Stop this Catalogue before editing its definition.");return false;
            }
            auto profiles=doc.value("superSets").toObject();
            if(!id.isEmpty()&&(!profiles.contains(id)||
                profiles.value(id).toObject()!=QJsonObject::fromVariantMap(expected))){
                message=tr("Catalogue changed elsewhere. Reload before saving.");return false;
            }
            auto row=QJsonObject::fromVariantMap(draft);
            if(row.value("name").isString())row.insert("name",row.value("name").toString().trimmed());
            if(!validSuperSet(row,doc.value("collections").toObject(),doc.value("displays").toObject())){
                message=tr("Choose a Catalogue name, unique existing sets, valid displays and fallback options.");return false;
            }
            profiles.insert(key,row);doc.insert("superSets",profiles);return true;
        });
        return ok?key:QString();
    }

    Q_INVOKABLE bool removeSuperSet(const QString &id,const QVariantMap &expected){
        return mutate([&](QJsonObject &doc,QString &message){
            if(doc.value("activeSuperSet").toObject().value("id").toString()==id){
                message=tr("Stop this Catalogue before deleting it.");return false;
            }
            auto profiles=doc.value("superSets").toObject();
            if(!profiles.contains(id)||profiles.value(id).toObject()!=QJsonObject::fromVariantMap(expected)){
                message=tr("Catalogue changed elsewhere. Reload before deleting.");return false;
            }
            profiles.remove(id);
            if(profiles.isEmpty())doc.remove("superSets");else doc.insert("superSets",profiles);
            return true;
        });
    }

    // One active profile, with stable independent bindings preserved underneath.
    // Reject conflicting named groups rather than silently disabling them.
    bool startSuperSet(const QString &id,const QVariantMap &expected,int seconds,const QVariantMap *reviewed=nullptr){
        return mutate([&](QJsonObject &doc,QString &message){
            const auto row=doc.value("superSets").toObject().value(id).toObject();
            if(row.isEmpty()||row!=QJsonObject::fromVariantMap(expected)||seconds<5||seconds>86400){
                message=tr("Review the Catalogue and choose a valid playback interval.");return false;
            }
            if(doc.contains("activeSuperSet")){
                message=tr("Stop the active Catalogue before starting another.");return false;
            }
            const auto members=row.value("members").toArray();
            auto groups=doc.value("rotationGroups").toObject();
            QJsonObject overlaps;
            for(auto it=groups.constBegin();it!=groups.constEnd();++it){
                const auto group=it.value().toObject();
                if(!group.value("enabled").toBool())continue;
                for(const auto &member:group.value("members").toArray())if(members.contains(member)){
                    overlaps.insert(it.key(),group);break;
                }
            }
            if(reviewed){
                if(overlaps!=QJsonObject::fromVariantMap(*reviewed)){
                    message=tr("Playback arrangements changed. Review them before starting the Catalogue.");return false;
                }
                for(auto it=overlaps.constBegin();it!=overlaps.constEnd();++it){
                    auto group=it.value().toObject();group.insert("enabled",false);groups.insert(it.key(),group);
                }
                doc.insert("rotationGroups",groups);
            }else if(!overlaps.isEmpty()){
                message=tr("Stop overlapping synchronised playback before starting the Catalogue.");return false;
            }
            doc.insert("activeSuperSet",QJsonObject{{"id",id},{"seconds",seconds}});return true;
        });
    }
    bool stopSuperSet(const QString &id){
        return mutate([&](QJsonObject &doc,QString &message){
            if(id.isEmpty()||doc.value("activeSuperSet").toObject().value("id").toString()!=id){
                message=tr("The Catalogue is no longer active.");return false;
            }
            doc.remove("activeSuperSet");return true;
        });
    }
    bool setSuperSetInterval(const QString &id,int seconds){
        return mutate([&](QJsonObject &doc,QString &message){
            auto active=doc.value("activeSuperSet").toObject();
            if(id.isEmpty()||active.value("id").toString()!=id||seconds<5||seconds>86400){
                message=tr("Invalid Catalogue or playback interval.");return false;
            }
            active.insert("seconds",seconds);doc.insert("activeSuperSet",active);return true;
        });
    }

    Q_INVOKABLE bool removeCollection(const QString &id,const QVariantMap &expected){
        return removeCollectionImpl(id,expected,{},nullptr);
    }
    Q_INVOKABLE bool removeReviewedCollection(const QString &id,const QVariantMap &expected,
                                             const QVariantMap &reviewedGroups,QStringList reviewedDisplays){
        reviewedDisplays.sort();
        return removeCollectionImpl(id,expected,reviewedGroups,&reviewedDisplays);
    }
private:
    bool removeCollectionImpl(const QString &id,const QVariantMap &expected,
                              const QVariantMap &reviewedGroups,const QStringList *reviewedDisplays){
        return mutate([&](QJsonObject &doc,QString &message){
            auto collections=doc.value("collections").toObject();
            if(!collections.contains(id)||collections.value(id).toObject()!=QJsonObject::fromVariantMap(expected)){
                message=tr("Set changed elsewhere. Reload before deleting.");return false;
            }
            // Require the user to remove a child/fallback reference explicitly.
            // Never silently change a saved narrative or its uncovered-display policy.
            for(const auto &value:doc.value("superSets").toObject()){
                const auto profile=value.toObject();
                for(const auto &child:profile.value("children").toArray())
                    if(child.toObject().value("collectionId").toString()==id){
                        message=tr("This set belongs to a Catalogue. Remove it from the Catalogue first.");return false;
                    }
                for(const auto &fallback:profile.value("fallbacks").toObject())
                    if(fallback.toObject().value("collectionId").toString()==id){
                        message=tr("This set is a Catalogue fallback. Change the fallback before deleting.");return false;
                    }
            }
            auto groups=doc.value("rotationGroups").toObject();
            QJsonObject affected;
            for(auto it=groups.constBegin();it!=groups.constEnd();++it)
                if(it.value().toObject().value("collectionId").toString()==id)affected.insert(it.key(),it.value());
            auto bindings=doc.value("displayCollections").toObject();
            QStringList displays;
            for(const auto &key:bindings.keys())if(bindings.value(key).toString()==id)displays.append(key);
            displays.sort();
            // Legacy callers cannot implicitly detach a group. Reviewed callers
            // must confirm every reference, including disabled arrangements.
            if(!reviewedDisplays&&!affected.isEmpty()){
                message=tr("This set is used by a saved synchronised arrangement.");return false;
            }
            if(affected!=QJsonObject::fromVariantMap(reviewedGroups)||(reviewedDisplays&&*reviewedDisplays!=displays)){
                message=tr("Playback settings changed. Review the set again before deleting.");return false;
            }
            for(const auto &key:affected.keys()){
                auto record=affected.value(key).toObject();
                record.remove("collectionId"); // All compatible sets, retaining enabled state and interval.
                groups.insert(key,record);
            }
            if(!affected.isEmpty())doc.insert("rotationGroups",groups);
            for(const auto &key:displays)bindings.remove(key);
            if(!displays.isEmpty())doc.insert("displayCollections",bindings);
            const auto removedRefs=collections.value(id).toObject().value("sets").toArray();
            collections.remove(id);
            auto sets=doc.value("sets").toObject();
            pruneCollectionScenes(sets,collections,removedRefs);
            doc.insert("collections",collections);doc.insert("sets",sets);
            return true;
        });
    }

public:
    // Setup independent binding: compare the full reviewed snapshot under
    // the same lock as the binding write. Never dismantle an active group.
    bool bindSetupIndependentCollection(const QString &display,const QString &id,const QVariantMap &expected){
        if(id.isEmpty())return fail(tr("Choose an individual wallpaper set."));
        return mutate([&](QJsonObject &doc,QString &message){
            if(!setupPlaybackSnapshotMatches(expected,doc.toVariantMap())||
                !doc.value("displays").toObject().contains(display)){
                message=tr("Playback configuration changed since setup review.");return false;
            }
            for(const auto &entry:doc.value("rotationGroups").toObject()){
                const auto group=entry.toObject();
                if(group.value("enabled").toBool()&&group.value("members").toArray().contains(display)){
                    message=tr("Display belongs to an active arrangement.");return false;
                }
            }
            const auto collection=doc.value("collections").toObject().value(id).toObject();
            bool usable=false;
            const auto excluded=collection.value("excludedImages").toArray();
            for(const auto &entry:collection.value("images").toArray()){
                const QFileInfo file(QUrl(entry.toString()).toLocalFile());
                if(!excluded.contains(entry)&&file.isFile()&&file.isReadable()){usable=true;break;}
            }
            const auto folders=collection.value("folders").toObject();
            for(auto it=folders.begin();it!=folders.end();++it){
                const QFileInfo info(it.key());
                if(it.value().toObject().value("enabled").toBool()&&info.isDir()&&info.isReadable()){usable=true;break;}
            }
            if(!usable){message=tr("The selected individual wallpaper set is unavailable.");return false;}
            auto bindings=doc.value("displayCollections").toObject();
            bindings.insert(display,id);doc.insert("displayCollections",bindings);return true;
        });
    }
    Q_INVOKABLE bool setDisplayCollection(const QString &display,const QString &expected,const QString &id){
        return applyDisplayCollection(display,expected,id,{},{});
    }
    // A confirmed switch must either change both records or leave both intact.
    bool applyDisplayCollection(const QString &display,const QString &expected,const QString &id,
                                const QString &groupId,const QVariantMap &expectedGroup){
        return mutate([&](QJsonObject &doc,QString &message){
            auto bindings=doc.value("displayCollections").toObject();
            if(!doc.value("displays").toObject().contains(display)){
                message=tr("Unknown registered display.");return false;
            }
            if(bindings.value(display).toString()!=expected){
                message=tr("Display collection changed elsewhere. Reload before applying.");return false;
            }
            if(!groupId.isEmpty()&&doc.value("activeSuperSet").toObject().value("id").toString()==groupId){
                const auto profile=doc.value("superSets").toObject().value(groupId).toObject();
                if(id.isEmpty()||profile!=QJsonObject::fromVariantMap(expectedGroup)||!profile.value("members").toArray().contains(display)){
                    message=tr("Catalogue playback changed. Review the displays again.");return false;
                }
                doc.remove("activeSuperSet");
            }else if(!groupId.isEmpty()){
                auto groups=doc.value("rotationGroups").toObject();
                auto group=groups.value(groupId).toObject();
                if(id.isEmpty()||!group.value("enabled").toBool()||
                   !group.value("members").toArray().contains(display)||
                   group!=QJsonObject::fromVariantMap(expectedGroup)){
                    message=tr("Synchronised playback changed. Review the displays again.");return false;
                }
                group.insert("enabled",false);
                groups.insert(groupId,group);
                doc.insert("rotationGroups",groups);
            }
            if(!id.isEmpty()){
                const auto collection=doc.value("collections").toObject().value(id).toObject();
                if(collection.isEmpty()||(collection.value("images").toArray().isEmpty()&&
                    collection.value("folders").toObject().isEmpty())){
                    message=tr("Choose a collection containing individual wallpapers.");return false;
                }
                const auto groups=doc.value("rotationGroups").toObject();
                for(const auto &v:groups){
                    const auto group=v.toObject();
                    if(group.value("enabled").toBool()&&group.value("members").toArray().contains(display)){
                        message=tr("Disable synchronised playback before changing this display's independent collection.");return false;
                    }
                }
                bindings.insert(display,id);
            }else bindings.remove(display);
            doc.insert("displayCollections",bindings);return true;
        });
    }
    Q_INVOKABLE QString canonicalImage(const QUrl &url)const{return imageKey(url);}
    Q_INVOKABLE QVariantMap collectionMembership(const QVariantMap &record,const QStringList &scanned,
            const QStringList &folderFiles,const QVariantMap &status)const{
        const auto folders=record.value("folders").toMap();
        bool ready=true;
        QStringList unavailable,waiting;
        for(auto it=folders.cbegin();it!=folders.cend();++it){
            if(!it.value().toMap().value("enabled").toBool())continue;
            auto state=status.value(it.key()).toString();
            const QFileInfo root(it.key());
            if(!root.isDir()||!root.isReadable())state="unavailable";
            if(state!="ready"){
                ready=false;
                if(state=="unavailable")unavailable.append(it.key());else waiting.append(it.key());
            }
        }
        QHash<QString,QString> spelling;
        for(const auto &url:scanned)spelling.insert(imageKey(QUrl(url)),url);
        QSet<QString> excluded,seen,dynamicSeen;
        for(const auto &v:record.value("excludedImages").toList())excluded.insert(imageKey(v.toUrl()));
        QStringList members,urls,dynamic;
        auto append=[&](const QString &key){
            if(key.isEmpty()||excluded.contains(key)||seen.contains(key))return;
            seen.insert(key);members.append(key);
            const QUrl url(key);const QFileInfo file(url.toLocalFile());
            if(file.isFile()&&file.isReadable())urls.append(spelling.value(key,url.toString()));
        };
        for(const auto &v:record.value("images").toList())append(imageKey(v.toUrl()));
        if(!folders.isEmpty())for(const auto &v:folderFiles){
            const auto key=imageKey(QUrl(v));
            if(key.isEmpty()||dynamicSeen.contains(key))continue;
            dynamicSeen.insert(key);dynamic.append(key);append(key);
        }
        return {{"members",members},{"urls",urls},{"dynamic",dynamic},{"ready",ready},
            {"unavailable",unavailable},{"waiting",waiting},{"total",members.size()}};
    }
    Q_INVOKABLE QVariantMap displayCollection(const QString &display,const QStringList &scanned) const {
        return displayCollectionWithFolders(display,scanned,{},{});
    }
    Q_INVOKABLE QVariantMap displayCollectionWithFolders(const QString &display,const QStringList &scanned,
            const QStringList &folderFiles,const QVariantMap &status)const{
        const auto id=data_.value("displayCollections").toObject().value(display).toString();
        if(id.isEmpty())return {};
        const auto record=data_.value("collections").toObject().value(id).toObject();
        auto result=collectionMembership(record.toVariantMap(),scanned,folderFiles,status);
        result.insert("id",id);result.insert("name",record.value("name").toString());
        const auto mode=record.value("orderMode").toString("shuffle");
        result.insert("orderMode",mode);
        if(mode=="custom"){
            // Match persisted canonical identities to the actual playable URL
            // spelling so escaped paths and aliases do not break ordering.
            QHash<QString,QString> available;
            for(const auto &url:result.value("urls").toStringList())available.insert(imageKey(QUrl(url)),url);
            QStringList ordered;
            for(const auto &entry:record.value("imageOrder").toArray()){
                const auto key=entry.toString();
                if(available.contains(key))ordered.append(available.value(key));
            }
            result.insert("imageOrder",ordered);
        }
        return result;
    }

    // Groups reserve registered identities, never connector names. Saved
    // configuration is inert until the playback integration is enabled.
    Q_INVOKABLE QString saveRotationGroup(const QString &id,const QVariantMap &expected,
            const QString &name,QStringList members,int minutes) {
        return saveRotationGroupCollection(id,expected,name,members,minutes,expected.value("collectionId").toString());
    }
    Q_INVOKABLE QString saveRotationGroupCollection(const QString &id,const QVariantMap &expected,
            const QString &name,QStringList members,int minutes,const QString &collectionId) {
        if(minutes<1||minutes>1440){fail(tr("Invalid interval."));return {};}
        const int seconds=expected.contains("seconds")&&expected.value("minutes").toInt()==minutes?
            expected.value("seconds").toInt():minutes*60;
        return saveRotationGroupDuration(id,expected,name,members,seconds,collectionId);
    }
    Q_INVOKABLE QString saveRotationGroupDuration(const QString &id,const QVariantMap &expected,
            const QString &name,QStringList members,int seconds,const QString &collectionId) {
        if(name.trimmed().isEmpty() || members.size()<2 || seconds<5 || seconds>86400) {
            fail(tr("Enter a name, at least two displays and a valid interval."));return {};
        }
        const int count=members.size();members.removeDuplicates();members.sort();
        if(members.size()!=count){fail(tr("Duplicate group member."));return {};}
        const QString key=id.isEmpty()?QUuid::createUuid().toString(QUuid::WithoutBraces):id;
        const bool ok=mutate([&](QJsonObject &doc,QString &message){
            auto groups=doc.value("rotationGroups").toObject();
            if(!id.isEmpty() && (!groups.contains(id) || groups.value(id).toObject()!=QJsonObject::fromVariantMap(expected))) {
                message=tr("Group changed elsewhere. Reload before saving.");return false;
            }
            const auto displays=doc.value("displays").toObject();
            QJsonArray ids;
            for(const auto &member:members) {
                if(!displays.contains(member)){message=tr("Unknown registered display.");return false;}
                for(auto it=groups.begin();it!=groups.end();++it)
                    if(it.key()!=key && it.value().toObject().value("members").toArray().contains(member)){
                        message=tr("A display already belongs to another rotation group.");return false;
                    }
                ids.append(member);
            }
            if(!collectionId.isEmpty()&&!doc.value("collections").toObject().contains(collectionId)){
                message=tr("Selected collection no longer exists.");return false;
            }
            auto record=groups.value(key).toObject();
            if(collectionId.isEmpty())record.remove("collectionId");else record.insert("collectionId",collectionId);
            if(record.value("enabled").toBool() && record.value("members").toArray()!=ids){message=tr("Disable group playback before changing membership.");return false;}
            record.insert("name",name.trimmed());record.insert("members",ids);
            // Keep legacy minutes as a rounded-up fallback for older versions.
            record.insert("minutes",(seconds+59)/60);record.insert("seconds",seconds);
            if(!record.contains("enabled"))record.insert("enabled",false);
            groups.insert(key,record);doc.insert("rotationGroups",groups);return true;
        });
        return ok?key:QString();
    }
    // Rename only: do not rewrite membership, source, duration or enabled state.
    Q_INVOKABLE bool renameArrangement(const QString &id,const QString &expectedName,const QString &name){
        if(id.isEmpty()||name.trimmed().isEmpty()){fail(tr("Enter an arrangement name."));return false;}
        return mutate([&](QJsonObject &doc,QString &message){
            auto groups=doc.value("rotationGroups").toObject();
            auto record=groups.value(id).toObject();
            if(record.isEmpty()||record.value("name").toString()!=expectedName){
                message=tr("Arrangement name changed elsewhere. Reopen the rename dialogue.");return false;
            }
            record.insert("name",name.trimmed());groups.insert(id,record);
            doc.insert("rotationGroups",groups);return true;
        });
    }
    // Direct synchronised playback: find an existing exact member layout or create
    // an internal record. Validate the complete pool before committing anything.
    Q_INVOKABLE QString startSynchronisedPlayback(QStringList members,const QString &collectionId,int seconds){
        return startSynchronisedImpl(members,collectionId,seconds,nullptr);
    }
    // Wizard calls must create a new arrangement, not overwrite even a
    // disabled saved group. The optimistic check runs inside the same lock.
    QString startSetupSynchronisedPlayback(const QStringList &members,int seconds,const QVariantMap &expected,const QString &collectionId={}){
        return startSynchronisedImpl(members,collectionId,seconds,&expected);
    }
    static bool setupPlaybackSnapshotMatches(const QVariantMap &expected,const QVariantMap &latest){
        const auto a=QJsonObject::fromVariantMap(expected),b=QJsonObject::fromVariantMap(latest);
        for(const auto &key:{"displays","libraryFolders","sets","assignments","rotationGroups","displayCollections","collections","superSets","activeSuperSet"})
            if(a.value(key)!=b.value(key))return false;
        return true;
    }
    // Change an active arrangement in place, checking the original group
    // under the same lock as readable-set validation and the final write.
    QString switchSynchronisedCollection(const QString &id,const QVariantMap &expected,
                                         const QString &collectionId,int seconds){
        if(id.isEmpty()||!expected.value("enabled").toBool()){
            fail(tr("Synchronised playback is no longer active."));return {};
        }
        return startSynchronisedImpl(expected.value("members").toStringList(),collectionId,seconds,nullptr,id,&expected);
    }
    QString startSynchronisedImpl(QStringList members,const QString &collectionId,int seconds,const QVariantMap *expected,
                                  const QString &switchId={},const QVariantMap *expectedGroup=nullptr){
        const int count=members.size();members.removeDuplicates();members.sort();
        if(count<2||members.size()!=count||seconds<5||seconds>86400){
            fail(tr("Choose at least two distinct displays and a valid interval."));return {};
        }
        QString key;
        const bool ok=mutate([&](QJsonObject &doc,QString &message){
            if(expected&&!setupPlaybackSnapshotMatches(*expected,doc.toVariantMap())){
                message=tr("Playback configuration changed since setup review.");return false;
            }
            const auto displays=doc.value("displays").toObject();
            const auto collections=doc.value("collections").toObject();
            QJsonArray ids;
            QStringList labels;
            for(const auto &id:members){
                if(!displays.contains(id)){message=tr("Unknown registered display.");return false;}
                ids.append(id);labels.append(displays.value(id).toObject().value("label").toString());
            }
            if(!collectionId.isEmpty()&&!collections.contains(collectionId)){
                message=tr("Selected collection no longer exists.");return false;
            }
            const auto allowed=collections.value(collectionId).toObject().value("sets").toArray();
            const auto sets=doc.value("sets").toObject();
            bool hasReadable=false;
            for(auto it=sets.begin();it!=sets.end();++it){
                if(!collectionId.isEmpty()&&!allowed.contains(it.key()))continue;
                const auto map=it.value().toObject().value("members").toObject();
                if(map.keys()!=members)continue;
                bool readable=true;
                for(const auto &v:map){
                    const QUrl url(v.toString());const QFileInfo info(url.toLocalFile());
                    if(imageKey(url).isEmpty()||!info.isFile()||!info.isReadable()){readable=false;break;}
                }
                if(readable){hasReadable=true;break;}
            }
            if(!hasReadable){message=tr("No complete readable wallpaper sets match these displays and the chosen collection.");return false;}
            auto groups=doc.value("rotationGroups").toObject();
            if(expectedGroup&&(!groups.contains(switchId)||
                groups.value(switchId).toObject()!=QJsonObject::fromVariantMap(*expectedGroup)||
                !groups.value(switchId).toObject().value("enabled").toBool())){
                message=tr("Arrangement changed elsewhere. Reopen the playback dialog.");return false;
            }
            for(auto it=groups.begin();it!=groups.end();++it){
                const auto old=it.value().toObject().value("members").toArray();
                auto oldIds=old.toVariantList();
                QStringList sorted;for(const auto &v:oldIds)sorted.append(v.toString());sorted.sort();
                if(sorted==members&&!expected){key=it.key();continue;}
                for(const auto &id:members)if(old.contains(id)){
                    message=tr("A display belongs to another saved synchronised arrangement. Edit or remove that arrangement in Advanced playback first.");return false;
                }
            }
            if(expectedGroup&&key!=switchId){
                message=tr("Arrangement membership changed. Reopen the playback dialog.");return false;
            }
            if(key.isEmpty())key=QUuid::createUuid().toString(QUuid::WithoutBraces);
            auto record=groups.value(key).toObject();
            if(!record.contains("name"))record.insert("name",labels.join(" + "));
            record.insert("members",ids);record.insert("seconds",seconds);record.insert("minutes",(seconds+59)/60);
            record.insert("enabled",true);
            if(collectionId.isEmpty())record.remove("collectionId");else record.insert("collectionId",collectionId);
            if(!expected){
                const auto activeId=doc.value("activeSuperSet").toObject().value("id").toString();
                const auto profile=doc.value("superSets").toObject().value(activeId).toObject();
                for(const auto &member:profile.value("members").toArray())if(ids.contains(member)){
                    doc.remove("activeSuperSet");break;
                }
            }
            groups.insert(key,record);doc.insert("rotationGroups",groups);return true;
        });
        return ok?key:QString();
    }

    Q_INVOKABLE bool setRotationGroupEnabled(const QString &id,const QVariantMap &expected,bool enabled) {
        return mutate([&](QJsonObject &doc,QString &message){
            auto groups=doc.value("rotationGroups").toObject();
            auto record=groups.value(id).toObject();
            if(!groups.contains(id)||record!=QJsonObject::fromVariantMap(expected)){
                message=tr("Group changed elsewhere. Reload before changing playback.");return false;
            }
            record.insert("enabled",enabled);groups.insert(id,record);doc.insert("rotationGroups",groups);return true;
        });
    }
    Q_INVOKABLE bool removeRotationGroup(const QString &id,const QVariantMap &expected) {
        return mutate([&](QJsonObject &doc,QString &message){
            auto groups=doc.value("rotationGroups").toObject();
            if(!groups.contains(id)||groups.value(id).toObject()!=QJsonObject::fromVariantMap(expected)){
                message=tr("Group changed elsewhere. Reload before deleting.");return false;
            }
            groups.remove(id);doc.insert("rotationGroups",groups);return true;
        });
    }

    // Manual configuration and dismissing the invitation are not wizard completion.
    Q_INVOKABLE bool dismissSetupInvitation() {
        return mutate([](QJsonObject &doc, QString &) { doc.insert("setupInvitationDismissed",true); return true; });
    }

    // Wizard state is global and is only written when explicitly completed or skipped.
    Q_INVOKABLE bool setSetupCompleted(bool completed) {
        return mutate([&](QJsonObject &doc, QString &) { doc.insert("setupCompleted",completed); return true; });
    }
signals:
    void changed();
private:
    QString path_, error_;
    QJsonObject data_;
    static QJsonObject empty() {
        return {{"schemaVersion",1},{"setupCompleted",false},{"displays",QJsonObject{}},
                {"assignments",QJsonObject{}},{"sets",QJsonObject{}}};
    }
    static QString imageKey(const QUrl &url) {
        if (!url.isLocalFile() || !url.host().isEmpty() || url.hasQuery() || url.hasFragment()
            || !QDir::isAbsolutePath(url.toLocalFile())) return {};
        return QUrl::fromLocalFile(QDir::cleanPath(url.toLocalFile())).toString(QUrl::FullyEncoded);
    }
    // Never infer legacy ownership from a name or missing file. Only scenes
    // created for a collection or explicitly adopted may be removed when
    // the last reference disappears.
    static void pruneCollectionScenes(QJsonObject &sets,const QJsonObject &collections,const QJsonArray &candidates){
        QSet<QString> referenced;
        for(const auto &record:collections)
            for(const auto &ref:record.toObject().value("sets").toArray())referenced.insert(ref.toString());
        for(const auto &ref:candidates){
            const auto id=ref.toString();
            if(!referenced.contains(id)&&sets.value(id).toObject().value("collectionOwned").toBool())
                sets.remove(id);
        }
    }
    // Shared with the library's explicit companion batch save.
    static bool appendCompanionSet(QJsonObject &sets,const QJsonObject &displays,const QString &label,
            const QVariantMap &members,QStringList &created,QString &message) {
        const auto name=label.trimmed();
        if(name.isEmpty()||members.size()<2){message=tr("Each set needs a name and at least two displays.");return false;}
        QJsonObject map;
        QSet<QString> used;
        for(auto it=members.cbegin();it!=members.cend();++it){
            const auto key=imageKey(it.value().toUrl());
            const QFileInfo file(QUrl(key).toLocalFile());
            if(!displays.contains(it.key())||key.isEmpty()||used.contains(key)||!file.isFile()||!file.isReadable()){
                message=tr("A proposed set contains an unavailable display, duplicate image or unreadable file.");return false;
            }
            used.insert(key);map.insert(it.key(),key);
        }
        for(const auto &existing:sets)if(existing.toObject().value("members").toObject()==map){
            message=tr("A matching set already exists. Refresh the proposals before saving.");return false;
        }
        const auto id=QUuid::createUuid().toString(QUuid::WithoutBraces);
        sets.insert(id,QJsonObject{{"name",name},{"members",map}});
        created.append(id);
        return true;
    }
    static bool validId(const QString &id) {
        const QUuid uuid(id);
        return !uuid.isNull() && uuid.toString(QUuid::WithoutBraces)==id;
    }
    static void rememberMonitorImages(QJsonObject &rule,const QJsonArray &refs,const QJsonObject &sets){
        auto seen=rule.value("seen").toArray();
        for(const auto &ref:refs)for(const auto &url:sets.value(ref.toString()).toObject().value("members").toObject())
            if(!seen.contains(url))seen.append(url);
        rule.insert("seen",seen);
    }
    static bool validMonitorFolder(const QJsonObject &rule,const QJsonObject &displays){
        const auto path=rule.value("path").toString();
        const auto tags=rule.value("tags").toObject();
        if(!QDir::isAbsolutePath(path)||QDir::cleanPath(path)!=path||tags.size()<2||!rule.value("seen").isArray())return false;
        QSet<QString> used;
        for(auto it=tags.constBegin();it!=tags.constEnd();++it){
            const auto tag=it.value().toString().trimmed().toLower();
            if(!displays.contains(it.key())||tag.isEmpty()||used.contains(tag))return false;
            used.insert(tag);
        }
        for(const auto &url:rule.value("seen").toArray())
            if(!url.isString()||imageKey(QUrl(url.toString()))!=url.toString())return false;
        return true;
    }
    static bool validFolders(const QJsonObject &folders) {
        for(auto it=folders.begin();it!=folders.end();++it) {
            const auto row=it.value().toObject();
            if(!QDir::isAbsolutePath(it.key()) || QDir::cleanPath(it.key())!=it.key() ||
                !it.value().isObject() || !row.value("enabled").isBool() ||
                !row.value("recursive").isBool())return false;
        }
        return true;
    }
    static bool validSuperSet(const QJsonObject &row,const QJsonObject &collections,
                              const QJsonObject &displays){
        const auto mode=row.value("orderMode").toString();
        if(!row.value("name").isString()||row.value("name").toString().trimmed().isEmpty()||
            (mode!="shuffle"&&mode!="filename"&&mode!="custom")||
            !row.value("members").isArray()||!row.value("children").isArray()||
            !row.value("fallbacks").isObject())return false;
        QSet<QString> members,children;
        for(const auto &member:row.value("members").toArray()){
            const auto id=member.toString();
            if(!member.isString()||!displays.contains(id)||members.contains(id))return false;
            members.insert(id);
        }
        if(members.isEmpty())return false;
        for(const auto &value:row.value("children").toArray()){
            const auto child=value.toObject();
            const auto id=child.value("collectionId").toString(),kind=child.value("kind").toString();
            if(!value.isObject()||!child.value("collectionId").isString()||
                !collections.contains(id)||children.contains(id))return false;
            if(kind=="single"){
                if(!child.value("displayId").isString()||!members.contains(child.value("displayId").toString()))return false;
            }else if(kind=="multi"){
                if(members.size()<2||child.contains("displayId"))return false;
            }else return false;
            children.insert(id);
        }
        if(children.isEmpty())return false;
        const auto fallbacks=row.value("fallbacks").toObject();
        for(auto it=fallbacks.constBegin();it!=fallbacks.constEnd();++it){
            const auto fallback=it.value().toObject();
            const auto policy=fallback.value("policy").toString();
            if(!members.contains(it.key())||!it.value().isObject())return false;
            if(policy=="set"){
                if(!fallback.value("collectionId").isString()||
                    !collections.contains(fallback.value("collectionId").toString()))return false;
            }else if(policy=="keep"||policy=="independent"||policy=="compatible"){
                if(fallback.contains("collectionId"))return false;
            }else return false;
        }
        return true;
    }
    static bool valid(const QJsonObject &doc) {
        if (doc.value("schemaVersion")!=QJsonValue(1) || !doc.value("setupCompleted").isBool()
            || !doc.value("displays").isObject() || !doc.value("assignments").isObject()
            || !doc.value("sets").isObject()) return false;
        if(doc.contains("setupInvitationDismissed")&&!doc.value("setupInvitationDismissed").isBool())return false;
        if(doc.contains("followWindowDisplay")&&!doc.value("followWindowDisplay").isBool())return false;
        if(doc.contains("expertControls")&&!doc.value("expertControls").isBool())return false;
        if (doc.contains("libraryFolders") && (!doc.value("libraryFolders").isObject() || !validFolders(doc.value("libraryFolders").toObject()))) return false;
        if (doc.contains("libraryPreferences")) {
            if (!doc.value("libraryPreferences").isObject()) return false;
            const auto p=doc.value("libraryPreferences").toObject();
            if(p.contains("sections")&&!p.value("sections").isBool())return false;
            if(p.contains("compactSections")&&!p.value("compactSections").isBool())return false;
            if(p.contains("sectionSort")){const auto v=p.value("sectionSort");const int n=v.toInt(-1);if(!v.isDouble()||v.toDouble()!=n||n<0||n>3)return false;}
            if(p.contains("playbackSidebarOpen")&&!p.value("playbackSidebarOpen").isBool())return false;
            if(p.contains("playbackSidebarWidth")){const auto w=p.value("playbackSidebarWidth");const int n=w.toInt(-1);if(!w.isDouble()||w.toDouble()!=n||(n!=0&&(n<260||n>1000)))return false;}
            if(p.contains("setsSidebarOpen")&&!p.value("setsSidebarOpen").isBool())return false;
            if(p.contains("setsSidebarWidth")){const auto w=p.value("setsSidebarWidth");const int n=w.toInt(-1);if(!w.isDouble()||w.toDouble()!=n||(n!=0&&(n<160||n>640)))return false;}
            if(p.contains("sidebarOpen")&&!p.value("sidebarOpen").isBool())return false;
            if(p.contains("sidebarWidth")){const auto w=p.value("sidebarWidth");const int n=w.toInt(-1);if(!w.isDouble()||w.toDouble()!=n||n<140||n>640)return false;}
            for (const auto &key:{QString("grouping"),QString("sorting"),QString("thumbnail")}) {
                const auto v=p.value(key);
                const int n=v.toInt(-1);
                if (!v.isDouble() || v.toDouble()!=n) return false;
                if (key=="thumbnail") {
                    // Old preset indices remain valid for migration on next save.
                    if (!((n>=0 && n<=2) || (n>=80 && n<=400))) return false;
                } else if (n<0 || n>(key=="grouping"?4:3)) return false;
            }
        }
        const auto displays=doc.value("displays").toObject();
        QSet<QString> hardwareKeys,portKeys;
        for (auto it=displays.begin(); it!=displays.end(); ++it) {
            const auto v=it.value().toObject();
            if (!validId(it.key()) || !it.value().isObject() || !v.value("label").isString()
                || v.value("label").toString().trimmed().isEmpty() || !v.value("connector").isString()
                || !v.value("hardwareKey").isString()) return false;
            const QString hw=v.value("hardwareKey").toString();
            if (!hw.isEmpty() && hardwareKeys.contains(hw)) return false;
            if (!hw.isEmpty()) hardwareKeys.insert(hw);
            // Optional fields keep existing schema-v1 catalogues readable.
            for (const auto &field : {QString("portKey"),QString("manufacturer"),QString("model")})
                if (v.contains(field) && !v.value(field).isString()) return false;
            const QString pk=v.value("portKey").toString();
            if (!pk.isEmpty()) {
                if (!hw.isEmpty() || portKeys.contains(pk) ||
                    pk!=DisplayIdentity::portKey(v.value("connector").toString(),
                        v.value("manufacturer").toString(),v.value("model").toString())) return false;
                portKeys.insert(pk);
            }
        }
        if(doc.contains("rotationGroups")) {
            if(!doc.value("rotationGroups").isObject())return false;
            const auto groups=doc.value("rotationGroups").toObject();
            QSet<QString> reserved;
            for(auto it=groups.begin();it!=groups.end();++it) {
                const auto row=it.value().toObject();
                const auto members=row.value("members").toArray();
                const auto period=row.value("minutes");
                const int minutes=period.toInt(-1);
                if(!validId(it.key())||!it.value().isObject()||!row.value("name").isString()||
                    row.value("name").toString().trimmed().isEmpty()||!row.value("members").isArray()||
                    members.size()<2||!period.isDouble()||period.toDouble()!=minutes||minutes<1||minutes>1440||
                    !row.value("enabled").isBool())return false;
                if(row.contains("seconds")){
                    const auto duration=row.value("seconds");const int seconds=duration.toInt(-1);
                    if(!duration.isDouble()||duration.toDouble()!=seconds||seconds<5||seconds>86400||
                        minutes!=(seconds+59)/60)return false;
                }
                if(row.contains("collectionId")&&(!row.value("collectionId").isString()||
                    !doc.value("collections").toObject().contains(row.value("collectionId").toString())))return false;
                for(const auto &member:members) {
                    const auto id=member.toString();
                    if(!member.isString()||!displays.contains(id)||reserved.contains(id))return false;
                    reserved.insert(id);
                }
            }
        }
        const auto assignments=doc.value("assignments").toObject();
        for (auto it=assignments.begin(); it!=assignments.end(); ++it) {
            if (imageKey(QUrl(it.key()))!=it.key() || !it.value().isArray() || it.value().toArray().isEmpty()) return false;
            QSet<QString> seen;
            for (const auto &id : it.value().toArray()) {
                if (!id.isString() || !displays.contains(id.toString()) || seen.contains(id.toString())) return false;
                seen.insert(id.toString());
            }
        }
        const auto sets=doc.value("sets").toObject();
        for (auto it=sets.begin(); it!=sets.end(); ++it) {
            const auto v=it.value().toObject(), members=v.value("members").toObject();
            if (!validId(it.key()) || !it.value().isObject() || !v.value("name").isString()
                || v.value("name").toString().trimmed().isEmpty() || !v.value("members").isObject()
                || members.size()<2) return false;
            if(v.contains("collectionOwned")&&!v.value("collectionOwned").isBool())return false;
            for (auto m=members.begin(); m!=members.end(); ++m) {
                const QString url=m.value().toString();
                if (!displays.contains(m.key()) || !m.value().isString() || url.isEmpty() || imageKey(QUrl(url))!=url) return false;
            }
        }
        if(doc.contains("collections")){
            if(!doc.value("collections").isObject())return false;
            const auto collections=doc.value("collections").toObject();
            for(auto it=collections.begin();it!=collections.end();++it){
                const auto row=it.value().toObject();
                if(!validId(it.key())||!it.value().isObject()||!row.value("name").isString()||
                    row.value("name").toString().trimmed().isEmpty()||!row.value("images").isArray()||!row.value("sets").isArray())return false;
                if(row.contains("folders")&&(!row.value("folders").isObject()||!validFolders(row.value("folders").toObject())))return false;
                if(row.contains("monitorFolder")&&(!row.value("monitorFolder").isObject()||!validMonitorFolder(row.value("monitorFolder").toObject(),displays)))return false;
                if(row.contains("excludedImages")){
                    if(!row.value("excludedImages").isArray())return false;
                    QSet<QString> excluded;
                    for(const auto &image:row.value("excludedImages").toArray()){
                        const auto url=image.toString();
                        if(!image.isString()||url.isEmpty()||imageKey(QUrl(url))!=url||excluded.contains(url))return false;
                        excluded.insert(url);
                    }
                }
                QSet<QString> seen,seenSets;
                for(const auto &image:row.value("images").toArray()){
                    const auto url=image.toString();
                    if(!image.isString()||url.isEmpty()||imageKey(QUrl(url))!=url||seen.contains(url))return false;
                    seen.insert(url);
                }
                for(const auto &ref:row.value("sets").toArray()){
                    const auto id=ref.toString();
                    if(!ref.isString()||!sets.contains(id)||seenSets.contains(id))return false;
                    seenSets.insert(id);
                }
                if(row.contains("orderMode")){
                    const auto mode=row.value("orderMode").toString();
                    if(mode!="shuffle"&&mode!="custom"&&mode!="filename")return false;
                }
                if(row.contains("imageOrder")){
                    if(!row.value("imageOrder").isArray())return false;
                    QSet<QString> ordered;
                    const auto excluded=row.value("excludedImages").toArray();
                    for(const auto &entry:row.value("imageOrder").toArray()){
                        const auto url=entry.toString();
                        if(!entry.isString()||url.isEmpty()||imageKey(QUrl(url))!=url||ordered.contains(url)||
                            excluded.contains(url)||(row.value("folders").toObject().isEmpty()&&!seen.contains(url)))return false;
                        ordered.insert(url);
                    }
                }
                if(row.contains("setOrder")){
                    if(!row.value("setOrder").isArray())return false;
                    QSet<QString> ordered;
                    for(const auto &entry:row.value("setOrder").toArray()){
                        const auto id=entry.toString();
                        if(!entry.isString()||!seenSets.contains(id)||ordered.contains(id))return false;
                        ordered.insert(id);
                    }
                }
            }
        }
        if(doc.contains("superSets")){
            if(!doc.value("superSets").isObject())return false;
            const auto profiles=doc.value("superSets").toObject(),collections=doc.value("collections").toObject();
            for(auto it=profiles.constBegin();it!=profiles.constEnd();++it)
                if(!validId(it.key())||collections.contains(it.key())||!it.value().isObject()||
                    !validSuperSet(it.value().toObject(),collections,displays))return false;
        }
        if(doc.contains("activeSuperSet")){
            const auto active=doc.value("activeSuperSet").toObject();
            const auto profile=doc.value("superSets").toObject().value(active.value("id").toString()).toObject();
            const auto seconds=active.value("seconds");
            if(!doc.value("activeSuperSet").isObject()||!active.value("id").isString()||profile.isEmpty()||
                !seconds.isDouble()||seconds.toDouble()!=seconds.toInt()||seconds.toInt()<5||seconds.toInt()>86400)return false;
            const auto members=profile.value("members").toArray();
            for(const auto &value:doc.value("rotationGroups").toObject()){
                const auto row=value.toObject();
                if(!row.value("enabled").toBool())continue;
                for(const auto &member:row.value("members").toArray())if(members.contains(member))return false;
            }
        }
        if(doc.contains("displayCollections")){
            if(!doc.value("displayCollections").isObject())return false;
            const auto bindings=doc.value("displayCollections").toObject(),collections=doc.value("collections").toObject();
            for(auto it=bindings.begin();it!=bindings.end();++it)
                if(!displays.contains(it.key())||!it.value().isString()||!collections.contains(it.value().toString()))return false;
        }
        return true;
    }
    bool read(QJsonObject &out, QString &message) const {
        QFile f(path_);
        if (!QFileInfo::exists(path_) && !QFileInfo(path_).isSymLink()) { out=empty(); return true; }
        if (!f.open(QIODevice::ReadOnly)) { message=f.errorString(); return false; }
        QJsonParseError parse;
        const auto doc=QJsonDocument::fromJson(f.readAll(), &parse);
        if (parse.error!=QJsonParseError::NoError || !doc.isObject()) {
            message=tr("Wallpaper catalogue is invalid JSON. Original file preserved."); return false;
        }
        out=doc.object();
        if (!valid(out)) { message=tr("Unsupported or invalid catalogue schema. Original file preserved."); return false; }
        return true;
    }
    bool fail(const QString &message) { if (error_!=message) {error_=message;emit changed();} return false; }
    bool mutate(const std::function<bool(QJsonObject &, QString &)> &operation) {
        if (!QDir().mkpath(QFileInfo(path_).absolutePath())) return fail(tr("Cannot create catalogue directory."));
        QLockFile lock(path_+".lock");
        // Do not block the Plasma GUI waiting on another writer.
        if (!lock.tryLock(0)) return fail(tr("Wallpaper catalogue is busy or locked. Try again."));
        QJsonObject fresh;
        QString message;
        if (!read(fresh,message) || !operation(fresh,message)) return fail(message);
        if (!valid(fresh)) return fail(tr("Catalogue update failed validation."));
        QSaveFile file(path_);
        file.setDirectWriteFallback(false);
        if (!file.open(QIODevice::WriteOnly)) return fail(file.errorString());
        const QByteArray bytes=QJsonDocument(fresh).toJson(QJsonDocument::Indented);
        if (file.write(bytes)!=bytes.size()) { file.cancelWriting(); return fail(file.errorString()); }
        if (!file.commit()) return fail(file.errorString());
        lock.unlock();
        data_=fresh; error_.clear(); emit changed(); return true;
    }
};
