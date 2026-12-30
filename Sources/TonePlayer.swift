import AudioToolbox
import Foundation

struct AudioFailure: LocalizedError {
    let action: String
    let status: OSStatus
    var errorDescription: String? { "Couldn't \(action) (Core Audio error \(status))." }
}

/// What the model needs from a player. Tests swap in a silent one.
protocol TonePlaying: AnyObject {
    /// What it's playing through, or nil when stopped.
    var speaker: Speaker? { get }
    var level: Double? { get }
    func start(on speaker: Speaker, level: Double) throws
    func setLevel(_ level: Double)
    /// Fades out, unless `immediately` is set.
    func stop(immediately: Bool)
}

/// Fills audio buffers with the tone. Each playback has its own, kept until it has stopped.
final class ToneRenderer {
    var tone: Tone
    let control: OpaquePointer

    init(sampleRate: Double, level: Double) throws {
        tone = Tone(sampleRate: sampleRate, level: level)
        guard let control = ToneControlCreate(tone.targetGain) else {
            throw AudioFailure(action: "prepare the tone", status: kAudio_MemFullError)
        }
        self.control = control
    }

    deinit { ToneControlDestroy(control) }

    /// Runs on the audio thread, so it must never wait or allocate.
    func render(_ frames: Int, into buffers: UnsafeMutableAudioBufferListPointer) {
        tone.fade(to: ToneControlGetGain(control))
        for frame in 0..<frames {
            let sample = tone.next()
            for buffer in buffers {
                guard let samples = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
                let channels = Int(buffer.mNumberChannels)
                for channel in 0..<channels { samples[frame * channels + channel] = sample }
            }
        }
        if tone.isSilent { ToneControlMarkSilent(control) }
    }
}

/// Plays the tone through one speaker. It's tied to that speaker, so the tone never
/// follows the sound output to your headphones.
final class TonePlayer: TonePlaying {
    private var playback: (unit: AudioUnit, renderer: ToneRenderer)?
    private static let queue = DispatchQueue(label: "io.kern.abuzz.stopping")
    private(set) var speaker: Speaker?
    private(set) var level: Double?

    init() { SystemSpeakers.allowSleepWhilePlaying() }
    deinit { stop(immediately: false) }

    func start(on speaker: Speaker, level: Double) throws {
        stop(immediately: true)
        var description = AudioComponentDescription(
            componentType: kAudioUnitType_Output, componentSubType: kAudioUnitSubType_HALOutput,
            componentManufacturer: kAudioUnitManufacturer_Apple, componentFlags: 0, componentFlagsMask: 0)
        guard let component = AudioComponentFindNext(nil, &description) else {
            throw AudioFailure(action: "find the audio output", status: kAudio_ParamError)
        }
        let renderer = try ToneRenderer(sampleRate: speaker.sampleRate, level: level)
        var instance: AudioUnit?
        try Self.check(AudioComponentInstanceNew(component, &instance), "open the audio output")
        guard let unit = instance else { throw AudioFailure(action: "open the audio output", status: kAudio_ParamError) }
        do {
            try Self.set(unit, kAudioOutputUnitProperty_CurrentDevice, speaker.id, "choose the speakers")
            let format = AudioStreamBasicDescription(
                mSampleRate: speaker.sampleRate, mFormatID: kAudioFormatLinearPCM,
                mFormatFlags: kAudioFormatFlagsNativeFloatPacked | kAudioFormatFlagIsNonInterleaved,
                mBytesPerPacket: 4, mFramesPerPacket: 1, mBytesPerFrame: 4,
                mChannelsPerFrame: min(speaker.channels, 2), mBitsPerChannel: 32, mReserved: 0)
            try Self.set(unit, kAudioUnitProperty_StreamFormat, format, "set the audio format", scope: kAudioUnitScope_Input)
            let callback = AURenderCallbackStruct(inputProc: { context, _, _, _, frames, data in
                guard let data else { return kAudio_ParamError }
                Unmanaged<ToneRenderer>.fromOpaque(context).takeUnretainedValue()
                    .render(Int(frames), into: UnsafeMutableAudioBufferListPointer(data))
                return noErr
            }, inputProcRefCon: Unmanaged.passUnretained(renderer).toOpaque())
            try Self.set(unit, kAudioUnitProperty_SetRenderCallback, callback, "connect the tone", scope: kAudioUnitScope_Input)
            try Self.check(AudioUnitInitialize(unit), "prepare the audio output")
            // The output may have changed while this was being set up.
            guard SystemSpeakers().currentID == speaker.id else {
                throw AudioFailure(action: "start, because the sound output changed", status: kAudio_ParamError)
            }
            try Self.check(AudioOutputUnitStart(unit), "start the tone")
        } catch {
            Self.dispose(unit, renderer)
            throw error
        }
        playback = (unit, renderer)
        self.speaker = speaker
        self.level = level
    }

    func setLevel(_ level: Double) {
        guard let playback else { return }
        ToneControlSetGain(playback.renderer.control, Tone.gain(level: level))
        self.level = level
    }

    func stop(immediately: Bool) {
        guard let (unit, renderer) = playback else { return }
        playback = nil
        speaker = nil
        level = nil
        if immediately { return Self.dispose(unit, renderer) }
        ToneControlSetGain(renderer.control, 0)
        Self.disposeWhenSilent(unit, renderer, deadline: .now() + 0.5)
    }

    private static func disposeWhenSilent(_ unit: AudioUnit, _ renderer: ToneRenderer, deadline: DispatchTime) {
        queue.asyncAfter(deadline: .now() + 0.02) {
            if ToneControlIsSilent(renderer.control) || .now() >= deadline {
                dispose(unit, renderer)
            } else {
                disposeWhenSilent(unit, renderer, deadline: deadline)
            }
        }
    }

    /// The audio thread may use the renderer until the unit is gone.
    private static func dispose(_ unit: AudioUnit, _ renderer: ToneRenderer) {
        withExtendedLifetime(renderer) {
            AudioOutputUnitStop(unit)
            AudioUnitUninitialize(unit)
            AudioComponentInstanceDispose(unit)
        }
    }

    private static func check(_ status: OSStatus, _ action: String) throws {
        if status != noErr { throw AudioFailure(action: action, status: status) }
    }

    private static func set<T>(_ unit: AudioUnit, _ property: AudioUnitPropertyID, _ value: T, _ action: String,
                               scope: AudioUnitScope = kAudioUnitScope_Global) throws {
        try withUnsafeBytes(of: value) {
            try check(AudioUnitSetProperty(unit, property, scope, 0, $0.baseAddress, UInt32($0.count)), action)
        }
    }
}
