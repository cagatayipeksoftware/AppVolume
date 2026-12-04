/// One Core Audio process object (a process that has touched audio).
public struct AudioProcessInfo: Equatable, Sendable {
    public let objectID: UInt32
    public let pid: Int32
    public let bundleID: String?
    public let isRunningOutput: Bool

    public init(objectID: UInt32, pid: Int32, bundleID: String?, isRunningOutput: Bool) {
        self.objectID = objectID
        self.pid = pid
        self.bundleID = bundleID
        self.isRunningOutput = isRunningOutput
    }
}

/// A user-facing app, possibly backed by several audio processes (helpers).
public struct AudioApp: Equatable, Identifiable, Sendable {
    public let bundleID: String
    public var processObjectIDs: [UInt32]
    public var isPlaying: Bool
    public var id: String { bundleID }

    public init(bundleID: String, processObjectIDs: [UInt32], isPlaying: Bool) {
        self.bundleID = bundleID
        self.processObjectIDs = processObjectIDs
        self.isPlaying = isPlaying
    }
}

public func groupProcesses(_ procs: [AudioProcessInfo],
                           ownPID: Int32,
                           resolveApp: (AudioProcessInfo) -> String?) -> [AudioApp] {
    var byApp: [String: AudioApp] = [:]
    for p in procs where p.pid != ownPID {
        guard let id = resolveApp(p) else { continue }
        var app = byApp[id] ?? AudioApp(bundleID: id, processObjectIDs: [], isPlaying: false)
        app.processObjectIDs.append(p.objectID)
        app.isPlaying = app.isPlaying || p.isRunningOutput
        byApp[id] = app
    }
    return byApp.values
        .map { var a = $0; a.processObjectIDs.sort(); return a }
        .sorted { $0.bundleID < $1.bundleID }
}

/// Maps a helper process's bundle id to the running app it belongs to,
/// e.g. "com.google.Chrome.helper" → "com.google.Chrome". Safari's audio
/// comes from the shared "com.apple.WebKit.GPU" process, attributed to
/// Safari when it is running.
public func resolveHelperBundleID(_ processBundleID: String?, runningApps: [String]) -> String? {
    guard let id = processBundleID else { return nil }
    if id.hasPrefix("com.apple.WebKit.") {
        return runningApps.contains("com.apple.Safari") ? "com.apple.Safari" : nil
    }
    return runningApps
        .filter { id == $0 || id.hasPrefix($0 + ".") }
        .max { $0.count < $1.count }
}
