# AppVolume

macOS menü çubuğu uygulaması: her uygulamanın sesini ayrı ayrı ayarlar (sürgü %0–100 + sessize al). Sürücü yok; Core Audio process tap kullanır. Mac App Store'da **ücretsiz** yayınlanıyor.

## Son durum (2026-12-04)

- **1.0 (build 2) App Store incelemesine gönderildi.** Sıradaki adım: Apple'ın cevabını beklemek. Red gelirse Resolution Center mesajına göre düzelt/cevap yaz, sürümü değiştirmeden build numarasını artırıp yeniden yükle.
- Build 2 = build 1 + İngilizce arayüz. Build numarası `project.yml` → `CURRENT_PROJECT_VERSION`; her yeni yüklemede artır, sonra `xcodegen generate`.
- App Store Connect:
  - Birincil dil Türkçe, ek dil English (U.S.).
  - Fiyat ücretsiz, Çin anakarası çıkarıldı.
  - App Privacy: "Data Not Collected".
  - DSA: trader değil.
- US sayfasında isim "AppVolume" kullanılamadı (İngilizce'de başkası almış), bu yüzden ekli bir isim kullanılıyor (ör. "AppVolume: Per-App Volume"). Uygulamanın kendi görünen adı yine AppVolume.
- Mağaza metinleri, anahtar kelimeler, inceleme notu: `docs/app-store.md`.
- Mağaza görselleri (2880×1800, TR + EN) Figma'da tasarlandı ve kullanıcının Masaüstündeki "AppVolume App Store Görselleri" klasörüne çıkarıldı. Menü görünümleri `ScreenshotRenderer` ile çizdirilebilir (aşağıda).

## Komutlar

```bash
swift test                 # 31 test, AppVolumeCore
swift build                # debug
./build.sh                 # release, sandbox + ad-hoc imza, ~/Applications'a kurar ve açar
xcodegen generate          # project.yml değişince Xcode projesini yeniden üret
```

- App Store derlemesi: Xcode'da **AppVolumeApp** şeması → Product → Archive → Distribute → App Store Connect.
- "AppVolume" şemasını kullanma: o, SwiftPM'in çıplak çalıştırılabilir dosyasıdır.

Ekran görüntüsü çizdirme (yalnızca DEBUG). Yerelleştirmenin çalışması için binary bir .app paketinin içinde, `Resources/Localization/*.lproj` ile birlikte olmalı:

```bash
AppVolume.app/Contents/MacOS/AppVolume --render-screenshots <klasör> -AppleLanguages '(en)'
```

Bu komut 5 sahneyi (mixer, mute, focus, login, permission) açık/koyu temada, 3x çözünürlükte çizer.

## Mimari

- `Sources/AppVolumeCore`: saf, test edilen mantık.
  - `VolumeStore`: UserDefaults anahtarı `appSettings`, JSON. Varsayılan değer kaydedilmez.
  - `TapPolicy` / `VerifyPolicy`: ne zaman tap açılacağına ve izin kararına bakar.
  - `GainMixer`: gerçek zamanlı kazanç, rampalı.
  - `AudioApp`: süreç gruplama ve yardımcı süreç → ana uygulama eşleme.
- `Sources/AppVolume`: Core Audio bağlantısı ve arayüz.
  - `MixerModel`: @MainActor, 1 sn zamanlayıcı, tap'leri ayarlarla uzlaştırır.
  - `AppTap`: tap + özel aggregate cihaz + IOProc.
  - `MenuView`: SwiftUI `MenuBarExtra(.window)`.
  - `LoginItem`: SMAppService, opt-in.
  - `AppResolver`, `CoreAudioUtils`.
- `Resources/`:
  - `Info.plist`: `$(...)` değişkenleri; `build.sh` bunları sed ile doldurur.
  - entitlements: app-sandbox, audio-input.
  - `PrivacyInfo.xcprivacy`, simge.
  - `Localization/{en,tr}.lproj`.

## Değiştirmeden önce bil

- **İzin tasarımı (en önemli kısım):**
  - Sorun: macOS, "Sistem Sesi Kaydı" izni reddedilmiş olsa bile `mutedWhenTapped` tap'i hedef uygulamayı susturur. İzni okumak için de resmi bir API yok.
  - Bu yüzden önce sesi kesmeyen bir **verify tap** açılır.
  - Gerçek sinyal gelirse aktif (susturan, kazanç uygulayan) tap'e geçilir.
  - Uygulama ≥3 sn çaldığı hâlde sinyal yoksa izin `.missing` sayılır ve verify tap her 5 sn'de bir yeniden kurulur.
  - Bu akışı bozma: izinsiz durumda uygulamaların sesi asla kesilmemeli.
  - Kendi sürecini tap'lemek izin istemez, bu yüzden izin testi olarak kullanılamaz.
- %100'de ve sessize alınmamış uygulamaya tap açılmaz (`TapPolicy.shouldTap`).
- Özel API yok (TCC, responsibility API vb. kaldırıldı); App Store ve sandbox uyumluluğu için böyle kalmalı.
- Girişte başlatma kullanıcıya sorulur, varsayılan kapalıdır (App Store 2.4.5).
- **Yerelleştirme:**
  - Kaynak dil Türkçe: `Localizable.strings` anahtarları Türkçe metinlerdir. Yeni bir arayüz metni eklerken iki dosyaya da ekle.
  - Yüzde biçimi anahtarı `"%%%lld"` (TR `%40`, EN `40%`).
- Swift 6 araç zinciri, dil modu 5, minimum macOS 15.

## Repo kuralları

- Public repo: github.com/cagatayipeksoftware/AppVolume.
- Commit ve PR'lara **Claude/co-author satırı ekleme**.
- Git `user.email` yerel ayarı GitHub noreply adresidir. Değiştirme; kişisel e-posta hiçbir dosyada veya commit'te görünmemeli.
- README ve kullanıcıya dönük belgeler Türkçe (README'de kısa İngilizce özet var).
