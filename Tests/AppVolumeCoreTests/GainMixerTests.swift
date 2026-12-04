import CoreAudio
import Testing
@testable import AppVolumeCore

/// Owns a heap AudioBufferList of interleaved Float32 buffers.
final class TestBuffers {
    let list: UnsafeMutableAudioBufferListPointer
    private var storage: [UnsafeMutablePointer<Float>] = []
    private let layout: [Int]  // channels per buffer
    let frames: Int

    init(channels layout: [Int], frames: Int, fill: (_ buffer: Int, _ frame: Int, _ channel: Int) -> Float = { _, _, _ in 0 }) {
        self.layout = layout
        self.frames = frames
        list = AudioBufferList.allocate(maximumBuffers: max(layout.count, 1))
        list.count = layout.count
        for (b, ch) in layout.enumerated() {
            let p = UnsafeMutablePointer<Float>.allocate(capacity: ch * frames)
            for f in 0..<frames { for c in 0..<ch { p[f * ch + c] = fill(b, f, c) } }
            storage.append(p)
            list[b] = AudioBuffer(mNumberChannels: UInt32(ch), mDataByteSize: UInt32(ch * frames * 4), mData: UnsafeMutableRawPointer(p))
        }
    }

    func sample(buffer b: Int = 0, frame f: Int, channel c: Int) -> Float {
        storage[b][f * layout[b] + c]
    }

    deinit {
        storage.forEach { $0.deallocate() }
        free(list.unsafeMutablePointer)
    }
}

@Suite struct GainMixerTests {
    @Test func steadyGainScalesInput() {
        let input = TestBuffers(channels: [2], frames: 64) { _, f, c in Float(f + 1) * (c == 0 ? 0.01 : -0.01) }
        let output = TestBuffers(channels: [2], frames: 64)
        let mixer = GainMixer(initialGain: 0.5)
        mixer.render(input: input.list, inputBufferStart: 0, output: output.list)
        for f in 0..<64 { for c in 0..<2 {
            #expect(abs(output.sample(frame: f, channel: c) - input.sample(frame: f, channel: c) * 0.5) < 1e-6)
        } }
    }

    @Test func targetChangeRamps() {
        let input = TestBuffers(channels: [2], frames: 128) { _, _, _ in 1.0 }
        let output = TestBuffers(channels: [2], frames: 128)
        let mixer = GainMixer(initialGain: 1.0)
        mixer.setTarget(0)
        mixer.render(input: input.list, inputBufferStart: 0, output: output.list)
        #expect(output.sample(frame: 0, channel: 0) > 0.98)
        #expect(output.sample(frame: 127, channel: 0) == 0)
        for f in 1..<128 { #expect(output.sample(frame: f, channel: 0) <= output.sample(frame: f - 1, channel: 0)) }
    }

    @Test func mutedSecondBufferIsSilent() {
        let input = TestBuffers(channels: [2], frames: 32) { _, _, _ in 0.7 }
        let output = TestBuffers(channels: [2], frames: 32)
        let mixer = GainMixer(initialGain: 1.0)
        mixer.setTarget(0)
        mixer.render(input: input.list, inputBufferStart: 0, output: output.list)
        mixer.render(input: input.list, inputBufferStart: 0, output: output.list)
        for f in 0..<32 { for c in 0..<2 { #expect(output.sample(frame: f, channel: c) == 0) } }
    }

    @Test func monoInputFeedsBothChannels() {
        let input = TestBuffers(channels: [1], frames: 16) { _, f, _ in Float(f) / 16 }
        let output = TestBuffers(channels: [2], frames: 16)
        GainMixer(initialGain: 1).render(input: input.list, inputBufferStart: 0, output: output.list)
        for f in 0..<16 {
            #expect(output.sample(frame: f, channel: 0) == Float(f) / 16)
            #expect(output.sample(frame: f, channel: 1) == Float(f) / 16)
        }
    }

    @Test func extraOutputChannelsAreZeroed() {
        let input = TestBuffers(channels: [2], frames: 16) { _, _, _ in 0.5 }
        let output = TestBuffers(channels: [4], frames: 16) { _, _, _ in 9 }
        GainMixer(initialGain: 1).render(input: input.list, inputBufferStart: 0, output: output.list)
        for f in 0..<16 {
            #expect(output.sample(frame: f, channel: 0) == 0.5)
            #expect(output.sample(frame: f, channel: 1) == 0.5)
            #expect(output.sample(frame: f, channel: 2) == 0)
            #expect(output.sample(frame: f, channel: 3) == 0)
        }
    }

    @Test func skipsDeviceInputBuffersBeforeTap() {
        // buffer 0 = output device's own mic stream, buffer 1 = tap
        let input = TestBuffers(channels: [1, 2], frames: 8) { b, _, _ in b == 0 ? 9 : 0.25 }
        let output = TestBuffers(channels: [2], frames: 8)
        GainMixer(initialGain: 1).render(input: input.list, inputBufferStart: 1, output: output.list)
        #expect(output.sample(frame: 3, channel: 0) == 0.25)
    }

    @Test func nonInterleavedOutputMapsByBuffer() {
        let input = TestBuffers(channels: [2], frames: 8) { _, _, c in c == 0 ? 0.1 : 0.2 }
        let output = TestBuffers(channels: [1, 1], frames: 8)
        GainMixer(initialGain: 1).render(input: input.list, inputBufferStart: 0, output: output.list)
        #expect(output.sample(buffer: 0, frame: 2, channel: 0) == Float(0.1))
        #expect(output.sample(buffer: 1, frame: 2, channel: 0) == Float(0.2))
    }

    @Test func emptyInputGivesSilence() {
        let input = TestBuffers(channels: [], frames: 8)
        let output = TestBuffers(channels: [2], frames: 8) { _, _, _ in 9 }
        GainMixer(initialGain: 1).render(input: input.list, inputBufferStart: 0, output: output.list)
        for f in 0..<8 { #expect(output.sample(frame: f, channel: 0) == 0) }
    }
}

@Suite struct SignalDetectionTests {
    @Test func zerosAreNoSignal() {
        let input = TestBuffers(channels: [2], frames: 32)
        #expect(containsSignal(input.list, from: 0) == false)
    }
    @Test func singleSampleIsSignal() {
        let input = TestBuffers(channels: [2], frames: 32) { _, f, c in f == 20 && c == 1 ? 0.0001 : 0 }
        #expect(containsSignal(input.list, from: 0))
    }
    @Test func deviceInputBeforeTapIsIgnored() {
        let input = TestBuffers(channels: [1, 2], frames: 8) { b, _, _ in b == 0 ? 0.5 : 0 }
        #expect(containsSignal(input.list, from: 1) == false)
    }
    @Test func emptyListIsNoSignal() {
        let input = TestBuffers(channels: [], frames: 8)
        #expect(containsSignal(input.list, from: 0) == false)
    }
}
