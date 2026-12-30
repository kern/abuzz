import CoreAudio
import Foundation

@MainActor var failures = 0

@MainActor func check(_ condition: Bool, _ name: String) {
    print(condition ? "ok    \(name)" : "FAIL  \(name)")
    if !condition { failures += 1 }
}

final class PretendSpeakers: SpeakerSource {
    static let soundbar = Speaker(id: 10, uid: "soundbar", name: "Soundbar", sampleRate: 48_000, channels: 2)
    static let headphones = Speaker(id: 20, uid: "headphones", name: "Headphones", sampleRate: 44_100, channels: 2)

    var currentID: AudioDeviceID? = soundbar.id
    var all = [soundbar, headphones]
    func connected() -> [Speaker] { all }

    /// Plugs in these speakers and sends the Mac's sound to the first.
    func connect(_ speakers: Speaker...) {
        all = speakers
        currentID = speakers.first?.id
    }
}

/// Records what it's asked to do, without making a sound.
final class PretendPlayer: TonePlaying {
    enum Event: Equatable { case start(Speaker), level(Double), fadeOut, cut }

    private(set) var speaker: Speaker?
    private(set) var level: Double?
    var events: [Event] = []
    var fails = false

    func start(on speaker: Speaker, level: Double) throws {
        if fails { throw AudioFailure(action: "start the tone", status: -50) }
        (self.speaker, self.level) = (speaker, level)
        events.append(.start(speaker))
    }

    func setLevel(_ level: Double) {
        self.level = level
        events.append(.level(level))
    }

    func stop(immediately: Bool) {
        if speaker != nil { events.append(immediately ? .cut : .fadeOut) }
        (speaker, level) = (nil, nil)
    }
}
