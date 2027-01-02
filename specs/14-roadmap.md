# 14 — Uygulama Sırası (Claude Code görev listesi)

Her görev bir **ana spec**'e dayanır (görev satırında ilk yazılan) ve satırda listelenen kabul kriterleriyle (testlerle) biter; diğer spec'ler bağlam ve atıf içindir. Sıra bağımlılığa göredir. **Faz 0'daki spike (T0.2) Faz 1 ile paralel yürür** ve sonucu 03 (H1/H2) ile 04'ü (lean back) etkiler.

Bu proje salon reposundan bağımsızdır; salon reposuna hiçbir görevde yazılmaz. Tek temas T1.2'deki bir kerelik golden üretimidir.

**v1.0 kapsam kilidi (karar: PM, 2027-01-01):** v1.0 tam kapsamla çıkar (13 "v1.0 kapsam kilidi"). Kalan görevler `docs/pm/v1-delivery-plan.md`'deki PR sırasıyla (`PR-00` → `PR-16`) yapılır; bu liste görevlerin içeriğini ve kabul kriterlerini tutar. Ertelenenler "v1.1'e ertelenenler" başlığındadır.

## Faz 0 — Hazırlık ve spike
- [x] T0.1 Repo iskeleti: Xcode projesi (Debug/Beta/Release), `Packages/` altında `SoloEngine` (Linux'ta `swift test`), `SoloCalibrate`, `SoloPose`, `SoloCapture`, `SoloHealth`, `SoloRecording` boş paketleri; String Catalog TR/EN; CI (Linux `swift test` + `solo-calibrate validate`, macOS `xcodebuild test`) — 02 (AC-2.1, AC-2.3, AC-2.5)
- [ ] T0.2 **Spike:** Vision 2B/3B FPS ve gecikme, 3B eksenleri, `centerHead`↔`nose`, güven dağılımı, önden lean back derinliği, ses çıkış gecikmesi (hoparlör/Bluetooth), termal ve pil. Ölçüm uygulaması `Spike/` (Debug hedefi, üretime girmez). Sonuçları 02 tablosuna yaz; H1/H2 kararını 03'e, `lean_back_front`/`high_kick` kararını 04 ve 05'e işle — 02 (AC-2.4), 03

## Faz 1 — Kaynaktan devralma (bir kerelik)
- [x] T1.1 Kaynak kopyaları: salon reposunun `c2fe3fd` commit'inden şablonları `exercises/source/` altına aynen kopyala, sağlama toplamı listesini yaz; `docs/reference/b2b/` içeriğinin aynı commit'ten olduğunu doğrula — 04 (AC-4.2)
- [x] T1.2 `tools/golden-export`: geçici dizinde `c2fe3fd` kopyası üzerinde çalışan TS betiği; kaynak golden ve ifade golden'ını `fixtures/source-golden/` altına üret, iki kez çalıştırıp aynı çıktıyı doğrula — 03 (AC-3.1) *Durum (2026-11-24): 133 motor durumu (11 şablon) ve 180 ifade girdisi `fixtures/source-golden/` altında; iki çalıştırma bayt bayt aynı, `run.sh --check` taze dışa aktarmayla eşitliği doğrular. Biçim 03 "Üretilen golden".*

## Faz 2 — Swift motoru
- [x] T2.1 Şema ve yükleyici: rule pack (Codable, katı), ref 04 doğrulama kuralları, `LandmarkSequence` v1/v2 (`skeleton`, `null` noktalar), iskelet yetenek kontrolü `unsupported_landmark`; `solo-calibrate validate` — 03 (AC-3.4, AC-3.5), 04 (AC-4.1)
- [x] T2.2 İfade dili: tokenize, parse, üç değerli değerlendirme; ifade golden'ı — 03 (AC-3.3). *Durum (2026-11-24): ifade golden'ının 180 girdisi Swift'te aynı (`ExpressionGoldenTests`).*
- [x] T2.3 Metrikler (kaynak kapalı liste), One Euro, görünüm tespiti, yakın taraf — 03
- [x] T2.4 Tekrar sayıcı, hata değerlendirici, uyarı kuralları, güvenlik duraklatması, takip kaybı; zaman damgalı olaylar; ham metrik geçmişi — 03
- [x] T2.5 Kaynak uyumluluğu tüm kaynak golden'larda yeşil (Linux CI); anlık görüntü altyapısı (`UPDATE_SNAPSHOTS`) — 03 (AC-3.2, AC-3.7) *Durum (2026-11-24): Swift motoru 133 durumun tümünde olay, rep durumu ve metriklerde (≤ 1e-9) kaynakla aynı; gevşetme ya da `superseded` gerekmedi (`SoloEngineSourceConformanceTests`). Değişmezlik CI'da `scripts/ci/check-source-golden.sh` ile denetlenir.*
- [x] T2.6 Kurulum değerlendirmesi ve kişi seçimi (ref 08 A3, ref 07) — 03, 12
- [ ] T2.7 Yeni metrik fonksiyonları: `min`, `angle2d`, `lateralLean2d`, `chainHeight2d`, `sagittalLean`, `sagittalLean2d`; sentetik vücut aracı ve `toVision19` — 04 (AC-4.3) *Durum: fonksiyonlar, birim testleri, sentetik vücut (eskiv, dövüş duruşu) ve `toVision19` tamam; AC-4.3 anlık görüntüleri `fixtures/snapshots/snap_*` (test şablonları `fixtures/snapshots/packs/`). Önden duck için 04 açık soru 6 kararıyla `heightOverShoulders2d` eklendi (T2.8 ile).*
- [ ] T2.8 Bu projenin şablonları (draft): `exercises/` altında 2B eskivler, `bob_weave_left/right`, `lean_back` (yandan; `lean_back_front` yalnız H1 doğrulanırsa), `squat`/`pushup` (2B), `reverse_lunge`, `jumping_jack`; `fixtures/equivalence/` kopyaları, testleri ve anlık görüntüleri — 04 (AC-4.4, AC-4.5, AC-4.8) *Durum: 11 şablon `exercises/` altında (`draft`; metinler taslak, onay kapısı 2026-12-06'da kaldırıldı), `fixtures/equivalence/` (`slip_left`, `duck`), şablon testleri ve `fixtures/snapshots/project_*` tamam. AC-4.4 sentetik `vision19` dizileriyle sağlanıyor. Golden kısmı (2026-11-24): 04 açık soru 7 kararıyla (kapsam: eşik sınırı ve duck'ta 0,003 üstü gürültü dışında) 17 golden durumunun hepsi aynı sonucu verir. `lean_back_front` H1 kararını bekler (oluşturulmadı). Bulgular 04'te: duck'ın gürültü riski, `forward_lean_start` çıkarıldı, lunge `knee_near`.*
- [x] T2.9 `solo-calibrate report` ve `--sweep` (ref 09 ölçüt tanımları) — 03, 09
- [x] T2.10 `solo-calibrate suggest`: etiketli kayıtlardan tekrar eşiği önerisi, taslakla karşılaştırma, `--out` — 03 (AC-3.8), 04 *Durum (2026-11-25): `SoloCalibrateKit/Suggest`. Sentetik squat setlerinde (geçerli ve eksik denemeli) önerinin sayım doğruluğu %100, yanlış taslağınki %0. Etiketle eşleşmeyen dizi dışarıda kalır. `--out` kopyası doğrulayıcıdan geçer (`SuggestTests`). Gerçek kayıtla deneme pilotta yapılacak.*

## Faz 3 — Kamera, poz, teknik modu
- [x] T3.1 `SoloCapture`: kamera oturumu, kare kuyruğu, host saati; sahte kamera (dosyadan kare akışı) — 02 (AC-2.2) *Durum (2026-11-24):*
  - *Saat: `SoloClock` (`LiveClock`, `ManualClock`).*
  - *Kare kaynağı: uygulamada `FrameSource` (`CameraFrameSource`, `SequenceFrameSource`). Debug derlemesinde ana listeden bir landmark dizisi dosyası seçilir; antrenmanlar kamera yerine o diziyle, döngüde çalışır.*
  - *Test: `FakeCameraTests`, sahte saatle uçtan uca. Kareler, seans makinesi ve kayıtlar aynı saatte.*
  - *Açık kalanlar: AC-2.2'nin ses kısmı T3.3'teki planlı sesle; gerçek kamerada `synchronizationClock` eşlemesinin doğrulanması T0.2 cihaz ölçümüyle.*
- [ ] T3.2 `SoloPose`: Vision 2B (+3B, karara göre) → `Frame` dönüşümü, ön kamera aynalama kuralı — 03 (AC-3.6) *Durum (2026-11-25): Vision 2B → `Frame` dönüşümü, aday seçimi ve döndürme kodda; AC-3.6'nın sentetik birim testi `SoloPoseTests`'te (y ekseni, sol/sağ, ön kamerada sola kaçışta `lateralLean2d` > 0). Kalan: cihazda sabit pozlu görüntü testi ve 3B (H1/H2), ikisi de T0.2 spike'ına bağlı.*
- [x] T3.3 Ses çıkışı: `AVAudioEngine` planlı çalma, çıkış gecikmesi, TTS yedeği, ses oturumu kuralları; ses dosyaları ve `cueOnsetMs` meta verisi — 02, 05
- Durum (2026-11-24, T3.3 kısmı):
  - *Yapıldı: `SoloCapture/CueOut`. İşaret sesi `AVAudioPlayerNode` ile host saatinde ileri bir zamana planlanır (`HostClock.hostTicks`). `t_cue` = çıkış gecikmesi + I/O tamponu + `cueOnsetMs` (`CueTiming`). Meta veri `cues.json` (05). Dosyası olmayan işaret TTS ile söylenir ve `rtApproximate` işaretlenir; Bluetooth'ta da öyle. Sonuç tonları `ToneOut`. Ses oturumu 02'ye uygun (`SpeechOut`).*
  - *PR-04 (2027-01-02): TR ve EN için geçici ses dosyaları (CC0), `scripts/audio/measure-onset.swift` ve paket testi `CueAudioBundleTests` (AC-5.16). Hoparlörde tepki süresi artık yaklaşık değildir. Kalan: gerçek insan kayıtları Kapı 2'de (05 açık soru 4); çıkış gecikmesinin cihazda doğrulanması T4.5'te.*
- [x] T3.4 Seans motoru (06 Bölüm 1) + hazır antrenman JSON'ları + SwiftData modeli ve göç altyapısı (11 Bölüm 1; seans kayıtları buradan itibaren yazılır) — 06 (AC-6.1–AC-6.5), 11 (AC-11.1, AC-11.2)
- Durum (2026-11-24, T3.4): seans motoru (`SoloEngine/Session`: `SessionMachine`, `Workout`), girdiler, komutlar ve kayıtlar (06 "Girdiler ve komutlar"), `serialize`/`restore`; hazır antrenmanlar `eskiv_temeli`, `refleks`, `kondisyon` (`exercises/workouts/`, `solo-calibrate validate` denetler). Kondisyon devresi formatı (06 "Devre") eklendi; `kondisyon` 3 turlu devredir. SwiftData modeli (`App/Data/SoloSchema.swift`: `SoloSchemaV1`, `SoloMigrationPlan`, `SessionRecorder`) uygulamada kayıtları yazar. Testler AC-6.1–AC-6.5, AC-11.1 ve AC-11.2'yi kapsar. "Hızlı karma" refleks moduna bağlıdır ve T4.4 ile gelir (06). Görev o dosya dışında tamamdır.
- [ ] T3.5 Ekranlar: S1–S3, T1–T3, Y1; eskiv çizimleri — 12 (AC-12.1, AC-12.2 T2 kısmı; AC-12.3, AC-12.4; AC-12.7 T2 kısmı)
- Durum (2026-11-24, T3.5 kısmı): uygulama seans motoruyla çalışır. Ana listede hazır antrenmanlar ve tek hareket var; tek hareket 1×10'luk tek bloklu antrenmandır. Akış: S2 → S1 (ilk kameralı bloğun şablonuyla `assessSetup`; refleks bloğunda eskiv şablonlarıyla, 06) → ısınma adımları (adım gösterimiyle, 04 "Adım gösterimleri") → T1 (set x/y, gösterim) → sesli 3-2-1 → T2 (x / hedef) → "Set bitti mi?" → T3 dinlenme → soğuma → Y1. Duraklatma, atla/geri al, arka plan, kamera ve ses kesintisi bağlı. Kayıtlar SwiftData deposuna yazılır (T3.4). **Geçici:** refleks blokları, deneme döngüsü (Faz 4) gelene kadar uygulamada kendiliğinden atlanır ve bu kullanıcıya söylenir. Görünümü farklı sonraki bloklarda görünüm ipucu `READY`'de verilir; motor her yeni sette o şablonun görünümüyle yeniden kurulur. Cihaz denemesinde bulunan iki hata (2026-11-22) bu kuralla giderildi: "Refleks" S1'de kalıyordu, "Kondisyon"da önden ve yandan şablonların görünüm kesişimi boş olduğu için kurulum bitmiyordu. Alt sekme çubuğu, O ekranları, H3 ve R ekranları sonradan geldi (T4.4, T7.1). H1 (2026-11-25): bugünün önerisi (MVP: son yapılan, ilkinde "Eskiv temeli"), Teknik, Refleks (son medyan RT), Kondisyon ve Hazır antrenmanlar bölümleri. AC-12.1/AC-12.2 (2026-11-25): sayaç ve saldırı adı `LiveText` ile ölçülerek yerleşir (12 "Sayaç ve saldırı adının boyutu"). Önceki yazı dikey ekranda taşıyordu: "10/10" ve "Sol kroşe!" genişliğe sığmıyordu. `LiveLayoutTests` en küçük ve en büyük ekranda, iki yönde ölçer; `SNAPSHOT_DIR` ile PNG yazar. S3 içeriği taslaktır (onay kapısı 2026-12-06'da kaldırıldı, 00 açık soru 1).
- Durum (2027-01-01, PR-01): E4 uygulamaya bağlandı (06 "E4", AC-6.21; 12 E6). Seansın durumu `active-session.json` dosyasında tutulur (`App/Data/SessionCheckpoint.swift`); açılışta 30 dk içinde "Antrenmana devam et" / "Bitir", sonrasında seans `aborted` kapanır. Süreli setin saati duraklamada durur. Testler: `SessionResumeTests`, `SessionMachineTests`, `ReflexSetTests`. Cihazda bakılacak: gerçek kamerayla devam, telefon kilitliyken yazma ve kapanıştan sonra Apple Sağlık kaydı.
- Durum (2027-01-01, PR-03): S1'de telefon eğimi (`DeviceTilt`, CoreMotion), R1'de nötr daire, E3 (24 FPS alt sınırı, `FrameRateCheck`) ve E5 (kayıt yazılamadı) bağlandı; Y1'de "Sağlık'a kaydedildi" (AC-12.17–AC-12.19, `SetupAndErrorFlowTests`). Cihazda bakılacak: standa hafif geriye yaslanan telefonda 10° sınırı ve E3 ölçümü. E3'ün cihaz listesi T0.2 ile kesinleşir.
- [x] T3.6 Kademeli çalışma ve tanı paneli — 02 (AC-2.6) *Durum (2026-11-24): termal `serious` → 24 fps (kamera ve sahte kamera), seans kaydına `fps24`, kullanıcıya gösterilmez, antrenman sürer; `critical` → E4 "kısa bir mola" ve duraklatma. Tanı panelinde termal durum ve düşüşler. 3B adımı H2'de yoktur (2B çalışılıyor). `DegradationTests` sahte termal durumla.*
- Durum (2026-11-22, cihaz deneme dilimi): T3.1 ve T3.2'nin çekirdeği ile T3.3 (yalnız TTS yedeği), T3.5 (S2, S1, T1, T2 ve Y1 sade hâli; eskiv hedef dairesi, balonlar, kesikli çizgiler ve ok, geometrisi `SoloEngine` `HeadGuideTracker`; eğilme çizgisi o anki omuz genişliğiyle çizilir, böylece baş çizgiyi metrik eşiği geçtiğinde geçer; kondisyon şablonlarında hedef çizgisi `TargetLineTracker`; S1 ve T1'de gösterim animasyonu, `exercises/demos/`) ve T3.6 (yalnız tanı paneli) kısımları, telefonda bir şablonu baştan sona denemek için kuruldu. Ön kamera; H2, yani yalnız 2B; kişi seçimi ve `assessSetup` motordan. Henüz yok: sahte kamera, saat eşlemesinin testi, planlı ses ve ses dosyaları, seans motoru (T3.4), telefon eğimi (CoreMotion), arka kamera, kademeli çalışma. Görevler bu kısımlar bitene kadar `[ ]` kalır. Şablonlar uygulamaya `scripts/xcode/copy-exercises.sh` ile kopyalanır; derleme kum havuzu yalnız bildirilen girdileri okuttuğu için dosyalar `scripts/xcode/exercises.xcfilelist`'te sayılır ve bir test listeyi `exercises/*.json` ile eşit tutar.

## Faz 4 — Refleks modu
- [x] T4.1 Katalog şeması ve `muay_thai.json` taslağı; southpaw aynalaması — 05 (AC-5.3, AC-5.6, AC-5.8) *Durum (2026-11-24):*
  - *Katalog: `SoloEngine/Reflex/ReflexCatalog` (katı yükleyici, `resolved(for:)`, `templateIssues`, `isUsable(release:)`); biçimi 05 "Seviye kaydı ve doğrulama"da.*
  - *Veri: `exercises/reflex/muay_thai.json` (`draft`, 6 seviye, H1 doğrulanmadığı için `high_kick` yok). Uygulama paketine kopyalanır. Saldırı anahtarları TR/EN String Catalog'da.*
  - *Doğrulama: `solo-calibrate validate` katalogları, `comboGapMs` kuralını ve antrenmanlardaki `catalogId`'yi denetler.*
  - *AC-5.8'in ekran kısmı (TestFlight'ta "taslak eşleme" ibaresi) T4.4'te gelir.*
- [x] T4.2 Deneme döngüsü, sınıflandırma, tepki süresi (ham metrik interpolasyonu), kombinasyon, aldatma, seviye önerisi — 05 (AC-5.1, AC-5.2, AC-5.4, AC-5.5) *Durum (2026-11-24): `SoloEngine/Reflex/ReflexSet` (deneme döngüsü, `classifyReflexTrial`, `ReflexSetSummary`, `ReflexLevelAdvice`, tohumlu `ReflexRandom`); motora ham eşik geçişi (`rawConfirmCrossing`), dönüş ilerlemesi ve hazır duruş süresi eklendi. Uygulama ayrıntıları 05'te. Sentetik boksörle testler: RT bir kare içinde, aynı tohum aynı set. Ses önceliği ve sonuç tonları T4.3'te.*
- [x] T4.3 Refleks geri bildirimi ve ses önceliği (konuşma–işaret çakışmaması) — 05 (AC-5.7) *Durum (2026-11-24): `ReflexSet` sonuç tonları, form uyarısı, yön ipucu, set özeti ve konuşma–işaret arbitrajı; güvenlik duraklatması `cancelCues` ile planlı işareti iptal eder. Sahte ses çıkışıyla zaman çizelgesi testi (`ReflexFeedbackTests`). Metinler TR/EN String Catalog'da; `DataKeysTests` motorun söyleyebildiği anahtarları denetler.*
- [ ] T4.4 Ekranlar R1–R3, H3; "Hızlı karma" antrenmanı ve seçim gösterimi (06) — 12 (AC-12.1, AC-12.2 R2 kısmı; AC-12.7 R2 kısmı), 06
- Durum (2026-11-24, T4.4):
  - *Refleks blokları uygulamada çalışır. Seviye ve işaret sayısı antrenman başında sabitlenir. Kayıtlar `ReflexTrial`'a setiyle yazılır.*
  - *Ekranlar: R1 (gard al, seviye, işaret sayısı, "yaklaşık" notu, taslak ibaresi), R2 (saldırı adı ekran yüksekliğinin %22'si, sonuç ikonu ve tepki süresi, sayaç, hedef balonu yok), R3 (dinlenmede set özeti ve seviye önerisi), H3 (eskiv seçimi, sonra seviye kartları).*
  - *~~İşaret sesi şimdilik TTS ile planlanır, bu yüzden tepki süresi "yaklaşık" işaretlenir.~~ Planlı ses dosyaları PR-04 ile geldi (T3.3).*
  - *AC-5.8: Release derlemesi taslak katalogla refleks bloğunu atlar.*
  - *"Hızlı karma" (06 \"Seçim\") eklendi.*
  - *Test: `ReflexFlowTests` (sahte kamerayla uçtan uca).*
  - *AC-12.1/AC-12.2'nin R2 kısmı T3.5 ile geldi (`LiveLayoutTests`). ~~R1'de başın etrafındaki nötr daire~~ (PR-03, 2027-01-01).*
- [ ] T4.5 Cihazda RT doğrulaması (ağır çekim yöntemi) — 05 (AC-5.9)

## Faz 5 — Kayıt modu (Beta)
- [ ] T5.1 Rıza, katılımcılar, kayıt paketi yazımı (video + poz + motor + uygulama akışları, PTS eşleme), depolama güvenliği — 09 (AC-9.1–AC-9.3, AC-9.7–AC-9.9)
- Durum (2026-11-25, T5.1 kısmı):
  - *Yapıldı: `SoloRecording`'de `RecordingLibrary` ve `RecordingWriter`.*
    - *Katılımcı kodu, rıza (18+ zorunlu, sürümlü), geri çekmede tüm paketlerin silinmesi.*
    - *Paket: video ses izsiz HEVC ve her karesine aynı PTS'li poz satırı; `engine.jsonl`, `app.jsonl`, `meta.json`.*
    - *Depolama: yedekten hariç, `NSFileProtectionComplete`; boş alan eşikleri; 11/12 ay saklama.*
    - *Testler AC-9.2, AC-9.3, AC-9.7 ve AC-9.9'u gerçek `AVAssetWriter` videosuyla kapsar. Koruma sınıfı simülatörde raporlanmadığı için o kısım cihazda denetlenir (AC-9.8).*
  - *Beta arayüzü (2026-11-25): Ayarlar → Geliştirici → Kayıt modu. Onaylı açma; X2 katılımcılar ve geri çekme (dışa aktarılmış dosyalar hatırlatılır); X3 rıza (18+ katılımcının kendisi işaretler); X1 liste; X4 kayıt başlatma, kırmızı KAYIT bandı ve çerçeve. Kamera kareleri Vision sonrası yazıcıya gider; motor (metrikler, rep durumu, olaylar) ve uygulama (durum, işaret, deneme, kademeli çalışma) satırları yazılır. Disk alanı API'si gizlilik bildirimine eklendi (E174.1).*
  - *Kalan: AC-9.2 UI testi (UI test hedefi yok), cihazda 10 dakikalık AC-9.3 testi ve koruma sınıfı (AC-9.8), hukuki rıza metni (09 açık soru 1).*
- [ ] T5.2 Oynatma ekranı ve notlar — 09 (AC-9.4)
- Durum (2026-11-25, T5.2): X5 `PlaybackView` (video ve aynı PTS'li iskelet, olay işaretli zaman çizelgesi, kare kare, 0,25/0,5/1× hız, işaretten işarete atlama, not ekleme ve silme, yazar rolü, etiket). X6 yeniden oynatma tablosu ve "Kopyala". X7 yalnız eklem dosyası paylaşımı. Notlar `notes.json`'da; zamanını içeren denemeye bağlanır ve her deneme etiketliyse dışa aktarımda `labels.reps` olur (testli). Not düzenleme, refleks kaydı (X4'te tür seçimi, `meta.mode: "reflex"`), refleks notlarında doğru tepki etiketi ve dışa aktarımda `reflex` alanı (03) eklendi (testli). Deneme işaretleme (2026-11-27): `marks.json`, dışa aktarımda `labels.reps[].span`, `suggest` aralıklarla çalışır. Kalan: AC-9.4 kare kare kaymanın cihazda doğrulanması, refleks kayıtlarında X6 (tepki sınıflandırma doğruluğu).
- [ ] T5.3 Yeniden oynatma ve değer taraması — 09 (AC-9.5)
- Durum (2026-11-25, T5.3 kısmı): `RecordingReplay` (kayıttaki olaylar, aynı karelerde yeniden koşu, parametre yoluyla değişiklik, eski/yeni farkı, değer taraması `Calibration.sweep` ile). AC-9.5 testli: sentetik bir kayıtta değişmemiş eşiklerle yeniden oynatma kayıttaki olayların aynısını verir. Olaylar artık yapılandırılmış JSON (`EngineEvent.jsonObject`); videonun alamadığı kare de poz satırı alır (`inVideo: false`). Kalan: X6 ekranı (parametre seçimi, iki şerit, sonuç tablosu, "Kopyala (JSON)").
- [x] T5.4 Landmark dışa aktarma; örnek dosyanın `solo-calibrate` ile okunması (CI) — 09 (AC-9.6) *Durum (2026-11-25):*
  - *`RecordingExport`: `poses.jsonl` → `LandmarkSequence` v2 `vision19` `team`, katı `meta` (03). Dosya gzip'li `.json.gz`, adı meta'daki dışa aktarım listesine yazılır; video ve görüntü girmez.*
  - *`fixtures/export-sample/slip_left.json` CI'da katı şemayla ve `solo-calibrate report` ile okunur.*
  - *Etiketler oynatma notlarıyla (T5.2) gelir; paylaşım düğmesi X7 ile birlikte (T5.2).*

## Faz 6 — HealthKit ve kalori
- [ ] T6.1 MET tablosunu Compendium 2024'ten doğrula (kodlarıyla), Keytel denklemlerini kaynağından doğrula; enerji hesabı — 08 (AC-8.1, AC-8.3, AC-8.7)
- Durum (2026-11-25, T6.1 kısmı):
  - *Yapıldı: enerji hesabı `SoloEngine/Energy` (segment zaman çizelgesi, duraklatma sayılmaz, net kcal, nabız kapsamı ve yöntem seçimi, kilo önceliği, 5'e yuvarlama); AC-8.1 ve AC-8.3 testli. `exercises/energy/met.json` Compendium 2024 kodlarıyla: kalistenik 02020 7,5 (spec'teki 8,0 2011 değeriydi), ısınma 02024 2,8, soğuma 02101 2,3. `solo-calibrate validate` enerji dosyalarını denetler.*
  - *Kalan:*
    - *dinlenme MET'i (1,5) için 2024 karşılığı bulunamadı;*
    - *Keytel katsayıları makalenin tam metniyle doğrulanmalı. `keytel.json` `verified: false` olduğu sürece nabız yöntemi kapalı, MET kullanılır. **v1.1'e ertelendi** (karar: PM, 2027-01-01);*
    - *~~AC-8.7~~ (2026-11-25): kalori yalnız Y1'de, `EnergyEstimate` ile gösterilir; `ScreenTextTests` TR ve EN'de "tahmin"/"estimate" ibaresini ekrandan okur.*
- [ ] T6.2 `SoloHealth`: izinler, `HKWorkoutSession`/`HKLiveWorkoutBuilder`, blok etkinlikleri, enerji örnekleri, iptal/silme — 08 (AC-8.2, AC-8.4–AC-8.6)
- Durum (2026-11-25, T6.2 kısmı):
  - *Yapıldı: `SoloHealth` `HealthWorkout` (blok başına etkinlik ve net enerji örneği, ana tür en uzun blok, 3 dk'dan kısa iptal atılır, kilo yoksa enerji örneği yok; AC-8.2 ve AC-8.5 sahte depoyla testli). `LiveHealthStore` (`HKWorkoutSession` ve canlı builder, builder'ın enerji toplaması kapalı, kapalı alan) derleniyor.*
  - *Uygulamaya bağlandı (2026-11-25): HealthKit yetkisi (`GymSpotSolo.entitlements`), izin metinleri TR/EN, O6 ve Ayarlar'da izin. Antrenman boyunca enerji zaman çizelgesi tutulur; blok bitince o bloğun etkinliği ve net kalorisi yazılır. Y1'de "≈ … kcal (tahmin)" ve yöntem gösterilir. İzin yoksa hiçbir akış kesilmez. Test: `HealthFlowTests` (sahte depo).*
  - *Kalan:*
    - *~~HealthKit'ten kilo okuma~~ (2026-11-25: liste açılınca son `bodyMass` okunur, 90 günden yeniyse profilden önce gelir, saklanmaz);*
    - *~~silmede "Sağlık'taki kaydı da sil?" sorusu~~ (2027-01-01, PR-02: G2 ve "Tüm verilerimi sil"; AC-8.12);*
    - *~~oturum türünün plandan seçilmesi~~ (2027-01-01, PR-02: türe göre en uzun toplam süre, AC-8.13);*
    - *cihaz testi (AC-8.4; UUID, Sağlık'tan silme ve O5 dahil) ve AC-8.6 (PR-15).*
  - *PR-02 (2027-01-01): `HKWorkout` UUID'si seansa yazılır; O5'te "Sağlık'tan al"; yaş ve cinsiyet okuma izinleri kaldırıldı (v1.1, 08 "İzinler"). Testler: `SoloHealthTests`, `HealthFlowTests` (sahte depo).*

## Faz 7 — MVP tamamlama ve pilot
- [ ] T7.1 İlk açılış O1–O7, O9; Ayarlar; dışa aktarma ve silme — 12, 10 (AC-10.3, AC-10.4, AC-10.6, AC-10.7)
- Durum (2026-11-24, T7.1):
  - *Yapıldı: ilk açılış O1–O7 ve O9 (`App/Home/OnboardingView`; sağlık yanıtları saklanmaz), alt sekme çubuğu (Antrenman · İlerleme · Ayarlar), Ayarlar (A).*
  - *Profil ayarları antrenmana uygulanır: kamera, form uyarısı sesi, sonuç tonları, yavaş tempo (`minDurationMs` × 2 ve "Daha yavaş"; 05 öntanımlısı `slow`).*
  - *Dışa aktarma `exportVersion: 1` ve silme `DataPortability`'de. Testler AC-10.3, AC-10.4 ve AC-10.7'yi kapsar.*
  - *AC-10.6 (2026-11-25): `ScreenTextTests` ekranı bir pencerede çizer ve görüntüsünü Vision'ın cihaz içi metin tanımasıyla okur (TR ve EN; ağ yok). Tıbbi uyarı O2, S2 ve Ayarlar'da görünür. Aynı test, ekranda ham anahtar görünmemesini de denetler. Bu denetim dört hata buldu (`LocalizedStringKey` içinde ara değer yanlış anahtarı arıyordu): O2 sağlık soruları ham anahtar olarak görünüyordu; Ayarlar'daki gizlilik, koşullar ve tıbbi uyarı metinleri de etkileniyordu; R2 sonucunun VoiceOver etiketi de öyle. Hepsi düzeltildi.*
  - *Henüz yok:*
    - *~~O5'te "Sağlık'tan al" ve O6'da "İzin ver"~~ (T6.2; PR-02, 2027-01-01);*
    - *gizlilik politikası ile kullanım koşullarının hukuki metni (10 açık soru 1; uygulamadakiler taslak);*
    - *tema seçimi (sistem teması izlenir).*
- [x] T7.2 İlerleme G1–G3 — 12 *Durum (2026-11-24): `App/Home/ProgressHome` (G1 Swift Charts: 8 haftalık antrenman sayısı, seviyeye göre medyan RT, isabet; G2 geçmiş, detay ve silme; G3 son 30 günde eskiv bazında temiz tekrar oranı ve en sık hatalar). Hesaplar `ProgressStats`'ta, testli. Silmede Sağlık sorusu PR-02 ile geldi (2027-01-01).*
- [x] T7.3 Gizlilik: ağ isteği testi, bağımlılık listesi, `PrivacyInfo.xcprivacy` — 10 (AC-10.1, AC-10.2, AC-10.5) *Durum (2026-11-24):*
  - *`App/Resources/PrivacyInfo.xcprivacy`: izleme yok, toplanan veri yok, `SystemBootTime` (35F9.1, `HostClock`).*
  - *`scripts/ci/check-privacy.sh` (Linux CI) gerekçe isteyen API'leri bildirime karşı tarar; uzak paket ve ağ API'si kullanılırsa kırılır.*
  - *`PrivacyTests`: bir antrenman boyunca `URLProtocol` sayacı 0, bildirim paket içinde.*
  - *AC-10.1'in "Release UI test akışları" kısmı UI test hedefi gelince (T7.4) aynı sayaçla genişletilir.*
- [ ] T7.4 TR/EN gözden geçirme, erişilebilirlik — 12 (AC-12.5, AC-12.6)
- Durum (2026-11-25, T7.4 kısmı): kural 6'nın yasaklı ifade testi tüm String Catalog'da (TR/EN, kök eşleşmesi; `ForbiddenPhraseTests`). İki metin değişti ("heart condition" → "heart problem", "Diagnostics" → "Developer panel"). Kalan: metinlerin insan gözüyle gözden geçirilmesi, VoiceOver ile O1–O7, O9 ve A akışları (AC-12.6), koyu/açık tema kontrolü.
- [ ] T7.5 TestFlight dağıtımı, pilot (hafta 0 kalibrasyon kayıtları → eşik taraması → şablon ve katalog güncellemesi) — 13, 11 (AC-11.6)
- Durum (2026-12-04, T7.5 hazırlığı): geçici simge, şifreleme beyanı, zaman damgalı derleme numarası ve `scripts/release/archive-beta.sh` (02 "Dağıtım", AC-2.7). İlk yükleme 2026-12-04: derleme 202612041938, bundle kimliği `com.gymspot.solo` (App Store Connect kaydı bu kimlikle açıldı; ad değişse de kimlik kalır). Kalan: dahili test grubuna derlemenin eklenmesi, harici test için gizlilik politikası adresi ve beta incelemesi, pilot.
- [ ] T7.6 Pilot değerlendirmesi, geri bildirim listesi, v1.0 kapsam güncellemesi — 13

## Faz 8 — v1.0
Her biri önce ilgili spec'teki "v1.0" bölümünün kesinleştirilmesini gerektirir.
- [ ] T8.1 `sequence:` hata konumu (Swift + anlık görüntü) ve teep'in yeni sürümü — 04 (AC-4.6)
- [ ] T8.2 `lead_`/`rear_` sanal noktaları — 04 (AC-4.7)
- [ ] T8.3 `low_kick` → `check` işaret eşlemesi: `exercises/reflex/muay_thai.json`'a saldırı ve tepki, TR/EN işaret metinleri — 05, 04. *(Uzlaştırma, 2027-01-01: `check` şablonu, gösterimi ve testleri T8.26'da yapıldı; kalan yalnız katalog işi.)*
- [x] T8.4 `hold` tipi (şema, `HoldTracker`, tutuş seti, T2 tutuş sayacı) ve "Tutuş hareketleri" (04): `plank`, `side_plank`, `wall_sit`, `single_leg_balance`, `guard_hold`, `superman` — 04, 06, 11, 12 (AC-4.17, AC-4.18, AC-6.15, AC-12.10). T8.24 bununla kapanır.
  - *Durum (2026-12-20):* Şema (`hold`, `during_hold`; kaynak ifade golden'ının konum iletisi korunur), `HoldTracker` ve motorda `HOLD_STARTED`/`HOLD_ENDED`, tutuş hatalarının yeniden tespiti, seans makinesinde tutuş seti (`holdTargetsMs`), T2 tutuş sayacı. Altı şablon (`draft`), sentetik vücutlar `SoloEngineTesting/Holds.swift`, gösterimler. Testler: `HoldTests` (AC-4.17, AC-4.18), `HoldSessionTests` (AC-6.15), `HoldFlowTests` (AC-12.10, sahte kamerayla uçtan uca). Gerçek kayıtla kalibrasyon (09) sonraki adımdır.
- [x] T8.10 v1.0 kondisyon şablonları: 04'teki "tanım bekliyor" satırlarının tanımları, şablon dosyaları ve testleri — 04, 06. *(Uzlaştırma, 2027-01-01: `burpee` ve `glute_bridge` T8.26'da, `superman` ve `guard_hold` T8.4'te yapıldı. `standing_rotation` v1.1'e ertelendi. Ayrı iş kalmadı.)*
- [ ] T8.5 Raunt modu — 05 (AC-5.10), 12 R4
- [ ] T8.6 Haftalık program motoru ve H4 — 06 (AC-6.6, AC-6.7)
- [x] T8.7 Postür değerlendirmesi P0–P3 (O8 ve hatırlatma T8.6 ile) — 07 "Uygulama" (AC-7.1–AC-7.5, AC-7.7), 11 şema V3, 12 (AC-12.11)
- [x] T8.30 Duruş ölçümü düzeltmesi (cihazda tamamlanmıyordu) ve ekranların sadeleştirilmesi: hareketsizlik, görünüm, eğim ve ipucu kuralları; H1 grup karoları, P0–P3 düzeni, İlerleme sırası; `draft` şablon denetimi — 07 (AC-7.8), 12 (AC-12.8, AC-12.9), 04 (AC-4.19). *Kalan: cihazda doğrulama.*
- [x] T8.31 Hareket başına kalori tahmini: `met.json` `moves` tablosu, seans hesabının buna bağlanması, H5 ve H6/H7 satırlarında 10 dakikalık tahmin — 08 (AC-8.8, AC-8.9), 12.
- [x] T8.32 Sporcu figürü: gösterimlerde çöp adam yerine kadın / erkek sporcu, profil seçimi (şema V4), O3, H1 ve Ayarlar — 04 (AC-4.20), 11 (AC-11.1), 12.
- [x] T8.33 Yeni görünüm: Bugün, Hareketler (ayrı sekme), S2, T2 düğmeleri ve İlerleme yeniden düzenlendi; renk ve yazı dili — 12 (AC-12.8, AC-12.9, AC-12.12, AC-12.13, AC-12.14), 08 (AC-8.9). *Kalan: cihazda akıcılık.*
- [x] T8.34 Çökme düzeltmesi: tema renkleri arka plandaki çizimde de çözülür (202612251348 sürümünde duruş ölçümünde çökme) — 12 (AC-12.15).
- [x] T8.35 80-90'lar renkleri; gösterimlerde yeniden çöp adam; duruş gözleminde gerçek vücut hatlı çizim — 12 (AC-12.12), 04 (AC-4.20), 07 (AC-7.9). *Kalan: cihazda doğrulama.*
- [x] T8.36 30 günlük fotoğraf videosu; seans kalorisinin kayda yazılması — 15 (AC-15.1–AC-15.7), 10, 12 (G4, Y1). *Kalan: cihazda gerçek fotoğraflarla hizalama ve yüz gizleme.*
- [x] T8.37 Dambıl ve lastik hareketleri, ekipman seçimi — 04 (AC-4.21), 06 (AC-6.18), 08, 11 (V5), 12 (karar: kullanıcı, 2026-12-26).
- [ ] T8.38 **(v1.1)** Barfiks ve asılı kalma — 04 (gerçek kayıtla ölçülebilirlik; karar: kullanıcı, 2026-12-26; v1.1'e ertelendi, karar: PM, 2027-01-01).
- [x] T8.39 "Evde Muay Thai" hazır antrenmanı (~40 dk): sesli kombinasyon çağrıları, rehberli hareket adımları ve kalorileri — 06 (AC-6.19), 04 (AC-4.22), 08 (AC-8.10), 12 (AC-12.16) (karar: kullanıcı, 2026-12-27). *T8.22'nin `crunch`, `leg_raise`, `bicycle_crunch` adımlarını da içerir; geri kalanı T8.22'de.*
- [x] T8.40 "Evde Boks" hazır antrenmanı (~44 dk): sayımlı eskivler, 4 × 3 dk kombinasyon rauntu — 06 (AC-6.20), 08 (AC-8.11) (karar: kullanıcı, 2026-12-28).
- Durum (2026-12-21, T8.7): `SoloEngine/Posture/Posture.swift` (dokuz ölçü, kalite kapısı, 3+3 sn pencere ve medyan, tekrarlanabilirlik, bantlar, bayraklar) ve `SoloEngineTesting/PostureBody` sentetik vücudu; uygulamada `App/Posture` (P0 İlerleme kartı, P1 onaylar ve eğim göstergesi, P2 kamera ve sesli yönerge, P3 sonuç, çizim ve ayrıntılar), Ayarlar'da sonuçları silme. Bantlar taslaktır. **Açık:** telefon eğimi işaretinin (ön kamera görüntüsünde dönüş yönü) cihazda doğrulanması; O8 ve 4 haftalık hatırlatma T8.6 ile.
- [ ] T8.8 StoreKit 2, kilitler, satın alma ekranı — 11 (AC-11.3–AC-11.5). Ürünler, fiyat, deneme ve Aile Paylaşımı kesin (karar: PM, 2027-01-01; 11 Bölüm 3).
- [ ] T8.9 Ürün adı, mağaza metni (07 yasaklı ifade kontrolü), gizlilik politikası, ekran görüntüleri; App Store incelemesi — 00, 10

### Dövüş destek antrenman setleri (2026-12-04)
Hepsi v1.0'dır; MVP'yi ve pilotu (T7.5, T7.6) etkilemez. Her görev önce ilgili spec bölümünün kesinleşmesini gerektirir. Onay kapısı yoktur (00 açık soru 1).
- [ ] T8.11 Sayımlı `jump_rope` şablonu (koşullu): 04 açık soru 4 (`riseFromBaseline`) kararı, sonra şablon, sentetik test, gösterim ve kayıtla ölçülebilirlik — 04 "Dövüş destek şablonları" (AC-4.11, AC-4.12). **Bağımlılık:** 04 açık soru 4, T5.2 deneme işaretleme. T8.13'ü bekletmez: `round_conditioning` 06'daki yedekle (`jumping_jack`) kurulur. *(Uzlaştırma, 2027-01-01: `knee_drive` ve `burpee` tanım, şablon, test ve gösterimleriyle T8.26'da; `plank`, `single_leg_balance`, `guard_hold` T8.4'te; rehberli `guided.jump_rope` T8.39'da yapıldı. `burpee`'nin kayıtla ölçülebilirliği T8.23'te.)*
- [x] T8.12 Devrede `roundTimer` (zil, son 10 sn) ve "aynı tur, aynı görünüm" doğrulaması; süreli kondisyon bloğunun hız birimi göstermemesi — 06 Bölüm 4 (AC-6.8'in doğrulama kısmı, AC-6.9, AC-6.12). **Bağımlılık:** yok (mevcut seans motoru ve 05 ses önceliği). *Durum (2026-12-04):*
  - *`Workout.timedRounds`; yükleyici `roundTimer`'lı devrede `durationSec` ister.*
  - *Seans motoru `SOUND round.bell` (tur başında `set.go`, sonunda `prompt.set_done` yerine) ve `round.last_ten` üretir. Zilden ve "Son on saniye"den sonraki 600 ms'de form uyarısı düşer; zille aynı anda gelen konuşma 600 ms ertelenir (testli).*
  - *`solo-calibrate validate` turdaki ortak görünümü denetler. Kural yalnız `roundTimer`'lı devrelere uygulanır, MVP devreleri karışık görünümlüdür (06 "Kapsam").*
  - *Zil `ToneOut.bell` ile sentezlenir. `round.last_ten` TR/EN.*
  - *AC-6.12: katalogda hız birimi yok (`StringCatalogTests.noTextShowsARate`); süreli set süre dolunca biter (mevcut motor).*
- [ ] T8.13 Dövüş destek setlerinin JSON dosyaları (`round_conditioning`, `core_guard`, `legs_push`, `mobility`), mobilite adım metinleri (TR/EN) ve adım gösterimleri — 06 Bölüm 4 (AC-6.8), 04 "Adım gösterimleri". `burpee` ve `jump_rope` yerine 06'daki yedekler kullanılır. **Bağımlılık:** T8.12, T8.4, T8.26 (`knee_drive`); hepsi tamam.
- [ ] T8.14 Dinlenme ekranı içeriği (sonraki raunt özeti, önceki raunda göre sayısal değişim; reklam ve teklif yok) — 06 "Dinlenme ekranı" (AC-6.10), 12. **Bağımlılık:** T8.12.
- [ ] T8.15 Haftalık program kalıplarına setlerin eklenmesi (K günü seçimi, hedef ağırlığı, raunt sayısıyla sığdırma) — 06 Bölüm 4 "Haftalık programdaki yeri" (AC-6.11). **Bağımlılık:** T8.6, T8.13.
- [ ] T8.16 Set ve hareket kilitleri — 11 Bölüm 2 (AC-11.7). **Bağımlılık:** T8.8, T8.13.
- [ ] T8.17 Ürün adı (aday "RoundSpot") için App Store ve marka taraması, `AppBrand`/`app.name` değişikliği (`PR-16`; bundle kimliği `com.gymspot.solo` sabit kalır, karar: PM, 2027-01-01); mağaza metninde dövüş destek setlerinin anlatımı — 00 açık soru 2 ve 5. **Bağımlılık:** T8.9 ile birlikte yürür.

### İşaret kanalı (2026-12-05)
- [x] T8.18 İşaret kanalı ayarı (ses ve ekran / yalnız ses / yalnız ekran), ekran işareti, ekran kanalında `t_cue` (`cueShown`), kanalın kayda ve istatistiğe ayrılması (şema V2, `exportVersion: 2`) — 05 "İşaret kanalı" (AC-5.11–AC-5.15), 11, 12 R2/A/G1. **Bağımlılık:** yok. Cihazda `displayLatencyMs` ölçümü AC-5.9 ile birlikte.
  - *Durum (2026-12-05):*
    - Motor: `CueChannel`, `ReflexSet.cueShown`, `cueDisplayEnds`; denemeler ve set özeti kanalı taşır; seviye önerisi ses ve ekran ölçümlü setleri karşılaştırmaz (AC-5.12–AC-5.14).
    - Uygulama: Ayarlar'da kanal seçimi ve arka kamera kuralı (AC-5.15); ekran kanalında görüntü yenileme sayacıyla (`CADisplayLink`) gösterim ve `t_cue`; tam ekran sarı işaret; R3 etiketi; G1'de ayrı, kesikli ekran serisi; şema V2 ve `exportVersion: 2` (AC-5.11).
    - Kalan (cihazda): ağır çekimle `displayLatencyMs` ölçümü ve ekran kanalının RT doğrulaması (AC-5.9 ile birlikte).

### Kaçış ve refleks geliştirme (2026-12-05, araştırma sonrası)
- [x] T8.19 "Çok geniş kaçış" (`too_wide`) hatası, slip şablonları sürüm 3 — 04 (AC-4.13). Eşik kayıtlarla kalibre edilir.
- [x] T8.20 "Yorgunken refleks" antrenmanı, dinç ve yorgun karşılaştırması (Y1) — 06 (AC-6.13), 12 Y1.
  - *Durum (2026-12-05):* T8.19 ve T8.20 tamam: `too_wide` slip şablonlarında (sürüm 3, anlık görüntüler yalnız sürüm alanında değişti), `yorgun_refleks.json`, `ReflexFatigueComparison` ve Y1 satırları (TR/EN). Kalan: `too_wide` eşiğinin kayıtlarla kalibrasyonu.
- [ ] T9.1 **(v1.1) Ana yön:** görsel rakip — 05 "Görsel rakip". Önce açık sorular (hazırlık hareketleri ve kesme noktaları; cihazda okunabilirlik), sonra rakip anahtar kare formatı (04'e ek), çizim ve seviye tablosu. **Bağımlılık:** T8.18 (ekran kanalı, `cueShown`), 04 "Adım gösterimleri" (figür çizimi).

### Temel vücut ağırlığı hareketleri (2026-12-06)
Onay kapısı yok (00 açık soru 1). Sıra: önce `hold` gerektirmeyen sayımlılar, sonra rehberliler, sonra `hold`'lular.
- [x] T8.21 Sayımlı temel hareketler, `hold` gerektirmeyenler: `jump_squat`, `forward_lunge`, `side_lunge`, `knee_pushup`, `pike_pushup`, `chair_dips`, `skater`, `butt_kick`. Şablon dosyaları (`draft`), gösterimleri, sentetik testleri, `howTo`/`cue` (TR/EN), H1 "Kondisyon" listesi — 04 "Temel vücut ağırlığı hareketleri" (AC-4.11, AC-4.12, AC-4.14). **Bağımlılık:** yok.
  - *Durum (2026-12-08):* sekiz şablon (`draft`, sürüm 1) ve gösterimleri; sentetik vücutlar (`Bodyweight.swift`: yana lunge, dizde ve pike şınav, dips, tek ayak); her şablon için sayım ve hata testleri (iki tohum, gürültülü), AC-4.9 hedef çizgisi testi (`jump_squat`, `forward_lunge`, `knee_pushup`), AC-4.10 gösterim testi. Uygulama şablonları paketten kendiliğinden listeler (H1 "Kondisyon"). Kalan: kayıtlarla kalibrasyon (`calibrated`).
- [ ] T8.22 Kalan rehberli hareket adımları: `calf_raise`, `glute_bridge`, `situp`, `superman`, `mountain_climber` için `guided.<id>` metinleri (TR/EN), adım gösterimleri ve MET satırları; tek hareket listesinden rehberli antrenman — 04 (AC-4.14), 06 "Rehberli hareket adımı" (AC-6.14), 08 (AC-8.10). **Bağımlılık:** yok.
  - *Uzlaştırma (2027-01-01):* `guided.crunch`, `guided.leg_raise`, `guided.bicycle_crunch` ve `guided.not_counted` T8.39'da yapıldı. `glute_bridge`, `situp`, `mountain_climber` (T8.26) ve `superman` (T8.4) için sayımlı taslak şablon ve gösterim vardır; eksik olan yalnız rehberli adımdır, gösterimi şablonunkinden türetilebilir (`guided.crunch` gibi). Sıfırdan gösterim yalnız `calf_raise` için gerekir.
- [ ] T8.23 "Önce rehberli" şablonların (`ExerciseCatalog.trial`, `burpee` dahil) kayıt modunda ölçülebilirlik denemesi; ölçütü sağlayanların sayımlı sürüme geçişi — 04 (AC-4.11). **Bağımlılık:** T5.2 deneme işaretleme, pilot kayıtları. *(Uzlaştırma, 2027-01-01: `draft` şablonlar T8.4 ve T8.26'da yapıldı.)*
- [x] T8.24 `hold`'lu temel hareketler: `wall_sit`, `side_plank` — 04. **Bağımlılık:** T8.4. *(T8.4 ile kapandı, 2026-12-20.)*
- [x] T8.28 Kullanıcı antrenmanları: `Workout` yazıcısı, oluşturucu kuralları (SoloEngine), şema V3 `CustomWorkout`, H5 seçim kipi, H6, H8 — 06 Bölüm 5, 11, 12 (AC-6.16, AC-12.11)
- [x] T8.29 VKİ sihirbazı: `WorkoutWizard` ve `exercises/programs/wizard.json`, H7 — 06 Bölüm 5 (AC-6.17). **Bağımlılık:** T8.28.
- Durum (2026-12-21, T8.28 ve T8.29): `SoloEngine/Session/UserWorkout.swift` (sınırlar, blok kuralları, tahmini süre, `Workout.json()` yazıcısı) ve `WorkoutWizard.swift` (VKİ, darbe, hacim, yuvalar, süreye sığdırma, SplitMix64 tohumu); kurallar `exercises/programs/wizard.json` (`solo-calibrate validate` denetler). Uygulamada şema V3 (`CustomWorkout`, `PostureAssessment`), dışa aktarma `exportVersion: 3`, H5 seçim kipi, H6, H7, H8 (`App/Home/UserWorkouts.swift`), düşük darbeli ısınma adımı `warmup.march` ve gösterimi. İleri seviyenin dinlenmesi 15 sn'dir (dinlenme adımı 15 sn).
- [x] T8.26 Ek hareketler: `teep`, `knee_strike`, `check`, `sumo_squat`, `curtsy_lunge`, `split_squat`, `good_morning`, `glute_bridge`, `donkey_kick`, `incline_pushup`, `decline_pushup`, `crunch`, `situp`, `leg_raise`, `mountain_climber`, `knee_drive`, `tuck_jump`, `burpee`. Şablon dosyaları (`draft`), sentetik vücutlar, gösterimler, testler, `ExerciseCatalog.trial` — 04 "Ek hareketler" (AC-4.10, AC-4.15, AC-4.16). **Bağımlılık:** yok.
  - *Durum (2026-12-20):* 18 şablon (`draft`) ve gösterimleri; sentetik vücutlar `SoloEngineTesting/MoreMoves.swift` (sıçrama, sumo, çapraz lunge, kalça menteşesi, köprü, dört ayak, eğimli şınav, mekik, bacak kaldırma, mountain climber, burpee) ve `OneLegParams`'a dışa açılma ile gard. `MoreMovesTemplateTests` (AC-4.15). Uygulamada `ExerciseCatalog.strikeIds`/`techniqueIds`/`trial`, gruplar, H1 "Vuruş ve blok" sırası; `HomeLayoutTests` (AC-4.16). Test sırasında düzeltilen spec: check'in kaval açısı argüman sırası, `donkey_kick`/`mountain_climber` hatasız ve yakın taraftan hazır duruş, `knee_drive` hedefi, `crunch` bölgeleri.
- [x] T8.27 Arayüz: H1 "Vuruş ve blok" sırası, grup başına 4 karo ve "Tümü (N)", "ölçüm denemede" etiketi, H5 hareket kütüphanesi (arama, grup ve görünüm süzgeci); TR/EN metinler — 12 (AC-12.8, AC-12.9). **Bağımlılık:** T8.26.
  - *Durum (2026-12-20):* `App/Home/MoveLibrary.swift` (H5: `LibraryGroup`, `MoveLibraryFilter` ile Türkçe harf ve büyük/küçük harf duyarsız arama, grup çipleri, görünüm süzgeci, `MoveRow`). H1'de grup başına 4 karo (`ExerciseCatalog.tilesPerGroup`), "Tümü (N)" ve "Tüm hareketler"; "ölçüm denemede" etiketi kartta, satırda ve VoiceOver cümlesinde. `MoveLibraryTests` (AC-12.9).

### Görsel dil (2026-12-08)
- [x] T8.25 Modern görsel dil: tek vurgu rengi, kartlar, H1 kart düzeni (bugün, eskiv kartlarında gösterim figürü, refleks kartında son RT, gruplu kondisyon karoları, hazır antrenman kartları), G1 sayı kartları — 12 "Görsel dil" (AC-12.8). *Durum (2026-12-08):* `App/Design/Theme.swift`; `ExerciseCatalog.Group` (04 tablolarının grupları); `HomeLayoutTests` (gruplar, TR/EN metinler). Tam sayfanın metin tanıma testi CI simülatöründe kararsız çıktığı için eklenmedi. Antrenman ekranları değişmedi.

### Hareket Stüdyosu (2026-12-09)
Yeni hareketin taslağı telefonda, kayıttan üretilir (09 "Hareket Stüdyosu"). Yalnız Beta.
- [x] T9.2 Motor: öneri hesabının `SoloEngine`'e taşınması (`solo-calibrate suggest` değişmeden), aday metrikler, metrik seçimi, taslak şablon üretimi, taslak kimliği — 09 (AC-9.10, AC-9.11), 03 (AC-3.8 yeşil kalır). **Bağımlılık:** yok.
  - *Durum (2026-12-09):* `SoloEngine/Calibration/Suggest.swift` (öneri hesabı; rapor ve komut `SoloCalibrateKit`'te kaldı, AC-3.8 testleri değişmeden yeşil) ve `Studio.swift` (adaylar, seçim, taslak, kimlik, kayıt yer tutucusu). `StudioTests`: yandan squat ve şınav, önden yana lunge ve jumping jack (iki tohum + başka tohumla sayım %100), az deneme, işaretsiz dizi, hareketsiz dizi, yer tutucunun hiç saymaması, kimlik kuralı.
- [x] T9.3 Uygulama: X8 ve X9, kayıt yer tutucusuyla kayıt, `Studio/` depolama, "Taslak oluştur", "Dene", "Paylaş", "Sil"; TR/EN metinler — 09 (AC-9.12), 12. **Bağımlılık:** T9.2, T5.2 deneme işaretleme.
  - *Durum (2026-12-09):* `SoloRecording/StudioStore.swift` (tanım, taslak, kayıtlar, işaret sayısı, paylaşım dosyaları; kayıt kitaplığıyla aynı koruma) ve `App/Recording/StudioViews.swift` (X8, X9; kayıt modu ekranından açılır). Kayıt başlatma `RecordingFeature.technique`'e taşındı (X4 ve stüdyo aynı yoldan kaydeder). `StudioStoreTests`: sentetik squat kaydı → işaretler → taslak (sayım %100) → paylaşım (yalnız `.json` ve `.json.gz`) → silme (kayıtlar kalır). `StudioTextsTests`: taslaklar katalogda yok, aday ve uyarı adları TR/EN. Kalan: cihazda gerçek kayıtla deneme.
- [x] T9.4 Motor: gösterimin kayıttan çıkarılması (aday sırası, pencere, eksik nokta, yan görünümde tek çizgi, örnekleme, dikiş, koordinat, kontrol), poz düzenleme (yayılım, ikiz eklem, hız), `DemoGenerator.recorded` istisnası — 09 "Gösterim" (AC-9.13, AC-9.14), 04 (AC-4.10). **Bağımlılık:** T9.2.
  - *Durum (2026-12-20):* `SoloEngine/Calibration/StudioDemo.swift` (aday sırası, pencere, eksik nokta doldurma, yan görünümde uzak taraf yakın taraftan okunur, örnekleme, dikiş, yumuşatma, kutu, kontrol; `move`, `withFrameMs`, `DemoEditor` geri alma). `DemoGenerator.recorded` (şimdilik boş) ve `DemoTests` istisnası. `StudioDemoTests`: yandan squat ve önden jumping jack gösterimi (sayım, kutu, dikiş, tek çizgi), tipik deneme önce, eksik eklemli denemenin atlanması, kısa boşluğun doldurulması, adaysız hata; yayılım, ikiz eklem, hız sınırı, geri alma.
- [x] T9.5 Uygulama: X9'da gösterim bölümü, X10 poz düzenleyici, gösterimin `Studio/`'da saklanması ve paylaşıma girmesi, "Dene"de gösterim; TR/EN metinler — 09 (AC-9.14), 12. **Bağımlılık:** T9.4, T9.3.
  - *Durum (2026-12-20):* `StudioStore` gösterimi `Studio/<kimlik>.demo.json` olarak saklar, siler ve paylaşıma ekler. `App/Recording/StudioDemoViews.swift`: X9 gösterim bölümü (önizleme, çıkar, sayım durumu) ve X10 (sürüklenebilir eklemler, zaman çubuğu, oynat, yayılım, hız, geri al, yeniden çıkar, kaydet; ön kameradaki gibi aynalı). "Dene" taslağın gösterimini `TrainingModel.extraDemos` ile S1 ve T1'de oynatır. `StudioStoreTests`: gerçek kayıt yolundan gösterim çıkarma, kaydetme, düzenleme, paylaşım (`.json`, `.demo.json`, `.json.gz`), silme. Kalan: cihazda gerçek kayıtla deneme.

## v1.1'e ertelenenler (karar: PM, 2027-01-01)
- Nabız tabanlı kalori: `keytel.json` katsayılarının doğrulanması (T6.1 kalanı); v1.0 yalnız MET — 08
- `standing_rotation` şablonu ve metriği (T8.10'dan) — 04, 06 açık soru 2
- T8.38 barfiks ve asılı kalma — 04
- T9.1 görsel rakip — 05
- Apple Watch uygulaması: canlı nabız (antrenman yansıtma) ve bilekte titreşimli işaret — 08
- iCloud eşitlemesi (CloudKit) — 10

## Sonrası (sıra belirlenmedi)
- Kickboks ve boks spor paketleri (şablonlar, kataloglar, programlar) — 00, 11
- Hocanın sesiyle işaret paketi — 05
- Görsel işaret modu — 05
- Uzaktan şablon güncellemesi (imzalı paket; 00 kural 2 değişikliği gerektirir) — 10

## Claude Code'a görev verme şablonu
> "specs/<NN-…>.md içindeki <AC-x.y> kabul kriterlerini karşılayan <Tx.y> görevini yap. Önce testleri yaz, sonra uygula. Kaynak golden testleri yeşil kalmalı. Spec dışı davranış ekleme; eksik veya çelişen nokta varsa dur ve belirt."

## Açık sorular
1. Faz sırası: kayıt modu (Faz 5) refleks modundan (Faz 4) önce mi gelmeli? Pilot hafta 0'daki kalibrasyon kayıtları için kayıt modu gerekir, ama refleks kayıtları için refleks modu da gerekir. Öneri: T5.1–T5.2'yi teknik modundan hemen sonra (Faz 3'ten sonra) yapıp eskiv kalibrasyonunu erken başlatmak; refleks kayıtları Faz 4'ten sonra.
2. Mac erişimi: Faz 3'ten itibaren görevler Xcode ve gerçek cihaz ister; Claude Code bulut oturumunda yalnız `SoloEngine` (Linux) görevleri tam yapılabilir. Diğer görevlerin yerel Mac'te Claude Code ile yürütülmesi planlanmalı.
