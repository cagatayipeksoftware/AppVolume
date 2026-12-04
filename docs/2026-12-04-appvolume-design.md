# AppVolume — design (short)

**Intent:** macOS has no per-app volume. The user wants their own menu bar app,
started at login, to set each app's volume separately.

**Goals**
- Menu bar icon (no Dock icon); popover lists apps currently producing audio.
- Per app: volume slider 0–100 % and mute toggle.
- Per-app volume remembered by bundle ID across launches.
- Follows the default output device (headphones/speakers switch).
- "Launch at login" toggle, on by default.
- Installed to `~/Applications/AppVolume.app`.

**Non-goals:** boosting above 100 %, EQ, per-app output device routing, a kernel/HAL driver.

**Anti-goals:** audible glitches/doubling (app heard both at original and adjusted
volume), apps going silent when AppVolume quits.

**Constraints:** macOS 27.2, Apple Silicon, Xcode 26/Swift 6.4 available. Requires
one-time "System Audio Recording" (TCC audio capture) permission.

**Approaches**
1. *Core Audio process taps (picked).* Per app, `CATapDescription` with
   `muteBehavior = .mutedWhenTapped` + private aggregate device (tap + default output),
   IOProc copies tap input to output scaled by gain. No driver, public API since 14.2.
2. *Virtual HAL audio driver* (Background Music style): heavy, needs install as root,
   fragile across OS updates. Rejected.
3. *Wrap an existing tool:* not what the user asked for. Rejected.

**Decided by user:** the design above, as proposed.

**Builder's calls:** only tap an app while its volume ≠ 100 % or it is muted (at 100 %
leave the audio path untouched — zero risk/latency); SMAppService for login item;
SwiftUI `MenuBarExtra(.window)`; built with `swiftc` + a small build script (no Xcode
project); ad-hoc code signing.
