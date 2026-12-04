import AppKit
import AppVolumeCore

/// Maps an audio process to the app the user sees (e.g. "Google Chrome
/// Helper" or Safari's WebKit GPU process → the browser).
enum AppResolver {
    private typealias ResponsibleFn = @convention(c) (pid_t) -> pid_t
    private static let responsible: ResponsibleFn? = {
        guard let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid") else { return nil }
        return unsafeBitCast(sym, to: ResponsibleFn.self)
    }()

    static func appBundleID(for process: AudioProcessInfo) -> String? {
        if process.pid > 0 {
            let owner = responsible?(process.pid) ?? process.pid
            for pid in [owner, process.pid] where pid > 0 {
                if let app = NSRunningApplication(processIdentifier: pid),
                   app.activationPolicy != .prohibited,
                   let id = app.bundleIdentifier {
                    return id
                }
            }
        }
        // Fallback: a running app whose bundle id prefixes the helper's.
        guard let id = process.bundleID else { return nil }
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy != .prohibited }
            .compactMap(\.bundleIdentifier)
            .filter { id == $0 || id.hasPrefix($0 + ".") }
            .max { $0.count < $1.count }
    }

    static func name(for bundleID: String) -> String {
        if let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first,
           let name = app.localizedName { return name }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        }
        return bundleID
    }

    static func icon(for bundleID: String) -> NSImage {
        if let icon = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first?.icon { return icon }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSImage(systemSymbolName: "app", accessibilityDescription: nil) ?? NSImage()
    }
}
