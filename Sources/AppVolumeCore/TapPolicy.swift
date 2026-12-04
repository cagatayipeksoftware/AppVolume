import CoreAudio

/// Decides whether an app's audio must be routed through a tap.
/// At full volume and unmuted the app's audio path is left untouched.
public enum TapPolicy {
    public static func shouldTap(_ setting: AppSetting) -> Bool {
        setting.muted || setting.volume < 0.995
    }
}

public func effectiveGain(_ setting: AppSetting) -> Float {
    setting.muted ? 0 : setting.volume
}

/// macOS gives no public way to read the "System Audio Recording" permission,
/// and a muting tap silences the app even when permission is denied. So every
/// app is first tapped *without* muting; only real audio arriving through that
/// tap proves permission, and only then is the app muted and re-played at the
/// chosen gain.
public enum VerifyPolicy {
    public enum Outcome: Equatable { case confirmed, waiting, noPermission }

    /// How long an app must report playing with nothing captured before we
    /// conclude permission is missing.
    public static let noPermissionAfter: Double = 3.0

    /// - Parameter playingFor: seconds the app has continuously reported
    ///   producing output, or nil if it is not playing.
    public static func outcome(signalSeen: Bool, playingFor: Double?) -> Outcome {
        if signalSeen { return .confirmed }
        if let playingFor, playingFor >= noPermissionAfter { return .noPermission }
        return .waiting
    }
}

/// True if any sample in the tap's buffers (from `start` on) is non-zero.
/// Denied permission yields exact digital silence.
public func containsSignal(_ input: UnsafeMutableAudioBufferListPointer, from start: Int) -> Bool {
    guard input.count > 0 else { return false }
    let first = start < input.count ? start : input.count - 1
    for b in first..<input.count {
        guard let raw = input[b].mData else { continue }
        let p = raw.assumingMemoryBound(to: Float.self)
        for i in 0..<Int(input[b].mDataByteSize) / 4 where p[i] != 0 { return true }
    }
    return false
}
