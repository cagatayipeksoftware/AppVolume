import Foundation
import ServiceManagement

/// "Launch at login" is opt-in: the App Store does not allow starting at
/// login without the user's consent, so the menu asks once.
enum LoginItem {
    private static let askedKey = "loginItemAsked"

    static var status: SMAppService.Status { SMAppService.mainApp.status }
    static var isEnabled: Bool { status == .enabled || status == .requiresApproval }

    static var hasAsked: Bool {
        get { UserDefaults.standard.bool(forKey: askedKey) }
        set { UserDefaults.standard.set(newValue, forKey: askedKey) }
    }

    @discardableResult
    static func set(_ enabled: Bool) -> Bool {
        hasAsked = true
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            return true
        } catch {
            NSLog("AppVolume login item: \(error)")
            return false
        }
    }
}
