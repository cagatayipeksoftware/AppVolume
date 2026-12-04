/// Decides whether an app's audio must be routed through a tap.
/// At full volume and unmuted the app's audio path is left untouched.
/// Without capture permission a tap would silence the app, so never tap.
public enum TapPolicy {
    public static func shouldTap(_ setting: AppSetting, permissionGranted: Bool) -> Bool {
        permissionGranted && (setting.muted || setting.volume < 0.995)
    }
}

public func effectiveGain(_ setting: AppSetting) -> Float {
    setting.muted ? 0 : setting.volume
}
