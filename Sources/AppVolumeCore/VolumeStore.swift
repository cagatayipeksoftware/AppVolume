import Foundation

/// Per-app volume setting. Volume is 0.0...1.0 (no boost).
public struct AppSetting: Codable, Equatable, Sendable {
    public var volume: Float
    public var muted: Bool

    public init(volume: Float, muted: Bool) {
        self.volume = volume
        self.muted = muted
    }

    public static let `default` = AppSetting(volume: 1.0, muted: false)
}

/// Remembers per-app settings in UserDefaults, keyed by bundle ID.
public final class VolumeStore {
    private static let key = "appSettings"
    private let defaults: UserDefaults
    private var settings: [String: AppSetting]

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode([String: AppSetting].self, from: data) {
            settings = decoded
        } else {
            settings = [:]
        }
    }

    public var storedBundleIDs: [String] { Array(settings.keys) }

    public func setting(for bundleID: String) -> AppSetting {
        settings[bundleID] ?? .default
    }

    public func set(_ setting: AppSetting, for bundleID: String) {
        var s = setting
        s.volume = min(max(s.volume, 0), 1)
        if s == .default {
            settings.removeValue(forKey: bundleID)
        } else {
            settings[bundleID] = s
        }
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: Self.key)
        }
    }

    public func removeAll() {
        settings = [:]
        defaults.removeObject(forKey: Self.key)
    }
}
