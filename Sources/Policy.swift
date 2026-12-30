/// Decides whether the tone should play. Pure state, so it can be tested without speakers.
struct Policy {
    enum State: Equatable {
        /// Switched off.
        case off
        /// On, but no speakers have been chosen yet.
        case needsSpeaker
        /// On, but the Mac is going to sleep.
        case asleep
        /// On, but the chosen speakers aren't connected.
        case disconnected
        /// On, but the Mac is playing through something else.
        case otherOutput
        case play
    }

    var isOn: Bool
    /// Speakers are matched by the ID macOS keeps for them, since names can repeat.
    var chosen: String
    var isAsleep = false

    func state(current: String?, connected: Set<String>) -> State {
        if !isOn { return .off }
        if chosen.isEmpty { return .needsSpeaker }
        if isAsleep { return .asleep }
        if !connected.contains(chosen) { return .disconnected }
        return current == chosen ? .play : .otherOutput
    }
}
