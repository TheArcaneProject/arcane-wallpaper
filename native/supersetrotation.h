#pragma once

#include <algorithm>
#include <cstdint>
#include <deque>
#include <optional>
#include <random>
#include <set>
#include <string>
#include <utility>
#include <vector>

// Timer-independent block scheduler. The runtime resolves eligible artwork,
// display assignments, natural names and fallback separately. A frame ID is
// scoped to a child collection: the same wallpaper may occur in two sets.
class SuperSetRotation {
public:
    using Id = std::string;
    using Ids = std::vector<Id>;
    using Queue = std::deque<Id>;
    enum class Order { Shuffle, Filename, Custom };
    struct Child {
        Id id;
        Order order = Order::Shuffle;
        Ids entries; // eligible entries, already in effective filename/custom order
        bool operator==(const Child &other) const {
            return id == other.id && order == other.order && entries == other.entries;
        }
    };
    struct Frame {
        Id child;
        Id entry;
        bool operator==(const Frame &other) const {
            return child == other.child && entry == other.entry;
        }
    };
    struct Session {
        Frame current;
        Ids visitedChildren;
        Queue remainingChildren;
        Ids visitedEntries;
        Queue remainingEntries;
    };

    explicit SuperSetRotation(std::uint32_t seed = std::random_device{}()) : rng_(seed) {}

    // A refresh is not a playback action. Keep progress when eligible entries
    // change; an unavailable current frame is reported as such until advanced.
    // The caller supplies stable IDs, never display names or array positions.
    bool configure(Order order, std::vector<Child> children) {
        if (order == order_ && children == children_) return true;
        Ids ids;
        for (const auto &child : children) {
            ids.push_back(child.id);
            if (!validIds(child.entries)) return false;
        }
        if (!validIds(ids)) return false;
        if (order == Order::Shuffle && order_ != Order::Shuffle)
            session_.remainingChildren.clear();
        const auto *previousChild = findChild(session_.current.child);
        const auto nextChild = std::find_if(children.begin(), children.end(),
            [&](const Child &child) { return child.id == session_.current.child; });
        if (previousChild && nextChild != children.end() &&
            previousChild->order != Order::Shuffle && nextChild->order == Order::Shuffle)
            session_.remainingEntries.clear();
        order_ = order;
        children_ = std::move(children);
        reconcile();
        return true;
    }

    std::optional<Frame> current() const {
        const auto *child = findChild(session_.current.child);
        if (child && contains(child->entries, session_.current.entry))
            return session_.current;
        return std::nullopt;
    }

    std::optional<Frame> start() {
        if (auto frame = current()) return frame;
        return next();
    }

    // Only the primary frame advances the schedule. A fallback wallpaper
    // changing on an uncovered display must never call next().
    std::optional<Frame> next() {
        if (!session_.remainingEntries.empty()) return consumeEntry();
        return nextChild();
    }

    // Explicit user action: abandon the remainder of this child cycle.
    std::optional<Frame> nextChild() {
        const auto eligible = eligibleChildren();
        if (eligible.empty()) return std::nullopt; // retain session through outages
        if (session_.remainingChildren.empty()) {
            session_.visitedChildren.clear();
            reconcileQueue(order_, eligible, session_.visitedChildren, session_.remainingChildren);
        }
        session_.current = {takeFirst(session_.remainingChildren), {}};
        session_.visitedChildren.push_back(session_.current.child);
        session_.visitedEntries.clear();
        session_.remainingEntries.clear();
        const auto *child = findChild(session_.current.child);
        reconcileQueue(child->order, child->entries, session_.visitedEntries, session_.remainingEntries);
        return consumeEntry();
    }

    Session session() const { return session_; }

    // Persistence adapter stores this state alongside the Super Set identity.
    // Restore rejects internally inconsistent state without modifying progress.
    // Call configure() with live eligibility first.
    // Stale IDs are allowed: unavailable members are reconciled against live
    // eligibility without forgetting entries already visited in this cycle.
    bool restore(const Session &saved) {
        if (!validIds(saved.visitedChildren) || !validIds(saved.remainingChildren) ||
            !validIds(saved.visitedEntries) || !validIds(saved.remainingEntries) ||
            !disjoint(saved.visitedChildren, saved.remainingChildren) ||
            !disjoint(saved.visitedEntries, saved.remainingEntries)) return false;
        if (saved.current.child.empty()) {
            if (!saved.current.entry.empty() || !saved.visitedChildren.empty() ||
                !saved.visitedEntries.empty() || !saved.remainingEntries.empty()) return false;
        } else if (saved.current.entry.empty() ||
                   !contains(saved.visitedChildren, saved.current.child) ||
                   !contains(saved.visitedEntries, saved.current.entry)) return false;
        session_ = saved;
        reconcile();
        return true;
    }

private:
    Order order_ = Order::Shuffle;
    std::vector<Child> children_;
    Session session_;
    std::mt19937 rng_;

    static bool contains(const Ids &ids, const Id &id) {
        return std::find(ids.begin(), ids.end(), id) != ids.end();
    }
    template<typename Container>
    static bool validIds(const Container &ids) {
        std::set<Id> unique;
        for (const auto &id : ids)
            if (id.empty() || !unique.insert(id).second) return false;
        return true;
    }
    static bool disjoint(const Ids &a, const Queue &b) {
        const std::set<Id> seen(a.begin(), a.end());
        return std::none_of(b.begin(), b.end(), [&](const Id &id) { return seen.count(id); });
    }
    static Id takeFirst(Queue &ids) {
        auto id = std::move(ids.front());
        ids.pop_front();
        return id;
    }
    const Child *findChild(const Id &id) const {
        const auto it = std::find_if(children_.begin(), children_.end(),
            [&](const Child &child) { return child.id == id; });
        return it == children_.end() ? nullptr : &*it;
    }
    Ids eligibleChildren() const {
        Ids ids;
        for (const auto &child : children_)
            if (!child.entries.empty()) ids.push_back(child.id);
        return ids;
    }

    void reconcileQueue(Order order, const Ids &eligible, const Ids &visited, Queue &remaining) {
        const std::set<Id> seen(visited.begin(), visited.end());
        Ids candidates;
        for (const auto &id : eligible)
            if (!seen.count(id)) candidates.push_back(id);
        if (order != Order::Shuffle) {
            remaining.assign(candidates.begin(), candidates.end());
            return;
        }
        const std::set<Id> allowed(candidates.begin(), candidates.end());
        remaining.erase(std::remove_if(remaining.begin(), remaining.end(),
            [&](const Id &id) { return !allowed.count(id); }), remaining.end());
        if (remaining.empty()) {
            std::shuffle(candidates.begin(), candidates.end(), rng_);
            remaining.assign(candidates.begin(), candidates.end());
            return;
        }
        const std::set<Id> queued(remaining.begin(), remaining.end());
        for (const auto &id : candidates) {
            if (queued.count(id)) continue;
            std::uniform_int_distribution<std::size_t> position(0, remaining.size());
            remaining.insert(remaining.begin() + position(rng_), id);
        }
    }

    void reconcile() {
        reconcileQueue(order_, eligibleChildren(), session_.visitedChildren, session_.remainingChildren);
        const auto *child = findChild(session_.current.child);
        if (child)
            reconcileQueue(child->order, child->entries, session_.visitedEntries, session_.remainingEntries);
        else
            session_.remainingEntries.clear();
    }

    std::optional<Frame> consumeEntry() {
        if (session_.remainingEntries.empty()) return std::nullopt;
        session_.current.entry = takeFirst(session_.remainingEntries);
        session_.visitedEntries.push_back(session_.current.entry);
        return session_.current;
    }
};
