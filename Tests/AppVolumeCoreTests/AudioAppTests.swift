import Testing
@testable import AppVolumeCore

@Suite struct AudioAppTests {
    let chrome = AudioProcessInfo(objectID: 10, pid: 100, bundleID: "com.google.Chrome", isRunningOutput: false)
    let chromeHelper = AudioProcessInfo(objectID: 11, pid: 101, bundleID: "com.google.Chrome.helper", isRunningOutput: true)
    let me = AudioProcessInfo(objectID: 12, pid: 500, bundleID: "local.appvolume.AppVolume", isRunningOutput: true)
    let daemon = AudioProcessInfo(objectID: 13, pid: 50, bundleID: nil, isRunningOutput: true)

    func resolve(_ p: AudioProcessInfo) -> String? {
        guard let id = p.bundleID else { return nil }
        return id.hasPrefix("com.google.Chrome") ? "com.google.Chrome" : id
    }

    @Test func helperMergesIntoParentApp() {
        let apps = groupProcesses([chromeHelper, chrome], ownPID: 500, resolveApp: resolve)
        #expect(apps == [AudioApp(bundleID: "com.google.Chrome", processObjectIDs: [10, 11], isPlaying: true)])
    }

    @Test func dropsOwnProcessAndUnresolvable() {
        let apps = groupProcesses([me, daemon, chrome], ownPID: 500, resolveApp: resolve)
        #expect(apps.map(\.bundleID) == ["com.google.Chrome"])
        #expect(apps[0].isPlaying == false)
    }

    @Test func sortedByBundleID() {
        let spotify = AudioProcessInfo(objectID: 20, pid: 200, bundleID: "com.spotify.client", isRunningOutput: true)
        let music = AudioProcessInfo(objectID: 21, pid: 201, bundleID: "com.apple.Music", isRunningOutput: true)
        let apps = groupProcesses([spotify, music], ownPID: 1, resolveApp: resolve)
        #expect(apps.map(\.bundleID) == ["com.apple.Music", "com.spotify.client"])
    }
}
