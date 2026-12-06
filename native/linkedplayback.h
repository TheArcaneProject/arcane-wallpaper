#pragma once
#include <QObject>
#include <QTimer>
#include <QMap>
#include <QHash>
#include <QStringList>
#include <QVariantMap>
#include <QRandomGenerator>
#include <QFileInfo>
#include <QUrl>
#include <algorithm>

// One coordinator per source directory and complementary tag pair, shared by
// wallpaper instances in the same plasmashell process, even across QML engines.
class LinkedPlayback;
class LinkedGroup : public QObject {
public:
    LinkedGroup();
    QList<LinkedPlayback *> members;
    QStringList available, queue, seen, back, forward;
    QString current, reason;
    bool ready = false, paused = false;
    int interval = 300000;
    QTimer timer;
    void reconcile();
    void notify();
    void restart();
    void next(bool automatic = false);
    void previous();
    void select(const QString &id);
    void setPaused(bool value);
    void reshuffle();
private:
    void setCurrent(const QString &id, const QString &why);
    void fillQueue();
};

class LinkedPlayback : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap state READ state NOTIFY stateChanged)
public:
    explicit LinkedPlayback(QObject *parent = nullptr) : QObject(parent) {}
    ~LinkedPlayback() override { leave(); }
    Q_INVOKABLE void configure(const QUrl &folder, const QString &ownTag,
                               const QString &otherTag, const QVariantMap &catalog,
                               int milliseconds, bool initiallyPaused, const QString &resumeUrl)
    {
        const QString a = ownTag.trimmed().toLower(), b = otherTag.trimmed().toLower();
        const QString path = folder.isLocalFile() ? QFileInfo(folder.toLocalFile()).canonicalFilePath() : QString();
        if (path.isEmpty() || a.isEmpty() || b.isEmpty() || a == b) { leave(); return; }
        QStringList tags{a,b}; tags.sort();
        // Length-prefixed key prevents separator collisions.
        const QString key = QString::number(path.size()) + ":" + path
            + QString::number(tags[0].size()) + ":" + tags[0] + tags[1];
        if (groupKey != key || tag != a) {
            leave();
            groupKey = key; tag = a;
            if (!groups().contains(key)) groups().insert(key, new LinkedGroup);
            group = groups().value(key);
            group->members.append(this);
        }
        images = catalog; period = qBound(60000, milliseconds, 86400000);
        initialPause = initiallyPaused; resume = resumeUrl;
        group->reconcile();
    }
    Q_INVOKABLE void leave() {
        if (!group) return;
        auto *old = group;
        const QString key = groupKey;
        group = nullptr; groupKey.clear(); tag.clear(); images.clear();
        old->members.removeAll(this);
        if (old->members.isEmpty()) { groups().remove(key); old->deleteLater(); old->timer.stop(); }
        else old->reconcile();
        emit stateChanged();
    }
    QVariantMap state() const {
        if (!group) return {{ "ready", false }, {"status", "waiting"}};
        QStringList urls, remaining;
        for (const auto &id : group->available) urls.append(images.value(id).toString());
        for (const auto &id : group->queue) remaining.append(images.value(id).toString());
        return {
            {"ready", group->ready}, {"status", !group->ready ? "waiting" : group->available.isEmpty() ? "empty" : "linked"},
            {"url", group->ready ? images.value(group->current).toString() : QString()},
            {"urls", urls}, {"remaining", remaining}, {"count", group->available.size()},
            {"canNext", group->ready && group->available.size() > 1},
            {"canPrevious", group->ready && !group->back.isEmpty()},
            {"paused", group->paused}, {"reason", group->reason}
        };
    }
    Q_INVOKABLE void next() { if (group) group->next(); }
    Q_INVOKABLE void previous() { if (group) group->previous(); }
    Q_INVOKABLE void select(const QString &url) {
        if (!group || !group->ready) return;
        for (auto it = images.cbegin(); it != images.cend(); ++it)
            if (it.value().toString() == url) { group->select(it.key()); return; }
    }
    Q_INVOKABLE void setPaused(bool value) { if (group && group->ready) group->setPaused(value); }
    Q_INVOKABLE void reshuffle() { if (group && group->ready) group->reshuffle(); }
signals:
    void stateChanged();
private:
    friend class LinkedGroup;
    static QHash<QString, LinkedGroup *> &groups() {
        static QHash<QString, LinkedGroup *> instances;
        return instances;
    }
    LinkedGroup *group = nullptr;
    QString groupKey, tag, resume;
    QVariantMap images;
    int period = 300000;
    bool initialPause = false;
};

inline LinkedGroup::LinkedGroup() {
    timer.setSingleShot(true);
    QObject::connect(&timer, &QTimer::timeout, this, [this] { next(true); });
}
inline void LinkedGroup::notify() {
    for (auto *member : members) emit member->stateChanged();
}
inline void LinkedGroup::restart() {
    timer.stop();
    if (ready && !paused && available.size() > 1) timer.start(interval);
}
inline void LinkedGroup::reshuffle() {
    for (int i = queue.size() - 1; i > 0; --i)
        queue.swapItemsAt(i, QRandomGenerator::global()->bounded(i+1));
    notify();
}
inline void LinkedGroup::fillQueue() {
    if (!queue.isEmpty()) return;
    seen.clear();
    if (!current.isEmpty()) seen.append(current);
    for (const auto &id : available) if (id != current) queue.append(id);
    for (int i = queue.size() - 1; i > 0; --i)
        queue.swapItemsAt(i, QRandomGenerator::global()->bounded(i+1));
}
inline void LinkedGroup::setCurrent(const QString &id, const QString &why) {
    current = id; reason = why;
    queue.removeAll(id);
    if (!id.isEmpty() && !seen.contains(id)) seen.append(id);
}
inline void LinkedGroup::reconcile() {
    const bool wasReady = ready;
    const auto oldAvailable = available;
    const QString oldCurrent = current;
    const int oldInterval = interval;
    ready = members.size() == 2 && members[0]->tag != members[1]->tag;
    if (!ready) { timer.stop(); available.clear(); notify(); return; }
    auto *leader = members[0];
    if (members[1]->tag == "21x9" || (leader->tag != "21x9" && members[1]->tag < leader->tag))
        leader = members[1];
    interval = leader->period;
    if (!wasReady && current.isEmpty()) paused = leader->initialPause;
    available.clear();
    for (auto it = members[0]->images.cbegin(); it != members[0]->images.cend(); ++it)
        if (members[1]->images.contains(it.key())) available.append(it.key());
    auto prune = [this](QStringList &list) {
        list.erase(std::remove_if(list.begin(), list.end(), [this](const QString &id) {
            return !available.contains(id);
        }), list.end());
    };
    prune(queue); prune(seen); prune(back); prune(forward);
    for (const auto &id : available) {
        if (!seen.contains(id) && !queue.contains(id) && id != current)
            queue.insert(QRandomGenerator::global()->bounded(int(queue.size()+1)), id);
    }
    if (!available.contains(current)) {
        current.clear(); forward.clear();
        // Restore a valid previously displayed pair from the leader, if possible.
        if (!wasReady && !leader->resume.isEmpty())
            for (const auto &id : available)
                if (leader->images.value(id).toString() == leader->resume) { current = id; break; }
        if (current.isEmpty() && !available.isEmpty()) {
            fillQueue();
            if (!queue.isEmpty()) current = queue.takeFirst();
            else current = available.first();
        }
        setCurrent(current, "reconcile");
    }
    if (!wasReady || oldAvailable != available || oldCurrent != current || oldInterval != interval) restart();
    notify();
}
inline void LinkedGroup::next(bool automatic) {
    if (!ready || (automatic && paused) || available.size() < 2) return;
    QString target;
    bool returned = false;
    while (!forward.isEmpty() && target.isEmpty()) {
        const QString id = forward.takeLast();
        if (available.contains(id) && id != current) { target = id; returned = true; }
    }
    if (target.isEmpty()) {
        fillQueue();
        while (!queue.isEmpty() && target.isEmpty()) {
            const QString id = queue.takeFirst();
            if (available.contains(id) && id != current) target = id;
        }
    }
    if (target.isEmpty()) { restart(); return; }
    if (!current.isEmpty()) back.append(current);
    while (back.size() > 200) back.removeFirst();
    setCurrent(target, returned ? "return" : automatic ? "automatic" : "next");
    restart(); notify();
}
inline void LinkedGroup::previous() {
    if (!ready) return;
    while (!back.isEmpty()) {
        const QString target = back.takeLast();
        if (!available.contains(target) || target == current) continue;
        if (!current.isEmpty()) forward.append(current);
        setCurrent(target, "return"); restart(); notify(); return;
    }
    notify();
}
inline void LinkedGroup::select(const QString &id) {
    if (!ready || !available.contains(id) || id == current) return;
    if (!current.isEmpty()) back.append(current);
    while (back.size() > 200) back.removeFirst();
    forward.clear(); setCurrent(id, "select"); restart(); notify();
}
inline void LinkedGroup::setPaused(bool value) {
    if (paused == value) return;
    paused = value; restart(); notify();
}
