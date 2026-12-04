import Testing
@testable import AppVolumeCore

@Suite struct TapPolicyTests {
    @Test func noTapAtFullVolume() {
        #expect(TapPolicy.shouldTap(.default) == false)
    }
    @Test func tapWhenReduced() {
        #expect(TapPolicy.shouldTap(AppSetting(volume: 0.5, muted: false)))
    }
    @Test func tapWhenMuted() {
        #expect(TapPolicy.shouldTap(AppSetting(volume: 1.0, muted: true)))
    }
    @Test func effectiveGainHonorsMute() {
        #expect(effectiveGain(AppSetting(volume: 0.6, muted: true)) == 0)
        #expect(effectiveGain(AppSetting(volume: 0.6, muted: false)) == Float(0.6))
    }
}

@Suite struct VerifyPolicyTests {
    @Test func signalConfirms() {
        #expect(VerifyPolicy.outcome(signalSeen: true, playingFor: 0) == .confirmed)
        #expect(VerifyPolicy.outcome(signalSeen: true, playingFor: nil) == .confirmed)
    }
    @Test func notPlayingKeepsWaiting() {
        #expect(VerifyPolicy.outcome(signalSeen: false, playingFor: nil) == .waiting)
    }
    @Test func briefPlaybackKeepsWaiting() {
        #expect(VerifyPolicy.outcome(signalSeen: false, playingFor: 2.9) == .waiting)
    }
    @Test func sustainedPlaybackWithoutSignalMeansNoPermission() {
        #expect(VerifyPolicy.outcome(signalSeen: false, playingFor: 3.0) == .noPermission)
    }
}
