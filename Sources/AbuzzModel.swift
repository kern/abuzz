import AppKit
import ServiceManagement

@MainActor
final class AbuzzModel: ObservableObject {
    @Published private(set) var state = Policy.State.off
    @Published private(set) var isPlaying = false
    @Published private(set) var speakers: [Speaker] = []
    @Published private(set) var current: Speaker?
    @Published private(set) var message: String?
    @Published private(set) var opensAtLogin = false
    @Published var isOn: Bool {
        didSet {
            defaults.set(isOn, forKey: "isOn")
            update()
        }
    }
    /// The chosen speakers, or empty before any are chosen.
    @Published var chosen: String {
        didSet {
            defaults.set(chosen, forKey: "speakerUID")
            defaults.set(speakers.first { $0.uid == chosen }?.name, forKey: "speakerName")
            update()
        }
    }
    @Published var level: Double {
        didSet {
            defaults.set(level, forKey: "level")
            update()
        }
    }

    private let defaults: UserDefaults
    private let source: SpeakerSource
    private let player: TonePlaying
    private var isAsleep = false
    private var hasQuit = false

    /// Tests pass pretend parts, and turn off `observes` to call `update()` themselves.
    init(defaults: UserDefaults = .standard, source: SpeakerSource = SystemSpeakers(),
         player: TonePlaying = TonePlayer(), observes: Bool = true) {
        self.defaults = defaults
        self.source = source
        self.player = player
        defaults.register(defaults: ["isOn": true, "level": Tone.defaultLevel])
        isOn = defaults.bool(forKey: "isOn")
        chosen = defaults.string(forKey: "speakerUID") ?? ""
        let saved = defaults.double(forKey: "level")
        level = Tone.levelRange.contains(saved) ? saved : Tone.defaultLevel
        if observes { observeSystem() }
        update()
        refresh()
    }

    /// Remembered so it can be shown while the speakers are disconnected.
    var chosenName: String {
        speakers.first { $0.uid == chosen }?.name ?? defaults.string(forKey: "speakerName") ?? "your speakers"
    }

    // MARK: Playing

    func toggle() { isOn.toggle() }

    /// Compares what should be playing with what is, and fixes any difference.
    func update() {
        guard !hasQuit else { return }
        let currentID = source.currentID
        // Stop first if the output has moved on; listing the speakers takes a moment.
        if let playing = player.speaker, playing.id != currentID || playing.uid != chosen { player.stop(immediately: true) }

        let connected = source.connected()
        if speakers != connected { speakers = connected }
        let speaker = connected.first { $0.id == currentID }
        if current != speaker { current = speaker }

        let policy = Policy(isOn: isOn, chosen: chosen, isAsleep: isAsleep)
        let newState = policy.state(current: speaker?.uid, connected: Set(connected.map(\.uid)))
        if newState == .play, let speaker {
            if player.speaker != speaker {
                do {
                    try player.start(on: speaker, level: level)
                    message = nil
                } catch {
                    message = "\(error.localizedDescription) Trying again."
                }
            } else if player.level != level {
                player.setLevel(level)
            }
        } else {
            if player.speaker != nil { player.stop(immediately: newState != .off) }
            if state == .play { message = nil }
        }
        if state != newState { state = newState }
        if isPlaying != (player.speaker != nil) { isPlaying = player.speaker != nil }
    }

    func setAsleep(_ asleep: Bool) {
        isAsleep = asleep
        update()
    }

    /// Fades out for good. The switch is remembered for the next launch.
    func prepareToQuit() {
        hasQuit = true
        player.stop(immediately: false)
        isPlaying = false
    }

    private func observeSystem() {
        SystemSpeakers.observe { [weak self] in MainActor.assumeIsolated { self?.update() } }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.setAsleep(true) }
        }
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.setAsleep(false) }
        }
        // Catches changes that a speaker's driver doesn't announce, and retries after a failure.
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
    }

    // MARK: Settings

    /// Re-reads what can change outside the app; called whenever the panel opens.
    func refresh() { opensAtLogin = SMAppService.mainApp.status == .enabled }

    func setOpensAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            message = "Couldn't change the login item: \(error.localizedDescription)"
        }
        if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        refresh()
    }
}
