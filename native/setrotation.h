#pragma once

#include <QObject>
#include <QTimer>
#include <QStringList>
#include <QSet>
#include <QMap>
#include <QVariantMap>
#include <QRandomGenerator>
#include <algorithm>

// One instance per explicit sync group. Membership is persistent identity,
// not the set of connected screens. UI/registry adapters are separate.
class SetRotation : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap state READ state NOTIFY changed)
public:
    explicit SetRotation(QObject *parent=nullptr):QObject(parent) {
        timer_.setSingleShot(true);
        timer_.setTimerType(Qt::PreciseTimer);
        connect(&timer_,&QTimer::timeout,this,[this]{next(true);});
    }

    // Each entry is a saved set ID -> display ID -> image URL. The caller
    // supplies only sets whose image files are valid and permitted. We also
    // enforce exact membership so unrelated or partial sets cannot rotate.
    bool configure(const QStringList &members,const QVariantMap &sets,int intervalMs) {
        QStringList ids=members;
        ids.removeDuplicates();ids.sort();
        if(ids.size()<2 || ids.size()!=members.size() || ids.contains(QString()) ||
            intervalMs<5000 || intervalMs>86400000)return false;
        QMap<QString,QVariantMap> accepted;
        for(auto it=sets.cbegin();it!=sets.cend();++it) {
            if(it.key().isEmpty())continue;
            const auto row=it.value().toMap();
            if(row.keys()!=ids)continue;
            bool valid=true;
            for(const auto &id:ids)if(row.value(id).toString().trimmed().isEmpty()){valid=false;break;}
            if(valid)accepted.insert(it.key(),row);
        }
        const bool membershipChanged=ids!=members_;
        const bool periodChanged=intervalMs!=interval_;
        const bool catalogueChanged=accepted!=sets_;
        if(!membershipChanged && !periodChanged && !catalogueChanged)return true;
        const auto oldCurrent=current_;
        const auto oldImages=sets_.value(current_);
        if(membershipChanged) {
            current_.clear();queue_.clear();seen_.clear();back_.clear();forward_.clear();
            online_.intersect(QSet<QString>(ids.cbegin(),ids.cend()));
        }
        members_=ids;sets_=accepted;interval_=intervalMs;
        prune(queue_);prune(back_);prune(forward_);
        for(auto it=seen_.begin();it!=seen_.end();) {
            if(!sets_.contains(*it))it=seen_.erase(it);else ++it;
        }
        for(const auto &id:sets_.keys()) {
            if(id!=current_ && !seen_.contains(id) && !queue_.contains(id))
                queue_.insert(QRandomGenerator::global()->bounded(int(queue_.size()+1)),id);
        }
        if(!sets_.contains(current_)) {
            current_.clear();forward_.clear();
            fillQueue();
            if(!queue_.isEmpty())setCurrent(queue_.takeFirst());
        }
        if(membershipChanged || periodChanged || oldCurrent!=current_ || oldImages!=sets_.value(current_) || !timer_.isActive())restart();
        emit changed();
        return true;
    }

    // Offline members remain in membership and do not block rotation.
    // The caller reads imageFor() when a display returns.
    void setOnline(const QStringList &ids) {
        QSet<QString> next;
        for(const auto &id:ids)if(members_.contains(id))next.insert(id);
        if(next==online_)return;
        online_=next;
        // Do not reset the group's timer on hotplug.
        emit changed();
    }
    QString imageFor(const QString &displayId) const {
        if(!online_.contains(displayId))return {};
        return sets_.value(current_).value(displayId).toString();
    }
    int remaining()const{return timer_.remainingTime();}
    QVariantMap state() const {
        QStringList online=online_.values();online.sort();
        QStringList offline;
        for(const auto &id:members_)if(!online_.contains(id))offline.append(id);
        QStringList upcoming;
        for(auto it=forward_.crbegin();it!=forward_.crend();++it)
            if(*it!=current_&&sets_.contains(*it)&&!upcoming.contains(*it))upcoming.append(*it);
        for(const auto &id:queue_)if(id!=current_&&!upcoming.contains(id))upcoming.append(id);
        return {{"upcoming",upcoming},{"history",back_},{"members",members_},{"online",online},{"offline",offline},
                {"current",current_},{"images",sets_.value(current_)},
                {"count",sets_.size()},{"queue",queue_},{"paused",paused_},
                {"interval",interval_},{"timerRunning",timer_.isActive()},
                {"canNext",sets_.size()>1},{"canPrevious",!back_.isEmpty()}};
    }
    // Serializable session data, deliberately excluding connectivity and timer deadlines.
    QVariantMap session() const {
        auto seen=seen_.values();seen.sort();
        return {{"current",current_},{"queue",queue_},{"seen",seen},{"back",back_},{"forward",forward_},{"paused",paused_}};
    }
    // Configure against the current catalogue first. Restore only eligible IDs and
    // preserve the saved order; newly available sets are appended in shuffled order.
    bool restoreSession(const QVariantMap &saved) {
        if(!saved.contains("current")||!saved.contains("queue")||!saved.contains("seen")||
           !saved.contains("back")||!saved.contains("forward")||!saved.contains("paused"))return false;
        const auto oldCurrent=saved.value("current").toString();
        const auto savedQueue=saved.value("queue").toStringList();
        const auto savedSeen=saved.value("seen").toStringList();
        queue_=savedQueue;prune(queue_);queue_.removeDuplicates();
        seen_.clear();
        for(const auto &id:savedSeen)if(sets_.contains(id))seen_.insert(id);
        back_=saved.value("back").toStringList();prune(back_);
        forward_=saved.value("forward").toStringList();prune(forward_);
        while(back_.size()>200)back_.removeFirst();
        while(forward_.size()>200)forward_.removeFirst();
        current_=sets_.contains(oldCurrent)?oldCurrent:QString();
        if(!current_.isEmpty()){seen_.insert(current_);queue_.removeAll(current_);}
        for(auto it=queue_.begin();it!=queue_.end();) {
            if(seen_.contains(*it))it=queue_.erase(it);else ++it;
        }
        QStringList added;
        for(const auto &id:sets_.keys())if(id!=current_&&!seen_.contains(id)&&!queue_.contains(id))added.append(id);
        shuffle(added);queue_.append(added);
        if(current_.isEmpty()){
            // Current set disappeared; choose the next surviving queued set,
            // otherwise start a fresh cycle. Stale forward history is discarded.
            forward_.clear();fillQueue();
            if(!queue_.isEmpty())setCurrent(queue_.takeFirst());
        }
        paused_=saved.value("paused").toBool();
        restart();emit changed();return true;
    }
    void next(bool automatic=false) {
        if((automatic && paused_) || sets_.size()<2)return;
        QString target;
        while(!forward_.isEmpty() && target.isEmpty()) {
            const auto id=forward_.takeLast();
            if(id!=current_ && sets_.contains(id))target=id;
        }
        if(target.isEmpty()) {
            fillQueue();
            while(!queue_.isEmpty() && target.isEmpty()) {
                const auto id=queue_.takeFirst();
                if(id!=current_ && sets_.contains(id))target=id;
            }
        }
        if(target.isEmpty()){restart();return;}
        pushBack();setCurrent(target);restart();emit changed();
    }
    void previous() {
        while(!back_.isEmpty()) {
            const auto target=back_.takeLast();
            if(target==current_ || !sets_.contains(target))continue;
            if(!current_.isEmpty())forward_.append(current_);
            setCurrent(target);restart();emit changed();return;
        }
        emit changed();
    }
    bool select(const QString &id) {
        if(!sets_.contains(id))return false;
        if(id==current_)return true;
        pushBack();forward_.clear();setCurrent(id);restart();emit changed();return true;
    }
    void setPaused(bool paused) {
        if(paused_==paused)return;
        paused_=paused;restart();emit changed();
    }
    void reshuffle() {shuffle(queue_);emit changed();}
signals:
    void changed();
private:
    QStringList members_,queue_,back_,forward_;
    QSet<QString> online_,seen_;
    QMap<QString,QVariantMap> sets_;
    QString current_;
    QTimer timer_;
    int interval_=300000;
    bool paused_=false;
    void restart() {
        timer_.stop();
        if(!paused_ && sets_.size()>1 && !current_.isEmpty())timer_.start(interval_);
    }
    void prune(QStringList &list) {
        list.erase(std::remove_if(list.begin(),list.end(),[this](const QString &id){return !sets_.contains(id);}),list.end());
    }
    static void shuffle(QStringList &list) {
        for(int i=int(list.size())-1;i>0;--i)list.swapItemsAt(i,QRandomGenerator::global()->bounded(i+1));
    }
    void fillQueue() {
        if(!queue_.isEmpty())return;
        seen_.clear();
        if(!current_.isEmpty())seen_.insert(current_);
        for(const auto &id:sets_.keys())if(id!=current_)queue_.append(id);
        shuffle(queue_);
    }
    void setCurrent(const QString &id) {
        current_=id;queue_.removeAll(id);if(!id.isEmpty())seen_.insert(id);
    }
    void pushBack() {
        if(!current_.isEmpty())back_.append(current_);
        while(back_.size()>200)back_.removeFirst();
    }
};
