// Run with: make test
// Everything here uses pretend speakers, so nothing is played.
import CoreAudio
import Foundation

func state(isOn: Bool = true, chosen: String = "bar", isAsleep: Bool = false,
           current: String? = "bar", connected: Set<String> = ["bar", "phones"]) -> Policy.State {
    Policy(isOn: isOn, chosen: chosen, isAsleep: isAsleep).state(current: current, connected: connected)
}

check(state() == .play, "policy: plays when the chosen speakers are the output")
check(state(connected: ["bar"]) == .play, "policy: other speakers don't matter")
check(state(isOn: false) == .off, "policy: off")
check(state(chosen: "") == .needsSpeaker && state(chosen: "", current: "") == .needsSpeaker, "policy: needs speakers to be chosen")
check(state(isAsleep: true) == .asleep, "policy: quiet while the Mac sleeps")
check(state(current: "phones") == .otherOutput && state(current: nil) == .otherOutput, "policy: waits while another output is used")
check(state(connected: ["phones"]) == .disconnected, "policy: waits while disconnected")

try testTone()
await testModel()

// Reads this Mac's real speakers. A build server may have none.
let speakers = SystemSpeakers().connected()
check(Set(speakers.map(\.uid)).count == speakers.count && speakers.allSatisfy { $0.channels > 0 && $0.sampleRate > 0 },
      "system: lists this Mac's speakers")

// macOS keeps a Mac awake while audio plays, unless the app says otherwise.
let player = TonePlayer()
var sleepAllowed: UInt32 = 0, size = UInt32(MemoryLayout<UInt32>.size)
var property = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertySleepingIsAllowed,
                                          mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
check(AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &property, 0, nil, &size, &sleepAllowed) == noErr
      && sleepAllowed == 1, "system: the tone doesn't keep the Mac awake")
withExtendedLifetime(player) {}

print(failures == 0 ? "All passed" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
