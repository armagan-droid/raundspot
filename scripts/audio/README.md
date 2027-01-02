# İşaret sesleri

`App/Resources/audio/{tr,en}/` altındaki `.caf` dosyaları (48 kHz, mono, 16 bit) **geçicidir**; Kapı 2'de gerçek insan kayıtlarıyla değiştirilir.

## Gerçek kayıtları koymak
1. Aynı adlarla (`jab`, `cross`, `left_hook`, `right_hook`, `stop`) dosyaları değiştir. WAV'dan: `afconvert -f caff -d LEI16@48000 -c 1 jab.wav jab.caf`
2. `swift scripts/audio/measure-onset.swift App/Resources/audio/tr App/Resources/audio/en`
3. `CueAudioBundleTests`'i çalıştır. Dosya 1 sn'den kısa olmalıdır. Üst seviyelerde işaretler 450 ms arayla gelebilir; daha uzun kelimenin sonu kesilir.

## Geçici seslerin kaynağı ve lisansı
Piper (`piper-tts` 1.9.3) ile üretildi; araç ve modeller depoda ya da uygulamada yoktur.

| Dil | Ses modeli | Lisans |
|---|---|---|
| en | `en_US-joe-medium` (temel: `nl_BE-rdh`) | CC0 |
| tr | `hu_HU-imre-medium` (temel: `nl_BE-rdh`), Türkçe ses birimleriyle | CC0 |

- Piper'ın tek Türkçe modeli (`tr_TR-dfki`) CC BY-NC-SA'dır, ticari uygulamada kullanılamaz. Bu yüzden Türkçe kelimeleri CC0 bir Macar sesi okur; hafif aksan duyulabilir.
- macOS `say` sesleri kullanılmaz: Apple lisansı onları yalnız kişisel, ticari olmayan kullanıma açar.
- Türkçe ses birimleri: `dʒˈɛb`, `dˈyːz`, `sˈol kroʃˈɛ`, `sˈaː kroʃˈɛ`, `dˈuːr`.
