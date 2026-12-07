# Continuous named-set rotation — engine foundation

SetRotation is an isolated native coordinator for one arbitrary-size group of registered display IDs. It accepts complete saved sets with exactly the group's membership; the future integration layer supplies readable and permitted images. The engine owns one timer, a shuffled no-repeat automatic queue, shared previous/forward history, pause, selection and reshuffle.

Connectivity is separate from membership. Rotation continues even when all members are offline. Returning displays can query the current set's image for their identity without resetting the timer. Separate group instances do not share state. Removed or incomplete sets are pruned; no valid sets stops the timer. A single valid set remains stationary.

This stage adds a native test target only; it does not replace legacy duo playback, add desktop controls, persist group configuration or modify current wallpaper behaviour. File validation, exclusion policy, catalogue persistence, routing, reconnect notification and independent/group timer arbitration belong to the subsequent integration stage. The queue/history are session-only at this stage. Timer tests check running state and call the automatic advance path directly rather than waiting a real minute.
