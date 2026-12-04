import AppKit
import AppVolumeCore
import CoreAudio
import os

private let log = Logger(subsystem: "com.cagatayipeksoftware.AppVolume", category: "tap")

@MainActor
final class MixerModel: ObservableObject {
    static let shared = MixerModel()

    /// What we have learned about the "System Audio Recording" permission.
    /// There is no public API to read it; it is inferred from verify taps.
    enum Permission { case unknown, granted, missing }

    @Published private(set) var apps: [AudioApp] = []
    @Published private(set) var permission: Permission = .unknown
    @Published private(set) var lastError: String?

    private let store: VolumeStore
    private var taps: [String: AppTap] = [:]
    private var failedAt: [String: Date] = [:]
    private var playingSince: [String: Date] = [:]
    private var seen: Set<String> = []
    private var names: [String: String] = [:]
    private var icons: [String: NSImage] = [:]
    private var outputDevice = CoreAudio.defaultOutputDevice()
    private var timer: Timer?

    /// A verify tap that saw nothing for this long while the app was playing
    /// is rebuilt, so permission granted meanwhile is picked up.
    private static let verifyRetryInterval: TimeInterval = 5

    private init() {
        store = VolumeStore()
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            Task { @MainActor in MixerModel.shared.refresh() }
        }
        CoreAudio.addDefaultOutputListener {
            Task { @MainActor in MixerModel.shared.refresh() }
        }
    }

    #if DEBUG
    /// Static model for rendering App Store screenshots: no engine, no timer.
    init(demoApps: [(id: String, setting: AppSetting, playing: Bool)], permission: Permission, names: [String: String] = [:]) {
        let suite = "AppVolumeDemo-\(UUID().uuidString)"
        store = VolumeStore(defaults: UserDefaults(suiteName: suite)!)
        for app in demoApps { store.set(app.setting, for: app.id) }
        apps = demoApps.map { AudioApp(bundleID: $0.id, processObjectIDs: [], isPlaying: $0.playing) }
        self.permission = permission
        self.names = names
    }
    #endif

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
        if let tap = taps[id], tap.mode == .active, TapPolicy.shouldTap(s) {
            tap.setGain(effectiveGain(s))
        } else {
            refresh()
        }
    }

    func refresh() {
        guard timer != nil else { return }  // demo model
        let device = CoreAudio.defaultOutputDevice()
        if device != outputDevice { outputDevice = device }

        let all = groupProcesses(CoreAudio.processes(), ownPID: getpid(), resolveApp: AppResolver.appBundleID)
        let now = Date()
        for app in all {
            if app.isPlaying {
                seen.insert(app.bundleID)
                if playingSince[app.bundleID] == nil { playingSince[app.bundleID] = now }
            } else {
                playingSince[app.bundleID] = nil
            }
        }
        let visible = all
            .filter { seen.contains($0.bundleID) || store.setting(for: $0.bundleID) != .default }
            .sorted { name($0.bundleID).localizedCaseInsensitiveCompare(name($1.bundleID)) == .orderedAscending }
        if visible != apps { apps = visible }
        let present = Set(all.map(\.bundleID))
        seen.formIntersection(present)
        playingSince = playingSince.filter { present.contains($0.key) }
        reconcile(all, now: now)
    }

    /// Bring the set of live taps in line with the settings.
    private func reconcile(_ all: [AudioApp], now: Date) {
        var wanted: [String: AudioApp] = [:]
        for app in all where TapPolicy.shouldTap(store.setting(for: app.bundleID)) {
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
            guard let tap = taps[id] else {
                startTap(id, app, mode: .verify)
                continue
            }
            switch tap.mode {
            case .active:
                tap.setGain(effectiveGain(store.setting(for: id)))
            case .verify:
                let playingFor = playingSince[id].map { now.timeIntervalSince($0) }
                switch VerifyPolicy.outcome(signalSeen: tap.signalSeen, playingFor: playingFor) {
                case .confirmed:
                    promote(id)
                case .noPermission:
                    log.info("no signal from \(id, privacy: .public) while playing")
                    if permission != .granted { permission = .missing }
                    if now.timeIntervalSince(tap.createdAt) >= Self.verifyRetryInterval {
                        tap.invalidate()
                        taps[id] = nil
                        startTap(id, app, mode: .verify)
                    }
                case .waiting:
                    break
                }
            }
        }
    }

    private func startTap(_ id: String, _ app: AudioApp, mode: AppTap.Mode) {
        if let failed = failedAt[id], Date().timeIntervalSince(failed) < 10 { return }
        do {
            taps[id] = try AppTap(
                processObjectIDs: app.processObjectIDs,
                outputDevice: outputDevice,
                mode: mode,
                gain: effectiveGain(store.setting(for: id)),
                onSignal: { Task { @MainActor in MixerModel.shared.promote(id) } }
            )
            failedAt[id] = nil
            log.info("tap \(id, privacy: .public) mode=\(mode == .active ? "active" : "verify", privacy: .public)")
            if lastError != nil { lastError = nil }
        } catch {
            failedAt[id] = Date()
            lastError = "\(name(id)): \(error)"
        }
    }

    /// Real audio came through a verify tap: permission is proven, so switch
    /// that app to an active (muting, gain-applying) tap.
    private func promote(_ id: String) {
        guard let tap = taps[id], tap.mode == .verify, tap.signalSeen else { return }
        log.info("permission confirmed via \(id, privacy: .public)")
        permission = .granted
        let app = AudioApp(bundleID: id, processObjectIDs: tap.processObjectIDs, isPlaying: true)
        tap.invalidate()
        taps[id] = nil
        guard TapPolicy.shouldTap(store.setting(for: id)) else { return }
        startTap(id, app, mode: .active)
    }
}
