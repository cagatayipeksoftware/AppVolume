import AppVolumeCore
import CoreAudio
import Foundation

/// Routes one app's audio through a process tap: the app's own output is
/// muted while tapped, and an IOProc plays the tapped audio on the output
/// device at the chosen gain. Everything is private to this process, so if
/// AppVolume dies the system removes it and the app's audio returns.
final class AppTap {
    let processObjectIDs: [UInt32]
    let outputDevice: AudioObjectID
    private let mixer: GainMixer
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private static let ioQueue = DispatchQueue(label: "AppVolume.io", qos: .userInteractive)

    init(processObjectIDs: [UInt32], outputDevice: AudioObjectID, gain: Float) throws {
        self.processObjectIDs = processObjectIDs
        self.outputDevice = outputDevice
        self.mixer = GainMixer(initialGain: gain)
        do { try start() } catch { invalidate(); throw error }
    }

    private func start() throws {
        let desc = CATapDescription(stereoMixdownOfProcesses: processObjectIDs.map { AudioObjectID($0) })
        desc.uuid = UUID()
        desc.name = "AppVolume"
        desc.isPrivate = true
        desc.muteBehavior = .mutedWhenTapped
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
        try check(AudioDeviceCreateIOProcIDWithBlock(&procID, aggregateID, Self.ioQueue) { _, input, _, output, _ in
            mixer.render(input: UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input)),
                         inputBufferStart: inputStart,
                         output: UnsafeMutableAudioBufferListPointer(output))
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
