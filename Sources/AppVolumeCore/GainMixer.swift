import CoreAudio
import Synchronization

/// Copies tapped audio to the output device scaled by a gain, ramping
/// between gain changes to avoid clicks. `render` runs on the real-time
/// audio thread: it allocates nothing and takes no locks.
public final class GainMixer: @unchecked Sendable {
    private let target: Atomic<UInt32>
    private var current: Float  // touched only by the audio thread

    public init(initialGain: Float) {
        target = Atomic(initialGain.bitPattern)
        current = initialGain
    }

    public func setTarget(_ gain: Float) {
        target.store(min(max(gain, 0), 1).bitPattern, ordering: .relaxed)
    }

    public func render(input: UnsafeMutableAudioBufferListPointer,
                       inputBufferStart: Int,
                       output: UnsafeMutableAudioBufferListPointer) {
        let start = inputBufferStart < input.count ? inputBufferStart : input.count - 1
        let hasInput = start >= 0 && input.count > 0

        // Input channel count and frame count across the tap buffers.
        var inChannels = 0
        var frames = Int.max
        if hasInput {
            for b in start..<input.count {
                let ch = Int(input[b].mNumberChannels)
                guard ch > 0, input[b].mData != nil else { continue }
                inChannels += ch
                frames = min(frames, Int(input[b].mDataByteSize) / (4 * ch))
            }
        }
        for b in 0..<output.count {
            let ch = Int(output[b].mNumberChannels)
            guard ch > 0 else { continue }
            frames = min(frames, Int(output[b].mDataByteSize) / (4 * ch))
        }

        let goal = Float(bitPattern: target.load(ordering: .relaxed))
        let from = current
        current = goal

        var outFlat = 0
        for b in 0..<output.count {
            let outCh = Int(output[b].mNumberChannels)
            guard outCh > 0, let outRaw = output[b].mData else { continue }
            let out = outRaw.assumingMemoryBound(to: Float.self)
            let outFrames = Int(output[b].mDataByteSize) / (4 * outCh)

            for c in 0..<outCh {
                let k = outFlat + c
                let sourceFlat = k < inChannels ? k : (inChannels == 1 ? 0 : -1)
                guard sourceFlat >= 0, frames != Int.max, frames > 0 else {
                    for f in 0..<outFrames { out[f * outCh + c] = 0 }
                    continue
                }
                // Locate source buffer/channel.
                var rem = sourceFlat
                var srcPtr: UnsafeMutablePointer<Float>? = nil
                var srcStride = 1
                for ib in start..<input.count {
                    let ch = Int(input[ib].mNumberChannels)
                    guard ch > 0, let raw = input[ib].mData else { continue }
                    if rem < ch {
                        srcPtr = raw.assumingMemoryBound(to: Float.self) + rem
                        srcStride = ch
                        break
                    }
                    rem -= ch
                }
                guard let src = srcPtr else {
                    for f in 0..<outFrames { out[f * outCh + c] = 0 }
                    continue
                }
                let step = (goal - from) / Float(frames)
                if step == 0 {
                    for f in 0..<frames { out[f * outCh + c] = src[f * srcStride] * goal }
                } else {
                    for f in 0..<frames {
                        let g = f == frames - 1 ? goal : from + step * Float(f + 1)
                        out[f * outCh + c] = src[f * srcStride] * g
                    }
                }
                for f in frames..<max(frames, outFrames) { out[f * outCh + c] = 0 }
            }
            outFlat += outCh
        }
    }
}
