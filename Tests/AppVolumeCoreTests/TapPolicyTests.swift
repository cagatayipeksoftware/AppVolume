import Testing
@testable import AppVolumeCore

@Suite struct TapPolicyTests {
    @Test func noTapAtFullVolume() {
        #expect(TapPolicy.shouldTap(.default, permissionGranted: true) == false)
    }
    @Test func tapWhenReduced() {
        #expect(TapPolicy.shouldTap(AppSetting(volume: 0.5, muted: false), permissionGranted: true))
    }
    @Test func tapWhenMuted() {
        #expect(TapPolicy.shouldTap(AppSetting(volume: 1.0, muted: true), permissionGranted: true))
    }
    @Test func neverTapWithoutPermission() {
        #expect(TapPolicy.shouldTap(AppSetting(volume: 0.5, muted: false), permissionGranted: false) == false)
        #expect(TapPolicy.shouldTap(AppSetting(volume: 0.5, muted: true), permissionGranted: false) == false)
    }
    @Test func effectiveGainHonorsMute() {
        #expect(effectiveGain(AppSetting(volume: 0.6, muted: true)) == 0)
        #expect(effectiveGain(AppSetting(volume: 0.6, muted: false)) == Float(0.6))
    }
}
