# GymSpot Solo — v1.0 Ürünleştirme ve Teslimat Planı (PM → Claude Code)

> **Kullanım:** Bu belge Proje Yöneticisi (PM) tarafından **Claude Code** oturumlarına sıralı görev vermek için hazırlanmıştır.
> Claude Code her seferinde **yalnız bir PR** üzerinde çalışır, işi bitirip test çıktılarıyla PM'e raporlar; PM kabul edip merge ettikten sonra sıradaki PR'a geçilir.
> Proje kuralları için önce `CLAUDE.md` ve ilgili `specs/NN-*.md` dosyaları okunur.

---

## 1. Kesinleşmiş PM Kararları (v1.0 Kapsam Kilidi)

| Konu | Karar | Not |
|---|---|---|
| **v1.0 Kapsamı** | **Tam v1.0 (`PR-00` → `PR-16`)** | Çekirdek eksikler + Dövüş Destek Setleri + Raunt Modu + Haftalık Program/Postür + StoreKit 2 + Pilot/Kalibrasyon + App Store |
| **Ürün Adı** | Aday **"RoundSpot"** (kesinleşme: Kapı 2 / `PR-16`) | `com.gymspot.solo` bundle ID sabit kalır (`specs/00`) |
| **İşaret Sesleri (`PR-04`)** | Önce `scripts/audio/measure-onset.swift` + geçici `.caf` seti (TR/EN) | Gerçek insan kayıtları Kapı 2'de aynı betikle tek adımda yerine konur |
| **StoreKit 2 (`PR-13`)** | `solo.premium.yearly` (29,99 USD, 7 gün deneme) + `solo.premium.lifetime` (69,99 USD, yeni spor paketleri hariç) | **Aile Paylaşımı açık**; haftalık/aylık abonelik yok |
| **v1.1'e Ertelenenler** | `keytel.json` nabız kalorisi (v1.0 yalnız MET), `standing_rotation`, `T8.38` barfiks, `T9.1` görsel rakip, Apple Watch, iCloud | `specs/08` ve `specs/14` içine karar olarak işlenir (`PR-00`) |

---

## 2. Claude Code İçin Değişmez Çalışma Kuralları

1. **Önce `specs/` ve `CLAUDE.md` okunur.** Spec dışı davranış eklenmez; çelişki veya eksik görürsen durup PM'e bildir.
2. **Önce test, sonra kod.** Her görev bağlı olduğu `AC-x.y` kabul kriterlerini karşılayan testlerle kapanır.
3. **Yasaklı dosyalar:** `exercises/source/` ve `fixtures/source-golden/` dosyalarına ASLA dokunma; `docs/reference/b2b/` salt okunurdur.
4. **Gizlilik ve `check-privacy.sh` korumaları:**
   - Sunucu yok, üçüncü taraf SDK/paket yok, mikrofon izni yok.
   - `App/` veya `Packages/*/Sources/` Swift dosyalarında `UserDefaults` / `@AppStorage` kullanma (tercihler SwiftData `Profile`'da tutulur; gerekiyorsa `PrivacyInfo.xcprivacy` gerekçesi olmadan CI kırılır).
   - Swift kaynaklarına `"https://"` dize sabiti yazma (`check-privacy.sh` bunu ağ kullanımı sayar; gizlilik politikası ve kullanım koşulları uygulama içinde `Localizable.xcstrings` üzerinden gösterilir, web URL'i App Store Connect metadata'sında yer alır).
5. **Dil:** Kullanıcıya görünen her metin `App/Resources/Localizable.xcstrings` içinde hem TR hem EN olmalı; `ForbiddenPhraseTests` ve `StringCatalogTests` yeşil olmalı.
6. **PR Rapor Formatı:** Her PR sonunda Claude Code şu 5 başlığı raporlar:
   - Değiştirilen/eklenen dosyalar özeti
   - Karşılanan `AC-x.y` listesi
   - Çalıştırılan doğrulama komutları ve sonuçları
   - `specs/14-roadmap.md` ve bu belgedeki takip tablosu güncellemesi
   - Açık kalan riskler / fiziksel cihaz doğrulama notları

---

## 3. Master Takip Tablosu (Kanban)

| ID | Dalga | Görev | Ortam | Bağımlılık | Durum |
|---|---|---|---|---|---|
| **PR-00** | 0 | Spec & Roadmap uzlaştırma + PM kararları | `[Linux]` | — | `[x]` |
| **PR-01** | 1 | E4 Oturum kaldığı yerden devam (30 dk) | `[Mac]` | PR-00 | `[x]` |
| **PR-02** | 1 | T6.2 HealthKit kapanışı (UUID, silme, ana tür, O5) | `[Mac]` | PR-00 | `[x]` |
| **PR-03** | 1 | S1 CoreMotion eğim, R1 daire, E3/E5 hata akışları | `[Mac]` | PR-00 | `[x]` |
| **PR-04** | 1 | T3.3 Planlı ses hattı (`measure-onset` + `.caf` + test) | `[Mac]` | PR-00 | `[ ]` |
| **PR-05** | 1 | Beta X6 refleks yeniden oynatma + `Spike/` (T0.2) | `[Mac]` | PR-00 | `[ ]` |
| **KAPI 1** | — | **İNSAN/CİHAZ:** T0.2 Spike, T4.5 Ağır Çekim RT, TestFlight Pilotu | `[iPhone]` | PR-01..05 | `[ ]` |
| **PR-06** | 2 | T8.1 `sequence:`, T8.2 `lead_`/`rear_`, T8.3 `low_kick` | `[Linux]` | PR-00 | `[ ]` |
| **PR-07** | 2 | T8.13 Dövüş destek setleri + T8.22 kalan rehberliler | `[Mac]` | PR-06 | `[ ]` |
| **PR-08** | 2 | T8.14 Dinlenme ekranı (sonraki raunt + sayısal fark) | `[Mac]` | PR-07 | `[ ]` |
| **PR-09** | 3 | T8.5 Raunt Modu motoru (`SoloEngine`) | `[Linux]` | PR-06 | `[ ]` |
| **PR-10** | 3 | T8.5 Raunt Modu UI (R4 + G2) | `[Mac]` | PR-09, PR-08 | `[ ]` |
| **PR-11** | 4 | T8.6 & T8.15 Haftalık Program Motoru (`WeekPlanner`) | `[Linux]` | PR-07 | `[ ]` |
| **PR-12** | 4 | Şema V6 göçü (`Profile.theme` dahil) + H4, H1, O4/O8, Postür→Program | `[Mac]` | PR-10, PR-11 | `[ ]` |
| **PR-13** | 5 | T8.8 & T8.16 StoreKit 2, Kilitler, Paywall + Testler | `[Mac]` | PR-12 | `[ ]` |
| **KAPI 2** | — | **İNSAN:** Pilot kalibrasyon onayı + Ad/İkon/Ses/Hukuk teslimi | `[PM]` | KAPI 1, PR-13 | `[ ]` |
| **PR-14** | 6 | T7.6 Pilot kalibrasyonu → `calibrated` + `approved` katalog | `[Linux]` | KAPI 2 | `[ ]` |
| **PR-15** | 6 | T7.4 `AppUITests` (AC-10.1, AC-12.3, AC-8.6, AC-12.6) | `[Mac]` | PR-14 | `[ ]` |
| **PR-16** | 6 | T8.9 & T8.17 Marka, İkon, Hukuk, `1.0.0`, `archive-release.sh` | `[Mac]` | PR-15 | `[ ]` |
| **KAPI 3** | — | **İNSAN:** App Store Connect, Sandbox son test & İnceleme | `[PM]` | PR-16 | `[ ]` |

---

## 4. Kopyala-Yapıştır Claude Code Emir Kartları

### PR-00 · Spec & Roadmap Uzlaştırma `[Linux/Cloud OK]`
```text
Branch: chore/pr00-reconcile-roadmap-v1

Önce CLAUDE.md, docs/pm/v1-delivery-plan.md, specs/00-vision.md, specs/08-calories-healthkit.md, specs/11-data-and-purchases.md ve specs/14-roadmap.md dosyalarını oku.

Görev (yalnız dokümantasyon, kod değişikliği yok):
1. exercises/*.json ve exercises/demos/steps/*.json dosyalarını incele. T8.4, T8.26 ve T8.39 ile zaten tamamlanmış olan şablon ve adım gösterimlerini tespit edip specs/14-roadmap.md içindeki T8.3, T8.10, T8.11 ve T8.22 maddelerini mükerrer iş kalmayacak biçimde güncelle.
2. docs/pm/v1-delivery-plan.md Bölüm 1'deki kesinleşmiş PM kararlarını tarihli karar notu olarak ilgili spec'lere işle:
   - v1.0 kapsamı: Tam v1.0 (Raunt modu, Dövüş destek setleri, Haftalık program, Postür entegrasyonu, StoreKit 2, Kalibrasyon/Pilot).
   - v1.1'e ertelenenler: keytel.json nabız kalorisi (v1.0 yalnız MET), standing_rotation, T8.38 (barfiks).
   - StoreKit 2: solo.premium.yearly (29,99 USD, 7 gün ücretsiz deneme) + solo.premium.lifetime (69,99 USD, gelecek spor paketleri hariç), Aile Paylaşımı açık.
   - Ürün adı: aday "RoundSpot" korunur, final değişiklik PR-16'da yapılır; bundle ID com.gymspot.solo sabit kalır.
3. exercises/source/ ve fixtures/source-golden/ dosyalarına dokunma.

Doğrulama:
- (cd exercises/source && shasum -a 256 -c SHA256SUMS)
- scripts/ci/check-source-golden.sh
- scripts/ci/check-privacy.sh
- swift run --package-path Packages/SoloCalibrate solo-calibrate validate exercises/

Bitince docs/pm/v1-delivery-plan.md tablosunda PR-00'ı [x] işaretle ve 5 başlıklı PM raporunu döndür.
```

---

### PR-01 · Oturum Kaldığı Yerden Devam (E4) `[Mac/Xcode Zorunlu]`
```text
Branch: feat/pr01-e4-session-resume

Önce CLAUDE.md, docs/pm/v1-delivery-plan.md, specs/06-training-programs.md (Bölüm 1, E4) ve specs/10-privacy-security.md dosyalarını oku.

Görev:
SessionMachine.serialize() / deserialize() altyapısını uygulamaya bağla (E4):
1. App/Data/SessionCheckpoint.swift oluştur: aktif oturumu (SessionMachine verisi, workoutId, workoutJSON veya hazır kimlik, reflexLevel, savedAt) Application Support/active-session.json dosyasına atomik yaz; NSFileProtectionCompleteUntilFirstUserAuthentication ve isExcludedFromBackup = true uygula. UserDefaults kullanma.
2. TrainingModel durum geçişlerinde ve scenePhase == .background anında checkpoint'i güncelle; seans done veya aborted olunca dosyayı sil.
3. RootView açılışta geçerli checkpoint varsa:
   - savedAt üzerinden 30 dk (SessionTiming.resumeOfferMs) geçmemişse kullanıcıya "Antrenmana devam et" / "Bitir" seçeneği sun; devamda TrainingModel(restoring:...) ile kaldığı yerden aç.
   - 30 dk geçmişse SessionMachine.handle(.restored(now:)) ile seansı aborted kapatıp checkpoint'i temizle.
4. Yeni kullanıcı metinlerini Localizable.xcstrings içine hem TR hem EN ekle.

Önce AppTests/SessionResumeTests.swift testlerini yaz (kaydet/yükle, 30 dk içi devam, 30 dk dışı otomatik abort, temizleme), sonra uygula.
Doğrulama: xcodebuild test (GymSpotSolo) + scripts/ci/check-privacy.sh + swift test (SoloEngine).
specs/14-roadmap.md ve docs/pm/v1-delivery-plan.md (PR-01) durumunu güncelle ve raporla.
```

---

### PR-02 · HealthKit Kapanışı (`T6.2`) `[Mac/Xcode Zorunlu]`
```text
Branch: feat/pr02-t6.2-healthkit-finish

Önce CLAUDE.md, docs/pm/v1-delivery-plan.md, specs/08-calories-healthkit.md, specs/10-privacy-security.md ve specs/12-ui-screens.md (O5, G2, A) dosyalarını oku.

Görev (T6.2 kalan maddeler):
1. Packages/SoloHealth (SoloHealth.swift, LiveHealthStore.swift):
   - finishWorkout() kaydedilen HKWorkout UUID'sini döndürsün.
   - deleteWorkout(uuid:) ve deleteWorkouts(uuids:) metodlarını ekle (HealthStore protokolüne de ekle, sahte depoda test edilebilir olsun).
   - Oturum ana HKWorkoutActivityType'ını seans başında blokların tahmini sürelerine göre en uzun bloğun türünden önceden hesapla.
   - PM Kararı (2027-01-01, App Store HealthKit incelemesi): v1.0'da nabız kalorisi (Keytel) kapalı olduğu için kullanılmayan `dateOfBirth` ve `biologicalSex` okuma izinlerini `requestAuthorization()` içinden kaldır (v1.1 nabız kalorisiyle geri gelir); bu kararı `specs/08-calories-healthkit.md` "İzinler" bölümüne işle ve `NSHealthShareUsageDescription` metnini yalnız kullanılan izinleri (kilo + canlı nabız) açıklayacak biçimde güncelle.
2. App/Data/SoloSchema.swift & App/Training/TrainingModel.swift:
   - finishWorkout() dönüşündeki UUID'yi SessionRecorder üzerinden StoredSession.healthKitWorkoutUUID alanına yaz.
3. App/Home/ProgressHome.swift & App/Home/SettingsView.swift:
   - Tek antrenman silerken healthKitWorkoutUUID != nil ise "Sağlık'taki kaydı da sil?" onayı sor; evetse HealthKit'ten de sil.
   - "Tüm verilerimi sil" akışında HealthKit UUID'li seanslar varsa "Sağlık'a yazılan antrenmanları da sil?" seçeneğini sun.
4. App/Home/OnboardingView.swift:
   - O5 (Kilo) ekranına "Sağlık'tan al" düğmesi ekle (HealthKit'ten bodyMass oku; specs/08 gereği profile otomatik kopyalama, yalnız kullanıcı elle onaylamadıkça saklama).
5. Yeni metinler TR ve EN String Catalog'da olsun.

Önce SoloHealthTests ve AppTests/HealthFlowTests testlerini genişlet (AC-8.2, AC-8.5, silme akışları, ana tür seçimi), sonra uygula.
Doğrulama: xcodebuild test (GymSpotSolo + SoloHealth) + scripts/ci/check-privacy.sh.
specs/14-roadmap.md ve docs/pm/v1-delivery-plan.md (PR-02) durumunu güncelle ve raporla.
```

---

### PR-03 · S1 Eğim, R1 Nötr Daire ve E3/E5 Hata Durumları `[Mac/Xcode Zorunlu]`
```text
Branch: feat/pr03-setup-tilt-r1-errors

Önce CLAUDE.md, docs/pm/v1-delivery-plan.md ve specs/12-ui-screens.md (S1, R1, E3, E5, AC-12.5, AC-12.12) dosyalarını oku.

Görev:
1. S1 kurulumu (TrainingModel.swift): CMMotionManager yerçekimi vektöründen cihazın dikey sapma açısını (enjekte edilebilir sağlayıcıyla) oku ve SetupAssessment'a geçir; > 10° ise setup.hint.phone_upright göster ve kurulumu hazır sayma.
2. R1 hazırlık ekranı (GuideOverlay.swift / TrainingView.swift): başın etrafında nötr hazır olma dairesini çiz (R2'de hedef balonu yine çizilmez, AC-12.7).
3. E3 (cihaz yetersiz) ve E5 (depolama dolu / kayıt yazılamadı — antrenmanı kesmeden uyarı bandı) durumlarını TrainingModel ve TrainingView'da bağla.
4. NOT: Tema seçici (Profile.theme) UserDefaults kullanmadan SwiftData V6 ile PR-12'de eklenecektir; bu PR'da UserDefaults/@AppStorage ekleme.
5. Yeni metinler TR ve EN String Catalog'da olsun.

Önce AppTests/SetupAndErrorFlowTests.swift yaz (eğim > 10° testi, R1 dairesi, E3/E5 akışı, AC-12.12 kontrast ve AC-12.5 String Catalog), sonra uygula.
Doğrulama: xcodebuild test (GymSpotSolo) + scripts/ci/check-privacy.sh.
specs/14-roadmap.md ve docs/pm/v1-delivery-plan.md (PR-03) durumunu güncelle ve raporla.
```

---

### PR-04 · Planlı İşaret Sesleri Hattı (`T3.3`) `[Mac/Xcode Zorunlu]`
```text
Branch: feat/pr04-t3.3-cue-audio-pipeline

Önce CLAUDE.md, docs/pm/v1-delivery-plan.md, specs/05-reflex-mode.md ("Ses dosyaları ve meta veri") ve Packages/SoloCapture/Sources/SoloCapture/CueOut.swift dosyalarını oku.

Görev (T3.3):
1. scripts/audio/measure-onset.swift betiğini yaz: verilen dizindeki .caf dosyalarının başındaki sessizliği deterministik RMS eşiğiyle ölçüp cues.json (formatVersion: 1, anahtar -> { file, cueOnsetMs }) üretsin. Kullanımını kısa yorumla belgele (gerçek kayıtlar geldiğinde tek komutla yeniden üretilecek).
2. exercises/reflex/muay_thai.json içindeki tüm saldırı ve aldatma anahtarları (strike.jab, strike.cross, strike.left_hook, strike.right_hook, strike.stop) için App/Resources/audio/tr/ ve App/Resources/audio/en/ altına geçici yüksek kaliteli .caf ses dosyalarını ve measure-onset.swift ile üretilmiş cues.json dosyalarını ekle; Xcode bundle kopyalamasını doğrula.
3. AppTests/CueAudioBundleTests.swift yaz:
   - muay_thai.json'daki her saldırı/aldatma anahtarının TR ve EN audio paketinde dosyası ve geçerli cueOnsetMs değeri olduğunu doğrula.
   - CueOut'un bu dosyaları bulup yüklediğini ve hoparlör çıkışında rtApproximate == false döndüğünü doğrula (Bluetooth'ta yine true).

Önce testi yaz, sonra uygula.
Doğrulama: xcodebuild test (GymSpotSolo + SoloCapture) + scripts/ci/check-privacy.sh.
specs/14-roadmap.md ve docs/pm/v1-delivery-plan.md (PR-04) durumunu güncelle ve raporla.
```

---

### PR-05 · Beta X6 Refleks Yeniden Oynatma ve `T0.2` Spike Hedefi `[Mac/Xcode Zorunlu]`
```text
Branch: feat/pr05-t0.2-spike-and-x6-reflex

Önce CLAUDE.md, docs/pm/v1-delivery-plan.md, specs/02-architecture.md ("Spike T0.2", AC-2.3, AC-2.4) ve specs/09-recording-mode.md (AC-9.5) dosyalarını oku.

Görev:
1. Beta Kayıt Modu X6 refleks desteği: RecordingReplay.swift ve App/Recording/PlaybackView.swift içinde mode == "reflex" kayıtları için yeniden oynatma, etiketli notlara göre tepki sınıflandırma doğruluğu (correct/wrong/missed/feint) tablosu ve "Kopyala (JSON)" ekle; SoloRecordingTests'te sentetik refleks kaydıyla test et.
2. Spike/ (yalnız Debug Xcode hedefi): specs/02 "Spike T0.2" altındaki 8 ölçümü (2B/3B FPS & p95, 3B eksen, centerHead↔nose farkı, 2B güven dağılımı, lean back 3B z farkı, hoparlör/BT ses planlama sapması, 20 dk termal/pil) fiziksel cihazda çalıştırıp kopyalanabilir Markdown tablo çıktısı veren minimal Debug ölçüm uygulamasını ekle.
3. KRİTİK: Spike hedefi GymSpotSolo ve GymSpotSoloBeta hedeflerinden tamamen ayrı olmalı; Release ikilisine tek bir sembol bile girmemeli.

Önce SoloRecordingTests testini yaz, sonra uygula.
Doğrulama:
- xcodebuild test (GymSpotSolo + SoloRecording)
- scripts/ci/check-release-binary.sh .build/dd-release (AC-2.3, AC-2.5)
- scripts/ci/check-privacy.sh
specs/14-roadmap.md ve docs/pm/v1-delivery-plan.md (PR-05) durumunu güncelle ve raporla.
```

---

### PR-06 · Motor Kural Genişletmeleri (`T8.1`, `T8.2`, `T8.3`) `[Linux/Cloud OK]`
```text
Branch: feat/pr06-t8.1-t8.3-engine-rules

Önce CLAUDE.md, docs/pm/v1-delivery-plan.md, specs/04-exercise-rules.md (AC-4.6, AC-4.7) ve specs/05-reflex-mode.md dosyalarını oku.

Görev:
1. T8.1 (AC-4.6): SoloEngine şema, ifade ayrıştırıcı ve hata değerlendiricisine sequence: hata konumu desteğini ekle; exercises/teep.json içine sıralama hatasını ekle ve anlık görüntü testlerini güncelle (kaynak ifade golden konum iletileri değişmemeli).
2. T8.2 (AC-4.7): lead_/rear_ sanal eklem noktalarının kullanıcının gard yönüne (Stance: orthodox/southpaw) göre çözümlenmesini SoloEngine'e ekle; orthodox ve southpaw sentetik testleriyle doğrula.
3. T8.3: exercises/reflex/muay_thai.json taslağına low_kick -> check saldırı eşlemesini (ve ilgili TR/EN anahtarlarını; PR-04 sonrasıysa audio/tr ve audio/en seslerini) ekle.
4. exercises/source/ ve fixtures/source-golden/ dosyalarına ASLA dokunma.

Önce SoloEngineTests altında SequenceAndLeadRearTests.swift yaz, sonra uygula.
Doğrulama:
- (cd exercises/source && shasum -a 256 -c SHA256SUMS)
- scripts/ci/check-source-golden.sh
- swift test --package-path Packages/SoloEngine
- swift test --package-path Packages/SoloCalibrate
- swift run --package-path Packages/SoloCalibrate solo-calibrate validate exercises/
specs/14-roadmap.md ve docs/pm/v1-delivery-plan.md (PR-06) durumunu güncelle ve raporla.
```

---

### PR-07 · Dövüş Destek Setleri (`T8.13`) ve Kalan Rehberli Hareketler (`T8.22`) `[Mac/Xcode Zorunlu]`
```text
Branch: feat/pr07-t8.13-t8.22-support-sets

Önce CLAUDE.md, docs/pm/v1-delivery-plan.md, specs/06-training-programs.md (Bölüm 4, AC-6.8, AC-6.14), specs/04-exercise-rules.md (AC-4.10, AC-4.14) ve specs/08-calories-healthkit.md (AC-8.10) dosyalarını oku.

Görev:
1. T8.13: Aşağıdaki 4 hazır antrenman JSON'unu exercises/workouts/ altına oluştur:
   - round_conditioning.json (roundTimer: true, yalnız front görünüm; jump_rope onaylanmadığı için spec'teki yedek jumping_jack turuyla)
   - core_guard.json (guard_hold, single_leg_balance, plank)
   - legs_push.json (yan görünüm: squat, reverse_lunge, pushup; burpee onaylanmadığı için spec'teki yedekle)
   - mobility.json (yalnız guided: kalça, omuz/göğüs omurgası, boyun izometrik "ağrı varsa yapma" uyarısıyla, nefes ve gevşeme)
2. Mobilite adımları ve T8.22'de eksik kalan **5 rehberli hareketin tamamı** (`calf_raise`, `glute_bridge`, `situp`, `superman`, `mountain_climber`; son dördünün gösterimi mevcut şablonlardan türetilir, `calf_raise` sıfırdan eklenir) için `exercises/demos/steps/*.json` gösterimlerini, `exercises/energy/met.json` `steps` satırlarını ve TR/EN `Localizable.xcstrings` metinlerini ekle (AC-4.14).
3. PM Kararı (2027-01-01, AC-8.10): Önce `specs/08-calories-healthkit.md` (`AC-8.10`) ve `SoloCalibrateKit/Validate.swift` kuralını güncelle — `met.json` `steps` tablosu "hazır antrenmanlarda **veya** tek hareket rehberli listesinde (`guided.<id>`) kullanılan adımlarla" birebir eşleşsin (kullanılmayan satır hâlâ hata olsun).
4. Tek hareket listesinden (MoveLibrary) yalnız rehberli bir hareket seçildiğinde 3×30 sn + 30 sn dinlenme şeklinde S1 atlanarak ama S2 zorunlu olarak başlatılmasını sağla (AC-6.14).
5. scripts/xcode/exercises.xcfilelist, exercises-out.xcfilelist ve ExerciseCatalog.workouts sırasını güncelle.

Önce testleri (AppTests/SupportSetsAndGuidedTests.swift + validate) yaz, sonra uygula.
Doğrulama: swift test (SoloEngine, SoloCalibrate) + solo-calibrate validate exercises/ + xcodebuild test (GymSpotSolo).
specs/14-roadmap.md ve docs/pm/v1-delivery-plan.md (PR-07) durumunu güncelle ve raporla.
```

---

### PR-08 · Dinlenme Ekranı İçeriği (`T8.14`) `[Mac/Xcode Zorunlu]`
```text
Branch: feat/pr08-t8.14-rest-summary

Önce CLAUDE.md, docs/pm/v1-delivery-plan.md, specs/06-training-programs.md ("Dinlenme ekranı", AC-6.10), specs/07-posture.md (yasaklı ifadeler) ve specs/12-ui-screens.md (T3) dosyalarını oku.

Görev (T8.14):
1. T3 dinlenme ekranında sonraki raundun kısa özetini (hareket adları ve süreleri) ve önceki raunda göre yalnız sayısal değişimi göster:
   - Kondisyon rauntlarında aynı hareketin tekrar farkı (ör. "Diz çekme: 42 → 38").
   - Refleks ve raunt modunda medyan tepki süresi farkı (ör. "Medyan tepki: 410 → 395 ms").
2. Kesinlikle yorum, övgü, değerlendirme, reklam veya satın alma teklifi ekleme. Özet sesle okunmaz, ekranda kalır; sesli kanalda yalnız sonraki raundun başlangıcı söylenir.
3. Metinleri TR ve EN String Catalog'a ekle.

Önce AppTests/RestSummaryTests.swift yaz (hesaplama, ilk rauntta fark yok, TR/EN, ForbiddenPhraseTests), sonra uygula.
Doğrulama: xcodebuild test (GymSpotSolo).
specs/14-roadmap.md ve docs/pm/v1-delivery-plan.md (PR-08) durumunu güncelle ve raporla.
```

---

### PR-09 · Raunt Modu Motoru (`T8.5` — `SoloEngine`) `[Linux/Cloud OK]`
```text
Branch: feat/pr09-t8.5-round-engine

Önce CLAUDE.md, docs/pm/v1-delivery-plan.md, specs/05-reflex-mode.md ("Raunt modu", AC-5.10) ve specs/06-training-programs.md (Block.round) dosyalarını oku.

Görev:
Saf Swift raunt modu motorunu SoloEngine içine yaz:
1. Workout.swift ve SessionMachine.swift içine Block.round(catalogId, level, rounds, roundSec, restSec) ve SessionRecord.roundSummary desteğini ekle (mevcut workout JSON ve serialize uyumluluğu bozulmasın).
2. Packages/SoloEngine/Sources/SoloEngine/Reflex/RoundSession.swift:
   - Raunt sayısı (1–5, varsayılan 3), raunt süresi (60–180 sn, varsayılan 180), dinlenme (30–120 sn, varsayılan 60).
   - Raunt başı/sonu SOUND round.bell, son 10 sn round.last_ten; kullanıcı gard duruşundaysa ön süre başlar, raunt saati akmaya devam eder.
   - Gard yüzdesi: takip edilen karelerde guard_l > -0.3 && guard_r > -0.3 oranı.
   - Birimsiz aktivite: her saniye (burun + iki bilek + iki ayak bileği hız toplamı) / gövde boyu, 3 sn yürüyen ortalama; son 5 raunt ortalamasına göre low / mid / high (kuvvet, hız veya kalori birimi yok).
   - Hareketsizlik: 4 sn boyunca ortalamanın %20 altındaysa round.keep_moving (15 sn bekleme süresi).
   - Özet: raunt başına isabet, medyan RT, gard %, aktivite, rauntlar arası düşüş yüzdesi.

Önce Packages/SoloEngine/Tests/SoloEngineTests/RoundModeTests.swift yaz (AC-5.10: sahte saatle raunt/dinlenme/son 10 sn, sentetik dizide gard yüzdesi ±%2 doğruluk, hareketsizlik uyarısı), sonra uygula.
Doğrulama: swift test (SoloEngine, SoloCalibrate) + solo-calibrate validate exercises/ + scripts/ci/check-source-golden.sh.
specs/14-roadmap.md ve docs/pm/v1-delivery-plan.md (PR-09) durumunu güncelle ve raporla.
```

---

### PR-10 · Raunt Modu Uygulama Ekranı (`T8.5` — `R4`) `[Mac/Xcode Zorunlu]`
```text
Branch: feat/pr10-t8.5-round-ui

Önce CLAUDE.md, docs/pm/v1-delivery-plan.md, specs/05-reflex-mode.md ("Raunt modu") ve specs/12-ui-screens.md (R4, G2, AC-12.1, AC-12.2) dosyalarını oku.

Görev:
PR-09'da eklenen RoundSession'ı uygulamaya bağla:
1. Raunt modu başlatma akışı (seviye, raunt sayısı 1–5, raunt süresi 1–3 dk, dinlenme 30–120 sn seçimi; RootView'dan erişim).
2. TrainingModel ve TrainingView R4 ekranı: R2 yerleşimi + üstte raunt saati ve raunt numarası (ör. "Raunt 2/3"); dinlenmede raunt özeti (isabet, medyan RT, gard %, birimsiz aktivite seviyesi); Y1 özetinde rauntlar arası düşüş satırı.
3. Tüm yeni metinler TR ve EN String Catalog'da; hız/kuvvet/kalori iddiası yok (AC-6.12, ForbiddenPhraseTests).

Önce AppTests/RoundFlowTests.swift (sahte kamerayla uçtan uca) ve LiveLayoutTests R4 ölçümünü yaz, sonra uygula.
Doğrulama: xcodebuild test (GymSpotSolo).
specs/14-roadmap.md ve docs/pm/v1-delivery-plan.md (PR-10) durumunu güncelle ve raporla.
```

---

### PR-11 · Haftalık Program Motoru (`T8.6`, `T8.15` — `SoloEngine/Planner`) `[Linux/Cloud OK]`
```text
Branch: feat/pr11-t8.6-t8.15-week-planner

Önce CLAUDE.md, docs/pm/v1-delivery-plan.md, specs/06-training-programs.md (Bölüm 3 ve Bölüm 4 "Haftalık programdaki yeri", AC-6.6, AC-6.7, AC-6.11) ve specs/07-posture.md (bayrak tablosu, AC-7.6) dosyalarını oku.

Görev:
1. exercises/programs/muay_thai.json program kalıbını oluştur (gün dağılımları, T/K/M blok havuzları, 4 haftalık ilerleme parametreleri, hedef ağırlıkları, postür bayrak eşlemeleri).
2. Packages/SoloEngine/Sources/SoloEngine/Planner/WeekPlanner.swift:
   - Saf deterministik fonksiyon: WeekPlanner.plan(profile:preferences:history:postureFlags:seed:) -> WeekPlan.
   - 2–5 gün tablosu (defense / balanced / conditioning), ardışık K günü yasağı (uygun gün yoksa ikinciyi M'ye çevir).
   - K gününde round_conditioning, legs_push, core_guard seçimi (hedefe göre ağırlıklı, art arda aynı set yok); M gününde mobility; K günü öncesi 5–10 dk teknik bloğu.
   - 15/20/30/45 dk süreye sığdırma (önce raunt/set azaltma, sonra blok çıkarma; ısınma ve soğuma asla çıkarılmaz).
   - 4 haftalık döngü (1–3. hafta hacim ≤ +%10, 4. hafta %60 hafif hafta); refleks seviyesi otomatik değişmez.
   - Kaçırılan gün bir sonraki uygun güne kayar; aynı güne iki antrenman önerilmez.
   - Postür bayrakları yalnız ekler/öne alır; bayrak listesi boşsa bayraksız üretilir (AC-7.6).
3. SoloCalibrateKit Validate.swift içinde exercises/programs/muay_thai.json şema ve şablon doğrulamasını ekle.

Önce Packages/SoloEngine/Tests/SoloEngineTests/WeekPlannerTests.swift yaz (AC-6.6, AC-6.7, AC-6.11, AC-7.6), sonra uygula.
Doğrulama: swift test (SoloEngine, SoloCalibrate) + solo-calibrate validate exercises/.
specs/14-roadmap.md ve docs/pm/v1-delivery-plan.md (PR-11) durumunu güncelle ve raporla.
```

---

### PR-12 · Şema V6 Göçü, Tema Seçici, H4 Ekranı, O4/O8 ve Postür Program Bağlantısı `[Mac/Xcode Zorunlu]`
```text
Branch: feat/pr12-schema-v6-theme-and-h4

Önce CLAUDE.md, docs/pm/v1-delivery-plan.md, specs/11-data-and-purchases.md (AC-11.1, AC-11.2), specs/12-ui-screens.md (H1, H4, O4, O8, P3, A), specs/07-posture.md (AC-7.6) ve specs/10-privacy-security.md (AC-10.3, AC-10.4) dosyalarını oku.

Görev:
1. App/Data/SoloSchema.swift: SoloSchemaV6 oluştur ve SoloMigrationPlan'a V5->V6 hafif göç ekle:
   - Profile yeni alanları: theme (varsayılan "dark", dark|light|system), weeklyDays (varsayılan 3), sessionMinutes (varsayılan 20), preferredWeekdays ([Int] = []), lastPosturePromptAt (Date?).
   - Yeni modeller: RoundSummary, WeekPlanRecord, EntitlementCache.
   - SessionRecorder raunt özetlerini RoundSummary olarak yazsın (yazıldıktan sonra değişmez, AC-11.2).
2. Tema seçici (SettingsView + AppRoot): Profile.theme üzerinden Koyu/Açık/Sistem seçimi ve .preferredColorScheme uygulaması (UserDefaults kullanma; canlı antrenman ekranı koyu kalır).
3. App/Data/DataPortability.swift: exportVersion: 6 (yeni varlıkların JSON dışa aktarımı ve "Tüm verilerimi sil" kapsamına alınması).
4. App/Home/WeekPlanView.swift (H4): 7 gün şeridi (T/K/M/dinlenme), bugünün antrenmanı ve kaçırılan gün görünümü; RootView/TodayViews H1'de bugünün önerisini haftalık plandan alsın.
5. OnboardingView.swift: O4'e haftalık gün (2–5) ve süre (15/20/30/45 dk) seçimi; O7 ile O9 arasına O8 ("2 dakikalık duruş gözlemi yapalım mı?" -> P1 / "Sonra") ekle.
6. PostureViews.swift: P3 "Programına eklediklerimiz" gerçek bayrak etkilerini göstersin; son ölçümden 4 hafta geçince nazik hatırlatma; postür silinince haftalık plan bayraksız yenilensin (AC-7.6).

Önce göç testi (DataStoreTests V5->V6), dışa aktarma/silme testi (DataPortabilityTests) ve WeekPlanFlowTests yaz, sonra uygula.
Doğrulama: xcodebuild test (GymSpotSolo) + scripts/ci/check-privacy.sh.
specs/14-roadmap.md ve docs/pm/v1-delivery-plan.md (PR-12) durumunu güncelle ve raporla.
```

---

### PR-13 · StoreKit 2, Erişim Politikası ve Satın Alma Ekranı (`T8.8`, `T8.16`) `[Mac/Xcode Zorunlu]`
```text
Branch: feat/pr13-t8.8-t8.16-storekit

Önce CLAUDE.md, docs/pm/v1-delivery-plan.md ve specs/11-data-and-purchases.md (Bölüm 2 ve Bölüm 3, AC-11.3–AC-11.7) dosyalarını oku.

Görev:
1. App/Purchases/EntitlementManager.swift:
   - StoreKit 2 ürünleri: solo.premium.yearly (grup solo.premium, 7 gün ücretsiz deneme) ve solo.premium.lifetime (non-consumable).
   - Cihaz içi JWS doğrulama (VerificationResult.verified), Transaction.currentEntitlements + Transaction.updates dinleyicisi, revocationDate doluysa yetki iptali.
   - Çevrimdışı açılışta EntitlementCache okuma (abonelik expiresAt'e kadar, ömür boyu süresiz).
   - AppStore.sync() ile geri yükleme.
   - #if BETA derlemesinde tüm içerik açık (AC-11.6); Debug/Test'te sahte yapılandırma ile kilitler test edilebilir.
2. App/Purchases/AccessPolicy.swift:
   - specs/11 Bölüm 2 tablosunun birebir kural motoru (ücretsiz vs premium teknikler, refleks 1–2 vs 3–6, raunt, hazır antrenmanlar, dövüş destek setleri, tek hareketler, haftalık program, postürün programa etkisi).
   - Kilit yalnız antrenman başlamadan kontrol edilir (AC-11.4).
   - Güvenlik/sağlık özellikleri (S1, S2, ısınma, güvenlik duraklatması, işaret kanalı, postür ölçümü, H6/H7, HealthKit, dışa aktarma) asla kilitlenmez (AC-11.5, AC-11.7).
3. App/Purchases/PaywallView.swift:
   - App Store 3.1.2 uyumlu (fiyat, süre, yenileme koşulu, 7 gün deneme bitişi, Gizlilik Politikası & Kullanım Koşulları uygulama içi sayfaları, Satın Alımları Geri Yükle).
   - Ömür boyunun mevcut sporu ve dövüş destek setlerini kapsadığı, gelecek yeni spor paketlerini kapsamadığı açıkça yazsın.
   - Karanlık örüntü yok: kapatma düğmesi hep görünür, sahte sayaç yok, ön seçili pahalı seçenek yok.
   - Gösterim noktaları: kilitli öğeye dokununca, Ayarlar'dan, ve seviye 2'yi 3 kez bitirdikten sonra yalnız bir kez nazik öneri (SwiftData/Profile veya Session sayısından hesapla, UserDefaults kullanma).
4. RootView, MoveLibrary, LevelPicker, SettingsView entegrasyonları (kilit ikonları, başlamadan kontrol, geri yükle).
5. GymSpotSolo.storekit yapılandırma dosyası ve AppTests/StoreKitEntitlementTests.swift (SKTestSession ile satın alma, deneme, yenileme, iptal, iade, geri yükleme, çevrimdışı açılış, AC-11.3–AC-11.7).

Önce testleri yaz, sonra uygula.
Doğrulama: xcodebuild test (GymSpotSolo) + scripts/ci/check-privacy.sh.
specs/14-roadmap.md ve docs/pm/v1-delivery-plan.md (PR-13) durumunu güncelle ve raporla.
```

---

### PR-14 · Pilot Kalibrasyonu ve `approved` Katalog Aktivasyonu (`T7.6`) `[Linux/Cloud OK]`
```text
Branch: feat/pr14-t7.6-pilot-calibration-approved

[PM NOTU: Bu emir yalnız KAPI 1 & KAPI 2 tamamlanıp fixtures/recordings/ pilot verileri ve ölçüm sonuçları eklendikten sonra verilir.]

Önce CLAUDE.md, docs/pm/v1-delivery-plan.md, specs/02-architecture.md, specs/05-reflex-mode.md (AC-5.8, AC-5.9) ve specs/13-mvp-scope.md dosyalarını oku.

Görev:
1. fixtures/recordings/ altındaki pilot kayıtları üzerinde solo-calibrate report --sweep çalıştır; PM'in onayladığı eşik güncellemelerini ilgili exercises/*.json dosyalarına uygula ve ölçütleri geçen şablonları status: "calibrated" yap.
2. Pilot ölçütleri sağlandığı için exercises/reflex/muay_thai.json dosyasını status: "approved" yap (AC-5.8: Release derlemesinde refleks modu açılır).
3. PM'in sağladığı gerçek cihaz ölçümlerini işle:
   - TrainingModel.displayLatencyMs sabiti (ekran kanalı gecikmesi).
   - specs/02-architecture.md Spike T0.2 ölçüm tablosu ve H1/H2 kararı.
   - specs/13-mvp-scope.md pilot ölçüm sonuçları ve geri bildirim listesi.
4. Yalnız değişen proje şablonlarının fixtures/snapshots/ anlık görüntülerini UPDATE_SNAPSHOTS=1 ile güncelle; fixtures/source-golden/ ve exercises/source/ dosyalarına ASLA dokunma.

Doğrulama:
- (cd exercises/source && shasum -a 256 -c SHA256SUMS)
- scripts/ci/check-source-golden.sh
- swift test --package-path Packages/SoloEngine
- swift test --package-path Packages/SoloCalibrate
- swift run --package-path Packages/SoloCalibrate solo-calibrate validate exercises/
specs/14-roadmap.md ve docs/pm/v1-delivery-plan.md (PR-14) durumunu güncelle ve raporla.
```

---

### PR-15 · `AppUITests` Hedefi ve Erişilebilirlik Denetimi (`T7.4`) `[Mac/Xcode Zorunlu]`
```text
Branch: feat/pr15-t7.4-ui-tests-accessibility

Önce CLAUDE.md, docs/pm/v1-delivery-plan.md, specs/10-privacy-security.md (AC-10.1), specs/08-calories-healthkit.md (AC-8.6) ve specs/12-ui-screens.md (AC-12.3, AC-12.6) dosyalarını oku.

Görev:
1. GymSpotSolo.xcodeproj içine AppUITests hedefini ekle ve şu 4 test paketini yaz:
   - NetworkZeroUITests (AC-10.1): uygulama akışı boyunca uygulama kaynaklı ağ isteği sayacı = 0.
   - HandsFreeWorkoutUITests (AC-12.3): sahte kamerayla S2 "Alan güvenli" dokunuşu dışında ekrana dokunmadan bir hazır antrenmanın SESSION_DONE'a ulaşması.
   - HealthDeniedUITests (AC-8.6): HealthKit izni olmadan ilk açılış, antrenman, özet ve geçmiş akışlarının kesintisiz çalışması.
   - AccessibilityAuditUITests (AC-12.6): O1–O9 ve Ayarlar ekranlarında performAccessibilityAudit() çalıştır; çıkan VoiceOver/kontrast/dokunma hedefi (≥ 44 pt) sorunlarını düzelt.
2. .github/workflows/ci.yml macOS işine UI test çalıştırma adımını ekle.

Doğrulama: xcodebuild test (GymSpotSolo + AppUITests) + scripts/ci/check-privacy.sh.
specs/14-roadmap.md ve docs/pm/v1-delivery-plan.md (PR-15) durumunu güncelle ve raporla.
```

---

### PR-16 · Marka, Nihai İkon, Hukuki Metinler, Sürüm `1.0.0` ve Release Arşivi (`T8.9`, `T8.17`) `[Mac/Xcode Zorunlu]`
```text
Branch: release/pr16-v1.0.0-appstore-prep

[PM NOTU: Bu emir KAPI 2'de kesinleşen ürün adı, ikon PNG, hukuki metinler ve varsa gerçek ses kayıtları hazır olduktan sonra verilir.]

Önce CLAUDE.md, docs/pm/v1-delivery-plan.md, specs/00-vision.md, specs/02-architecture.md (AC-2.3, AC-2.5, AC-2.7), specs/07-posture.md (AC-7.4) ve specs/10-privacy-security.md dosyalarını oku.

Görev:
1. Ürün adını tek yerden güncelle: App/Resources/Localizable.xcstrings (app.name) ve InfoPlist.xcstrings (bundle ID com.gymspot.solo sabit).
2. PM'in sağladığı saydamlıksız 1024×1024 PNG dosyasını App/Assets.xcassets/AppIcon.appiconset/icon-1024.png yerine koy ve sips ile saydamlıksız olduğunu testte doğrula (AC-2.7).
3. Hukuki onaylı TR/EN Gizlilik Politikası ve Kullanım Koşulları metinlerini Localizable.xcstrings içine işle (NOT: Swift dosyalarına "https://" dizesi yazma, check-privacy.sh bunu yasaklar; uygulama içi metinler gösterilir, harici web URL'i App Store Connect metadata'sına yazılır).
4. GymSpotSolo.xcodeproj/project.pbxproj içinde MARKETING_VERSION değerini 1.0.0 yap.
5. scripts/release/archive-release.sh betiğini yaz: GymSpotSolo hedefini Release yapılandırmasıyla arşivlesin, UTC zaman damgalı build numarası versin, ardından otomatik olarak scripts/ci/check-release-binary.sh çalıştırıp SoloRecording sembolü (AC-2.3) ve NSMicrophoneUsageDescription (AC-2.5) olmadığını doğrulasın (--upload opsiyonel).
6. docs/store/metadata-tr.md ve docs/store/metadata-en.md App Store mağaza metinlerini yaz; ForbiddenPhraseTests'in bu dosyaları da taramasını sağla (AC-7.4).

Doğrulama:
- Tüm Linux + macOS test paketi
- scripts/ci/check-privacy.sh
- scripts/ci/check-release-binary.sh .build/dd-release
specs/14-roadmap.md ve docs/pm/v1-delivery-plan.md (PR-16) durumunu güncelle ve raporla.
```

---

## 5. İnsan / Cihaz Kapıları (PM Kontrol Listesi)

### Kapı 1 — Cihaz Spike, Ağır Çekim RT ve Pilot (Dalga 1 Sonrası)
- [ ] `Spike/` uygulamasını en az 2 fiziksel iPhone'da çalıştır → ölçüm tablosunu kaydet (`T0.2`).
- [ ] İkinci iPhone'da 240 FPS ağır çekimle ≥ 50 deneme (hoparlör + ekran kanalı) kaydet → RT hatası (`medyan ≤ 50 ms`, `p95 ≤ 100 ms`) ve `displayLatencyMs` değerini ölç (`T4.5`).
- [ ] `scripts/release/archive-beta.sh --upload` ile `GymSpotSoloBeta`'yı TestFlight'a yükle.
- [ ] Hoca + 5–10 katılımcı (≥ 1 southpaw) ile kayıt modunda etiketli teknik ve refleks kayıtlarını topla; `.json.gz` landmark dosyalarını `fixtures/recordings/` altına al.
- [ ] Gerçek iPhone'da karma antrenmanda Apple Sağlık uygulamasını kontrol et: çift sayım yok, blok türleri doğru, silme sorusu çalışıyor (`AC-8.4`).
- [ ] 30 günlük fotoğraf videosu hizalama ve yüz gizlemeyi gerçek fotoğraflarla cihazda doğrula (`T8.36`).

### Kapı 2 — Kalibrasyon Onayı & Yayın Varlıkları (Dalga 6 Öncesi)
- [ ] `solo-calibrate report --sweep` çıktılarını incele ve hedef metriklerin sağlandığını onayla (refleks ≥ %90, teknik sayım ≥ %95, yanlış uyarı ≤ %10).
- [ ] Nihai ürün adı ve App Store / marka taramasını tamamla.
- [ ] Saydamlıksız 1024×1024 PNG uygulama ikonunu hazırla.
- [ ] Gerçek insan sesi TR/EN `.caf` kayıtlarını sağla (veya geçici setle çıkma kararını onayla); `scripts/audio/measure-onset.swift` ile `cues.json`'ı yenile.
- [ ] Hukukçu onaylı TR/EN Gizlilik Politikası & Kullanım Koşulları metinlerini ve statik web URL'lerini (ör. GitHub Pages) yayınla.

### Kapı 3 — App Store Connect ve Lansman (`PR-16` Sonrası)
- [ ] `scripts/release/archive-release.sh --upload` çalıştır.
- [ ] App Store Connect'te `solo.premium` grubu, `solo.premium.yearly` (7 gün ücretsiz deneme) ve `solo.premium.lifetime` ürünlerini + US/TR fiyatlarını + Aile Paylaşımını tanımla.
- [ ] Apple Küçük İşletme Programı (%15) başvurusunu kontrol et.
- [ ] App Privacy ("Data Not Collected" + HealthKit açıklaması), Yaş Derecelendirmesi, TR/EN 6.9" & 6.5" ekran görüntüleri ve Review Notes girişlerini tamamla.
- [ ] Sandbox hesabıyla son cihaz geçişini (deneme, satın alma, iade, geri yükleme, uçak modu çevrimdışı, Release ikilisinde Kayıt Modu yok) yap ve App Review'a gönder.
