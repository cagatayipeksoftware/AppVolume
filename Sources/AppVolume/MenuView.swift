import AppVolumeCore
import ServiceManagement
import SwiftUI

struct MenuView: View {
    @ObservedObject var model: MixerModel
    @State private var loginEnabled: Bool
    @State private var loginAsked: Bool

    private let live: Bool

    init(model: MixerModel, loginEnabled: Bool = LoginItem.isEnabled, loginAsked: Bool = LoginItem.hasAsked, live: Bool = true) {
        self.model = model
        self.live = live
        _loginEnabled = State(initialValue: loginEnabled)
        _loginAsked = State(initialValue: loginAsked)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Uygulama Sesleri").font(.headline)

            if !loginAsked { loginBanner }
            if model.permission == .missing { permissionBanner }

            if model.apps.isEmpty {
                Text("Şu an ses çıkaran uygulama yok")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
            } else {
                ForEach(model.apps) { app in AppRow(model: model, app: app) }
            }

            if let error = model.lastError {
                Text(error).font(.caption).foregroundStyle(.red).lineLimit(2)
            }

            Divider()

            Toggle("Girişte başlat", isOn: Binding(
                get: { loginEnabled },
                set: { on in LoginItem.set(on); loginEnabled = LoginItem.isEnabled; loginAsked = true }
            ))
            .toggleStyle(.checkbox)
            if LoginItem.status == .requiresApproval {
                Button("Sistem Ayarları'nda onayla…") { SMAppService.openSystemSettingsLoginItems() }
                    .buttonStyle(.link).font(.caption)
            }

            HStack {
                Button("Hepsini sıfırla") { model.resetAll() }
                Spacer()
                Button("Çık") { NSApp.terminate(nil) }
            }
        }
        .padding(14)
        .frame(width: 320)
        .onAppear {
            guard live else { return }
            loginEnabled = LoginItem.isEnabled
            model.refresh()
        }
    }

    private var permissionBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Sesi ayarlayabilmek için \"Sistem Sesi Kaydı\" izni gerekli. Ses yalnızca seviyesini değiştirmek için kullanılır, hiçbir şey kaydedilmez. İzin verene kadar uygulamaların sesine dokunulmaz.")
                .font(.caption)
                .fixedSize(horizontal: false, vertical: true)
            Button("Sistem Ayarları'nı aç") { AppResolver.openPrivacySettings() }
        }
        .padding(8)
        .background(.yellow.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))
    }

    private var loginBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Mac açıldığında AppVolume otomatik başlasın mı?")
                .font(.caption)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Evet") { LoginItem.set(true); loginEnabled = LoginItem.isEnabled; loginAsked = true }
                Button("Hayır") { LoginItem.hasAsked = true; loginAsked = true }
            }
        }
        .padding(8)
        .background(.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 6))
    }
}

private struct AppRow: View {
    @ObservedObject var model: MixerModel
    let app: AudioApp

    var body: some View {
        let s = model.setting(app.bundleID)
        HStack(spacing: 8) {
            Image(nsImage: model.icon(app.bundleID)).resizable().frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.name(app.bundleID)).font(.callout).lineLimit(1)
                    .foregroundStyle(app.isPlaying ? .primary : .secondary)
                HStack(spacing: 6) {
                    Button { model.toggleMute(app.bundleID) } label: {
                        Image(systemName: s.muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .frame(width: 18)
                    }
                    .buttonStyle(.borderless)
                    .help(s.muted ? Text("Sesi aç") : Text("Sessize al"))
                    Slider(value: Binding(
                        get: { Double(s.volume) },
                        set: { model.setVolume(Float($0), for: app.bundleID) }
                    ), in: 0...1)
                    .controlSize(.small)
                    .disabled(s.muted)
                    Group {
                        if s.muted {
                            Text("Sessiz")
                        } else {
                            Text("%\(Int((s.volume * 100).rounded()))")  // localized: "%lld%%" in English
                        }
                    }
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 42, alignment: .trailing)
                }
            }
        }
    }
}
