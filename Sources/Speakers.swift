import CoreAudio
import Foundation

/// Something the Mac can play sound through.
struct Speaker: Identifiable, Equatable {
    /// Changes each time the speaker connects. `uid` doesn't.
    let id: AudioDeviceID
    let uid: String
    let name: String
    let sampleRate: Double
    let channels: UInt32
}

/// Where the model gets its speakers. Tests swap in pretend ones.
protocol SpeakerSource {
    /// The Mac's current sound output.
    var currentID: AudioDeviceID? { get }
    func connected() -> [Speaker]
}

struct SystemSpeakers: SpeakerSource {
    private static let system = AudioObjectID(kAudioObjectSystemObject)

    var currentID: AudioDeviceID? {
        Self.value(Self.system, kAudioHardwarePropertyDefaultOutputDevice, initial: AudioDeviceID(kAudioObjectUnknown))
    }

    func connected() -> [Speaker] {
        var address = Self.address(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(Self.system, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(Self.system, &address, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.prefix(Int(size) / MemoryLayout<AudioDeviceID>.size).compactMap(Self.speaker)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Calls back on the main queue when a speaker comes or goes, or the output changes.
    static func observe(_ onChange: @escaping () -> Void) {
        for selector in [kAudioHardwarePropertyDefaultOutputDevice, kAudioHardwarePropertyDevices] {
            var address = address(selector)
            AudioObjectAddPropertyListenerBlock(system, &address, .main) { _, _ in onChange() }
        }
    }

    /// Playing audio normally stops the Mac from sleeping when idle. This opts Abuzz out.
    static func allowSleepWhilePlaying() {
        var address = address(kAudioHardwarePropertySleepingIsAllowed)
        var allowed: UInt32 = 1
        AudioObjectSetPropertyData(system, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &allowed)
    }

    /// Nil for microphones and for devices that are on their way out.
    private static func speaker(_ id: AudioDeviceID) -> Speaker? {
        let channels = outputChannels(id)
        guard channels > 0,
              value(id, kAudioDevicePropertyDeviceIsAlive, initial: UInt32(0)) == 1,
              let uid = string(id, kAudioDevicePropertyDeviceUID),
              let name = string(id, kAudioObjectPropertyName),
              let rate = value(id, kAudioDevicePropertyNominalSampleRate, initial: 0.0), rate.isFinite, rate > 0 else { return nil }
        return Speaker(id: id, uid: uid, name: name, sampleRate: rate, channels: channels)
    }

    private static func address(_ selector: AudioObjectPropertySelector,
                                scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func value<T>(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, initial: T) -> T? {
        var address = address(selector), value = initial, size = UInt32(MemoryLayout<T>.size)
        let status = withUnsafeMutablePointer(to: &value) { AudioObjectGetPropertyData(id, &address, 0, nil, &size, $0) }
        return status == noErr ? value : nil
    }

    private static func string(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var address = address(selector), value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = withUnsafeMutablePointer(to: &value) { AudioObjectGetPropertyData(id, &address, 0, nil, &size, $0) }
        return status == noErr ? value?.takeRetainedValue() as String? : nil
    }

    private static func outputChannels(_ id: AudioDeviceID) -> UInt32 {
        var address = address(kAudioDevicePropertyStreamConfiguration, scope: kAudioDevicePropertyScopeOutput)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &address, 0, nil, &size) == noErr,
              size >= MemoryLayout<AudioBufferList>.size else { return 0 }
        let memory = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { memory.deallocate() }
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, memory) == noErr else { return 0 }
        return UnsafeMutableAudioBufferListPointer(memory.assumingMemoryBound(to: AudioBufferList.self))
            .reduce(0) { $0 + $1.mNumberChannels }
    }
}
