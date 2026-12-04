import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        MainActor.assumeIsolated { ScreenshotRenderer.runIfRequested() }
        #endif
        _ = MixerModel.shared
    }

    func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated { MixerModel.shared.shutdown() }
    }
}

@main
struct AppVolumeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            MenuView(model: .shared)
        } label: {
            Image(systemName: "slider.horizontal.3")
        }
        .menuBarExtraStyle(.window)
    }
}
