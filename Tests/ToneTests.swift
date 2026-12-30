import CoreAudio
import Foundation

@MainActor func testTone() throws {
    let rates = [44_100.0, 48_000, 96_000]

    // MARK: Sound

    for rate in rates {
        var tone = Tone(sampleRate: rate, level: -40)
        for _ in 0..<Int(rate * 2) { _ = tone.next() } // past the fade in
        var previous = tone.next(), cycles = 0, peak: Float = 0
        for _ in 0..<Int(rate) {
            let sample = tone.next()
            if previous <= 0, sample > 0 { cycles += 1 }
            peak = max(peak, abs(sample))
            previous = sample
        }
        check(cycles == 20 && abs(peak - 0.01) < 0.00001, "tone: 20 Hz at the right level on a \(Int(rate)) Hz device")
    }

    var loud = Tone(sampleRate: 48_000, level: 0)
    check(loud.next() == 0, "tone: starts from silence")
    check((0..<480).allSatisfy { _ in abs(loud.next()) < 0.002 }, "tone: fades in gently")
    let limit = Float(pow(10, -12.0 / 20))
    check((0..<150_000).allSatisfy { _ in abs(loud.next()) <= limit }, "tone: never louder than -12 dB")
    check(abs(Tone.gain(level: -100) - 0.001) < 0.000001, "tone: never set below -60 dB")

    // MARK: Volume changes

    /// The biggest step between samples; a jump would be heard as a click.
    func biggestStep(_ tone: inout Tone, from first: Float, samples: Int) -> Float {
        var previous = first, biggest: Float = 0
        for _ in 0..<samples {
            let sample = tone.next()
            biggest = max(biggest, abs(sample - previous))
            previous = sample
        }
        return biggest
    }

    for rate in rates {
        var tone = Tone(sampleRate: rate, level: -35)
        for _ in 0..<Int(rate * 2.017) { _ = tone.next() }
        var isSmooth = true, arrives = true
        for level in [-12.0, -60, -35] {
            let expected = Float(sin(tone.phase) * tone.gain), target = Tone.gain(level: level)
            tone.fade(to: target)
            let sample = tone.next()
            isSmooth = isSmooth && abs(sample - expected) < 0.0000001
                && biggestStep(&tone, from: sample, samples: Int(rate * 0.15) + 1) < 0.001
            arrives = arrives && abs(tone.gain - target) < 0.0000001
        }
        check(isSmooth && arrives, "volume: changes without clicks at \(Int(rate)) Hz")
    }

    var tone = Tone(sampleRate: 48_000, level: -12)
    for _ in 0..<100_031 { _ = tone.next() }
    tone.fade(to: 0)
    check(biggestStep(&tone, from: tone.next(), samples: 3_600) < 0.001, "fade out: no clicks")
    let expected = Float(sin(tone.phase) * tone.gain)
    tone.fade(to: 0.01)
    check(abs(tone.next() - expected) < 0.0000001, "fade out: can be interrupted smoothly")
    tone.fade(to: 0)
    for _ in 0...7_200 { _ = tone.next() }
    check(tone.isSilent && (0..<1_000).allSatisfy { _ in tone.next() == 0 }, "fade out: ends in complete silence")

    // MARK: Filling audio buffers

    let renderer = try ToneRenderer(sampleRate: 48_000, level: -35)
    /// Renders into `buffers` separate buffers with `channels` channels each.
    func render(_ frames: Int, buffers: Int = 1, channels: Int = 1) -> [[Float]] {
        let list = AudioBufferList.allocate(maximumBuffers: buffers)
        var memory: [UnsafeMutablePointer<Float>] = []
        for index in 0..<buffers {
            memory.append(.allocate(capacity: frames * channels))
            memory[index].initialize(repeating: 9, count: frames * channels)
            list[index] = AudioBuffer(mNumberChannels: UInt32(channels), mDataByteSize: UInt32(frames * channels * 4), mData: memory[index])
        }
        defer {
            memory.forEach { $0.deallocate() }
            free(list.unsafeMutablePointer)
        }
        renderer.render(frames, into: list)
        return memory.map { Array(UnsafeBufferPointer(start: $0, count: frames * channels)) }
    }

    _ = render(100_031)
    let separate = render(512, buffers: 2)
    check(separate[0] == separate[1] && separate[0].contains { $0 != 0 }, "buffers: the same tone in both speakers")
    let mixed = render(512, channels: 2)[0]
    check(stride(from: 0, to: 1_024, by: 2).allSatisfy { mixed[$0] == mixed[$0 + 1] } && !mixed.contains(9), "buffers: fills interleaved stereo")

    ToneControlSetGain(renderer.control, 0.01)
    _ = render(1)
    check(renderer.tone.targetGain == 0.01, "control: the audio thread picks up a new volume")
    ToneControlSetGain(renderer.control, 0)
    _ = render(1)
    check(!ToneControlIsSilent(renderer.control), "control: not reported silent during the fade")
    _ = render(7_201)
    check(ToneControlIsSilent(renderer.control), "control: reported silent after it")
}
