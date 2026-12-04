# AppVolume

macOS menü çubuğundan **her uygulamanın sesini ayrı ayrı** ayarlamaya yarayan küçük bir uygulama.

A tiny macOS menu bar app for **per-app volume control**. No audio driver required.

## Özellikler

- Menü çubuğunda simge olarak durur, Dock'ta görünmez
- O an ses çıkaran uygulamaları listeler. Her biri için ses sürgüsü (%0–100) ve sessize alma düğmesi vardır
- Her uygulamanın ses ayarını hatırlar
- Kulaklık ya da hoparlör değiştirince ayarlar yeni cihazda da geçerli olur
- Chrome, Safari gibi tarayıcıların yardımcı süreçlerini tarayıcının kendi satırında toplar
- İstersen Mac açılınca kendiliğinden başlar (ilk açılışta sorar)
- Türkçe ve İngilizce arayüz (Mac’in diline göre)

## Nasıl çalışır

macOS 14.2 ile gelen Core Audio **process tap** API'sini kullanır. Sesi ayarlanan uygulamanın çıkışı yakalanır, uygulamanın kendi sesi kapatılır ve yakalanan ses seçilen seviyede varsayılan çıkış cihazına gönderilir. %100'deki uygulamalara hiç dokunulmaz.

macOS, ses kaydı izni reddedilmiş olsa bile tap'lenen uygulamanın sesini kapatır ve izni okumak için resmi bir API sunmaz. Bu yüzden her uygulama önce **sesi kapatılmadan** dinlenir. Gerçek ses gelmesi iznin verildiğini kanıtlar ve ancak o zaman ses kısılmaya başlanır. İzin yoksa uygulamanın sesine hiç dokunulmaz, menüde de bir uyarı gösterilir. Uygulama yalnızca Apple'ın resmi API'lerini kullanır ve sandbox içinde çalışır.

Her şey bu sürece özeldir. AppVolume kapanırsa ya da çökerse sistem bu yapıları kaldırır ve uygulamaların sesi normale döner.

## Gereksinimler

- macOS 15 veya üzeri
- Derlemek için Xcode (Swift 6 araç zinciri)
- İlk kullanımda **"Sistem Sesi Kaydı"** izni. Ses yalnızca seviyesini değiştirmek için yakalanır, hiçbir şey kaydedilmez.

## Kurulum

```bash
git clone https://github.com/cagatayipeksoftware/AppVolume.git
cd AppVolume
./build.sh
```

`build.sh` uygulamayı derler, sandbox ile ad-hoc imzalar, `~/Applications/AppVolume.app` konumuna kurar ve başlatır.

### Xcode

`AppVolume.xcodeproj` dosyası [XcodeGen](https://github.com/yonaskolb/XcodeGen) ile `project.yml`'den üretilir (`xcodegen generate`). Xcode'da **AppVolumeApp** şemasını seç, Signing & Capabilities bölümünden kendi takımını (Team) belirle, sonra Product → Archive.

## Testler

```bash
swift test
```

## Proje yapısı

| Yol | İçerik |
|---|---|
| `Sources/AppVolumeCore` | Test edilen mantık: ayarların saklanması, tap ve izin doğrulama kararları, ses kazancı (gain) işleme, süreç gruplama |
| `Sources/AppVolume` | Core Audio bağlantısı, menü arayüzü (SwiftUI), girişte başlatma |
| `Tests/AppVolumeCoreTests` | Birim testleri |
| `Resources/` | Info.plist, entitlements, simge, gizlilik bildirimi |
| `project.yml` | Xcode projesi tanımı (XcodeGen) |
| `docs/` | Tasarım ve uygulama planı |

## Bilinen sınırlamalar

- Ses %100'ün üzerine çıkarılamaz.
- `build.sh` ile ad-hoc imzalı derlemelerde macOS ses iznini her yeniden derlemeden sonra tekrar isteyebilir.
- Safari'nin sesi paylaşılan WebKit sürecinden gelir. Safari açıksa bu ses Safari'ye atfedilir.
- Uygulama çalışırken izin geri alınırsa, sesi ayarlanmış uygulamalar AppVolume yeniden başlatılana kadar sessiz kalabilir.
- Bir uygulama çalmaya başladığında, ses kısılmadan önceki ilk birkaç milisaniye tam seviyede duyulabilir (izin doğrulaması).

## Gizlilik

AppVolume hiçbir veri toplamaz, sesi kaydetmez ve internete bağlanmaz. Ayrıntılar: [PRIVACY.md](PRIVACY.md)

## Lisans

MIT
