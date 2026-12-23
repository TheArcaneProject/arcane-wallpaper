#pragma once

#include <map>
#include <optional>
#include <set>
#include <string>
#include <vector>

// Describe who owns each display during a Super Set frame, without mutating
// normal independent bindings or inventing companions. The runtime adapter is
// responsible for resolving readable compatible images and executing actions.
namespace SuperSetFrame {
using Id = std::string;
enum class Kind { SingleMonitor, MultiMonitor };
enum class Action { Primary, KeepCurrent, ContinueIndependent, AllCompatible, FallbackSet };

struct Fallback {
    Action action = Action::KeepCurrent;
    Id collection;
};
struct DisplayAction {
    Action action;
    // Primary: artwork identity; FallbackSet: saved single-monitor collection ID.
    // Other actions intentionally contain no artwork or collection identity.
    Id reference;
};

using Plan = std::map<Id, DisplayAction>;
using Artwork = std::map<Id, Id>;
using Policies = std::map<Id, Fallback>;

inline std::optional<Plan> plan(const std::vector<Id> &displays, Kind kind,
                                const Artwork &primary, const Policies &fallbacks) {
    const std::set<Id> targets(displays.begin(), displays.end());
    if (targets.empty() || targets.size() != displays.size() || targets.count("")) return std::nullopt;
    if (kind == Kind::SingleMonitor ? primary.size() != 1 :
        targets.size() < 2 || primary.size() != targets.size()) return std::nullopt;
    Plan result;
    for (const auto &[display, image] : primary) {
        if (!targets.count(display) || image.empty()) return std::nullopt;
        result.emplace(display, DisplayAction{Action::Primary, image});
    }
    for (const auto &display : targets) {
        if (result.count(display)) continue;
        auto policy = fallbacks.find(display);
        const auto fallback = policy == fallbacks.end() ? Fallback{} : policy->second;
        switch (fallback.action) {
        case Action::KeepCurrent:
        case Action::ContinueIndependent:
        case Action::AllCompatible:
            if (!fallback.collection.empty()) return std::nullopt;
            break;
        case Action::FallbackSet:
            if (fallback.collection.empty()) return std::nullopt;
            break;
        case Action::Primary:
        default:
            return std::nullopt;
        }
        result.emplace(display, DisplayAction{fallback.action, fallback.collection});
    }
    return result;
}
} // namespace SuperSetFrame
