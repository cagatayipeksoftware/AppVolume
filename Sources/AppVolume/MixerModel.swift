import AppKit
import AppVolumeCore
import CoreAudio

@MainActor
final class MixerModel: ObservableObject {
    static let shared = MixerModel()

    @Published private(set) var apps: [AudioApp] = []
    @Published private(set) var permission: AudioPermission.Status = AudioPermission.status
    @Published private(set) var lastError: String?

    private let store = VolumeStore()
    private var taps: [String: AppTap] = [:]
    private var failedAt: [String: Date] = [:]
    private var seen: Set<String> = []
    private var names: [String: String] = [:]
    private var icons: [String: NSImage] = [:]
    private var outputDevice = CoreAudio.defaultOutputDevice()
    private var timer: Timer?
    private var requestingPermission = false

    private init() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            Task { @MainActor in MixerModel.shared.refresh() }
        }
        CoreAudio.addDefaultOutputListener {
            Task { @MainActor in MixerModel.shared.refresh() }
        }
    }

    // MARK: UI accessors

    func setting(_ id: String) -> AppSetting { store.setting(for: id) }
    func name(_ id: String) -> String {
        if let n = names[id] { return n }
        let n = AppResolver.name(for: id); names[id] = n; return n
    }
    func icon(_ id: String) -> NSImage {
        if let i = icons[id] { return i }
        let i = AppResolver.icon(for: id); icons[id] = i; return i
    }

    func setVolume(_ volume: Float, for id: String) {
        var s = store.setting(for: id)
        s.volume = volume
        s.muted = false
        update(s, for: id)
    }

    func toggleMute(_ id: String) {
        var s = store.setting(for: id)
        s.muted.toggle()
        update(s, for: id)
    }

    func resetAll() {
        store.removeAll()
        objectWillChange.send()
        refresh()
    }

    func requestPermission() {
        guard !requestingPermission else { return }
        requestingPermission = true
        AudioPermission.request { [weak self] _ in
            self?.requestingPermission = false
            self?.refresh()
        }
    }

    func shutdown() {
        timer?.invalidate()
        taps.values.forEach { $0.invalidate() }
        taps.removeAll()
    }

    // MARK: Engine

    private func update(_ s: AppSetting, for id: String) {
        store.set(s, for: id)
        objectWillChange.send()
        failedAt[id] = nil
        if let tap = taps[id] {
            tap.setGain(effectiveGain(s))
            if !TapPolicy.shouldTap(s, permissionGranted: true) { refresh() }
        } else if s != .default {
            if permission != .granted { requestPermission() }
            refresh()
        }
    }

    func refresh() {
        let currentPermission = AudioPermission.status
        if currentPermission != permission { permission = currentPermission }
        let device = CoreAudio.defaultOutputDevice()
        if device != outputDevice { outputDevice = device }

        let all = groupProcesses(CoreAudio.processes(), ownPID: getpid(), resolveApp: AppResolver.appBundleID)
        for app in all where app.isPlaying { seen.insert(app.bundleID) }
        let visible = all
            .filter { seen.contains($0.bundleID) || store.setting(for: $0.bundleID) != .default }
            .sorted { name($0.bundleID).localizedCaseInsensitiveCompare(name($1.bundleID)) == .orderedAscending }
        if visible != apps { apps = visible }
        seen.formIntersection(all.map(\.bundleID))
        reconcile(all)
    }

    /// Bring the set of live taps in line with the settings.
    private func reconcile(_ all: [AudioApp]) {
        let granted = permission == .granted
        var wanted: [String: AudioApp] = [:]
        for app in all where TapPolicy.shouldTap(store.setting(for: app.bundleID), permissionGranted: granted) {
            wanted[app.bundleID] = app
        }

        for (id, tap) in taps {
            let app = wanted[id]
            if app == nil || app!.processObjectIDs != tap.processObjectIDs || tap.outputDevice != outputDevice {
                tap.invalidate()
                taps[id] = nil
            }
        }

        guard outputDevice != kAudioObjectUnknown else { return }
        for (id, app) in wanted {
            let gain = effectiveGain(store.setting(for: id))
            if let tap = taps[id] {
                tap.setGain(gain)
                continue
            }
            if let failed = failedAt[id], Date().timeIntervalSince(failed) < 10 { continue }
            do {
                taps[id] = try AppTap(processObjectIDs: app.processObjectIDs, outputDevice: outputDevice, gain: gain)
                failedAt[id] = nil
                if lastError != nil { lastError = nil }
            } catch {
                failedAt[id] = Date()
                lastError = "\(name(id)): \(error)"
            }
        }
    }
}
