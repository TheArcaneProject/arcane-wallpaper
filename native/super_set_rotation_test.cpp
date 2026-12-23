#include "supersetrotation.h"
#include "supersetframe.h"

#include <cstdlib>
#include <iostream>

using Rotation = SuperSetRotation;
using Order = Rotation::Order;
using Frame = Rotation::Frame;
using Child = Rotation::Child;

#define CHECK(condition) do { if (!(condition)) { \
    std::cerr << "Line " << __LINE__ << ": " #condition "\n"; std::exit(1); \
} } while (false)

static void expect(const std::optional<Frame> &actual, const Frame &expected) {
    CHECK(actual && *actual == expected);
}

static void orderedBlocks() {
    Rotation rotation(42);
    CHECK(rotation.configure(Order::Custom, {
        {"Hogwarts", Order::Filename, {"01", "02", "03"}},
        {"Warcraft", Order::Custom, {"3", "1"}},
        {"Nightshade", Order::Filename, {"a"}}
    }));
    expect(rotation.start(), {"Hogwarts", "01"});
    expect(rotation.start(), {"Hogwarts", "01"});
    const std::vector<Frame> cycle = {
        {"Hogwarts", "02"}, {"Hogwarts", "03"}, {"Warcraft", "3"},
        {"Warcraft", "1"}, {"Nightshade", "a"}, {"Hogwarts", "01"}
    };
    for (int repeat = 0; repeat < 3; ++repeat)
        for (const auto &frame : cycle) expect(rotation.next(), frame);
}

static void shuffledBlocks() {
    for (unsigned seed = 0; seed < 100; ++seed) {
        Rotation rotation(seed);
        CHECK(rotation.configure(Order::Shuffle, {
            {"story", Order::Custom, {"3", "1", "2"}},
            {"random", Order::Shuffle, {"1", "2", "3", "4"}},
            {"solo", Order::Filename, {"1"}}
        }));
        for (int cycle = 0; cycle < 4; ++cycle) {
            std::set<std::string> children;
            for (int block = 0; block < 3; ++block) {
                auto frame = rotation.next();
                CHECK(frame && children.insert(frame->child).second);
                const auto child = frame->child;
                const int count = child == "story" ? 3 : child == "random" ? 4 : 1;
                std::set<std::string> entries;
                for (int i = 0; i < count; ++i) {
                    CHECK(frame && frame->child == child && entries.insert(frame->entry).second);
                    if (child == "story") CHECK(frame->entry == std::vector<std::string>({"3", "1", "2"})[i]);
                    if (i + 1 < count) frame = rotation.next();
                }
            }
        }
    }
}

static void restartAndRefresh() {
    const std::vector<Child> children = {
        {"a", Order::Shuffle, {"one", "two", "three", "four"}},
        {"b", Order::Filename, {"first", "second"}},
        {"c", Order::Filename, {"first"}}
    };
    Rotation rotation(123);
    CHECK(rotation.configure(Order::Shuffle, children));
    CHECK(rotation.start());
    CHECK(rotation.next());
    auto saved = rotation.session();
    Rotation restored(999);
    CHECK(restored.configure(Order::Shuffle, children));
    CHECK(restored.restore(saved));
    CHECK(restored.current() == rotation.current());
    const auto restoredState = restored.session();
    CHECK(restoredState.remainingChildren == saved.remainingChildren);
    CHECK(restoredState.remainingEntries == saved.remainingEntries);
    for (std::size_t n = 0; n < saved.remainingEntries.size(); ++n) {
        CHECK(rotation.configure(Order::Shuffle, children)); // no change / no reshuffle
        CHECK(rotation.next() == restored.next());
    }
    auto broken = restored.session();
    broken.remainingChildren.push_back(broken.current.child);
    CHECK(!restored.restore(broken));
    CHECK(restored.current() == rotation.current());
}

static void liveEligibility() {
    Rotation rotation(1);
    CHECK(rotation.configure(Order::Custom, {
        {"a", Order::Custom, {"1", "2", "3"}}, {"b", Order::Custom, {"4"}}
    }));
    expect(rotation.start(), {"a", "1"});
    CHECK(rotation.configure(Order::Custom, {{"a", Order::Custom, {"2", "3"}}, {"b", Order::Custom, {"4"}}}));
    CHECK(!rotation.current()); // unavailable current is never returned as playable
    expect(rotation.start(), {"a", "2"});
    CHECK(rotation.configure(Order::Custom, {{"a", Order::Custom, {"1", "2", "3", "5"}}, {"b", Order::Custom, {"4"}}}));
    expect(rotation.next(), {"a", "3"}); // restored "1" not replayed in the same cycle
    expect(rotation.next(), {"a", "5"});
    expect(rotation.next(), {"b", "4"});
    CHECK(rotation.configure(Order::Custom, {}));
    CHECK(!rotation.next());
    CHECK(rotation.configure(Order::Custom, {{"a", Order::Custom, {"1", "2"}}, {"b", Order::Custom, {"4"}}}));
    expect(rotation.start(), {"b", "4"}); // current returns after transient outage
    expect(rotation.next(), {"a", "1"});
    CHECK(rotation.configure(Order::Custom, {{"b", Order::Custom, {"4"}}, {"c", Order::Custom, {"6"}}}));
    expect(rotation.next(), {"b", "4"});
    expect(rotation.next(), {"c", "6"});
}

static void skipAndInvalidInput() {
    Rotation rotation(1);
    CHECK(rotation.configure(Order::Custom, {{"empty", Order::Custom, {}},
        {"story", Order::Custom, {"1", "2"}}, {"solo", Order::Custom, {"x"}}}));
    expect(rotation.start(), {"story", "1"});
    expect(rotation.nextChild(), {"solo", "x"});
    expect(rotation.next(), {"story", "1"});
    CHECK(!rotation.configure(Order::Custom, {{"story", Order::Custom, {"1", "1"}}}));
    CHECK(!rotation.configure(Order::Custom, {{"story", Order::Custom, {"1"}}, {"story", Order::Custom, {"2"}}}));
    expect(rotation.next(), {"story", "2"});
    Rotation empty(1);
    CHECK(empty.configure(Order::Shuffle, {}));
    CHECK(!empty.start());
    CHECK(!empty.nextChild());
}

static void mixedDisplayPlan() {
    namespace F = SuperSetFrame;
    const std::vector<std::string> displays = {"ultrawide", "secondary"};
    for (auto policy : {F::Action::KeepCurrent, F::Action::ContinueIndependent,
                        F::Action::AllCompatible, F::Action::FallbackSet}) {
        Rotation trial(7);
        CHECK(trial.configure(Order::Custom, {
            {"Warcraft", Order::Custom, {"one", "two", "three"}},
            {"Hogwarts", Order::Filename, {"scene1", "scene2"}}
        }));
        for (const std::string entry : {"one", "two", "three"}) {
            expect(trial.next(), {"Warcraft", entry});
            const std::string fallbackId = policy == F::Action::FallbackSet ? "wide-collection" : "";
            auto plan = F::plan(displays, F::Kind::SingleMonitor, {{"secondary", entry}},
                                {{"ultrawide", {policy, fallbackId}}});
            CHECK(plan && plan->size() == 2);
            CHECK(plan->at("secondary").reference == entry);
            CHECK(plan->at("secondary").action == F::Action::Primary);
            CHECK(plan->at("ultrawide").action == policy);
            CHECK(plan->at("ultrawide").reference == fallbackId);
            // Re-resolving fallback plans does not advance the primary frame.
            expect(trial.current(), {"Warcraft", entry});
        }
        expect(trial.next(), {"Hogwarts", "scene1"});
        auto plan = F::plan(displays, F::Kind::MultiMonitor,
            {{"ultrawide", "wide-scene1"}, {"secondary", "standard-scene1"}},
            {{"ultrawide", {policy, ""}}});
        CHECK(plan && plan->at("ultrawide").action == F::Action::Primary);
        CHECK(plan->at("secondary").action == F::Action::Primary);
        expect(trial.next(), {"Hogwarts", "scene2"});
        expect(trial.next(), {"Warcraft", "one"});
    }
    CHECK(!F::plan(displays, F::Kind::MultiMonitor, {{"secondary", "only"}}, {}));
    CHECK(!F::plan(displays, F::Kind::SingleMonitor, {{"unknown", "one"}}, {}));
    CHECK(!F::plan(displays, F::Kind::SingleMonitor, {{"secondary", "one"}},
        {{"ultrawide", {F::Action::FallbackSet, ""}}}));
    auto defaultPlan = F::plan(displays, F::Kind::SingleMonitor, {{"secondary", "one"}}, {});
    CHECK(defaultPlan && defaultPlan->at("ultrawide").action == F::Action::KeepCurrent);
}

int main() {
    orderedBlocks();
    shuffledBlocks();
    restartAndRefresh();
    liveEligibility();
    skipAndInvalidInput();
    mixedDisplayPlan();
    std::cout << "Super Set scheduler: all six regression scenarios passed\n";
}
