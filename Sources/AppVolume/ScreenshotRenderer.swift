#if DEBUG
import AppKit
import AppVolumeCore
import SwiftUI

/// Debug-only: `AppVolume --render-screenshots <dir>` draws the real menu UI
/// with demo data into PNGs (light + dark) for App Store artwork, then exits.
@MainActor
enum ScreenshotRenderer {
    static func runIfRequested() {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--render-screenshots"), i + 1 < args.count else { return }
        let dir = URL(fileURLWithPath: args[i + 1])
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let music = "com.apple.Music", safari = "com.apple.Safari", podcasts = "com.apple.podcasts"
        let facetime = "com.apple.FaceTime", tv = "com.apple.TV"

        let scenes: [(name: String, apps: [(id: String, setting: AppSetting, playing: Bool)],
                      permission: MixerModel.Permission, loginAsked: Bool)] = [
            ("mixer", [
                (facetime, AppSetting(volume: 1.0, muted: false), true),
                (music, AppSetting(volume: 0.3, muted: false), true),
                (podcasts, AppSetting(volume: 0.65, muted: false), true),
                (safari, AppSetting(volume: 0.8, muted: true), true),
            ], .granted, true),
            ("mute", [
                (music, AppSetting(volume: 0.55, muted: false), true),
                (safari, AppSetting(volume: 1.0, muted: true), true),
                (tv, AppSetting(volume: 1.0, muted: true), false),
            ], .granted, true),
            ("focus", [
                (facetime, AppSetting(volume: 1.0, muted: false), true),
                (music, AppSetting(volume: 0.15, muted: false), true),
                (safari, AppSetting(volume: 0.0, muted: false), true),
            ], .granted, true),
            ("login", [
                (music, AppSetting(volume: 0.4, muted: false), true),
                (tv, AppSetting(volume: 0.7, muted: false), true),
            ], .granted, false),
            ("permission", [
                (music, AppSetting(volume: 0.5, muted: false), true),
            ], .missing, true),
        ]

        for scene in scenes {
            for (suffix, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                let model = MixerModel(demoApps: scene.apps, permission: scene.permission, names: [
                    music: "Müzik", podcasts: "Podcast'ler", facetime: "FaceTime", safari: "Safari", tv: "TV",
                ])
                let view = MenuView(model: model, loginEnabled: scene.loginAsked, loginAsked: scene.loginAsked, live: false)
                    .background(Color(nsColor: .windowBackgroundColor))
                render(view, appearance: appearance, to: dir.appendingPathComponent("\(scene.name)-\(suffix).png"))
            }
        }
        print("rendered \(scenes.count * 2) screenshots to \(dir.path)")
        exit(0)
    }

    private static func render<V: View>(_ view: V, appearance: NSAppearance.Name, to url: URL) {
        let host = NSHostingView(rootView: view)
        host.appearance = NSAppearance(named: appearance)
        let size = host.fittingSize
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: appearance)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        host.display()

        // Render at 3x so it stays sharp when scaled up in the store artwork.
        let scale: CGFloat = 3
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = size
        NSAppearance(named: appearance)!.performAsCurrentDrawingAppearance {
            host.cacheDisplay(in: host.bounds, to: rep)
        }
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}
#endif
