# App Store Connect bilgileri

Ücretsiz uygulama. Bu dosyadaki metinleri App Store Connect'e kopyala.

## Genel

| Alan | Değer |
|---|---|
| Bundle ID | `com.cagatayipeksoftware.AppVolume` |
| SKU | `appvolume-mac` |
| Birincil dil | Türkçe (İngilizce yerelleştirme ekle) |
| Kategori | Utilities (Araçlar) |
| Fiyat | Ücretsiz |
| Yaş derecelendirmesi | 4+ (tüm sorulara "Hayır") |
| Gizlilik politikası URL | https://github.com/cagatayipeksoftware/AppVolume/blob/main/PRIVACY.md |
| Destek URL | https://github.com/cagatayipeksoftware/AppVolume/issues |
| App Privacy | **Data Not Collected** (Veri Toplanmıyor) |
| AB DSA trader durumu | **Trader değil** (ücretsiz, gelir yok) |
| Şifreleme | Info.plist'te `ITSAppUsesNonExemptEncryption = NO` |

## Türkçe

**Ad:** AppVolume
**Alt başlık (30):** Her uygulamanın sesi ayrı

**Tanıtım metni (170):**
Spotify'ı kıs, toplantıyı yüksek tut. Her uygulamanın sesini menü çubuğundan ayrı ayrı ayarla.

**Açıklama:**
macOS'ta her uygulamanın sesini ayrı ayrı ayarlamak artık mümkün.

AppVolume menü çubuğunda sessizce durur. Tıkladığında o an ses çıkaran uygulamaları listeler. Her biri için ayrı bir ses sürgüsü ve sessize alma düğmesi bulunur. Müziği kısarken toplantının sesini yüksek tutabilir, bildirim seslerini susturup videoyu dinlemeye devam edebilirsin.

• Her uygulama için ayrı ses seviyesi (%0–100)
• Tek tıkla sessize alma
• Ayarlarını hatırlar, uygulama yeniden açıldığında da geçerli olur
• Kulaklık ya da hoparlör değiştirince ayarlar korunur
• Tarayıcıların sesini tek satırda toplar
• İstersen Mac açılınca otomatik başlar
• Sürücü kurulumu gerekmez, yalnızca Apple'ın resmi ses altyapısını kullanır

Gizlilik: AppVolume sesi yalnızca seviyesini değiştirmek için anlık olarak işler. Hiçbir şey kaydedilmez, internete bağlanmaz, veri toplamaz.

İlk kullanımda macOS "Sistem Sesi Kaydı" izni ister. Bu izin olmadan uygulamaların sesine dokunulmaz.

macOS 15 veya üzeri gerekir.

**Anahtar kelimeler (100):**
ses,mikser,uygulama sesi,ses ayarı,menü çubuğu,sessize al,kulaklık,hoparlör,volume,mixer

## English

**Name:** AppVolume
**Subtitle (30):** Per-app volume control

**Promotional text (170):**
Turn the music down, keep the meeting loud. Set every app's volume separately from your menu bar.

**Description:**
Finally, per-app volume control on your Mac.

AppVolume lives quietly in your menu bar. Click it to see every app that is playing sound, each with its own volume slider and mute button. Turn the music down while keeping your call loud, or silence a noisy tab without touching anything else.

• Separate volume for each app (0–100%)
• One-click mute
• Remembers your settings, even after apps restart
• Keeps working when you switch between headphones and speakers
• Groups browser audio into a single row
• Optional launch at login
• No audio driver to install — built on Apple's official audio APIs

Privacy: AppVolume processes audio in real time only to change its level. Nothing is recorded, it never connects to the internet, and it collects no data.

On first use, macOS asks for the "System Audio Recording" permission. Without it, AppVolume never touches any app's audio.

Requires macOS 15 or later.

**Keywords (100):**
volume,mixer,per app,audio,sound,menu bar,mute,headphones,speakers,control,level

## App Review notes (English)

AppVolume is a menu bar app (no Dock icon, no main window). To test:

1. After launch, click the slider icon in the menu bar.
2. Play audio in any app (e.g. Music or Safari). The app appears in the list.
3. Move its slider below 100%. macOS shows the "System Audio Recording" permission prompt; allow it. The app's volume is reduced within a moment.
4. The speaker button mutes/unmutes; moving the slider back to 100% restores the original audio path.

Why the permission is needed: per-app volume uses Core Audio process taps (macOS 14.2+). Audio is captured in real time, scaled, and played back to the default output device. Nothing is recorded, stored, or transmitted. If permission is not granted, the app does not alter any app's audio and shows a notice in the menu.

Launch at login is off by default and only enabled if the user chooses "Yes" in the menu.

No account or sign-in is required.

## Ekran görüntüsü

En az bir tane, şu boyutlardan biri: 1280×800, 1440×900, 2560×1600, 2880×1800.
Menüyü aç, ⌘⇧4 ve ardından Boşluk tuşuna basıp menü penceresine tıkla. Görüntüyü bana ver, mağaza boyutunda bir arka plana yerleştireyim.
