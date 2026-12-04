import Foundation
import Testing
@testable import AppVolumeCore

@Suite struct VolumeStoreTests {
    let suiteName = "AppVolumeTests-\(UUID().uuidString)"
    var defaults: UserDefaults { UserDefaults(suiteName: suiteName)! }

    @Test func unknownAppReturnsDefault() {
        let store = VolumeStore(defaults: defaults)
        #expect(store.setting(for: "com.example.none") == .default)
        #expect(AppSetting.default == AppSetting(volume: 1.0, muted: false))
    }

    @Test func roundTripsThroughFreshStore() {
        VolumeStore(defaults: defaults).set(AppSetting(volume: 0.3, muted: true), for: "com.spotify.client")
        let fresh = VolumeStore(defaults: defaults)
        #expect(fresh.setting(for: "com.spotify.client") == AppSetting(volume: 0.3, muted: true))
    }

    @Test func clampsVolume() {
        let store = VolumeStore(defaults: defaults)
        store.set(AppSetting(volume: 1.7, muted: false), for: "a")
        store.set(AppSetting(volume: -0.2, muted: false), for: "b")
        #expect(store.setting(for: "a").volume == 1.0)
        #expect(store.setting(for: "b").volume == 0.0)
    }

    @Test func storingDefaultRemovesEntry() {
        let store = VolumeStore(defaults: defaults)
        store.set(AppSetting(volume: 0.5, muted: false), for: "a")
        store.set(.default, for: "a")
        #expect(store.storedBundleIDs.isEmpty)
    }
}
