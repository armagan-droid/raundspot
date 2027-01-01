# 06 — Seans Motoru, Kondisyon ve Haftalık Program

Saf Swift, `SoloEngine/Session` ve `SoloEngine/Planner`. ref 03'teki program motorunun **bireysel** karşılığı: istasyon, devir, QR, tenant kavramları yoktur.

## Bölüm 1 — Seans motoru (MVP)
### Veri
```swift
Workout { id, name: Localized, sport: "muay_thai" | "boxing", blocks: [Block], estimatedMinutes }
Block =
  | warmup(steps: [GuidedStep])                     // kamerasız, sesli zamanlayıcı; kamerayla sayım yok
  | technique(exerciseId, sets, reps, restSec, mode: strict|lenient)  // tempo: Profile.techniqueTempo (05)
  | reflex(catalogId, level, cues: Int?, restSec)   // 05
  | conditioning(exerciseId, sets, reps?, durationSec?, restSec, mode)
  | round(catalogId, level, rounds, roundSec, restSec)  // v1.0, 05 "Raunt modu"
  | guided(steps: [GuidedStep])                     // mobilite / soğuma, kamerasız
GuidedStep { textKey, durationSec, audioKey? }
```
- Hazır antrenmanlar (MVP) veridir: `exercises/workouts/*.json`. Haftalık program (v1.0) bunları ve blok kalıplarını kullanır.
- Her blok, şablonun sürümünü seans başında sabitler ve kayda yazar (ref 03 ilkesi).

### Durumlar
```
IDLE → SETUP → WARMUP → READY → COUNTDOWN → ACTIVE ⇄ CONFIRM → (REST → READY) | BLOCK_DONE
BLOCK_DONE → READY (sonraki blok) | COOLDOWN → SESSION_DONE
```
- `SETUP`: seansın **ilk bloğundan önce**, bir kez: tıbbi uyarı ve alan onayı (12 S2), ardından antrenmanda en az bir kameralı blok varsa kamera kurulumu (12 S1). Isınma dahil hiçbir blok bundan önce başlamaz (00 kural 7). Yalnız kamerasız bloklardan oluşan antrenmanda (ör. rehberli mobilite) S1 atlanır, S2 atlanmaz. Seans sırasında takip kaybından sonra (ref 03 kural 10) yalnız S1 kontrolleri yeniden sağlanır; alan onayı yeniden istenmez.
- `WARMUP`: ısınma adımları sesli; `SKIP_WARMUP` ile atlanabilir, atlanınca bir kez "Isınmadan başlamak sakatlık riskini artırır" (`safety.warmup_skipped`) gösterilir ve seans kaydına `warmupSkipped = true` yazılır.
- `ACTIVE`: bloğun türüne göre teknik/kondisyon seti (ref 03 kural 3–5) ya da refleks seti (05 deneme döngüsü).
- `CONFIRM`: hareketsizlik (ref 03 kural 5: 10/20 sn) yalnız teknik ve kondisyon setlerinde; refleks setinde kullanılmaz (deneme döngüsünün kendi "Hazırlık" uyarısı vardır).
- `PAUSED`, `ABORTED`: ref 03'teki gibi; ayrıca uygulama arka plana geçince, telefon araması gelince ya da kamera kesilince (`AVCaptureSession` kesinti bildirimi) otomatik `PAUSED`; öne gelince elle "Devam".
- Terminal: `SESSION_DONE`, `ABORTED`.

### Geçiş kuralları
ref 03'ün şu kuralları aynen geçerlidir: 2 (geri sayım), 3 (sayaç; strict/lenient), 4 (set sonu), 5 (hareketsizlik, yalnız teknik/kondisyon), 6 (dinlenme), 10 (takip kaybı, 5 sn), 11 (güvenlik duraklatması), 12 (iptal), 15 (geçersiz girdi). Kaldırılanlar: 1'in yürütücü kısmı, 7'nin `TRANSFER`'i, 8, 9'un `TRANSFER` kısmı, 13, 14 (elle kayıt yok: kamera yoksa uygulama zaten antrenman başlatmaz).
Eklenenler:
- **E1 Refleks bloğu:** `ACTIVE`'de 05 deneme döngüsü yürür; set, işaret sayısı kadar `REFLEX_ATTEMPT_DONE` gelince biter (`END_SET` ile erken bitirilebilir). Set özeti 05.
- **E2 Ses kesintisi:** başka uygulama ses oturumunu alırsa (ör. sesli mesaj) refleks seti `PAUSED` olur; teknik setinde yalnız uyarılar susar.
- **E3 Antrenman sonu:** son bloktan sonra `COOLDOWN` (guided adımlar, atlanabilir), sonra `SESSION_DONE`; HealthKit kaydı (08) ve özet.
- **E4 Kaldığı yerden devam:** durum `serialize/deserialize` edilir (ref AC-3.5). Uygulama kapanırsa 30 dk içinde açıldığında "Antrenmana devam et" önerilir; sonra seans `ABORTED` olarak kapanır. Uygulama kısmı (PR-01, 2027-01-01):
  - **Kayıt noktası:** alan onayından sonra her durum geçişinde, her denemeden sonra ve uygulama arka plana geçince tek dosyaya yazılır (`active-session.json`, 10 "Güvenlik"). İçinde makine durumu, çözülmüş antrenman, şablon sürümleri, refleks seviyesi ve henüz depoya bağlanmamış kayıtlar vardır. Seans bitince ya da iptal edilince dosya silinir. S2 onayından önce kapanan seans için devam önerilmez.
  - **Süre duvar saatiyle ölçülür:** motorun host saati telefon uyurken durur ve yeniden başlatmada sıfırlanır. Açılışta durumun zamanları `savedAt` ile bugünkü host saatine taşınır.
  - **Devam:** seans `PAUSED` açılır; kullanıcı telefonu yerleştirip elle "Devam" der. Sayılan tekrarlar ve refleks denemeleri korunur, set kaldığı sayıdan sürer. Süreli setin saati duraklamada ve ardından gelen geri sayımda işlemez (her duraklama için geçerlidir).
  - **Kapanış:** "Bitir" ya da 30 dk'nın dolması seansı `ABORTED` yapar; bitiş zamanı kayıt noktasının zamanıdır.
  - Şablon sürümü değiştiyse (uygulama güncellendi) ya da dosya okunamıyorsa devam önerilmez.

### Girdiler ve komutlar (bu projenin eklemeleri)
ref 03 girdilerine (motor olayları, `USER_ACTION`, `TICK`) eklenenler. Devir ve elle kayıt girdileri yoktur.
- `USER_ACTION`: ref 03'tekiler (`START`, `READY`, `PAUSE`, `RESUME`, `END_SET`, `CONTINUE_SET`, `SKIP_BLOCK`, `UNDO_SKIP`, `ABORT`), ek olarak `CONFIRM_SPACE` (S2 "Alan güvenli" dokunuşu) ve `SKIP_WARMUP`. Soğuma `SKIP_BLOCK` ile atlanır.
- `SETUP_READY`: S1 kurulumu hazır (uygulama `assessSetup` 1,5 sn kesintisiz hazır kalınca verir, 12). `SETUP`'ta alan onayından önce gelirse yok sayılır. Takip kaybıyla duraklamadan sonra S1 kontrolleri yeniden sağlanınca da gelir; bu durumda `TRACKING_RESTORED` gibi işlenir.
- `INTERRUPTED { kind: background | call | camera }`: otomatik `PAUSED` (E4 ile aynı kurallar, elle "Devam").
- `AUDIO_INTERRUPTED`, `AUDIO_RESUMED`: E2.
- `REFLEX_ATTEMPT_DONE`: refleks deneme döngüsü (05, ayrı makine, Faz 4) bir denemenin sonucunu verdi. Seans motoru refleks setinde yalnız deneme sayar ve kayıt komutunu döngünün kendisi üretir.
- `RESTORED { now }`: E4, serileştirilmiş durumdan açılış.
- Komutlar: `SPEAK { key }`, `SHOW { key }`, `PERSIST { record }`. Anahtarlar String Catalog anahtarıdır (00 kural 8). Uyarı anahtarı `cue.<exerciseId>.<faultId>` ve metni şablonun `cue` alanından gelir.
- Kayıtlar: `session` (`active` / `done` / `aborted`, `warmupSkipped`), `block` (`done` / `partial` / `skipped`, `exerciseVersion`), `set` (`validReps`, `faultyReps`, `target`, `belowTarget`, `mode`), `rep` (`outcome`, `faults`, `durationMs`, `counted`). Kimlikler enjekte edilen üreticiden gelir (ref 03).
- Kamerasız bloklar (`warmup`, `guided`) `WARMUP` ya da `COOLDOWN` durumunda adım adım yürür: her adımın başında `SPEAK { textKey }`, süre `TICK` ile ilerler. Son blok `guided` ise `COOLDOWN` olur, aradaki `guided` bloklar da aynı durumda yürür.
- S1 (`SETUP`) ilk kameralı bloğun şablonuyla denetlenir. Bu blok refleks ise kontrol, seviyenin kabul ettiği eskiv şablonlarıyla yapılır (12 "Birden çok şablon"). Görünümü farklı sonraki bloklarda (ör. önden jumping jack'ten sonra yandan squat), `READY`'de o şablonun görünüm ipucu (`turn_side`, `face_camera`) gösterilir ve söylenir. Bütün antrenmanın şablonlarını birlikte denetlemek yanlıştır: önden ve yandan şablonların görünüm kesişimi boştur ve kurulum hiç tamamlanmaz (cihaz denemesinde bulundu, 2026-11-22).
- Sabitler: geri sayım 3 sn, hareketsizlik 10 / 20 sn, takip kaybı 5 sn, devam önerisi 30 dk (ref 03, E4).

### Hazır antrenman dosyası (`exercises/workouts/<id>.json`)
```json
{ "formatVersion": 1, "id": "eskiv_temeli", "name": { "tr": "…", "en": "…" }, "sport": "muay_thai", "estimatedMinutes": 15,
  "blocks": [
    { "type": "warmup", "steps": [ { "textKey": "warmup.jog", "durationSec": 60 } ] },
    { "type": "technique", "exerciseId": "slip_left", "sets": 2, "reps": 8, "restSec": 45, "mode": "lenient" },
    { "type": "reflex", "catalogId": "muay_thai", "level": 1, "cues": 15, "restSec": 60 },
    { "type": "conditioning", "exerciseId": "squat", "sets": 3, "reps": 12, "restSec": 60, "mode": "lenient" },
    { "type": "circuit", "rounds": 3, "restSec": 60,
      "blocks": [ { "type": "conditioning", "exerciseId": "jumping_jack", "reps": 20 }, { "type": "conditioning", "exerciseId": "squat", "reps": 12 } ] },
    { "type": "guided", "steps": [ … ] } ] }
```
- `level` bir tam sayı ya da `"chosen"`: kullanıcı seviyeyi antrenman başında seçer (H3). `conditioning` bloğu `reps` ya da `durationSec`'ten tam olarak birini taşır. `mode` öntanımlı `lenient`.
- `technique` ve `conditioning` bloklarının `exerciseId`'si `exercises/` altında bir şablon olmalıdır (AC-6.5, `solo-calibrate validate`). `reflex` bloğunun `catalogId`'si `exercises/reflex/` altında bir katalog olmalıdır (`solo-calibrate validate`, 05).
- `reflex` bloğu `sets` taşıyabilir (öntanımlı 1); `cues` yoksa seviyenin işaret sayısı geçerlidir (05, öntanımlı 20).
- **Devre** (`circuit`, 2026-11-24): iç bloklar sırayla, her biri bir set olarak yürür; bu `rounds` kez tekrarlanır. Devreler arasında `restSec` dinlenme olur (son devreden sonra olmaz). Hareketler arasında dinlenme yoktur: sıradaki set `READY`'de başlar, görünümü farklıysa görünüm ipucuyla birlikte (S1 kuralı yukarıda). İç bloklar yalnız `conditioning`'dir ve `sets` ile `restSec` taşımaz (`reps` ya da `durationSec`, isteğe bağlı `mode`). Yükleyici devreyi düz bloklara açar: devre r, hareket i → `sets: 1`, `restSec: 0` olan bir `conditioning` bloğu. Devreler arası dinlenme, turun son hareketinin bloğuna "bloktan sonra dinlenme" (`restAfterBlock`) olarak yazılır. Makine bir bloğun son seti bitip sıradaki kameralı bloğa geçerken bu süre kadar `REST`'e girer. Bloklar arasında başka dinlenme yoktur; `restSec` yalnız aynı bloğun setleri arasındadır. Kayıtlarda her hareket ayrı bir bloktur (`kind: conditioning`, 11).
- **Seçim** (T4.4, 2026-11-24): bir `technique` bloğu `exerciseId` yerine `"choose": { "from": ["slip_left", …], "count": 2 }` taşıyabilir. Kullanıcı antrenman başında (H3, 12) `from` listesinden tam `count` eskiv seçer. Yükleyici seçimi bloklardan ayrı tutar (`Workout.choices`: konum, liste, adet, set, tekrar, dinlenme, mod). Seçim yapılınca seçilenler o konuma, seçiliş sırasıyla teknik bloklar olarak girer; `restAfterBlock` indeksleri buna göre kayar. Seans motoru yalnız çözülmüş bloklarla çalışır; çözülmemiş seçim atlanır. Kurallar: `count` ≥ 1 ve `from` uzunluğunu aşmaz; `from` tekrarsızdır ve her öğesi `exercises/` altında bir şablondur (`solo-calibrate validate`).
- "Hızlı karma" bu biçimle yazılır: teknik (seçilen 2 eskiv, 2×8, 45 sn) → refleks (seviye seçilir, 2 set, 60 sn) → kondisyon devresi ×2 → soğuma. `reverse_lunge` 20 tekrar = her bacak 10.
- **Dinç ve yorgun karşılaştırması (2026-12-05):** bir seansta ilk kondisyon bloğundan önce ve son kondisyon bloğundan sonra refleks seti varsa, antrenman sonu (12 Y1) iki tarafı karşılaştırır. Dinç taraf, ilk kondisyon bloğundan önceki refleks setlerinin denemeleridir; yorgun taraf, son kondisyon bloğundan sonrakilerdir. Biçim yalnız sayıdır ve yorum içermez: her taraf için isabet (x/n) ve medyan RT, sonra yorgun − dinç farkı (isabet puanı ve ms). Örnek: "Dinç: 14/15, 380 ms · Yorgun: 11/15, 450 ms (−20 puan, +70 ms)". Bir tarafta RT'li deneme yoksa o tarafın RT'si "—" yazılır. Bir seansta işaret kanalı değişmez; iki taraf aynı ölçümdür (05 "İşaret kanalı"). Kayıt formatı değişmez, karşılaştırma kayıtlardan hesaplanır. Dosya formatına alan eklenmez; kural blok sırasından çıkar. "Hızlı karma"da refleks kondisyondan önce olduğu için karşılaştırma yoktur.
- Ref 03 kural 5'teki "`CONTINUE_SET` → sayaç sıfırlanır" ifadesi, bu projede **hareketsizlik sayacı** olarak okunur. Tekrar sayacı korunur, çünkü sıfırlamak yapılan tekrarları silerdi.

### MVP hazır antrenmanları (taslak)
| Antrenman | Süre | Bloklar |
|---|---|---|
| Eskiv temeli | ~15 dk | Isınma (3 dk) → teknik `slip_left` 2×8, `slip_right` 2×8, `duck` 2×8, `bob_weave_left/right` 1×6 → refleks seviye 1 (15) → soğuma (2 dk) |
| Refleks | ~11 dk | Isınma (3 dk) → refleks seçilen seviye ×3 set (60 sn dinlenme) → soğuma |
| Kondisyon | ~15 dk | Isınma → devre ×3: `jumping_jack` 20, `squat` 12, `pushup` 8, `reverse_lunge` 10 (her bacak), 60 sn dinlenme → soğuma |
| Yorgunken refleks (2026-12-05) | ~16 dk | Isınma → refleks seçilen seviye, 1 set (15 işaret, "dinç") → kondisyon devresi ×2: `jumping_jack` 30, `squat` 15, `pushup` 10; 30 sn dinlenme → refleks aynı seviye, 1 set (15 işaret, "yorgun") → soğuma |
| Hızlı karma | ~20 dk | Isınma → teknik (seçilen 2 eskiv) → refleks seviye seçimi ×2 → kondisyon devresi ×2 → soğuma |

## Bölüm 2 — Kuvvet ve kondisyon içeriği
Muay Thai'nin yoğun kullandığı kas grupları ve kameranın izleyebildiği hareketler. "İzlenir" = şablonla sayılır ve form denetlenir; "rehberli" = kamerasız, sesli zamanlayıcıyla.

| Kas grubu / beceri | Muay Thai'deki rolü | İzlenen hareketler | Rehberli | Sürüm |
|---|---|---|---|---|
| Kalça ve kalça bükücüler | Diz, tekme, teep | `squat`, `reverse_lunge`; `knee_strike` serisi | Kalça açıcı esneme | MVP; diz v1.0 |
| Arka bacak (kalça arkası, arka uyluk, baldır) | Tekme gücü, sıçrayış, lean back'te ağırlık | `reverse_lunge`; `glute_bridge` (yan) | Arka uyluk esnemesi | MVP; köprü v1.0 |
| Gövde dönmesi | Yumruk ve tekmenin kalçadan gelmesi | `standing_rotation` (önden: omuz açıklığı değişimi, yeni metrik gerekir) | Dönüşlü lunge (rehberli) | rehberli v1.0; `standing_rotation` v1.1 |
| Gövde dengesi (core) | Clinch, darbe alma | `plank` (hold) | Ölü böcek (rehberli) | v1.0 |
| Omuz dayanıklılığı | Gardı raunt boyunca tutmak | `pushup`; `guard_hold` (hold, gard tutma) | Omuz çevirme | MVP; gard v1.0 |
| Boyun ve üst sırt | Clinch, darbe alma | `superman` (yan, hold) | Boyun izometrik (yalnız rehberli, yavaş, uyarılı) | v1.0 |
| Tek ayak denge | Teep, check, diz | `single_leg_balance` (hold, önden) | — | v1.0 |
| Dayanıklılık / kondisyon | Raunt temposu | `jumping_jack`; `burpee`, `jump_rope` | — | MVP; diğerleri v1.0 |
| Mobilite | Yüksek tekme, lean back, bob & weave | — | Kalça, ayak bileği, göğüs omurgası, omuz rutinleri | MVP (rehberli) |

- `guard_hold`, `glute_bridge`, `superman` ve `burpee` tanımları 04'te ve şablonları `exercises/` altındadır (T8.4, T8.26). "Ölçüm denemede" olanlar (`glute_bridge`, `superman`, `burpee`) AC-4.11 sağlanmadan setlere şablon olarak girmez. `standing_rotation` v1.1'e ertelendi (karar: PM, 2027-01-01); v1.0 program kalıplarına girmez.
- **Boyun:** boyun egzersizleri kamerayla izlenmez ve yalnız izometrik (direnç hareketsiz) olarak, "ağrı varsa yapma" uyarısıyla rehberli verilir. Köprü (wrestler's bridge) gibi boyuna yük bindiren hareketler yoktur.
- Isınma ve soğuma içeriği taslaktır ve pilot geri bildirimiyle güncellenir; MVP taslağı: yerinde hafif sıçrama, kol çevirme, kalça çevirme, gölge hareketi (1 dk), dinamik esneme.

## Bölüm 3 — Haftalık program motoru (v1.0)
Saf, deterministik fonksiyon: `plan(profile, preferences, history, posture?, seed) → WeekPlan`.

### Girdi
| Alan | Değerler |
|---|---|
| Seviye | `beginner` (0–1 yıl), `intermediate` (1–3 yıl), `advanced` (3+ yıl) |
| Hedef | `defense` (eskiv ve refleks), `conditioning`, `balanced` |
| Haftalık gün | 2–5 |
| Seans süresi | 15, 20, 30, 45 dk |
| Uygun günler | Hafta günleri kümesi (opsiyonel) |
| Gard yönü | orthodox / southpaw |
| Postür bulguları | 07'deki bayraklar (opsiyonel) |
| Geçmiş | son 4 haftanın tamamlanan seansları, refleks seviyesi ve isabeti |

### Çıktı
```swift
WeekPlan { weekIndex, days: [PlanDay] }
PlanDay { weekday, kind: technique|conditioning|mobility|rest, workout: Workout }
```

### Kurallar
1. **Dağılım** (gün sayısı → T teknik+refleks, K kondisyon, M mobilite):

| Gün | `defense` | `balanced` | `conditioning` |
|---|---|---|---|
| 2 | T, T | T, K | K, T |
| 3 | T, T, K | T, K, T | K, T, K |
| 4 | T, T, K, M | T, K, T, M | K, T, K, M |
| 5 | T, T, K, T, M | T, K, T, K, M | K, T, K, T, M |
Teknik günlerinin hepsinde refleks bloğu vardır; kondisyon günleri 5–10 dk teknik bloğuyla başlayabilir (yorgunken teknik bozulmasın diye bu teknik bloğu kondisyondan önce gelir); kondisyon günlerinde refleks bloğu yoktur.
2. **Ardışıklık:** iki kondisyon günü ardışık gelmez; uygun günler buna izin vermiyorsa ikincisi mobiliteye çevrilir.
3. **Süreye sığdırma:** her gün kalıbı blokların tahmini süreleriyle seans süresine sığdırılır; sığmayan blok önce set sayısı azaltılarak, sonra bloğu çıkararak kırpılır. Isınma hiçbir zaman çıkarılmaz (en az 3 dk).
4. **İlerleme (4 haftalık döngü):** 1.–3. haftada hacim (set × tekrar) her hafta en fazla %10 artar; 4. hafta hafif (hacim %60). Refleks seviyesi, 05 "Seviye önerisi"ne göre kullanıcı kabul ederse yükselir; program kendiliğinden seviye değiştirmez.
5. **Kaçırılan gün:** plan sabit takvim değil sıradır: kaçırılan gün bir sonraki uygun güne kayar; aynı gün iki antrenman önerilmez.
6. **Postür etkisi:** 07 bayrakları mobilite ve kondisyon bloklarında hareket seçimini değiştirir (ör. "baş önde" → göğüs omurgası mobilitesi + `superman`), içerik tablosu 07'dedir. Postür bayrağı programdan bir hareket çıkarmaz, yalnız ekler veya öne alır.
7. **Tekrarlanabilirlik:** aynı girdi + aynı tohum → aynı plan (test). Tohum hafta başında üretilir ve planla saklanır.
8. Program kalıpları veridir: `exercises/programs/muay_thai.json` (gün kalıpları, blok havuzları, ilerleme parametreleri).
9. **Dövüş destek setleri (2026-12-04):** K ve M günlerinin içeriği Bölüm 4'teki setlerden gelir; kurallar orada.

## Bölüm 4 — Dövüş destek setleri (v1.0, 2026-12-04)
Dövüşü destekleyen dayanıklılık, kondisyon ve mobilite antrenmanları (00 "Problem"). Hepsi bu dosyadaki seans motoru ve hazır antrenman formatıyla (`exercises/workouts/*.json`) yazılır. Hareketler 04 "Dövüş destek şablonları"ndandır. Yeni motor yoktur; formata tek ekleme aşağıdaki `roundTimer` alanıdır.

**MVP değişmez:** MVP'de yalnız "Kondisyon" antrenmanı ve dört hareket (`squat`, `pushup`, `reverse_lunge`, `jumping_jack`) vardır. Aşağıdaki setlerin hiçbiri MVP'ye girmez (13).

### Ortak kurallar
- Her set ısınma bloğuyla başlar, soğuma bloğuyla biter. Isınma atlanabilir ama atlanınca uyarı verilir (E3, kural 7). Kurulum (S1, kameralı setlerde), alan onayı (S2) ve güvenlik duraklatması her sette aynen geçerlidir.
- **Raunt düzeni** bir `circuit`'tir. İç bloklar `durationSec` taşır; bir tur bir raunttur, turlar arası `restSec` raunt arası dinlenmedir.
- **`roundTimer`** (yeni, isteğe bağlı, `circuit` üzerinde, öntanımlı `false`): `true` ise raunt modunun (05) zamanlayıcı sesleri devrede de çalar.
  - Tur başında ve sonunda zil, tur bitmeden 10 sn önce "Son on saniye".
  - Bunlar planlanmış seslerdir. Konuşma onlarla üst üste binmez (05 ses önceliği kuralı).
  - Tur süresi iç blokların `durationSec` toplamıdır. `roundTimer: true` olan devrede her iç blok `durationSec` taşır; `reps` taşıyan iç blok yükleyicide reddedilir.
  - **Seslerin yeri (T8.12, 2026-12-04):**
    - Turun ilk hareketinde zil, geri sayımın sonundaki "Başla" (`set.go`) yerine çalar.
    - Turun son hareketinin süresi dolunca zil, "Set bitti" (`prompt.set_done`) yerine çalar.
    - "Son on saniye" (`round.last_ten`), turun kalan süresi (o anki hareketin kalanı + turda ondan sonraki hareketlerin süreleri) ilk kez 10 sn'ye inince bir kez söylenir. Turun toplam süresi 10 sn'den kısaysa söylenmez.
    - Zilden ya da "Son on saniye"den sonraki 600 ms içinde gelen form uyarısı söylenmez (05 ses önceliği kuralının karşılığı). Uyarının bekleme süresi işlemez, sonraki tekrarda yeniden söylenebilir.
    - Zille aynı anda söylenecek başka bir konuşma silinmez, zilden 600 ms sonraya ertelenir. Örnek: son turun bitişindeki "Antrenman bitti" ya da soğumanın ilk adımı.
    - Zil bir ses komutudur: `SOUND { key: "round.bell" }`. Konuşma değildir. Uygulama onu sonuç seslerinin üreticisiyle (05 "Sonuç sesi") sentezler: üç kısa vuruş. Sonuç sesleri ayardan kapatılsa da zil çalar, çünkü zamanlayıcının parçasıdır.
- **Görünüm kuralı:** `roundTimer: true` olan devrede bir turdaki iç blokların şablonları ortak bir görünümü paylaşır (hepsi `front` ya da hepsi `side`). Raunt ortasında kullanıcı telefona dönmek zorunda kalmaz. `solo-calibrate validate` bu kuralı denetler (AC-6.8). Görünüm değişikliği yalnız bloklar arasında, `READY`'deki görünüm ipucuyla olur (Bölüm 1).
  - **Kapsam (T8.12, 2026-12-04):** kural `roundTimer`'sız devrelere uygulanmaz. MVP'nin "Kondisyon" ve "Hızlı karma" devreleri önden `jumping_jack` ile yandan hareketleri karıştırır ve değişmez (13). Orada her hareket ayrı bir settir ve görünüm ipucuyla başlar (Bölüm 1).
- **Süreli hareket:** `durationSec` taşıyan `conditioning` bloğunda süre dolunca set biter. Sayaç bu sürede yapılan tekrarı gösterir. Hız (dakikada tekrar) gösterilmez (04).
- **Tutuş seti (2026-12-20, T8.4):** `hold` tipindeki şablonun `conditioning` bloğu (`reps` yok) bir tutuş setidir. Hedef bloğun `durationSec`'i, yoksa şablonun `targetMs`'idir. Tek hareketle başlatılan tutuş setinin hedefi `targetMs`'tir.
  - Motor `HOLD_STARTED` verince sayaç işler. `HOLD_ENDED` gelince tutulan süre toplama eklenir. Toplam (sürmekte olan tutuş dahil) hedefe ulaşınca set biter (`belowTarget: false`).
  - Kural 5'in karşılığı: tutuş yokken 10 sn geçerse onay sorusu, 20 sn geçerse set biter (`belowTarget: true`). Tutuş sürerken bu sayaç işlemez.
  - `roundTimer: true` devresindeki tutuş bloğu duvar saatiyle biter (raunt süresi); tutulan süre yine kaydedilir.
  - Her tutuş bir deneme kaydıdır (11): `outcome: valid`, `durationMs = heldMs`, `faults`. Set sona erdiğinde süren tutuş o ana kadarki süresiyle kaydedilir. Tutuş setinde `target` (tekrar) yoktur; `validReps` ve `faultyReps` 0'dır.
  - Form uyarıları set etkinken söylenir (kural 3). Tutuş başlayınca kısa "Süre başladı" (`hold.started`), bozulunca "Pozisyona dön" (`hold.broken`) söylenir ve gösterilir.
- Rehberli (kamerasız) adımlarda sayım ve form denetimi yoktur; ekran bunu bir kez söyler (04 "Ölçülebilirlik kuralı").
- **Rehberli hareket adımı (2026-12-06):** 04 "Temel vücut ağırlığı hareketleri"nde "Önce rehberli" ya da "Yalnız rehberli" olan hareket, `guided` bloğunda `GuidedStep { textKey: "guided.<id>", durationSec }` olarak verilir.
  - Adımın gösterimi vardır (04 "Adım gösterimleri", dosya adı `guided.<id>`). Adım boyunca ekranda "Bu hareket sayılmıyor" (`guided.not_counted`) yazar.
  - Süreyle yapılır; tekrar sayısı istenmez ve kaydedilmez. Yeni blok türü ya da motor yoktur: mevcut `guided` bloğudur.
  - Hareketler arası dinlenme ayrı bir adımdır (`guided.rest`).
  - Tek hareket listesinde (12 H1 "Kondisyon") rehberli hareket, tek `guided` bloklu bir antrenmandır: 3 × 30 sn, aralarda 30 sn dinlenme. Kameralı blok olmadığı için S1 atlanır, S2 atlanmaz (Bölüm 1 `SETUP`).

### Setler (taslak)
Süreler ve hareket listesi taslaktır.

| Set (`id`) | Süre | Blok yapısı | Görünüm | Bağımlılık |
|---|---|---|---|---|
| **Raunt kondisyonu** (`round_conditioning`) | ~20 dk | Isınma (4 dk) → devre ×3, `roundTimer: true`: `jumping_jack` 60 sn, `knee_drive` 60 sn, `jump_rope` 60 sn (raunt 3 dk); raunt arası 60 sn → soğuma (3 dk) | front | `knee_drive`, `jump_rope` (04; `jump_rope` onaylanmazsa yerine ikinci `jumping_jack` turu) |
| **Çekirdek ve gard dayanıklılığı** (`core_guard`) | ~18 dk | Isınma (3 dk) → `guard_hold` 3 × 60 sn (30 sn dinlenme) → `single_leg_balance` 2 × 30 sn her ayak (30 sn) → `plank` 3 × 30 sn (45 sn) → soğuma (3 dk) | front, sonra side (bloklar arası görünüm ipucu) | `hold` tipi (04, T8.4) |
| **Bacak ve itme dayanıklılığı** (`legs_push`) | ~20 dk | Isınma (3 dk) → devre ×3: `squat` 45 sn, `reverse_lunge` 45 sn, `pushup` 30 sn, `burpee` 30 sn; tur arası 60 sn → soğuma (3 dk) | side | `burpee` (04, koşullu; onaylanmazsa çıkarılır ve tur 2 dk olur) |
| **Mobilite ve ısınma** (`mobility`) | ~12 dk | Yalnız `guided`: kalça (4 dk), omuz ve göğüs omurgası (4 dk), boyun izometrik (2 dk, "ağrı varsa yapma" uyarısı), nefes ve gevşeme (2 dk) | kamerasız | Adım metinleri ve gösterimleri (04 "Adım gösterimleri") |

- **Mobilite ve ısınma** kamerasızdır: S1 atlanır, S2 atlanmaz (Bölüm 1 `SETUP`). Isınma sayılmaz; kendisi bir seanstır ve kısa bir ısınma adımıyla başlar.
- `reverse_lunge` süreli blokta iki bacağı sırayla çalışır; sayım ikisini birlikte sayar (04).
- `burpee` ve `jump_rope` 04'te "koşullu"dur. Kayıt modunda ölçülebilirliği gösterilmeden (AC-4.11) yerlerine yukarıda yazılan yedekler girer.

### Evde Muay Thai (`evde_muay_thai`, T8.39, 2026-12-27)
**Karar (kullanıcı, 2026-12-27):** ekipmansız, yaklaşık 40 dakikalık tam bir Muay Thai dersi hazır antrenman olarak eklenir. Ders akışı genel bir salon dersidir; hiçbir videonun görüntüsü, sesi, adı ya da markası kullanılmaz.

| Sıra | Blok | İçerik |
|---|---|---|
| 1 | Isınma (5 dk) | Yerinde yürüyüş, kol ve kalça çevirme, dinamik esneme, hafif sıçrama, gölge hareketi |
| 2 | İpsiz ip atlama | 2 × 60 sn, rehberli |
| 3 | Teknik (sayımlı) | `check`, `teep`, `knee_strike`; her biri 2 × 12, 45 sn dinlenme |
| 4 | Kombinasyon | 4 raunt × 2 dk, aralarında 45 sn, rehberli. Son raunt ters gardla başlar |
| 5 | Kuvvet ×3 | `squat` 15 ve `pushup` 10 (sayımlı); crunch, bacak kaldırma, bisiklet mekiği 30'ar sn (rehberli); 45 sn dinlenme |
| 6 | Gölge boksu | 2 dk, rehberli |
| 7 | Soğuma (~3 dk) | Nefes, kalça ve omuz esnemesi |

- **Kombinasyon çağrısı:** raunt 15 saniyelik `guided.combo_*` adımlarından oluşur. Uygulama her adımın başında kombinasyonu söyler; kullanıcı sıradaki çağrıya kadar onu tekrarlar. Aynı çağrı art arda gelmez. Yumruklar sayılmaz.
- Her kombinasyon rauntu ayrı bir `guided` bloğudur ve kendi dinlenmesiyle biter; "Geç" yalnız o raundu geçer.
- Yerdeki çekirdek hareketleri "önce rehberli"dir (04 AC-4.11, AC-4.16); bu yüzden şablonla değil rehberli adımla verilir.
- `estimatedMinutes` Bölüm 5'teki tahminle aynıdır. Hazır duruş ve kameraya dönüş süresi buna girmez.

### Evde Boks (`evde_boks`, T8.40, 2026-12-28)
**Karar (kullanıcı, 2026-12-28):** "Evde Muay Thai"nin boks sürümü. Yalnız yumruk ve eskiv vardır; tekme, diz ve teep yoktur. Dosyanın `sport` alanı `boxing`'dir (08 etkinlik türü).

| Sıra | Blok | İçerik |
|---|---|---|
| 1 | Isınma (5 dk) | "Evde Muay Thai" ile aynı |
| 2 | İpsiz ip atlama | 2 × 60 sn, rehberli |
| 3 | Eskiv (sayımlı) | `slip` 2 × 12, `duck` 2 × 10, `bob_weave_left` ve `bob_weave_right` 2 × 8 |
| 4 | Kombinasyon | 4 raunt × 3 dk, aralarında 60 sn, rehberli: temel yumruklar; gövde ve aparkat; eskivden sonra karşılık; ters gardla karışık |
| 5 | Kuvvet ×2 | "Evde Muay Thai"deki tur |
| 6 | Gölge boksu | 3 dk, rehberli (`guided.box_shadow`) |
| 7 | Soğuma (~3 dk) | Nefes, kalça ve omuz esnemesi |

- Raunt düzeni (3 dk raunt, 1 dk ara) amatör boksun yaygın düzenidir. Rauntlar uzun olduğu için kuvvet turu üç değil ikidir.
- Kombinasyon çağrısı kuralları aynıdır: 15 saniyede bir çağrı, aynı çağrı art arda gelmez, yumruklar sayılmaz. Çağrının içindeki eskiv de sayılmaz; eskiv yalnız 3. sırada sayılır.

### Haftalık programdaki yeri (Bölüm 3'e ek)
- **K (kondisyon) günü:** gövde `round_conditioning`, `legs_push` ve `core_guard`'dan sırayla seçilir. Aynı set iki K gününde art arda gelmez. Seçim tohumludur (kural 7).
- Hedefe göre ağırlık:
  - `defense`: `core_guard` öne alınır (gard dayanıklılığı);
  - `conditioning`: `round_conditioning` öne alınır;
  - `balanced`: sırayla.
- **M (mobilite) günü:** `mobility` seti.
- Postür bayrakları (kural 6) bu setlere yalnız ekler ya da öne alır.
- **Süreye sığdırma** (kural 3) raunt düzeninde önce raunt sayısını azaltır (en az 1), sonra blok çıkarır. Isınma ve soğuma çıkarılmaz.
- Kondisyon günündeki 5–10 dk teknik bloğu (kural 1) bu setlerin önüne gelir.

### Dinlenme ekranı (karar)
- **Reklam yoktur** (00 kural 2: reklam SDK'sı yok). Dinlenme aralarında satın alma teklifi de gösterilmez (11 "Satın alma ekranı kuralları").
- Dinlenmede yalnız sakin, bilgi veren içerik gösterilir. İzin verilenler:
  - **Sonraki raundun kısa özeti:** hareketler ve süreleri ("Sıradaki raunt: jumping jack 60 sn, diz çekme 60 sn …");
  - **Önceki raunda göre değişim**, yalnız sayı olarak:
    - kondisyon rauntlarında aynı hareketin tekrar sayısı ("Diz çekme: 42 → 38");
    - refleks ve raunt modunda medyan tepki süresi ("Medyan tepki: 410 → 395 ms").
- Değişim yorumlanmaz. "Yoruldun", "daha güçlüsün" gibi değerlendirme ve övgü yoktur (00 "Sakin ve ciddi ton"). Metinler 07'deki yasaklı ifade testinden geçer.
- Sesli kanalda yalnız sonraki raundun başlama zamanı söylenir. Özet ekranda kalır, okunmaz; kullanıcı ekrana bakmıyor olabilir.

## Bölüm 5 — Kullanıcı antrenmanları ve sihirbaz (v1.0, 2026-12-21)
**Karar (kullanıcı, 2026-12-21):** kullanıcı kütüphaneden (12 H5) kendi antrenmanını kurar; vücut kitle endeksine (VKİ) göre antrenman kuran bir sihirbaz vardır.

### Kullanıcı antrenmanı
- Biçim hazır antrenman dosyasıyla aynıdır (Bölüm 1 "Hazır antrenman dosyası", `formatVersion: 1`). Cihazda saklanır (11 `CustomWorkout`), `exercises/` altına yazılmaz. Kimlik `user_<uuid>`; `sport` profilin spor paketidir.
- Oluşturucu (12 H6) blokları şöyle kurar:
  - Başta standart ısınma, sonda standart soğuma vardır. Kullanıcı bunları çıkaramaz (00 kural 7, Bölüm 1 `SETUP`). Isınma "Kondisyon" antrenmanının ısınmasıdır. Düşük darbe seçiliyse "hafif sıçrama" adımı "yerinde yürüyüş"le (`warmup.march`) değişir.
  - Her hareket bir bloktur. Eskiv ile vuruş/blok (`ExerciseCatalog.techniqueIds`) `technique` bloğu olur; tutuş şablonu `durationSec`'li `conditioning` bloğu olur (Bölüm 1 "Tutuş seti"); kalan şablonlar `reps`'li `conditioning` bloğu olur. `mode` `lenient`'tır.
  - Sınırlar: 1–12 hareket. Set 1–5, tekrar 3–30, tutuş 10–120 sn (5'erli), dinlenme 0–120 sn (15'erli). Öntanım 2 set, 10 tekrar ya da 30 sn, 30 sn dinlenme.
  - Ad 1–40 karakterdir. Ad verilmezse "Antrenmanım N" olur.
- `estimatedMinutes` tahminidir: ısınma ve soğuma adımlarının süresi + her set için (tekrar × 3 sn ya da tutuş süresi) + setler arası dinlenme. Yukarı yuvarlanır.
- "Ölçüm denemede" hareketler (04 AC-4.16) kullanıcı antrenmanına eklenebilir; satırda etiketleri görünür. AC-4.16 yalnız hazır antrenman dosyalarına uygulanır.
- Kaydedilen antrenman yükleyicinin denetiminden geçer: şema (Bölüm 1), her `exerciseId` bir şablondur, sınırlar yukarıdaki gibidir. Geçmeyen kaydedilmez. Bir şablon sonradan kaldırılırsa antrenman listede "Bu antrenmandaki bir hareket artık yok" ile görünür ve başlatılamaz.
- Seans motoru değişmez: kullanıcı antrenmanı hazır antrenman gibi yürür. Seans kaydında `workoutId` antrenmanın kimliğidir.

### VKİ sihirbazı (12 H7)
Saf, deterministik fonksiyon: `WorkoutWizard.generate(input, config, templates, seed) → Workout`. Kurallar veridir: `exercises/programs/wizard.json`.

**Girdi:** boy (cm, 120–230), kilo (kg, 30–250), seviye (`beginner`/`intermediate`/`advanced`), odak (`full_body` tüm vücut, `lower` alt vücut, `upper_core` üst vücut ve çekirdek, `cardio` kondisyon), süre (15, 20 ya da 30 dk), ekipman (yok, dambıl, lastik ya da ikisi; T8.37).

**VKİ:** `kg / (boy m)²`, bir ondalığa yuvarlanır. Yalnız darbe ve hacmi ayarlamak için kullanılır:

| VKİ | Darbe | Hacim |
|---|---|---|
| < 25 | normal: her hareket | seviye tablosu |
| 25–29,9 | orta: `impact: high` hareketler yok | seviye tablosu |
| ≥ 30 | düşük: `impact: high` ve `impact: floor_transfer` hareketler yok, ısınmada yerinde yürüyüş | tekrar ve tutuş × 0,75 (alttan sınıra), dinlenme × 1,5 |

- Kategori adı (zayıf, fazla kilolu, obez vb.) gösterilmez ve söylenmez. Ekranda yalnız sayı ve şu açıklama vardır: "VKİ yalnız boy ve kiloya bakar; kas ve yağ oranını ayırt etmez. Burada yalnız sıçramalı hareketleri ve hacmi ayarlamak için kullanılır." Altında "Tıbbi tavsiye değildir" (00 kural 6). Metinler 07 yasaklı ifade testinden geçer.
- `impact` etiketi `wizard.json`'dadır: `high` = iki ayakla sıçrama ya da iniş (`jump_squat`, `tuck_jump`, `burpee`, `skater`, `jumping_jack`, `butt_kick`, `mountain_climber`); `floor_transfer` = yerle ayakta arasında hızlı geçiş (`burpee`). Etiketsiz hareket düşük darbelidir.

**Seviye tablosu** (`wizard.json`):

| Seviye | Set | Tekrar | Tutuş | Dinlenme |
|---|---|---|---|---|
| beginner | 2 | 8 | 20 sn | 45 sn |
| intermediate | 3 | 10 | 30 sn | 30 sn |
| advanced | 3 | 12 | 45 sn | 15 sn |

**Seçim:**
1. Hareket sayısı süreye göredir: 15 dk → 4, 20 dk → 5, 30 dk → 7.
2. Her odağın sıralı yuva listesi vardır. Her yuva bir havuzdur (ör. `full_body`: bacak, itme, çekirdek, kardiyo, bacak, itme, çekirdek). İlk N yuvanın her biri havuzundan bir hareket alır.
3. Havuzdan seçim tohumla yapılır. Aynı hareket iki kez seçilmez. Darbe kuralının dışarıda bıraktığı ve "ölçüm denemede" (`ExerciseCatalog.trial`) olan hareketler seçilmez. Havuzda uygun hareket kalmazsa yuva atlanır. **Ekipman (T8.37):** kullanıcının seçmediği ekipmanı isteyen hareket seçilmez. Ekipman seçildiyse havuzdaki ekipmanlı hareketler önce gelir ve her ikinci `push` yuvası `pull` (çekiş) olur; `pull` havuzu boşsa `push` kalır. Ekipman seçilmediyse sonuç eskisiyle aynıdır.
4. Bloklar oluşturucunun kurallarıyla kurulur (ısınma, hareketler, soğuma). Ad "Sihirbaz: <odak>, <süre> dk" olur.
5. **Süreye sığdırma:** `estimatedMinutes` süreyi aşarsa sondan başa doğru set sayısı 1 azaltılır (en az 1). Yine aşarsa sondaki hareket çıkarılır (en az 2 hareket kalır).
6. Aynı girdi, aynı tohum → aynı antrenman. Tohum her "Yeniden oluştur"da değişir.

- Sihirbazın sonucu önizlenir (12 H7). Kullanıcı kaydetmeden önce oluşturucuda düzenleyebilir; kayıt `CustomWorkout`tur (`source: wizard`). Girilen boy ve kilo profile yazılır (11 `Profile.heightCm`, `weightKg`; 08 "Kilo"). HealthKit kilosu öntanım olarak gösterilir ama saklanmaz (08).

## Kabul kriterleri
- AC-6.1: Seans motorunun her geçişi birim testle kapsanır (ref AC-3.1 kapsamında kalan kurallar + E1–E4).
- AC-6.2: "Eskiv temeli" antrenmanı sentetik olay akışıyla baştan sona `SESSION_DONE`'a ulaşır ve beklenen komut sırasını üretir.
- AC-6.3: Hiçbir blok (ısınma dahil) alan onayından önce, kameralı antrenmanda hiçbir blok kamera kurulumu hazır olmadan başlamaz; ısınma atlanınca uyarı bir kez gösterilir ve kayda yazılır.
- AC-6.4: Arka plana geçiş, arama ve kamera kesintisi seansı `PAUSED` yapar; 30 dk içinde yeniden açılınca devam önerilir, sonra `ABORTED` (sahte saat).
- AC-6.5: Hazır antrenman JSON'ları şemaya uyar ve kullandıkları her şablon 04 şablon setinde vardır (CI).
- AC-6.6: (v1.0) Program üretici: dağılım tablosu, ardışık kondisyon yasağı, süreye sığdırma, %10 artış sınırı ve 4. hafta hafiflemesi testlerle doğrulanır; aynı tohum aynı planı verir.
- AC-6.7: (v1.0) Postür bayrağı yalnız ekleme/öne alma yapar, hiçbir hareketi çıkarmaz (test).
- AC-6.8: (v1.0) Dövüş destek setlerinin JSON'ları şemaya uyar ve kullandıkları her şablon vardır. `roundTimer: true` olan devrede bir turdaki iç blokların ortak görünümü yoksa ya da bir iç blok `durationSec` taşımıyorsa dosya reddedilir. `roundTimer`'sız devre (MVP "Kondisyon") kabul edilir (`solo-calibrate validate`, CI; yükleyici testi).
- AC-6.9: (v1.0) `roundTimer: true` olan devrede zil tur başında (`set.go` yerine) ve sonunda (`prompt.set_done` yerine), "Son on saniye" turun bitmesine 10 sn kala bir kez verilir. Aynı çıktıda zil ile konuşma birlikte yer almaz: aynı anda gelen konuşma 600 ms ertelenir. Zil ya da "Son on saniye"den sonraki 600 ms içinde form uyarısı söylenmez. `roundTimer` olmayan devrede bu sesler yoktur (sahte saatle SoloEngine testi).
- AC-6.10: (v1.0) Dinlenme ekranının içeriği yalnız izin verilen öğelerden oluşur: sonraki raundun özeti ve önceki raunda göre tekrar sayısı ya da medyan RT değişimi. Değerler sahte kayıtlardan doğru hesaplanır (SoloEngine testi). Ekranda reklam, satın alma teklifi ya da yorum metni yoktur, metin yasaklı ifade testinden geçer (`ScreenTextTests` ve `ForbiddenPhraseTests`).
- AC-6.11: (v1.0) Haftalık program K günlerinde Bölüm 4 setlerinden seçer, aynı set iki K gününde art arda gelmez, M günü `mobility`'dir. Süreye sığdırma önce raunt sayısını azaltır, ısınmayı ve soğumayı çıkarmaz. Aynı tohum aynı seçimi verir (program testi).
- AC-6.13: "Yorgunken refleks" şemaya uyar. Karşılaştırma, kondisyondan önceki ve sonraki refleks setlerinden hesaplanır: isabet, medyan RT ve farklar sahte kayıtlarla doğrudur. Kondisyondan sonra refleks seti olmayan seansta karşılaştırma yoktur (SoloEngine testi). Y1 metni yasaklı ifade testinden geçer.
- AC-6.14: (v1.0) Rehberli hareket adımı sayım ve tekrar kaydı üretmez, ekranda "Bu hareket sayılmıyor" görünür. Tek hareket listesinden açılan rehberli hareket S1'i atlar, S2'yi atlamaz (SoloEngine testi + `ScreenTextTests`).
- AC-6.15: (T8.4) Tutuş seti: `HOLD_STARTED`/`HOLD_ENDED` akışıyla toplam hedefe ulaşınca set biter; süren tutuş hedefi geçince de biter; tutuş yokken 10 sn'de onay, 20 sn'de `belowTarget: true` ile biter; her tutuş `durationMs = heldMs` ile bir deneme kaydıdır; `roundTimer` devresinde duvar saati geçerlidir (birim test).
- AC-6.16: (Bölüm 5) Oluşturucu: hareket türüne göre doğru blok (teknik / tekrar / tutuş), başta ısınma ve sonda soğuma, sınır dışı değerler ve 12'den fazla hareket reddedilir. Kaydedilen antrenman `Workout.parse` ile aynısına döner (gidiş-dönüş testi). Silinmiş şablonlu antrenman başlatılamaz.
- AC-6.17: (Bölüm 5) Sihirbaz: VKİ hesabı ve bant sınırları (24,9 / 25,0 / 29,9 / 30,0); VKİ ≥ 25'te `high`, ≥ 30'da ayrıca `floor_transfer` hareket yok ve hacim kuralı uygulanır; deneme hareketi yok; hareket sayısı ve süreye sığdırma; aynı tohum aynı sonuç (birim test). Sihirbaz metinlerinde VKİ kategori adı yoktur (yasaklı ifade testi genişletilir: "obez", "obesity", "fazla kilolu", "overweight", "zayıf", "underweight").
- AC-6.18: (T8.37) Sihirbaz seçilmeyen ekipmanı isteyen hareketi hiç seçmez; ekipmansız girdi aynı tohumla eski sonucu verir; dambıl ya da lastikle üst vücut antrenmanında çekiş hareketi vardır (birim test).
- AC-6.19: (T8.39) "Evde Muay Thai" 38–45 dakikadır, ısınmayla başlar ve soğumayla biter. Kamerayla sayılan hareketleri yalnız `check`, `teep`, `knee_strike`, `squat` ve `pushup`'tır. Dört kombinasyon rauntunun çağrıları 15'er saniyedir ve 2 dakika sürer, aynı çağrı art arda gelmez, son raunt gard değişimiyle başlar (birim test).
- AC-6.21: (E4, PR-01) Uygulama kapanıp 30 dk içinde açılınca "Antrenmana devam et" ve "Bitir" sunulur; devam eden seans sayacı, set ve tekrar kayıtlarını ve refleks denemelerini korur, aynı seans satırına yazar. 30 dk geçmişse seans kendiliğinden `aborted` olur. Her kapanıştan sonra kayıt noktası dosyası yoktur (uygulama testi, sahte kamera).
- AC-6.20: (T8.40) "Evde Boks" 38–45 dakikadır, `sport` değeri `boxing`'dir, ısınmayla başlar ve soğumayla biter. Sayılan hareketleri yalnız `slip`, `duck`, `bob_weave_left`, `bob_weave_right`, `squat` ve `pushup`'tır; hiçbir adımda tekme, diz ya da teep yoktur. Dört raunt 3'er dakikadır, çağrılar 15 saniyedir, arada 60 sn dinlenme vardır, aynı çağrı art arda gelmez, son raunt gard değişimiyle başlar. Bilinmeyen `sport` reddedilir (birim test).
- AC-6.12: (v1.0) Süreli kondisyon bloğunda set süre dolunca biter ve sayaç tekrar sayısını gösterir; ekranda hız birimi (dakikada tekrar) görünmez (SoloEngine testi + `ScreenTextTests`).

## Açık sorular
1. ~~Hazır antrenmanların set/tekrar sayıları ve ısınma/soğuma içeriği hoca onayından geçmeli.~~ **Karar (2026-12-06):** onay kapısı yoktur (00 açık soru 1); içerik pilot geri bildirimiyle güncellenir.
2. Gövde dönmesi için izlenebilir bir hareket: önden omuz açıklığı değişimiyle "ayakta dönüş" sayılabilir mi, yeni metrik (`shoulderSpanRatio`) gerekir; değer görülmezse rehberli kalsın mı? *v1.1'e ertelendi (karar: PM, 2027-01-01).*
3. Seviye tanımı (yıl bazlı) yeterli mi, yoksa ilk açılışta kısa bir refleks testiyle (10 işaret) seviye mi önerilmeli?
4. Antrenman hatırlatma bildirimi (yerel bildirim) v1.0'da olmalı mı?
5. ~~Yasaklı ifade listesi ve sonuç vaatleri~~ — **karar (2026-12-04): liste genişletilmez.** Performans ve vücut sonucu ifadeleri ("dayanıklılığı artırır", "yağ yakar" gibi) yasak listesine eklenmez. 07'deki teşhis ve tedavi listesi ile `ForbiddenPhraseTests` olduğu gibi kalır. Kural 6 (sağlık iddiası yok, "tıbbi tavsiye değildir") değişmez.
6. ~~Raunt modu ile raunt formatlı devre~~ — **karar (2026-12-04):** iki ayrı ad kullanılır. "Raunt modu" refleksin raunt düzenidir (05). "Raunt kondisyonu" `round_conditioning` setidir; `roundTimer`'lı devre bu adla geçer. Ayrım sözlüğe (01) yazıldı.
7. ~~Dinlenmede önceki raunda göre değişim~~ — **karar (2026-12-04):** her zaman gösterilir, ayar eklenmez. Yalnız sayıdır, yorumsuzdur (yukarıda "Dinlenme ekranı"). Pilot ve v1.0 geri bildirimi olumsuz bulursa ayar olarak yeniden değerlendirilir.
8. ~~`mobility` setinin ücretsizliği~~ — **karar (2026-12-04):** ücretsizdir. Isınmayla aynı güvenlik amacını taşır ve "güvenlik premiuma bağlanmaz" ilkesi (11) kapsamında sayılır.

