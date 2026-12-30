import Foundation

/// A 20 Hz sine wave whose volume always changes smoothly, so it never clicks.
/// Used only by the audio thread once playback starts.
struct Tone {
    static let frequency = 20.0
    /// In dBFS, where 0 is the loudest a digital signal can be.
    static let levelRange: ClosedRange<Double> = -60 ... -12
    static let defaultLevel = -35.0

    static func gain(level: Double) -> Double {
        pow(10, min(max(level, levelRange.lowerBound), levelRange.upperBound) / 20)
    }

    let sampleRate: Double
    private(set) var targetGain: Double
    private(set) var gain = 0.0
    private(set) var phase = 0.0
    private var rampStart = 0.0
    private var rampFrame = 0
    private var rampFrames: Int

    /// Fades in over two seconds.
    init(sampleRate: Double, level: Double) {
        self.sampleRate = sampleRate
        targetGain = Self.gain(level: level)
        rampFrames = Int(sampleRate * 2)
    }

    var isSilent: Bool { targetGain == 0 && gain == 0 }

    /// Moves to a new volume from wherever the current fade has got to.
    mutating func fade(to target: Double, over seconds: Double = 0.15) {
        guard target != targetGain else { return }
        targetGain = target
        rampStart = gain
        rampFrame = 0
        rampFrames = max(1, Int(sampleRate * seconds))
    }

    mutating func next() -> Float {
        if rampFrame < rampFrames {
            let blend = 0.5 - 0.5 * cos(.pi * Double(rampFrame) / Double(rampFrames))
            gain = rampStart + (targetGain - rampStart) * blend
            rampFrame += 1
        } else {
            gain = targetGain
        }
        let sample = Float(sin(phase) * gain)
        phase += 2 * .pi * Self.frequency / sampleRate
        if phase >= 2 * .pi { phase -= 2 * .pi }
        return sample
    }
}
