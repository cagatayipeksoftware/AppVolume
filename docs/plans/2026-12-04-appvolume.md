# AppVolume Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Menu bar app that sets each app's output volume separately, starts at login.

**Architecture:** SwiftPM package. `AppVolumeCore` (pure logic: persistence, tap policy, gain DSP, process grouping) is unit-tested. `AppVolume` executable holds Core Audio glue (process taps + private aggregate devices + IOProc), the SwiftUI `MenuBarExtra`, and login item. `build.sh` wraps the binary into `~/Applications/AppVolume.app`.

**Tech Stack:** Swift 6.4 toolchain (language mode 5), SwiftUI, CoreAudio process taps (`CATapDescription`, `AudioHardwareCreateProcessTap`), ServiceManagement, Swift Testing.

**Spec:** `docs/2026-12-04-appvolume-design.md`

## Global Constraints
- Platform floor macOS 15 (needs `Synchronization.Atomic`); target machine macOS 27.2 arm64.
- Volume range 0.0–1.0, no boost. Default 1.0, unmuted.
- Bundle id `local.appvolume.AppVolume`; `LSUIElement = YES`; `NSAudioCaptureUsageDescription` present.
- No driver, no third-party dependencies.
- Install path `~/Applications/AppVolume.app`.

## Review Focus
1. Audio capture permission denied/undetermined → must NOT create a muting tap (app would go silent). Policy test in Task 1 (`shouldTap` false when permission not granted).
2. App at 100 % and unmuted → no tap at all (untouched audio path). Test in Task 1.
3. Browser audio comes from helper processes (Chrome Helper, WebKit GPU) → grouped under the parent app. Test in Task 3.
4. Mono tap or output with more/fewer channels than tap → no garbage, extra channels zeroed / mono duplicated. Test in Task 2.
5. Volume change mid-playback → ramped, no click; mute → exact silence. Test in Task 2.

---

### Task 1: Package scaffold, VolumeStore, TapPolicy

**Files:** Create `Package.swift`, `Sources/AppVolumeCore/VolumeStore.swift`, `Sources/AppVolumeCore/TapPolicy.swift`, `Tests/AppVolumeCoreTests/VolumeStoreTests.swift`, `Tests/AppVolumeCoreTests/TapPolicyTests.swift`

**Interfaces — Produces:**
- `struct AppSetting: Codable, Equatable { var volume: Float; var muted: Bool; static let default }`
- `final class VolumeStore { init(defaults: UserDefaults); func setting(for bundleID: String) -> AppSetting; func set(_: AppSetting, for bundleID: String) }` — key `"appSettings"`, JSON dict; volume clamped to 0...1; storing `.default` removes the entry.
- `enum TapPolicy { static func shouldTap(_ s: AppSetting, permissionGranted: Bool) -> Bool }` → `permissionGranted && (s.muted || s.volume < 0.995)`
- `func effectiveGain(_ s: AppSetting) -> Float` → `muted ? 0 : volume`

- [ ] Tests: unknown id → `.default`; set/get round-trip through a fresh `VolumeStore` on same suite; volume 1.7 → 1.0, -0.2 → 0.0; `shouldTap(.default, true) == false`; `shouldTap(vol 0.5, true) == true`; `shouldTap(muted, true) == true`; `shouldTap(vol 0.5, false) == false`; `effectiveGain(muted vol 0.6) == 0`.
- [ ] `swift test` fails (missing types) → implement → passes.
- [ ] `git init`, commit.

### Task 2: GainMixer (IOProc DSP)

**Files:** Create `Sources/AppVolumeCore/GainMixer.swift`, `Tests/AppVolumeCoreTests/GainMixerTests.swift`

**Interfaces — Produces:**
- `final class GainMixer { init(initialGain: Float); func setTarget(_ gain: Float) /* thread-safe, Atomic<UInt32> bit pattern */; func render(input: UnsafeMutableAudioBufferListPointer, inputBufferStart: Int, output: UnsafeMutableAudioBufferListPointer) }`
- Float32 samples. Input channels = buffers from `inputBufferStart` (fallback: last buffer if out of range), flattened as (buffer, channel) pairs; same for output. Output flat channel k ← input k if k < inCount; else input 0 if inCount == 1; else 0. Frames = min across buffers. Gain ramps linearly from current to target over the buffer, then current = target.

- [ ] Tests: stereo interleaved in → stereo out at gain 0.5 steady state equals input×0.5; target change 1→0 ramps (first sample ≈ 1×x, last sample 0, monotonic); mute target 0 for second buffer → all zeros; mono in → both stereo out channels equal; 2ch in → 4ch out: channels 2–3 zero; empty input list → output zeros.
- [ ] Fail → implement → pass → commit.

### Task 3: Process grouping

**Files:** Create `Sources/AppVolumeCore/AudioApp.swift`, `Tests/AppVolumeCoreTests/AudioAppTests.swift`

**Interfaces — Produces:**
- `struct AudioProcessInfo: Equatable { let objectID: UInt32; let pid: Int32; let bundleID: String?; let isRunningOutput: Bool }`
- `struct AudioApp: Equatable, Identifiable { let bundleID: String; var processObjectIDs: [UInt32]; var isPlaying: Bool; var id: String { bundleID } }`
- `func groupProcesses(_ procs: [AudioProcessInfo], ownPID: Int32, resolveApp: (AudioProcessInfo) -> String?) -> [AudioApp]` — drops own pid and unresolvable ones; merges by resolved id; sorted by bundleID; objectIDs sorted.

- [ ] Tests: Chrome + Chrome Helper (resolver maps both to `com.google.Chrome`) → one app, 2 ids, isPlaying if either plays; own pid dropped; resolver nil dropped.
- [ ] Fail → implement → pass → commit.

### Task 4: Core Audio glue

**Files:** Create `Sources/AppVolume/CoreAudioUtils.swift`, `Sources/AppVolume/AudioPermission.swift`, `Sources/AppVolume/AppTap.swift`, `Sources/AppVolume/AppResolver.swift`

**Interfaces — Produces:**
- `enum CoreAudio { static func processes() -> [AudioProcessInfo]; static func defaultOutputDevice() -> AudioObjectID; static func deviceUID(_:) -> String?; static func inputStreamCount(_:) -> Int; static func addDefaultOutputListener(_ block: @escaping () -> Void) }`
- `enum AudioPermission { static var status: Status { .granted/.denied/.unknown }; static func request(_ done: @escaping (Bool) -> Void) }` — TCC `kTCCServiceAudioCapture` via dlopen of TCC.framework (`TCCAccessPreflight`, `TCCAccessRequest`).
- `final class AppTap { init(processObjectIDs: [UInt32], outputDevice: AudioObjectID, gain: Float) throws; func setGain(_:); func invalidate() }` — `CATapDescription(stereoMixdownOfProcesses:)`, `muteBehavior = .mutedWhenTapped`, `isPrivate = true`; private aggregate (main sub-device = output UID, tap list with drift compensation, tap auto-start); `AudioDeviceCreateIOProcIDWithBlock` calling `GainMixer.render` with `inputBufferStart = inputStreamCount(output)`. `invalidate` stops IO, destroys proc, aggregate, tap; also in `deinit`.
- `enum AppResolver { static func appBundleID(for: AudioProcessInfo) -> String?; static func name/icon(for bundleID:) }` — responsible pid via `responsibility_get_pid_responsible_for_pid` (dlsym), then `NSRunningApplication`; fallback strip `.helper…` suffix of process bundle id.

- [ ] `swift build` succeeds. Manual check deferred to Task 5.
- [ ] Commit.

### Task 5: Model, menu UI, login item, bundle + install

**Files:** Create `Sources/AppVolume/MixerModel.swift`, `Sources/AppVolume/MenuView.swift`, `Sources/AppVolume/LoginItem.swift`, `Sources/AppVolume/AppVolumeApp.swift`, `Resources/Info.plist`, `build.sh`

**Interfaces:**
- `@MainActor final class MixerModel: ObservableObject { @Published apps: [AudioApp]; @Published permission; func volume(_ id) -> Float; func setVolume(_:for:); func toggleMute(_:); func resetAll() }` — 1 s timer refresh; apps list = currently playing ∪ seen-this-session while process alive; reconciles taps per `TapPolicy` (create / update gain / rebuild when process set or output device changes / invalidate). Invalidates all on quit.
- `enum LoginItem { static var isEnabled: Bool; static func set(_:); static func enableOnFirstRun() }` via `SMAppService.mainApp`.
- Menu: header, permission banner (request / open Settings `x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture`), rows (icon, name, mute button, slider, %), empty state "Şu an ses çıkaran uygulama yok", "Girişte başlat" toggle, "Hepsini sıfırla", "Çık". Turkish copy.
- `build.sh`: release build → bundle → ad-hoc `codesign` → copy to `~/Applications` → `open`.

- [ ] `./build.sh` succeeds; `codesign -dv` shows bundle id; app appears in menu bar.
- [ ] Manual: play audio, set 30 % → audibly quieter; mute → silent; 100 % → tap removed; quit → audio normal; login item listed in System Settings.
- [ ] Commit.
