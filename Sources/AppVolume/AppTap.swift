import AppVolumeCore
import CoreAudio
import Foundation
import Synchronization

/// Set once from the audio thread when real audio first arrives.
private final class SignalFlag: @unchecked Sendable {
    let value = Atomic<Bool>(false)
}

/// A process tap on one app, in one of two modes:
/// - `.verify`: the app is NOT muted and nothing is played; we only watch for
///   real audio, which proves the "System Audio Recording" permission.
///   (Without permission a muting tap would silence the app.)
/// - `.active`: the app's own output is muted and an IOProc re-plays the
///   tapped audio on the output device at the chosen gain.
/// Everything is private to this process, so if AppVolume dies the system
/// removes it and the app's audio returns.
final class AppTap {
    enum Mode { case verify, active }

    let processObjectIDs: [UInt32]
    let outputDevice: AudioObjectID
    let mode: Mode
    let createdAt = Date()
    private let mixer: GainMixer
    private let signal = SignalFlag()
    private let onSignal: @Sendable () -> Void
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private static let ioQueue = DispatchQueue(label: "AppVolume.io", qos: .userInteractive)

    var signalSeen: Bool { signal.value.load(ordering: .relaxed) }

    init(processObjectIDs: [UInt32], outputDevice: AudioObjectID, mode: Mode, gain: Float,
         onSignal: @escaping @Sendable () -> Void = {}) throws {
        self.processObjectIDs = processObjectIDs
        self.outputDevice = outputDevice
        self.mode = mode
        self.mixer = GainMixer(initialGain: gain)
        self.onSignal = onSignal
        do { try start() } catch { invalidate(); throw error }
    }

    private func start() throws {
        let desc = CATapDescription(stereoMixdownOfProcesses: processObjectIDs.map { AudioObjectID($0) })
        desc.uuid = UUID()
        desc.name = "AppVolume"
        desc.isPrivate = true
        desc.muteBehavior = mode == .active ? .mutedWhenTapped : .unmuted
        try check(AudioHardwareCreateProcessTap(desc, &tapID), "create tap")

        guard let outputUID = CoreAudio.deviceUID(outputDevice) else { throw CoreAudioError.noDeviceUID }
        let aggregate: [String: Any] = [
            kAudioAggregateDeviceNameKey: "AppVolume",
            kAudioAggregateDeviceUIDKey: "AppVolume-\(UUID().uuidString)",
            kAudioAggregateDeviceMainSubDeviceKey: outputUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outputUID]],
            kAudioAggregateDeviceTapListKey: [[
                kAudioSubTapDriftCompensationKey: true,
                kAudioSubTapUIDKey: desc.uuid.uuidString,
            ]],
        ]
        try check(AudioHardwareCreateAggregateDevice(aggregate as CFDictionary, &aggregateID), "create aggregate")

        let inputStart = CoreAudio.inputStreamCount(outputDevice)
        let mixer = self.mixer
        let signal = self.signal
        let onSignal = self.onSignal
        let verifying = mode == .verify
        try check(AudioDeviceCreateIOProcIDWithBlock(&procID, aggregateID, Self.ioQueue) { _, input, _, output, _ in
            let inList = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
            let outList = UnsafeMutableAudioBufferListPointer(output)
            if verifying {
                for b in outList { if let d = b.mData { memset(d, 0, Int(b.mDataByteSize)) } }
                if !signal.value.load(ordering: .relaxed), containsSignal(inList, from: inputStart),
                   signal.value.compareExchange(expected: false, desired: true, ordering: .relaxed).exchanged {
                    DispatchQueue.main.async(execute: onSignal)
                }
            } else {
                mixer.render(input: inList, inputBufferStart: inputStart, output: outList)
            }
        }, "create IOProc")
        try check(AudioDeviceStart(aggregateID, procID), "start device")
    }

    func setGain(_ gain: Float) { mixer.setTarget(gain) }

    func invalidate() {
        if aggregateID != kAudioObjectUnknown {
            if let procID {
                AudioDeviceStop(aggregateID, procID)
                AudioDeviceDestroyIOProcID(aggregateID, procID)
            }
            AudioHardwareDestroyAggregateDevice(aggregateID)
        }
        if tapID != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tapID) }
        procID = nil
        aggregateID = AudioObjectID(kAudioObjectUnknown)
        tapID = AudioObjectID(kAudioObjectUnknown)
    }

    deinit { invalidate() }
}
