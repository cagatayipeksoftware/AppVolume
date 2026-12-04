# AppVolume

macOS menü çubuğundan **her uygulamanın sesini ayrı ayrı** ayarlamaya yarayan küçük bir uygulama.

A tiny macOS menu bar app for **per-app volume control**. No audio driver required.

## Özellikler

- Menü çubuğunda simge olarak durur, Dock'ta görünmez
- O an ses çıkaran uygulamaları listeler. Her biri için ses sürgüsü (%0–100) ve sessize alma düğmesi vardır
- Her uygulamanın ses ayarını hatırlar
- Kulaklık ya da hoparlör değiştirince ayarlar yeni cihazda da geçerli olur
- Chrome, Safari gibi tarayıcıların yardımcı süreçlerini tarayıcının kendi satırında toplar
- Mac açılınca kendiliğinden başlar ("Girişte başlat")

## Nasıl çalışır

macOS 14.2 ile gelen Core Audio **process tap** API'sini kullanır. Sesi ayarlanan uygulamanın çıkışı yakalanır, uygulamanın kendi sesi kapatılır ve yakalanan ses seçilen seviyede varsayılan çıkış cihazına gönderilir. %100'deki uygulamalara hiç dokunulmaz.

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

`build.sh` uygulamayı derler, ad-hoc imzalar, `~/Applications/AppVolume.app` konumuna kurar ve başlatır.

## Testler

```bash
swift test
```

## Proje yapısı

| Yol | İçerik |
|---|---|
| `Sources/AppVolumeCore` | Test edilen mantık: ayarların saklanması, tap kararı, ses kazancı (gain) işleme, süreç gruplama |
| `Sources/AppVolume` | Core Audio bağlantısı, menü arayüzü (SwiftUI), girişte başlatma |
| `Tests/AppVolumeCoreTests` | Birim testleri |
| `docs/` | Tasarım ve uygulama planı |

## Bilinen sınırlamalar

- Ses %100'ün üzerine çıkarılamaz.
- Ad-hoc imzalı olduğu için her yeniden derlemeden sonra macOS ses iznini tekrar isteyebilir.
- İzin durumunu okumak ve yardımcı süreçleri doğru uygulamaya bağlamak için belgelenmemiş iki sistem fonksiyonu kullanılır (`TCCAccessPreflight`, `responsibility_get_pid_responsible_for_pid`). İleride bir macOS güncellemesi bunları değiştirebilir.

## Lisans

MIT
