# 04 — Hareket Kuralları ve Yeni Şablonlar

Temel: ref 04 (şema, tekrar algılama, ifade dili, görünüm, görünürlük, metrik fonksiyonları). Bu proje o formatı çatallanma anındaki haliyle devralır; bu dosya **bu projedeki eklemeleri**, şablon setini ve yeni şablonları tanımlar. ref 04 ile bu dosya çelişirse bu dosya geçerlidir.

## Genişletme ilkeleri
1. **Kapalı liste korunur:** her yeni metrik fonksiyonu, ifade yapısı ya da alan önce bu dosyaya yazılır, sonra Swift'e (testleriyle) girer. Spec'te olmayan alan yükleyicide hatadır (ref 04 katılığı sürer).
2. **Kaynak davranış korunur:** devralınan alan ve fonksiyonların anlamı değişmez; kaynak golden testleri (03) bunu sabitler. Anlam değişikliği gerekiyorsa yeni bir ad (fonksiyon, alan) eklenir.
3. **Kaynak kopyalar dokunulmazdır:** `exercises/source/` altındaki şablonlar yalnız kaynak golden içindir, uygulamaya girmez. Uygulamanın şablonları `exercises/` altındadır; kaynak bir şablondan türetilen şablon aynı `id`'yi taşır ve `derivedFrom: { "id", "version", "commit": "c2fe3fd" }` ile kökenini belirtir.
4. Her yeni şablon `status: "draft"` ile başlar ve `howTo` (TR/EN) taşır (ref 04'te eskiv paketleri için zorunlu olan kural bu projede tüm şablonlara uygulanır).

## Şema eklemeleri
### MVP
**`derivedFrom`** (opsiyonel): `{ id, version, commit }` — kaynak şablon kökeni (yalnız bilgi; motor davranışını etkilemez).

**`overlay.headTarget.back`** (opsiyonel, pozitif sayı): yan görünümde geriye yatma eşiği; `lean_back` hedef çizimi için. Kural ref 04'teki gibi: rep `target.enter` ile aynı değeri taşır (test).

**`overlay.targetLine`** (opsiyonel, nesne `{ "metric"?: <metrik adı> }`): kondisyon şablonlarında T2'deki hedef çizgisi (12). Yalnız çizimdir, sayım rep kuralıyla yapılır. Eşik ayrıca yazılmaz, `rep.target.enter`'dır. `metric` öntanımlı olarak `rep.metric`'tir; başka bir ad verilirse ya rep metriği olmalı ya da rep metriği `min`/`max`/`avg` ise onun argümanlarından biri. Çizginin dayandığı metrik `angle2d` ya da `diffY` olmalıdır. `min`/`max`/`avg` ise iki argümanı da bunlardan biri olmalıdır. Bu kurallara uymayan şablon yükleyicide reddedilir. Geometri, baş çizgiyi tam metriğin eşiği geçtiği anda geçecek biçimde o anki kareden hesaplanır:
- `angle2d: [a, b, c]`: hareketli nokta `a`. `P = b + |a − b| · döndür(birim(c − b), ±eşik)`, yani `b` etrafında, `b→c` kolundan eşik açısı kadar döndürülmüş ve `a`'nın o anki uzaklığında duran nokta. Dönme yönü `a`'nın kola göre o anki tarafıdır. Açı 170°'den büyükse (taraf belirsiz) son bilinen taraf kullanılır, hiç yoksa iki yönün ortalaması. Çizgi `P`'den geçen yataydır. Açı eşiğe eşitken `P = a`'dır.
- `diffY: [a, b]` (`(b.y − a.y) / gövde boyu`): çizgi `y = b.y − eşik · gövde boyu`; hareketli nokta `a`.
- `min`/`max`/`avg`: argümanların noktaları en az `minVisibility / 2` görünür olmalıdır (takip kaybı eşiği, ref 04: yan görünümde uzak bacak kısmen örtülür). `angle2d` argümanlarından yalnız biri çizilir: sabit kolu (`b→c`) dikeye en yakın olanı. Gerekçe: kol yatıklaştıkça eşik noktası eğri çizer ve "nokta çizginin ötesinde" ile "açı eşiğin ötesinde" ayrışır. Sentetik ters lunge'da arka bacaktan çizilen çizgi karelerin %86'sında, ön bacaktan çizilen her karede uyuşur. `diffY` argümanlarının her biri çizilir. Görüntü yüksekliğinin %2'sinden yakın çizgiler tek çizgi olur (jumping jack'te iki bilek tek çizgiye gider).
- İşaret durumları baş hedefindeki gibidir (ref 08 A5). **Git:** çizgi sarı yanıp söner ve hareketli noktadan çizgiye sarı bir ok uzanır. **Dön:** rep metriği hedefe ulaşınca çizgi yeşil olur. Başlangıç bölgesine dönüşte yeniden "git" olur.

**Gösterim animasyonu** (opsiyonel, şablon dosyasının dışında): `exercises/demos/<id>.json`. Hareketi bilmeyen kullanıcıya S1 ve T1'de döngüyle oynatılan figür gösterimi (12). Format: `{ "formatVersion": 1, "exercise": "<id>", "view": "front" | "side", "aspect": <pozitif sayı>, "frameMs": <pozitif tam sayı>, "frames": [ { "<landmark>": [x, y], … } ] }`. Noktalar `vision19`'un 17 eklemidir, MediaPipe adlarıyla. Koordinatlar normalize görüntü koordinatıdır (y aşağı, aynalanmamış). Kareler arası doğrusal ara değer alınır. Uygulama gösterimi önizlemeyle aynı dönüşümle çizer: ön kamerada aynalı, kullanıcının kendi görüntüsüyle aynı yöne hareket eder. Dosyalar `SoloEngineTesting` sentetik vücutlarından üretilir (`UPDATE_DEMOS=1 swift test …`). İstisna: Hareket Stüdyosu'nda kayıttan çıkarılıp düzenlenen gösterimler (09 "Gösterim") repoya dosya olarak girer; kaynakları dosyanın kendisidir ve `DemoGenerator.recorded` listesinde sayılırlar. Bunlara "üreticiyle aynı" testi uygulanmaz, AC-4.10'un sayım kısmı uygulanır. **Adım gösterimleri** (`exercises/demos/steps/<textKey>.json`): ısınma ve soğuma adımlarının (06 `GuidedStep`) gösterimidir. Format aynıdır, yalnız `"exercise"` yerine `"step": "<textKey>"` taşır (ikisinden tam olarak biri). Dosya adı adımın `textKey`'idir. Kamerayla sayım olmadığı için işaret çizilmez ve motor testine girmez. Hazır antrenmanlardaki her adımın bir gösterimi olmalıdır (test). Adım gösterimleri `SoloEngineTesting`'deki adım vücudundan (kol, bacak, kalça ve gövde açıları, zıplama) üretilir.
İsteğe bağlı `"extra": { "view": "front" | "side", "frames": [ … ] }`: aynı hareketin aynı zamanlamayla ikinci bir açıdan görünüşüdür, kare sayısı ana karelerle aynıdır. Hareketi derinlikte olan önden şablonlar için kullanılır (`duck`, `bob_weave_*`: öne eğilme ve diz bükme önden görünmez, yandan görünür). Ana görünümün yanında ikinci bir küçük figür olarak çizilir, motor testine girmez. Ana figürün üstüne şablonun canlı görüntüdeki işaretleri de çizilir (baş hedefi ya da hedef çizgisi; T2 ile aynı kurallar). Bu işaretler gösterim kareleri motordan geçirilerek hesaplanır. Başlangıç duruşu soluk bir siluet olarak arkada kalır. Ayrı dosyadır, çünkü şablonun `version`'ını ve eşdeğerlik kopyalarını (AC-4.4) etkilemez. `solo-calibrate validate` `demos/` alt dizinini kabul eder; her gösterimin `exercise`'ı `exercises/` altında bulunmalıdır.

**Gösterim figürü** (T8.35, 2026-12-25): gösterimler kalın, yuvarlak uçlu bir **çöp adamla** çizilir (`StickFigure`). T8.32'nin renkli sporcu figürü kaldırıldı: hareketi okumayı zorlaştırıyordu. Dosya biçimi değişmez; figür 17 eklemden hesaplanır, resim ya da 3D model dosyası yoktur.
- Baş daire, gövde ve uzuvlar aynı kalınlıkta çizgidir; yumruklar vurgu rengindedir. Kadın/erkek ayrımı yoktur (o seçim duruş gözlemi içindir, 07 "Vücut çizimi").
- **Yandan görünüşte** kameraya uzak kol ve bacak soluk, yakın olan tam renktir.
- Soluk başlangıç duruşu büyük panellerde (S1, S3, T1) ve büyük kartlarda çizilir, küçük satırlarda çizilmez. Hedef işaretleri aynıdır.
- Hareket Stüdyosu'nun poz düzenleyicisi (X10) eklemleri sürüklenen kendi çöp adamını kullanır.

**Yeni metrik fonksiyonları** (ref 04 "Metrik fonksiyonları" kapalı listesine eklenir):

| Fonksiyon | Tanım | Koordinat |
|---|---|---|
| `min: [m1, m2]` | iki metriğin küçüğü; biri `NaN` ise diğeri (`max`'in eşi). Sağ/sol değişen hareketlerde azalan tekrar metriği için (lunge) | — |
| `angle2d: [a, b, c]` | b noktasındaki a-b-c açısı, görüntü düzleminde (0–180°). Görüntü en-boy oranı düzeltilir (x, kare genişliği/yüksekliği oranıyla ölçeklenir) | görüntü (2B) |
| `lateralLean2d: [a, b]` | b→a doğrusunun görüntüde dikeyden işaretli sapması: a'nın b'ye göre kişinin soluna yatay uzaklığı / a–b görüntü uzunluğu. Kişinin solu: görüntüde sol omuzdan sağ omuza x farkının işaretiyle. Omuzların görüntü açıklığı / gövde boyu < 0,30 ise (kişi yan dönmüş) `NaN` | görüntü (2B) |
| `chainHeight2d: [p1, …, pn]` (2–6) | p1'in pn'den görüntüdeki dikey yüksekliği / zincirin görüntüdeki parça uzunlukları toplamı. 1 = dümdüz ve dik | görüntü (2B) |
| `heightOverShoulders2d: [a, b]` | a'nın b'den görüntüdeki dikey yüksekliği (`b.y − a.y`, yukarısı pozitif) / omuz genişliği (sol ve sağ omuzun görüntüdeki uzaklığı, x·k ile). Kameraya doğru öne eğilme yüksekliği kısaltır, omuz genişliğini kısaltmaz; önden duck bununla ölçülür (açık soru 6 kararı). Değer kişinin vücut oranına bağlıdır (sentetik vücut ayakta `nose`–`ankle` ≈ 4,3) | görüntü (2B) |
| `sagittalLean: [a, b]` | a'nın b'ye göre kişinin **arkasına** doğru yatay uzaklığı / a–b uzunluğu (pozitif = geriye). "Ön" yönü: omuz çizgisine dik yatay birim vektör; önden görünümde kameraya doğru, yandan görünümde görüntüde burnun yakın kulağa göre bulunduğu taraf | world (3B) |
| `sagittalLean2d: [a, b]` | `sagittalLean`'in yan görünüm karşılığı, görüntü düzleminde. Görünüm `side` değilse `NaN` | görüntü (2B) |

- **En-boy düzeltmesi:** yeni 2B fonksiyonlarda (`angle2d`, `lateralLean2d`, `chainHeight2d`, `sagittalLean2d`, `heightOverShoulders2d`) her uzunluk ve açı hesabından önce görüntü x'i `k = Frame.imageAspect` (görüntü genişliği / yüksekliği, kişinin dik durduğu yönde; 03 "Landmark dizisi") ile çarpılır, böylece x ve y aynı birimdedir. Kaynak 2B fonksiyonları (`diffY`, `angleFromVertical`, `kneeInwardRatio`, `signedOffset`) kaynak golden uyumu için düzeltilmez.
- **Omuz açıklığı / gövde boyu:** `|sol_omuz.x − sağ_omuz.x|·k` / düzeltilmiş gövde boyu (omuz ortası–kalça ortası uzaklığı, x·k ile). `lateralLean2d` ve `heightOverShoulders2d` bu oran < 0,30 ise, `sagittalLean2d` bu oran ≥ 0,30 ise (kişi yan dönmemiş) `NaN` verir; "görünüm" metrik düzeyinde bu geometriyle belirlenir (motorun set görünümü metrik hesabına girmez).
- **İşaret kuralları:** `lateralLean2d`: `sign(sol_omuz.x − sağ_omuz.x) · (a.x − b.x)·k / |a−b|`; ön kamera aynalaması işareti değiştirmez. `sagittalLean2d`: "ön" = `sign(nose.x − near_ear.x)` (görüntüde burnun yakın kulağa göre tarafı), değer `−ön · (a.x − b.x)·k / |a−b|`; ön 0 ise `NaN`. `sagittalLean`: omuz çizgisinin yatay (x–z) izdüşümüne dik birim vektör; omuzlar kameraya dönükse (`|Δx| ≥ 0,5 · omuz 3B uzaklığı`, `lateralLean` ile aynı ölçüt) z'si negatif olan (kameraya doğru) yön, değilse x işareti `sign(nose.x − near_ear.x)` (görüntü) ile aynı olan yön "ön"dür; değer `−((a − b) · ön) / |a − b|₃B`.
- **Tanımsız geometri:** sıfır uzunluk (açı kolu, a–b, zincir toplamı, omuz genişliği) `NaN` verir. Fonksiyonların örtük kullandığı noktalar (omuzlar, kalçalar; `sagittal*`'da `nose` ve `near_ear`), kaynaktaki `lateralLean` gibi görünürlük kapısına ve iskelet kontrolüne girmez; hepsi `vision19` 2B'de vardır.
- 2B fonksiyonlar H2 planının (03) temelidir: world kullanan her MVP şablonu bunlarla yeniden yazılır.
- `sagittalLean` yalnız 03'te H1 doğrulanırsa kullanılır (`lean_back_front`, önden).
- Test kapsamı: her yeni fonksiyon için tanımsız geometri (`NaN`), işaret yönü ve aynalama birim testleri + anlık görüntü (03).

### Hata konumu `never_in_rep` (2026-12-22)
`never_in_rep: <koşul>`: tekrar tamamlanırken değerlendirilir. Koşul, tekrarın (deneme başlangıcından bitişine) görünür karelerinin hiçbirinde doğru olmadıysa hata verir; görünür kare yoksa vermez. `reps` şablonlarındadır, `holdMs` almaz, uyarı kuralları `at_turn` ile aynıdır. Kaynak ifade golden'ının konum listesi değişmez.

### v1.0
**`lead_` / `rear_` sanal noktaları:** `near_`/`far_` gibi `LandmarkRef`'e eklenir. Çözüm seansın gard yönüne göredir: `orthodox` → lead = left, rear = right; `southpaw` → tersi. Gard yönü `ExerciseSetup`'a `stance` olarak girer. Kullanım: jab/cross ayrımı, "ön bacak teep", ön bacak check.

**`sequence:` hata konumu:** sıralama hatası için.
```ebnf
check    = position ":" expr | "sequence" ":" expr "before" expr ;
```
- Anlam: deneme boyunca A ifadesinin **ilk** doğru olduğu an `tA`, B'ninki `tB` (her ikisi de `holdMs` kadar kesintisiz doğru kalmalı; varsayılan 100 ms). `tA` tanımlı ve (`tB` tanımsız veya `tA < tB`) ise hata tespit edilir.
- Deneme bitince bir kez değerlendirilir (uyarı zamanlaması `at_turn` ile aynı, ref 05).
- Bilinmeyen değer kuralı aynen geçerlidir: bilinmeyen kare "doğru değil" sayılır.
- `before` ve `sequence` ayrılmış sözcük olur.

**`hold` tipi:** ref 04'te ayrılmıştı; tanım ve motor 2026-12-20'de (T8.4) yazıldı.
```jsonc
"type": "hold",
"hold": {
  "condition": "hip_line > 150 and tilt > 55",   // tutuş koşulu (yalnız ifade, `for` yok)
  "enterMs": 1000,          // koşul bu kadar kesintisiz sağlanınca tutuş başlar
  "graceMs": 500,           // koşul bu süreden kısa bozulursa tutuş sürer
  "targetMs": 30000         // tek hareket setinin hedefi; bloktaki durationSec bunu ezer
}
```
- **Şema:** `type: "hold"` olan şablonda `hold` zorunludur, `rep` ve `overlay.targetLine` yoktur. `type: "reps"`'te `hold` yoktur. `enterMs` 0–5000, `graceMs` 0–3000, `targetMs` 5000–600000 aralığındadır. `condition` tanımlı metrikleri kullanır.
- **Hatalar** yalnız `during_hold:` konumuyla yazılır; `hold` şablonunda başka konum, `reps` şablonunda `during_hold` reddedilir. Tutuş hatası `minor` ve `affectsValidity: false`'tur (süreyi durdurmaz, güvenlik duraklaması yoktur); `minConsecutiveReps` 1'dir. `holdMs` öntanımı 150 ms'dir (`during_rep` gibi). Kaynak ifade golden'ı değişmez: konum listesini sayan hata iletisi kaynaktaki üç konumu söyler.
- **Motor (`HoldTracker`):** koşul her karede yumuşatılmış metriklerle değerlendirilir. Kullandığı noktalar görünmüyorsa koşul sağlanmamış sayılır.
  - Dışarıda → koşul doğru olunca giriş başlar. Koşul `enterMs` kesintisiz doğru kalırsa `HOLD_STARTED` olur. Süre bu andan sayılır.
  - Tutuşta koşul bozulursa bozulma anı tutulur. Koşul `graceMs` dolmadan düzelirse tutuş sürer (süre durmaz). Bozulma `graceMs`'e ulaşırsa `HOLD_ENDED { heldMs, faults }` olur. `heldMs` bozulmanın başladığı ana kadardır. `faults` bu tutuşta tespit edilen hataların kimlikleridir (şablon sırasıyla, tekrarsız).
  - `during_hold` hatası yalnız tutuşta (`HOLD_STARTED` ile `HOLD_ENDED` arası) ve koşul sağlanırken değerlendirilir; tolerans süresindeki bozulma çıkış yoludur, form hatası sayılmaz. İfadesi `holdMs` kesintisiz doğru kalınca tespit edilir. Uyarı kuralları (`cooldownMs`, öncelik) aynen işler. İfade yanlışa dönünce hata yeniden tespit edilebilir.
  - `reset()` (yeni set) tutuşu sessizce bitirir: kullanıcı geri sayımda pozisyondaysa tutuş sette yeniden `enterMs` sonra başlar.
  - `readyPose` ve izleme kaybı `reps` şablonlarındaki gibidir. Yandan görünümde taraf değişimi tutuşta yapılmaz.
- **Set (06):** tutuş setinde sayaç tutulan süredir. Set, tutulan sürelerin toplamı hedefe ulaşınca biter. Hedef bloğun `durationSec`'i, yoksa `targetMs`'tir (06 "Tutuş seti").

**Durumlu metrik `riseFromBaseline: [a]`** (ip atlama için): a'nın son 2 sn'lik yürüyen medyanına göre görüntüde yükselişi / gövde boyu. ref 04'teki "metrikler her karede bağımsız hesaplanır" varsayımını bozduğu için ayrı onay gerektirir (açık soru).

## Şablon seti
| Şablon | Kaynak | Görünüm | Mod | Sürüm | Not |
|---|---|---|---|---|---|
| `slip_left`, `slip_right` | kaynaktan türetilmiş, 2B | front | teknik, refleks | **MVP** | Baş: `lateralLean2d(nose, …)` |
| `slip` | kaynaktan türetilmiş, 2B | front | teknik | **MVP** | Yön serbest (`max`); refleks kataloğunda yoktur, çünkü refleks modunda yön ölçülür (05) |
| `duck` | kaynaktan türetilmiş, 2B | front | teknik, refleks | **MVP** | `heightOverShoulders2d` |
| `bob_weave_left`, `bob_weave_right` | **yeni** | front | teknik, refleks | **MVP** | aşağıda |
| `lean_back` | **yeni** | side | teknik | **MVP** (deneysel) | aşağıda |
| `lean_back_front` | **yeni** (world) | front | refleks | yalnız 03 H1 doğrulanırsa (deneysel) | aşağıda |
| `squat` | kaynaktan türetilmiş (`angle2d`) | side | kondisyon | **MVP** | yandan |
| `pushup` | kaynaktan türetilmiş (`angle2d`) | side | kondisyon | **MVP** | |
| `reverse_lunge` | **yeni** | side | kondisyon | **MVP** | aşağıda |
| `jumping_jack` | **yeni** | front | kondisyon | **MVP** | aşağıda; ısınmada kamerasız rehberli adım olarak da geçer (06), orada sayılmaz |
| `check` | **yeni** | front | teknik, refleks | v1.0 | aşağıda |
| `teep` | kaynaktan türetilmiş + yeni hata (`sequence`) | side | teknik | v1.0 | şablon 2026-12-20 ("Ek hareketler"); `sequence` hatası motor desteğini bekler |
| `knee_strike` | kaynaktan türetilmiş | side | teknik, kondisyon | v1.0 | şablon 2026-12-20 ("Ek hareketler") |
| `plank`, `single_leg_balance` | **yeni** (`hold`) | side / front | kondisyon, mobilite | v1.0 | |
| `knee_drive` | **yeni** | front | kondisyon | v1.0 | tanım: "Ek hareketler" |
| `jump_rope` | **yeni** (`riseFromBaseline`) | front | kondisyon | v1.0 | açık soru |
| `guard_hold` | **yeni** (`hold`) | front | kondisyon | v1.0 | tanım: "Tutuş hareketleri" (T8.4); tutuş koşulu gard tanımıyla aynı (`guard_l > -0.3 and guard_r > -0.3`, 05) |
| `glute_bridge` | **yeni** | side | kondisyon | v1.0 | aşağıda "Temel vücut ağırlığı hareketleri" |
| `superman` | **yeni** (`hold`) | side | kondisyon | v1.0 | aşağıda "Temel vücut ağırlığı hareketleri" |
| `burpee` | **yeni** | side | kondisyon | v1.0 | tanım: "Ek hareketler" (önce rehberli) |
| `standing_rotation` | **yeni** (yeni metrik gerekir) | front | kondisyon | v1.1 | tanım bekliyor; v1.1'e ertelendi (karar: PM, 2027-01-01), 06 açık soru 2 |
| `straight_punch`, `mae_geri`, `shoulder_press` | yalnız `exercises/source/` | — | — | kapsam dışı | Muay Thai programına girmez (mae geri karate) ya da sonraki spor paketi |

"Tanım bekliyor" satırları yalnız yer ayırır (06 ve 07 bu adlara atıf yapar). Tam tanımları (metrikler, bölgeler, hatalar, `howTo`) bu dosyaya yazılmadan şablon dosyası oluşturulmaz ve program kalıplarına girmez (14 T8.10, T8.21).

### Kaynaktan türetilen eskivler (MVP)
Kaynak şablonun metrik adları ve hata kimlikleri **aynı kalır** (kaynak golden ile karşılaştırılabilsin), yalnız tanımlar 2B'ye geçer:
```jsonc
// exercises/slip_left.json (kesit)
{ "id": "slip_left", "version": 2, "status": "draft",
  "derivedFrom": { "id": "slip_left", "version": 1, "commit": "c2fe3fd" },
  "metrics": {
    "head_l_lh": { "lateralLean2d": ["nose", "left_hip"] },
    "head_l_rh": { "lateralLean2d": ["nose", "right_hip"] },
    "torso_l_l": { "lateralLean2d": ["left_shoulder", "left_hip"] }
    /* … diğerleri kaynak şablondaki gibi, lateralLean → lateralLean2d */ },
  "camera": { "minVisibility": 0.5 /* Vision güven ölçeğine göre kalibre edilecek */ } }
```
Eşikler (`rep.start`, `rep.target`, `neck_only` eşiği, `overlay.headTarget`) kalibrasyonla yeniden belirlenir (03). Başlangıç değerleri sentetik `vision19` dizilerinden çıkarılır.

**Çok geniş kaçış (`too_wide`, 2026-12-05):** `slip_left`, `slip_right` ve `slip` şablonlarına yeni hata; şablon sürümü 2 → 3. Antrenörlerin en sık düzelttiği kaçış hatası, gereğinden büyük kaçmaktır. Büyük kaçış dengeyi ve karşılık verme konumunu bozar; yumruk kıl payı ıskalamalıdır (05 araştırma notu).
- `too_wide` (minor, `at_turn`, `affectsValidity: false`, `minConsecutiveReps: 2`): `slip_left` için `head_left > 0.70`, `slip_right` için `head_right > 0.70`, `slip` için `head_slip > 0.70`. Cue: "Küçük kaç, yumruk kıl payı geçsin" / "Slip small, just enough to make it miss".
- Eşik taslaktır. Sentetik vücutta sayım eşiği 0,30 (~18°), gösterimdeki kaçış 0,46 (28°), 0,70 ise ~43°'dir. Kayıt modu etiketleriyle `report --sweep` taranır (03).
- Deneme geçerliliğini etkilemez: geniş kaçış da kaçıştır, yalnız uyarılır. Art arda iki denemede uyarılır, tek bir büyük kaçış uyarı almaz.

**Duck (`duck`, version 2):** metrik adları kaynaktaki gibi; `height_l = heightOverShoulders2d(nose, left_ankle)`, `height_r = heightOverShoulders2d(nose, right_ankle)`, `head_height = avg(height_l, height_r)`. Ölçek kaynaktan farklıdır: sentetik vücutta yeni değer / kaynak `chainHeight` oranı ayakta ve yana eskivde 4,545, derin duck'ta 4,59'dur (neredeyse orantılı). Kaynak eşikleri her eşiğin kendi derinliğindeki oranla taşınır: `start: { enter: 4.23, exit: 4.16 }`, `target: { enter: 3.94, exit: 4.00 }`, `attemptMinExcursion: 0.12` (kaynakta denemenin kesinleştiği 0,885 → 4,04), `readyPose`'ta `head_height > 4.18`, `overlay.headTarget.height: 3.94`. Eşiğe %1'den yakın sentetik durumlarda sonuç kaynaktan ayrılabilir (bu yüzden eşdeğerlik testi eşikten uzak durumlarla yapılır; golden dizileri T1.2'de). Uygulama kesikli çizgiyi `ayak bileği.y − height · omuz genişliği` yüksekliğine çizer (12). **Risk:** ayakta değer kişinin boy / omuz genişliği oranına bağlıdır (kaynak `chainHeight` ise kişiden bağımsızdır, dik = 1). Başlangıç bölgesi ayakta değerin yalnız ~%2,6 altındadır; geniş omuzlu bir kullanıcı ayaktayken başlangıç bölgesine girmeyebilir. Kalibrasyon (03) farklı vücut tiplerinden kayıtla bunu ölçer; sapma bölgeleri aşarsa set başı ayakta duruşa göre oran (açık soru 6 seçenek b) yeniden değerlendirilir.

## Yeni şablonlar
Yeni bir hareketin tasarım akışı:
1. Metrikler, `rep.metric`, hatalar ve TR/EN metinler JSON olarak yazılır; eşikler geniş bir taslaktır (`status: "draft"`).
2. `solo-calibrate validate` çalıştırılır.
3. Kayıt modunda (09) etiketli kayıt alınır.
4. `solo-calibrate suggest` tekrar eşiklerini önerir (03 "Şablon önerisi").
5. `report --sweep` ile hata eşikleri taranır.
6. Etiketli kayıtlarda pilot ölçütleri (sayım ≥ %95, yanlış uyarı ≤ %10; 13) sağlanınca şablon `calibrated` olur. Onay kapısı yoktur (00 açık soru 1 kararı).

Aşağıdaki eşikler sentetik verilerle **başlangıç değerleridir**; hepsi `draft`'tır ve kayıt modunun etiketli kayıtlarıyla kalibre edilir (03, 09). `howTo` ve `cue` metinleri yaygın kabul gören tekniğe göre yazılır ve pilot geri bildirimiyle güncellenir.

**Ortak başlangıç değerleri (T2.8, bu dosyada ayrıca yazılmayan alanlar):**
- Bu projenin bütün şablonlarında `camera.minVisibility: 0.5` (Vision güven ölçeği, kalibrasyonla); her şablon `vision19` 2B'de (H2) yüklenir (test).
- Hatalarda `cooldownMs: 4000`, `minConsecutiveReps: 1`, `affectsValidity: false` (aksi yazılmadıkça); `torso_forward` (lunge) `minConsecutiveReps: 2` (kaynak `excessive_forward_lean` gibi).
- `smoothing`: eskivler ve jumping jack `one_euro` 2.0 / 0.7 (kaynak eskivler), lunge 1.0 / 0.05 (kaynak squat).
- `squat` (yandan): kaynak eşikleri aynen; `knee_angle_near` → `angle2d`; `knee_valgus` metrikleri ve hatası **yok** (diz içe kaçma yandan görünmez; önden squat MVP şablon setinde yok). `pushup`: `angle` → `angle2d`, eşikler aynen.
- `reverse_lunge`: `attemptMinExcursion: 20`, `readyPose: knee_near > 165 for 1500ms`, `minVisibleLandmarks` yalnız yakın taraf (`near_shoulder`, `near_hip`, `near_knee`, `near_ankle`). Tekrar metriği `knee` (`min`) uzak bacak görünmezse yakın bacağı kullanır; ama hata ve `readyPose` ifadesi kullandığı metriklerin bütün noktaları görünmeden değerlendirilmez (ref 04 görünürlük kuralı), yandan uzak bacak çoğu zaman eşiğin altındadır. Bu yüzden derinlik hatası ve hazır duruş yakın bacağın açısıyla (`knee_near`) yazılır (T2.8 bulgusu).
- `jumping_jack`: `attemptMinExcursion: 0.3`; `minVisibleLandmarks`: burun, omuzlar, bilekler, kalçalar.
- `bob_weave_*`: `rep` ve `camera` duck ile aynı, `smoothing` eskivlerle aynı.
- Ad, `howTo`, `setupHint` ve `cue` metinleri taslaktır; pilot geri bildirimiyle güncellenir.

### Lean back (`lean_back`)
Yüksek tekmeye (ve düz yumruğa) karşı gövdeyi arka bacağın üzerine geriye yatırma; çene içeride, gözler önde, eller yukarıda.
- **Teknik modu: yandan.** Tekrar metriği `lean = sagittalLean2d(nose, near_hip)` (artan yön): baş kalçanın arkasına geçtikçe büyür. `start: { enter: 0.05, exit: 0.10 }`, `target: { enter: 0.30, exit: 0.25 }`, `attemptMinExcursion: 0.06`, `minDurationMs: 250`, `maxDurationMs: 2500`.
- **Refleks modu: ayrı şablon `lean_back_front`, önden, yalnız H1.** Şablon formatı tek bir metrik seti taşır; yandan 2B ve önden 3B tanım aynı dosyada olamaz, bu yüzden refleks sürümü ayrı bir şablondur. Tekrar metriği world'den: `lean = avg(sagittalLean(nose, left_hip), sagittalLean(nose, right_hip))` (`nose` 3B'de `centerHead` vekilidir, 03 H1). Bölgelerin başlangıç değerleri teknik sürümle aynıdır; kalibrasyonla ayrı belirlenir. Hatalar: `too_far` (aşağıdaki gibi, güvenlik için) ve `guard_dropped` (slip ile aynı, `guard_l`/`guard_r`; önden görünümde `near_` kullanılmaz). `readyPose`: `guard_l > -0.3 and guard_r > -0.3 and lean < 0.08 for 1000ms`. `overlay.headTarget` yoktur (refleks modunda balon çizilmez, 12). H1 doğrulanmazsa şablon dosyası oluşturulmaz; `lean_back_front` ve `high_kick` katalogda yer almaz (05).
- Hatalar (`lean_back`):
  - `guard_dropped` (minor, `during_rep`, `holdMs: 200`): `guard_near < -0.5` (yandan) — "Ellerin yukarıda kalsın" / "Keep your hands up".
  - ~~`forward_lean_start` (`at_start: lean < -0.05`)~~ **çıkarıldı (T2.8 bulgusu):** `at_start` tekrar metriğinin `start.exit`'i geçtiği karede değerlendirilir (ref 04); o karede `lean` ≈ 0,10 olduğundan koşul hiç sağlanamaz. Yerine `readyPose` öne eğik olmayan duruşu ister (`lean > -0.15`; gardda dik duruşta baş kalçanın biraz önündedir, sentetik vücut ≈ −0,065); set içinde öne eğik başlamayı yakalamak gerekirse ayrı bir metrik (ör. gövde `sagittalLean2d(near_shoulder, near_hip)`) pilot kayıtları gerektirirse eklenir.
  - `too_far` (major, `at_turn`): `lean > 0.6` — aşırı geriye yatma, denge kaybı riski — "Çok geriye gitme, dengeni koru" / "Don't lean back too far, stay balanced". `major` olduğu için art arda iki denemede güvenlik duraklatması (ref 05).
- `readyPose` (`lean_back`): `guard_near > -0.3 and lean > -0.15 and lean < 0.08 for 1000ms`.
- `overlay.headTarget` (`lean_back`): yandan görünüm için `back: 0.30` (yeni opsiyonel alan; yalnız çizim, 12).

### Bob & weave (`bob_weave_left`, `bob_weave_right`)
Kroşenin altından eğilip yana geçme: baş aşağı iner, alt noktada yana kayar, karşı tarafta doğrulur. Duck ile slip'in birleşimi. Yön, **başın alt noktada kaydığı taraftır** (kişinin solu/sağı), saldırıya göre değil; saldırı eşlemesi 05'tedir.
- Görünüm: front. `minVisibleLandmarks`: duck ile aynı (baştan ayağa).
- Tekrar metriği: duck'ın `head_height = avg(heightOverShoulders2d(nose, left_ankle), heightOverShoulders2d(nose, right_ankle))` (azalan). Bölgeler duck ile aynı başlangıç değerleri.
- Ek metrikler: `head_left` / `head_right` (`slip_left`'teki `lateralLean2d` tanımları).
- Hatalar:
  - `no_weave` (minor, **`affectsValidity: true`**, `never_in_rep`): tekrar boyunca baş hiç yana kaymadı; `bob_weave_left` için `never_in_rep: head_left >= 0.15`. (Sürüm 2, 2026-12-22: önceki `at_turn` kuralı yalnız en alçak kareye bakıyordu. Doğru tekrarda önce eğilinir, sonra kayılır; en alçak kare çoğu kez kaymadan öncedir ve doğru tekrar hatalı sayılabiliyordu, AC-4.19.) Yana kaymayan deneme bob & weave sayılmaz (`faulty`); refleks sınıflandırıcısı onu duck olarak değerlendirir (05). Cue: "Eğilirken yana da geç" / "Weave to the side as you dip".
  - `weave_before_dip` (minor, `at_start`): denemeye yana kayarak başlama (önce slip, sonra eğilme), `head_left > 0.20` — "Önce eğil, sonra yana geç" / "Dip first, then weave".
  - `guard_dropped`: duck ile aynı.
- `readyPose`: duck ile aynı.
- `overlay.headTarget`: `{ "height": <target.enter>, "lateral": 0.15, "sides": ["left"] }`; çizimde balon kesikli çizginin altında, ilgili tarafta (12).

### Check (`check`, v1.0)
Alçak tekmeye karşı kaval kemiğiyle blok: ön (veya arka) diz kalkar ve dışa açılır, kaval kemiği dik ya da hafif dışa eğik, ayak bileği dizin altında kalır.
- Görünüm: front (refleks modunda diğer tepkilerle aynı kadraj).
- Tekrar metriği: `knee_lift = max(diffY(left_knee, left_hip), diffY(right_knee, right_hip))` (artan). `start: { enter: -0.70, exit: -0.60 }`, `target: { enter: -0.20, exit: -0.30 }`.
- Ek metrikler (pozitif = dışa): `knee_out_l = lateralLean2d(left_knee, left_hip)` (sol diz kişinin soluna), `knee_out_r = lateralLean2d(right_hip, right_knee)` (argümanlar ters: sağ diz kişinin sağına gidince pozitif). `shin_l = angleFromVertical(left_ankle, left_knee)`, `shin_r` aynı (ayak bileğinden dize: dik kaval 0°; ters sıra 180° verir, 2026-12-20 düzeltmesi).
- Hatalar:
  - `knee_not_out` (minor, `at_turn`): `max(knee_out_l, knee_out_r) < 0.10` — kalkmayan bacağın değeri ~0 olduğundan `max` kalkan bacağı seçer. "Dizini dışa aç" / "Turn your knee out".
  - `foot_forward` (minor, `at_turn`): kaval kemiği öne uzamış (teep'e benziyor): `max(shin_l, shin_r) > 45` — "Kaval kemiğin dik kalsın" / "Keep your shin vertical".
  - `guard_dropped`: slip ile aynı.
- Not: Vision'da ayak ucu yoktur; ayak açısı ölçülmez (03).

### Teep sıralama hatası (v1.0)
Bu projenin `teep` şablonuna yeni hata (şablon sürümü artar):
- Ek metrikler: `kick_knee_l = angle2d(left_hip, left_knee, left_ankle)`, `kick_knee_r` aynı; `knee_height_l/r = diffY(left_knee, left_hip)`.
- Hata `extended_before_chamber` (minor, `affectsValidity: false`, `minConsecutiveReps: 1`):
```
"check": "sequence: (kick_knee_l > 150 and kick_height_l > -0.9) or (kick_knee_r > 150 and kick_height_r > -0.9) before max(knee_height_l, knee_height_r) > -0.2"
```
  Okunuşu: bacak, diz kalça hizasına kalkmadan düzleşip yükselmişse. Cue: "Önce dizini kaldır, sonra it" / "Lift your knee first, then push".

### Ters lunge (`reverse_lunge`, MVP)
Arka bacakla geri adım, iki diz ~90°'ye iner, başlangıca dönülür. Kalça, arka bacak ve tek ayak dengesi için.
- Görünüm: side. Tekrar metriği: `knee = min(angle2d(left_hip, left_knee, left_ankle), angle2d(right_hip, right_knee, right_ankle))` (azalan). `start: { enter: 160, exit: 150 }`, `target: { enter: 100, exit: 110 }`, `minDurationMs: 800`, `maxDurationMs: 6000`.
- Hatalar: `insufficient_depth` (`at_turn: knee_near > 100`, `affectsValidity: true`; `knee_near = angle2d(near_hip, near_knee, near_ankle)`), `torso_forward` (`at_turn: angleFromVertical(near_hip, near_shoulder) > 30`), `knee_past_toe` **yok** (ayak ucu yok; yerine bir kural aranır, açık soru 2).
- Taraf: kullanıcı bacakları sırayla değiştirir; sayım iki bacağı birlikte sayar.

### Jumping jack (`jumping_jack`, MVP)
Isınma ve kondisyon. Kollar yukarı + bacaklar açık, sonra başlangıç.
- Görünüm: front. Tekrar metriği: `arms = min(diffY(left_wrist, nose), diffY(right_wrist, nose))` (artan: bilekler burnun üstüne çıkınca). `start: { enter: -1.0, exit: -0.8 }`, `target: { enter: 0.1, exit: 0.0 }`, `minDurationMs: 300`, `maxDurationMs: 2500`.
- Hata: MVP'de yok; yalnız kollar sayılır. Bacakların açılıp açılmadığını ölçmek için yatay mesafe fonksiyonu (`diffX`) gerekir, kapalı listede yok (açık soru 3).
- `readyPose`: `arms < -0.9 for 800ms` (kollar yanda).

## Dövüş destek şablonları (v1.0, 2026-12-04)
Dövüşü destekleyen antrenman setleri (06 "Dövüş destek setleri") için şablon adayları. Yeni motor ya da yeni şablon türü gerekmez: `reps` ve v1.0'da tanımlanan `hold` tipi yeter. Tek istisna `jump_rope`'un durumlu metriğidir (açık soru 4). MVP'ye hiçbir şablon eklenmez.

**Ölçülebilirlik kuralı:**
- Her hareket için hangi görünümden (`front`/`side`) ve hangi metrikle ölçüldüğü bu tabloya yazılır.
- Tek kameradan, tek açıdan güvenilir ölçülemeyen hareket şablon olmaz. Ya aşağıdaki "Kapsam dışı hareketler" tablosuna girer ya da kamerasız, sesli zamanlayıcıyla rehberli verilir (06 `guided`). Rehberli adımda sayım ve form denetimi yoktur, ekranda da öyle söylenir.
- Kuvvet ve hız ölçülmez (00 "Kapsam dışı"). Tekrar sayısı ve tutuş süresi gösterilir; dakikada tekrar gibi bir hız birimi gösterilmez.

Metrikler **taslaktır**. Tanım (bölgeler, hatalar, `howTo`, `cue`) bu dosyaya yazılmadan şablon dosyası oluşturulmaz (14 T8.10, T8.11, T8.21). "Risk", Vision 2B ile ölçümün bozulma olasılığıdır; yüksek riskli şablon önce kayıt modunda (09) ölçülebilirliği gösterilmeden sete girmez.

| Grup | Hareket | Şablon | Görünüm | Metrik (taslak) | Ölçülebilirlik riski | Durum |
|---|---|---|---|---|---|---|
| Raunt formatlı kondisyon | Burpee | `burpee` | side | Tekrar: `stand = diffY(nose, near_ankle)` (azalan: yere inince düşer, kalkınca döner). Tek tekrar = ayakta → yerde → ayakta | **Yüksek:** yatay gövdede Vision güveni düşer; plank anında uzak taraf örtülür | v1.0, koşullu (önce kayıt modu ile doğrulama) |
| | Jumping jack | `jumping_jack` | front | Mevcut: `arms = min(diffY(left_wrist, nose), diffY(right_wrist, nose))` | Düşük | **MVP** (değişmez); setlerde `durationSec` ile |
| | Diz çekme (yerinde, sıralı) | `knee_drive` | front | Tekrar: `knee_lift = max(diffY(left_knee, left_hip), diffY(right_knee, right_hip))` (artan; `check` ile aynı metrik). Her diz bir tekrar | Orta: önden dizin öne çıkışı derinlikte görünmez, yalnız yükselişi ölçülür; hızlı tempoda yumuşatma tepeyi kırpabilir | v1.0 |
| | İp atlama taklidi (ipsiz, yerinde sıçrama) | `jump_rope` | front | Tekrar: `riseFromBaseline(nose)` (durumlu metrik, açık soru 4) | **Yüksek:** küçük sıçramada genlik gürültüye yakın; durumlu metrik ayrı onay ister | v1.0, koşullu (açık soru 4) |
| Çekirdek ve duruş dayanıklılığı | Plank | `plank` | side | `hold` koşulu: `hip_line = angle2d(near_shoulder, near_hip, near_ankle) > 160`. Hata (`during_hold`): kalça sarkması/yükselmesi, işaretli bir metrikle (tanım T8.4) | Orta: yer seviyesinde çekim; telefon alçak konmazsa vücut kadrajın altında kalır | v1.0 (T8.4) |
| | Tek ayak denge | `single_leg_balance` | front | `hold` koşulu: `foot_up = max(diffY(left_ankle, right_ankle), diffY(right_ankle, left_ankle)) > 0.15` (kalkan ayak bileği diğerinin üstünde) | Düşük | v1.0 (T8.4) |
| | Gard tutma süresi | `guard_hold` | front | `hold` koşulu: `guard_l > -0.3 and guard_r > -0.3` (05 gard tanımı) | Düşük | v1.0 (T8.4) |
| Mobilite | Kalça, omuz, boyun | — (şablon yok) | — | Ölçülmez: rehberli adımlar (06 `guided`, 04 "Adım gösterimleri") | Ölçülmez: hareket açıklığı tek açıdan güvenilir değil. Boyun yalnız izometrik ve uyarılı (06 Bölüm 2) | v1.0 içerik (rehberli); MVP'deki ısınma ve soğuma adımları sürer |
| Bacak ve itme dayanıklılığı | Squat | `squat` | side | Mevcut: `knee_angle_near` (`angle2d`) | Düşük | **MVP** (değişmez); setlerde `durationSec` ile |
| | Ters lunge | `reverse_lunge` | side | Mevcut: `knee = min(angle2d(…))` | Düşük–orta (uzak bacak örtülür, 04 T2.8 bulgusu) | **MVP** (değişmez) |
| | Şınav | `pushup` | side | Mevcut: dirsek `angle2d` | Orta: yer seviyesinde çekim | **MVP** (değişmez) |

- `knee_drive` ile `knee_strike` (v1.0, yandan, teknik) ayrıdır: `knee_drive` kondisyon için önden, sıralı ve tempolu diz kaldırmadır. Kalçanın öne itilmesi ve gövdenin geriye yatması değerlendirilmez.
- Bir set içinde aynı devre turundaki hareketler aynı görünümü taşır (06 "Dövüş destek setleri", AC-6.8). Bu yüzden raunt formatlı kondisyon önden, bacak ve itme dayanıklılığı yandan hareketlerle kurulur.

### Temel vücut ağırlığı hareketleri (v1.0, 2026-12-06)
**Karar (kullanıcı, 2026-12-06):** ekipmansız temel vücut ağırlığı hareketlerinin hepsi üründe bulunur. Yalnız koşu ve barfiks (bar ya da halka gerektiren hareketler) dışarıda kalır. *(Barfiks ve asılı kalma T8.38 ile ayrıca değerlendirilir; v1.1'e ertelendi, karar: PM, 2027-01-01.)* Yukarıdaki "Dövüş destek şablonları" tablosundaki hareketler de bu listenin parçasıdır ve tanımları orada kalır.

Bir hareket üç yoldan biriyle verilir:
- **Sayımlı:** şablon dosyası vardır; kamera tekrarı ya da tutuşu sayar ve form uyarısı verir.
- **Önce rehberli:** ölçülebilirlik riski yüksektir. Hareket, şablonu kayıt modunda pilot ölçütlerini sağlayana dek (AC-4.11) kamerasız, sesli zamanlayıcılı bir adım olarak verilir (06 "Rehberli hareket adımı"). Ekranda bunun sayılmadığı yazar. Ölçüt sağlanınca setler sayımlı şablonu kullanır.
- **Yalnız rehberli:** tek açıdan ölçülemez; şablonu olmaz.

Metrikler taslaktır ve sentetik vücutla başlar; eşikler kayıtlarla kalibre edilir (yukarıdaki "Yeni şablonlar" akışı). Ortak başlangıç değerleri ve görünürlük kuralı geçerlidir. `near_` yandan görünümde kameraya yakın taraftır.

| Grup | Hareket | `id` | Görünüm | Metrik (taslak) | Ölçülebilirlik riski | Veriliş |
|---|---|---|---|---|---|---|
| Bacak | Sıçramalı squat | `jump_squat` | side | `squat` ile aynı: `knee_angle_near` (azalan). Sıçrama yüksekliği ölçülmez | Düşük–orta: kalkışta hareket bulanıklığı | Sayımlı |
| | Öne lunge | `forward_lunge` | side | `reverse_lunge` ile aynı metrik, bölgeler ve hatalar | Düşük–orta: uzak bacak örtülür | Sayımlı |
| | Yana lunge | `side_lunge` | front | `knee = min(angle2d(left_hip, left_knee, left_ankle), angle2d(right_hip, right_knee, right_ankle))` (azalan). Her taraf bir tekrardır | Orta: bükülen bacak kameraya açılı durur; 2B açı gerçek açıdan büyük görünür | Sayımlı |
| | Duvarda oturma | `wall_sit` | side | `hold`: `knee_near > 70 and knee_near < 115` | Düşük | Sayımlı (`hold`, T8.4) |
| | Köprü | `glute_bridge` | side | `hip_ext = angle2d(near_shoulder, near_hip, near_knee)` (artan; sırtüstü ~120°, köprüde ~170°) | **Yüksek:** sırtüstü yatan vücutta güven düşer | Önce rehberli |
| | Parmak ucunda yükselme | `calf_raise` | side | `riseFromBaseline(nose)` (durumlu metrik, açık soru 4) | **Yüksek:** genlik birkaç santimdir; Vision'da topuk yok | Önce rehberli |
| İtme | Dizde şınav | `knee_pushup` | side | `pushup` ile aynı dirsek `angle2d`. `readyPose`'ta dizler yerde: `angle2d(near_hip, near_knee, near_ankle) < 140` | Orta: yer seviyesinde çekim | Sayımlı |
| | Pike şınav | `pike_pushup` | side | Dirsek `angle2d` (azalan). `readyPose`'ta kalça yukarıda: `angle2d(near_shoulder, near_hip, near_ankle) < 120` | Orta | Sayımlı |
| | Sandalyede dips | `chair_dips` | side | `elbow = angle2d(near_shoulder, near_elbow, near_wrist)` (azalan, ~170° → ~90°). `howTo`: sabit, kaymayan sandalye; omuzda ağrı varsa durulur | Orta: sandalye eli ve kalçayı örtebilir | Sayımlı |
| Çekirdek | Yan plank | `side_plank` | front | `hold`: `max(angle2d(left_shoulder, left_hip, left_ankle), angle2d(right_shoulder, right_hip, right_ankle)) > 160 and min(angleFromVertical(left_hip, left_shoulder), angleFromVertical(right_hip, right_shoulder)) > 45` (vücut düz ve yatık; ayakta duruş tutuş sayılmaz) | Orta: yan yatan gövde | Sayımlı (`hold`, T8.4) |
| | Crunch | `crunch` | side | `trunk = angle2d(near_shoulder, near_hip, near_knee)` (azalan) | **Yüksek:** sırtüstü; genlik küçük | Önce rehberli |
| | Mekik | `situp` | side | `crunch` ile aynı `trunk`, daha geniş bölgeler | **Yüksek:** sırtüstü | Önce rehberli |
| | Bacak kaldırma | `leg_raise` | side | `hip = angle2d(near_shoulder, near_hip, near_ankle)` (azalan, ~180° → ~90°) | **Yüksek:** sırtüstü | Önce rehberli |
| | Bisiklet crunch | `bicycle_crunch` | — | Ölçülmez: çapraz dönüş tek açıdan görünmez | — | Yalnız rehberli |
| | Superman | `superman` | side | `hold`: `diffY(near_wrist, near_hip) > 0.10 and diffY(near_ankle, near_hip) > 0.05` (yüzüstü; el ve ayak bileği kalçanın üstünde) | **Yüksek:** yüzüstü yatan vücut | Önce rehberli |
| | Mountain climber | `mountain_climber` | side | `knee_in = min(angle2d(left_shoulder, left_hip, left_knee), angle2d(right_shoulder, right_hip, right_knee))` (azalan). Her diz bir tekrardır | **Yüksek:** yatay gövde; uzak bacak örtülür | Önce rehberli |
| Kardiyo | Skater | `skater` | front | `foot_up` (`single_leg_balance` ile aynı, artan). Her tek ayak inişi bir tekrardır; yana kayma ölçülmez (`diffX` gerekmez) | Orta | Sayımlı |
| | Kıç tekmesi | `butt_kick` | front | `foot_up` (artan): topuk geride kalkınca ayak bileği diğerinin üstüne çıkar | Orta: önden geriye kalkış kısa görünür | Sayımlı |
| | Yüksek diz | — | — | `knee_drive` şablonudur (yukarıda) | — | Sayımlı |

- Squat, ters lunge, şınav, jumping jack (MVP), `knee_drive`, `burpee`, `jump_rope`, `plank`, `single_leg_balance`, `guard_hold` yukarıdaki tablolardadır.
- "Önce rehberli" hareketin şablon dosyası `draft` olarak yazılabilir ve kayıt modunda denenir. Ancak AC-4.11 sağlanmadan hiçbir sete şablon olarak girmez; setlerde yerine rehberli adımı bulunur.
- Bu listede olmayan bir temel vücut ağırlığı hareketi istenirse aynı kurallarla (tablo satırı, görünüm, metrik, risk, veriliş) eklenir.

**Sayımlı şablonların tanımları (T8.21, 2026-12-08):** hepsi `version: 1`, `draft`. Ortak başlangıç değerleri (yukarıda) geçerlidir. `smoothing` için önden hareketler `one_euro` 2.0 / 0.7, yandan hareketler 1.0 / 0.05 kullanır. Eşikler sentetik vücutlardan çıkarılır ve kayıtlarla kalibre edilir.
- **`jump_squat`** (side, `standing`): metrikler `squat` ile aynıdır (`knee_angle_near`, `torso_lean`). Sıçramalı squatta iniş paralelden yüksektir:
  - bölgeler `start: { enter: 160, exit: 150 }`, `target: { enter: 110, exit: 120 }`, `attemptMinExcursion: 20`, `minDurationMs: 500`, `maxDurationMs: 4000`;
  - hatalar: `insufficient_depth` (`at_turn: knee_angle_near > 110`, `affectsValidity: true`, "Biraz daha aşağı in") ve `excessive_forward_lean` (`squat` ile aynı);
  - `readyPose: knee_angle_near > 165 for 1500ms`; `overlay.targetLine` vardır.
- **`forward_lunge`** (side, `standing`): metrikler, bölgeler, hatalar, `readyPose` ve `overlay` `reverse_lunge` ile aynıdır; yalnız `howTo` ve kurulum metni farklıdır.
- **`side_lunge`** (front, `standing`):
  - metrikler `knee_l`, `knee_r` (`angle2d`), `knee = min(knee_l, knee_r)`;
  - bölgeler `start: { enter: 160, exit: 150 }`, `target: { enter: 115, exit: 125 }`, `attemptMinExcursion: 20`, `minDurationMs: 800`, `maxDurationMs: 6000`;
  - hata: `insufficient_depth` (`at_turn: knee > 115`, `affectsValidity: true`, "Kalçanı geriye it, biraz daha in");
  - `readyPose: knee > 165 for 1500ms`;
  - `minVisibleLandmarks`: iki kalça, iki diz, iki ayak bileği. Hedef çizgisi yoktur.
- **`knee_pushup`** (side, `horizontal`):
  - metrikler `elbow_angle` (`pushup` ile aynı), `body_line = angle2d(near_shoulder, near_hip, near_knee)`, `hip_offset = signedOffset(near_shoulder, near_hip, near_knee)`, `knee_bend = angle2d(near_hip, near_knee, near_ankle)`;
  - bölgeler ve `partial_range` `pushup` ile aynıdır; `hip_sag` ve `hip_pike` `pushup` ile aynıdır, omuz–diz çizgisine göre;
  - `readyPose: elbow_angle > 160 and body_line > 160 and knee_bend < 140 for 1500ms`; `overlay.targetLine` vardır.
- **`pike_pushup`** (side, `horizontal`):
  - metrikler `elbow_angle` ve `pike = angle2d(near_shoulder, near_hip, near_ankle)`;
  - bölgeler `start: { enter: 155, exit: 145 }`, `target: { enter: 105, exit: 115 }`, `attemptMinExcursion: 20`, `minDurationMs: 700`, `maxDurationMs: 8000`;
  - hatalar:
    - `partial_range` (`at_turn: elbow_angle > 105`, `affectsValidity: true`, "Başını ellerinin arasına doğru indir");
    - `hips_dropped` (`during_rep: pike > 130`, minor, `minConsecutiveReps: 2`, "Kalçanı yukarıda tut");
  - `readyPose: elbow_angle > 160 and pike < 120 for 1500ms`. Hedef çizgisi yoktur: kol dikeye yakındır, çizgi baş hizasına düşer.
- **`chair_dips`** (side, `horizontal`; mesafe tahmini yapılmaz, 12 S1):
  - metrik `elbow = angle2d(near_shoulder, near_elbow, near_wrist)`;
  - bölgeler `start: { enter: 155, exit: 145 }`, `target: { enter: 100, exit: 110 }`, `attemptMinExcursion: 20`, `minDurationMs: 700`, `maxDurationMs: 8000`;
  - hatalar:
    - `partial_range` (`at_turn: elbow > 100`, `affectsValidity: true`, "Dirseklerin 90 dereceye yaklaşsın");
    - `too_deep` (`at_turn: elbow < 70`, minor, "Bu kadar derin inme, omzunu zorlama");
  - `readyPose: elbow > 160 for 1500ms`. Hedef çizgisi yoktur.
- **`skater`** ve **`butt_kick`** (front, `standing`):
  - metrik `foot_up = max(diffY(left_ankle, right_ankle), diffY(right_ankle, left_ankle))` (artan);
  - bölgeler `start: { enter: 0.10, exit: 0.15 }`, `target: { enter: 0.35, exit: 0.30 }`, `attemptMinExcursion: 0.15`, `minDurationMs: 250`, `maxDurationMs: 2500`;
  - hata yoktur, yalnız sayılır (`jumping_jack` gibi); `readyPose: foot_up < 0.08 for 800ms`;
  - `minVisibleLandmarks`: iki kalça, iki diz, iki ayak bileği. Hedef çizgisi yoktur.
- Uyarı metinleri TR/EN şablonun `cue` alanındadır. Her şablonun bir gösterimi vardır (`exercises/demos/<id>.json`, AC-4.10).

### Ek hareketler (2026-12-20)
**Karar (kullanıcı, 2026-12-20):** "eklenebilecek bütün hareketler" eklenir. Liste, yaygın ekipmansız vücut ağırlığı listeleri ve evde Muay Thai antrenmanı kaynaklarından (teep ve diz drilleri, burpee, sıçramalı kondisyon) derlendi ve ölçülebilirlik kuralıyla süzüldü: tek kamera, tek açı, `vision19` 2B, mevcut metrik türleri. Yeni metrik türü (`riseFromBaseline`: `calf_raise`, `jump_rope`), dönüş ölçümü (`standing_rotation`, `bicycle_crunch`, Russian twist) ve kadrajdan çıkan hareketler (bear crawl, inchworm) eklenmez. Elin genişliğinden başka farkı olmayan şınav türleri (geniş, elmas) yandan ayırt edilemediği için ayrı şablon olmaz. `hold` gerektirenler (`plank`, `side_plank`, `wall_sit`, `single_leg_balance`, `guard_hold`, `superman`) T8.4 ile gelir.

Yeni şablonların hepsi `draft`'tır; eşikler aşağıdaki sentetik vücutlardan çıkarıldı ve kayıtlarla kalibre edilir. `smoothing` önden `one_euro` 2.0 / 0.7, yandan 1.0 / 0.05; kaynaktan türetilen vuruşlar kaynağın 3.0 / 1.0'ını korur. Her şablonun bir gösterimi vardır (AC-4.10). Bir tekrarı onaylayıp hedefe ulaşmayan deneme `insufficient_depth` (minor, `affectsValidity: true`, eşik `target.enter`) ile `faulty` olur; teep, diz vuruşu ve check kendi hatalarını taşır. İstisna: yandan iki tarafı birlikte okuyan `donkey_kick` ve `mountain_climber`. Uzak tarafın görünürlüğü eşiğin altında kaldığı için motor bu metrikle hata değerlendirmez (hata, kullandığı noktalar görünürse değerlendirilir). Bu ikisinde hata yoktur, kısa tekrar `incomplete` olur ve hazır duruş yakın taraftan ölçülür.

| Grup | Hareket | `id` | Görünüm | Tekrar metriği | Risk | Veriliş |
|---|---|---|---|---|---|---|
| Teknik (vuruş ve blok) | Teep | `teep` | side | kaynaktaki `kick_height = max(diffY(ankle, hip))` (artan) | Orta: hızlı vuruşta bulanıklık | Sayımlı |
| | Diz vuruşu | `knee_strike` | side | kaynaktaki `knee_height = max(diffY(knee, hip))` (artan) | Orta | Sayımlı |
| | Check | `check` | front | `knee_lift` (yukarıda "Check") | Orta | Sayımlı |
| Bacak | Sumo squat | `sumo_squat` | front | `knee = min(angle2d(hip, knee, ankle))` (azalan) | Orta: önden dizler dışa açıldığı için açı görünür | Sayımlı |
| | Çapraz lunge | `curtsy_lunge` | front | `hip_height = avg(diffY(left_hip, left_ankle), diffY(right_hip, right_ankle))` (azalan) | Orta: önden diz bükümü görünmez, kalça yüksekliği ölçülür; bacak/gövde oranı kişiye göre değişir | Sayımlı |
| | Split squat | `split_squat` | side | `reverse_lunge` ile aynı metrik, bölgeler ve hatalar | Düşük–orta | Sayımlı |
| | Good morning | `good_morning` | side | `hip_angle = angle2d(near_shoulder, near_hip, near_knee)` (azalan) | Düşük | Sayımlı |
| | Köprü | `glute_bridge` | side | `hip_ext` (yukarıdaki tablo; artan) | **Yüksek:** sırtüstü | Önce rehberli |
| | Donkey kick | `donkey_kick` | side | `kick = max(diffY(knee, hip))` (artan: diz kalça hizasına) | **Yüksek:** dört ayak, yatay gövde | Önce rehberli |
| İtme | Eğimli şınav | `incline_pushup` | side | `pushup`'ın dirsek açısı | Orta: sandalye eli örtebilir | Sayımlı |
| | Ayaklar yüksekte şınav | `decline_pushup` | side | `pushup`'ın dirsek açısı | Orta | Sayımlı |
| Çekirdek | Crunch, mekik, bacak kaldırma, mountain climber | `crunch`, `situp`, `leg_raise`, `mountain_climber` | side | yukarıdaki tablo | **Yüksek** | Önce rehberli |
| Kardiyo | Yüksek diz | `knee_drive` | front | `knee_lift = max(diffY(knee, hip))` (artan) | Orta | Sayımlı |
| | Diz çekerek sıçrama | `tuck_jump` | front | `tuck = min(diffY(left_knee, left_hip), diffY(right_knee, right_hip))` (artan: iki diz birden) | Orta: havadaki an kısa | Sayımlı |
| | Burpee | `burpee` | side | `stand = diffY(nose, near_ankle)` (azalan; hedef şınav duruşu) | **Yüksek** | Önce rehberli |

**Önce rehberli şablonlar (`ExerciseCatalog.trial`):** `glute_bridge`, `donkey_kick`, `crunch`, `situp`, `leg_raise`, `mountain_climber`, `burpee`, `superman` (T8.4). Şablon dosyası vardır ve kayıt modunda denenir (T8.23). AC-4.11 sağlanana dek hiçbir hazır antrenmana ya da sete girmez. Tek hareket olarak açılabilir; kartta ve listede "ölçüm denemede" etiketi taşır (12).

**Tanımlar** (hepsi `reps`, `minVisibility: 0.5`; bölgeler `start: {enter, exit}`, `target: {enter, exit}`, sonra `attemptMinExcursion`, `minDurationMs`–`maxDurationMs`):
- **`teep`** (version 2, `derivedFrom` teep v1): kaynak metrikleri, bölgeleri (`-1.4/-1.2`, `-0.3/-0.5`), `readyPose` (`guard_near > -0.3 for 1000ms`) ve hataları (`guard_dropped`, `excessive_lean`) aynen kalır; ad, `howTo` ve `posture: standing` eklenir. "Teep sıralama hatası" `sequence:` konumunu gerektirir; motorda yoktur, o hata eklenince sürüm 3 olur.
- **`knee_strike`** (version 2, `derivedFrom` knee_strike v1): teep gibi; bölgeler `-0.7/-0.6`, `0.0/-0.1`.
- **`check`** (front): metrikler ve hatalar yukarıdaki "Check"teki gibi; bölgeler `-0.70/-0.60`, `-0.20/-0.30`, 0,15, 200–3000; `readyPose: guard_l > -0.3 and guard_r > -0.3 and knee_lift < -0.7 for 1000ms`. Yalnız teknik şablonudur; refleks kataloğuna girişi ayrı karardır (05).
- **`sumo_squat`** (front): `knee_l`, `knee_r`, `knee = min(…)`; `160/150`, `115/125`, 20, 800–6000; `readyPose: knee > 165 for 1500ms`.
- **`curtsy_lunge`** (front): `hip_h_l`, `hip_h_r`, `hip_height = avg(…)`; `1.55/1.45`, `1.20/1.30`, 0,15, 800–6000; `readyPose: hip_height > 1.55 for 1500ms`. Ayakta değer sentetik vücutta 1,69'dur; kalibrasyon kişiler arası farkı ölçer (gerekirse set başı ayakta değere göre oran, `duck` riski gibi).
- **`split_squat`** (side): `reverse_lunge`'ın metrikleri, bölgeleri, hataları, `readyPose`'u ve `overlay`'i; ad ve `howTo` farklı.
- **`good_morning`** (side): `hip_angle`, `knee_angle = angle2d(near_hip, near_knee, near_ankle)`; `165/155`, `110/120`, 20, 800–6000; hata `knees_bent` (minor, `at_turn: knee_angle < 140`, `minConsecutiveReps: 2`, "Dizlerin hafif bükük kalsın, eğilmeyi kalçadan yap"); `readyPose: hip_angle > 165 and knee_angle > 155 for 1500ms`.
- **`glute_bridge`** (side, `horizontal`): `hip_ext`; `135/140`, `165/160`, 10, 600–6000; `readyPose: hip_ext < 135 for 1000ms`.
- **`donkey_kick`** (side, `horizontal`): `knee_lift_l/r`, `kick = max(…)`, `kick_near = diffY(near_knee, near_hip)`; `-0.70/-0.60`, `-0.20/-0.30`, 0,15, 400–5000; hata yok; `readyPose: kick_near < -0.7 for 1000ms`.
- **`incline_pushup`**, **`decline_pushup`** (side, `horizontal`): `pushup`'ın metrikleri, bölgeleri, hataları ve `overlay`'i, ek olarak `slope = angleFromVertical(near_ankle, near_shoulder)`. Eğim hazır duruşta ayırt edilir: incline `slope < 58` (eller yüksekte, sentetik 48°), decline `slope > 80` (ayaklar yüksekte, sentetik 87°); normal şınav 70° ile ikisine de hazır sayılmaz. `readyPose: elbow_angle > 160 and body_line_angle > 160 and slope … for 1500ms`.
- **`crunch`** (side, `horizontal`): `trunk = angle2d(near_shoulder, near_hip, near_knee)`; `130/127`, `112/117`, 5, 500–5000; `readyPose: trunk > 130 for 1000ms`.
- **`situp`** (side, `horizontal`): aynı `trunk`; `130/120`, `80/90`, 20, 700–6000; `readyPose: trunk > 130 for 1000ms`.
- **`leg_raise`** (side, `horizontal`): `hip`; `165/155`, `110/120`, 20, 700–6000; `readyPose: hip > 165 for 1000ms`.
- **`mountain_climber`** (side, `horizontal`): `knee_in_l/r`, `knee_in = min(…)`, `knee_in_near = angle2d(near_shoulder, near_hip, near_knee)`; `165/155`, `115/125`, 20, 250–3000; hata yok; `readyPose: knee_in_near > 165 for 1000ms`. Her diz bir tekrardır.
- **`knee_drive`** (front): `knee_lift_l/r`, `knee_lift = max(…)`; `-0.70/-0.60`, `-0.30/-0.40`, 0,15, 200–2500; `readyPose: knee_lift < -0.7 for 800ms`. Her diz bir tekrardır. Hedef check'ten alçaktır (uyluk ~65°): hızlı tempoda yumuşatma tepeyi kırpar (yukarıdaki risk).
- **`tuck_jump`** (front): `tuck = min(knee_lift_l, knee_lift_r)`; `-0.70/-0.60`, `-0.30/-0.40`, 0,15, 250–2500; `readyPose: tuck < -0.7 for 800ms`.
- **`burpee`** (side, `standing`): `stand`; `2.8/2.6`, `1.3/1.5`, 0,3, 800–6000; `readyPose: stand > 2.8 for 1000ms`. Şınav duruşuna inmeyen squat thrust (yalnız çömelme) onaylanır ama hedefe ulaşmaz.
- Kurulum metinleri mevcut şablonlarınkiyle aynıdır (yandan ayakta, yandan yerde, sandalyeli, önden, gardlı).

### Tutuş hareketleri (`hold`, 2026-12-20)
**Karar (kullanıcı, 2026-12-20):** tutuş hareketleri de eklenir ("hold hareketlerini de ekle"). Yukarıdaki tablolarda `hold` ile işaretli altı hareket şablon olur. Hepsi `draft`'tır; ortak değerler `enterMs: 1000`, `graceMs: 500`'dür. `readyPose` tutuş koşuludur (`<condition> for 800ms`): kullanıcı pozisyonu alır, geri sayımdan sonra süre başlar.

| `id` | Görünüm | Duruş | `targetMs` | Grup (12) | Veriliş |
|---|---|---|---|---|---|
| `plank` | side | horizontal | 30000 | Çekirdek | Sayımlı |
| `side_plank` | front | horizontal | 20000 | Çekirdek | Sayımlı |
| `wall_sit` | side | standing | 30000 | Bacak | Sayımlı |
| `single_leg_balance` | front | standing | 30000 | Çekirdek | Sayımlı |
| `guard_hold` | front | standing | 60000 | Çekirdek | Sayımlı |
| `superman` | side | horizontal | 20000 | Çekirdek | Ölçüm denemede (`ExerciseCatalog.trial`) |

- **`plank`**: `hip_line = angle2d(near_shoulder, near_hip, near_ankle)`, `hip_offset = signedOffset(near_shoulder, near_hip, near_ankle)` (+ kalça yukarıda), `tilt = angleFromVertical(near_ankle, near_shoulder)` (ayakta ~0°, yatay ~90°). Koşul `hip_line > 150 and tilt > 55`. Hatalar: `hip_sag` (`hip_offset < -0.06`, `holdMs` 600) — "Kalçanı yukarı al, vücudun düz olsun" / "Lift your hips, keep your body straight"; `hip_high` (`hip_offset > 0.06`, `holdMs` 600) — "Kalçanı indir" / "Lower your hips".
- **`side_plank`**: `line_l/r = angle2d(<s>_shoulder, <s>_hip, <s>_ankle)`, `line = max(…)`; `tilt_l/r = angleFromVertical(<s>_hip, <s>_shoulder)`, `tilt = min(…)`. Koşul `line > 150 and tilt > 45` (ayakta duruş tutuş sayılmaz). Hata `hip_drop` (`line < 162`, `holdMs` 600) — "Kalçanı hizada tut" / "Keep your hips in line".
- **`wall_sit`**: `knee_near = angle2d(near_hip, near_knee, near_ankle)`. Koşul `knee_near > 70 and knee_near < 115`. Hata `too_high` (`knee_near > 105`, `holdMs` 1000) — "Biraz daha in, uyluğun yere paralel olsun" / "Go a little lower, thighs parallel to the floor".
- **`single_leg_balance`**: `foot_up_l = diffY(left_ankle, right_ankle)`, `foot_up_r = diffY(right_ankle, left_ankle)`, `foot_up = max(…)`. Koşul `foot_up > 0.15`. Hata yok. Her iki ayak sayılır; ayak değişimi yeni bir tutuştur.
- **`guard_hold`**: `guard_l = diffY(left_wrist, left_shoulder)`, `guard_r` aynı (05 gard tanımı). Koşul `guard_l > -0.3 and guard_r > -0.3`. Hata yok: elin düşmesi tutuşu bitirir.
- **`superman`**: `wrist_up = diffY(near_wrist, near_hip)`, `ankle_up = diffY(near_ankle, near_hip)`, `tilt = angleFromVertical(near_ankle, near_shoulder)`. Koşul `wrist_up > 0.10 and ankle_up > 0.05 and tilt > 55` (yüzüstü; ayakta kollar yukarıda sayılmaz). Hata yok.
- **Gösterim:** tutuş gösterimi pozisyona giriş, tutuş ve çıkıştır (`repsPerLoop` 0). AC-4.10'un tutuş karşılığı: iki döngüde tam iki `HOLD_STARTED`, iki `HOLD_ENDED`, hata yok ve her tutuş döngünün en az %40'ı.
- Sentetik vücutlar `SoloEngineTesting`'dedir. Her şablon için: pozisyondaki gürültülü dizi tutuşu başlatır ve süreyi doğru ölçer; ayakta duruş tutuş sayılmaz; `graceMs`'ten kısa bozulma tutuşu bölmez, uzun bozulma böler; hatalı pozisyon hatasını verir ve süreyi durdurmaz (AC-4.18).

### Ekipmanlı hareketler (2026-12-26, T8.37)
**Karar (kullanıcı, 2026-12-26):** dambıl ve direnç lastiği hareketleri eklenir. Yükü kamera göremez. Bu yüzden:
- uygulama tekrarı sayar ve aşağıdaki belirgin hataları söyler; "form doğru" ya da "daha ağır al" demez;
- dambılın ağırlığını kullanıcı yazar (12 T1), uygulama ağırlık önermez;
- `howTo` güvenlik cümlesi taşır: hafif başlama, lastikte sağlam bağlantı.

**Biçim eki `equipment`** (isteğe bağlı): `{ "type": "dumbbell" }` ya da `{ "type": "band", "anchor": "feet" | "front" | "back" | "top" }`. `anchor` yalnız lastikte ve zorunludur: ayak altı, önde sabit nokta, sırtın arkası, yukarıda sabit nokta. Alan yoksa hareket ekipmansızdır. Sayımı etkilemez; kütüphane süzgeci, sihirbaz (06), ağırlık alanı ve gösterim çizimi okur. Gösterimde dambıl iki elde kısa çubuk, lastik elden bağlantı noktasına çizgidir.

| Hareket | `id` | Ekipman | Görünüm | Tekrar metriği | Hatalar |
|---|---|---|---|---|---|
| Omuz press | `db_shoulder_press` | dambıl | front | `wrist_up = min(diffY(el bileği, burun))` (artan; kolu aşağı bırakmak tekrar sayılmaz) | `insufficient_depth`, `uneven_arms` |
| Biceps curl | `db_curl` | dambıl | side | `elbow` (azalan) | `insufficient_depth`, `torso_swing` |
| Eğilerek çekiş | `db_row` | dambıl | side | `elbow` (azalan); hazır duruşta gövde eğik | `insufficient_depth`, `torso_up` |
| Goblet squat | `goblet_squat` | dambıl | side | `squat` ile aynı | `squat` ile aynı |
| Romen deadlift | `db_rdl` | dambıl | side | `good_morning` ile aynı `hip_angle` | `insufficient_depth`, `knees_bent` |
| Lastikle çekiş | `band_row` | lastik, önde | side | `elbow` (azalan); hazır duruşta kol önde | `insufficient_depth`, `torso_swing` |
| Lastikle göğüs press | `band_chest_press` | lastik, sırtta | side | `arm_open = angle2d(near_hip, near_shoulder, near_elbow)` (artan) | `insufficient_depth`, `elbow_short` |
| Lastikle yana açış | `band_lateral_raise` | lastik, ayakta | front | `raise = min(angle2d(kalça, omuz, el bileği))` (artan) | `insufficient_depth`, `too_high` |
| Lastikli squat | `band_squat` | lastik, ayakta | side | `squat` ile aynı | `squat` ile aynı |
| Lastikle yukarıdan çekiş | `band_pulldown` | lastik, yukarıda | front | `wrist_up` (azalan) | `insufficient_depth`, `uneven_arms` |
- Lastikle yüze çekiş eklenmez: yandan bakışta üst kol kameraya doğru açılır, dirsek açısı 2B'de anlamını yitirir.
- Hepsi `draft`'tır; eşikler sentetik vücutlardandır ve kayıtlarla kalibre edilir. Dambıl eli örtebilir: el bileği güveni düşerse tekrar sayılmaz, yanlış sayılmaz.

### Kapsam dışı hareketler
Tek kameradan, tek açıdan güvenilir ölçülemedikleri ya da ürün ilkelerine (00) aykırı oldukları için şablon olmazlar ve sete girmezler.

| Hareket | Neden ölçülemez / neden dışarıda |
|---|---|
| Ağır yük antrenmanı (halter, kettlebell, makine; dambıl ve lastik için "Ekipmanlı hareketler") | Yük ölçülemez. Ağırlık altında form hatası sakatlık riskidir; tek açıdan güvenli denetlenemez (00 "Kapsam dışı") |
| Yer çalışması (grappling, yerde güreş) | Temas ve çok kişili pozisyon; tek kişilik takip varsayımı bozulur (00) |
| Gerçek koşu, mekik koşusu, sprint | Kişi 2–3 m'lik kadrajdan çıkar; mesafe ve hız ölçümü kapsam dışı |
| Gerçek iple atlama hızı, çift geçiş | İp görünmez; hız ölçümü kapsam dışı. Yalnız ipsiz taklit (`jump_rope`) koşullu adaydır |
| Sıçrama yüksekliği, tekme ve yumruk hızı ya da kuvveti | Kuvvet ve hız ölçümü yok (00) |
| Barfiks ve halka | Bar ya da halka gerekir; kadraj ve bar örtmesi (karar 2026-12-06). Sandalyede dips ev eşyasıyla yapılır ve "Temel vücut ağırlığı hareketleri"ndedir |
| Ped, torba, partnerle drill | Partner ve ekipman (00 "Kapsam dışı") |

## Kabul kriterleri
- AC-4.1: `exercises/` ve `exercises/source/` altındaki tüm şablonlar Swift doğrulayıcısından geçer (bilinmeyen alan, tanımsız metrik, döngüsel metrik = hata; `solo-calibrate validate`, CI).
- AC-4.2: `exercises/source/` altındaki dosyalar kaynak commit'teki dosyalarla bayt bayt aynıdır (sağlama toplamı listesi, CI); uygulama paketine girmez.
- AC-4.3: Her yeni metrik fonksiyonu için Swift'te birim testi ve anlık görüntü vardır: işaret yönü, aynalama (sol↔sağ), tanımsız geometri → `NaN`.
- AC-4.4: `lateralLean2d` ve `heightOverShoulders2d` ile yazılmış `slip_left`/`duck`'ın **başlangıç sürümü** (`version: 2`, kalibrasyondan önce), kaynak golden dizilerinin `vision19` indirgemesinde kaynak şablonla aynı tekrar ve hata sonucunu verir (eşdeğerlik testi). Golden kapsamı (açık soru 7 kararı): eşik salınımı ve eşik sınırındaki durumlar dışında kalır, `duck` için gürültüsü 0,003'ü aşan diziler de dışında kalır. Bu sürümün dondurulmuş kopyası `fixtures/equivalence/` altında tutulur; kalibrasyonla `exercises/` altındaki sürüm değişince test bu kopyayla çalışmaya devam eder. Kalibre sürümler gerçek kayıtlarla (03 "Kalibrasyon") ve anlık görüntülerle korunur.
- AC-4.5: `bob_weave_left`: yana kaymayan eğilme `faulty` + `no_weave` olur, yana kayan `valid` olur; ters yöne kayan `faulty` (sentetik test).
- AC-4.6: (v1.0) `sequence:` hatası: diz önce kalkarsa tetiklenmez, bacak önce düzleşirse tetiklenir, iki koşul hiç sağlanmazsa tetiklenmez (sentetik test).
- AC-4.7: (v1.0) `lead_`/`rear_`: aynı fixture orthodox'ta ve aynalanmış southpaw'da aynı sonucu verir.
- AC-4.8: `exercises/` altındaki her şablonda `howTo` vardır; eksikse test hatası.
- AC-4.9: `overlay.targetLine`: kurallara uymayan şablon reddedilir. `squat`, `pushup`, `reverse_lunge`, `jumping_jack`, `jump_squat`, `forward_lunge` ve `knee_pushup` sentetik dizilerinde hareketli nokta, karelerin en az %90'ında, rep metriği eşiğin ötesindeyken ve yalnız o zaman çizginin ötesindedir (test).
- AC-4.10: Her gösterim, `vision19` 2B karelerine çevrilip kendi şablonuyla motordan geçirildiğinde (görünürlük 1, iki döngü) döngü başına beklenen sayıda `valid` tekrar verir ve hata vermez. Yani gösterim doğru bir tekrardır. Dosyalar üreticinin çıktısıyla aynıdır; `DemoGenerator.recorded`'dakiler hariç (test).
- AC-4.11: (v1.0) "Dövüş destek şablonları" ve "Temel vücut ağırlığı hareketleri" tablolarındaki her yeni şablon (ör. `knee_drive`, `burpee`, `plank`, `jump_squat`, `crunch`) tablodaki görünüm ve metrikle `vision19` 2B'de yüklenir. Sentetik dizide (iki tohum, gürültülü) beklenen sayıda `valid` tekrar verir; `hold` şablonlarında beklenen tutuş süresini ±1 kare içinde verir (SoloEngine testi). Bir şablon kayıt modu (09) etiketli kayıtlarında pilot ölçütlerini (sayım ≥ %95, yanlış uyarı ≤ %10) sağlamadan `calibrated` olmaz (`solo-calibrate report`). "Yüksek" riskli şablon (`burpee`, `jump_rope` ve "Önce rehberli" olanlar) bu sağlanmadan hiçbir sete şablon olarak girmez.
- AC-4.15: "Ek hareketler" tablosundaki her şablon tablodaki görünümle `vision19` 2B'de yüklenir ve sentetik vücudunda (iki tohum, gürültülü): tam tekrarlar `valid`, hedefe ulaşmayan ama onaylanan tekrar `faulty` + kendi hatası (`donkey_kick` ve `mountain_climber`'da `incomplete`), hareketsiz duruş hiçbir şey saymaz ve hazır duruşu tutar. Teep tam uzanmayı sayar, diz çekmeyi (chamber) saymaz; check dışa açılmayan dizi `knee_not_out` ile uyarır; incline ve decline hazır duruşu normal şınavda tutmaz; burpee yalnız çömelmeyi `valid` saymaz (SoloEngine testi).
- AC-4.16: `ExerciseCatalog.trial`'daki şablonlar hiçbir hazır antrenman dosyasında geçmez (test).
- AC-4.13: Sentetik dizide 25°'lik kaçışlar `too_wide` uyarısı almaz; art arda iki 50°'lik kaçış uyarı alır ve tekrarlar geçerli sayılır. `slip_left`, `slip_right` ve `slip` için (SoloEngine testi).
- AC-4.12: (v1.0) `exercises/` altındaki her v1.0 kondisyon şablonunun `camera.views` alanı bu dosyadaki tablodaki görünümle aynıdır. Tabloda olmayan bir kondisyon şablonu ve "Kapsam dışı hareketler" tablosundaki bir hareketin şablonu bulunmaz (şablon listesini tabloya karşı denetleyen birim testi, `ProjectTemplateTests`).
- AC-4.22: (T8.39) `guided.crunch` ve `guided.leg_raise` adım gösterimleri şablonlarının gösterimiyle aynı kareleri kullanır; öteki `guided.*` adımlarının gösterimi `StepDemos`'tan üretilir (test).
- AC-4.14: (v1.0) "Temel vücut ağırlığı hareketleri" tablosundaki her hareketin, verilişine göre şablonu ya da rehberli adımı vardır: "Sayımlı" olanın şablonu; "Önce rehberli" ve "Yalnız rehberli" olanın `guided.<id>` adımı (TR/EN metin ve adım gösterimi). Koşu ve barfiks için şablon ya da adım yoktur (`ProjectTemplateTests`).

- AC-4.17: (T8.4) `hold` şeması: `rep`'li ya da `hold`'suz `hold` şablonu, `hold`'lu `reps` şablonu, `hold` şablonunda `during_hold` dışı konum, `reps` şablonunda `during_hold`, `major` ya da `affectsValidity: true` tutuş hatası ve aralık dışı süreler reddedilir. `HoldTracker`: giriş (`enterMs`), tolerans (`graceMs`), `heldMs`, hata tespiti, yeniden tespit ve `reset()` birim testle kapsanır. Kaynak golden'lar yeşil kalır.
- AC-4.18: (T8.4) "Tutuş hareketleri" tablosundaki her şablon tablodaki görünümle `vision19` 2B'de yüklenir; sentetik testleri ve gösterimi (AC-4.10 tutuş karşılığı) geçer.
- AC-4.19: (T8.30) Taslak denetimi: `exercises/` kökündeki her şablonun TR/EN adı, `howTo`'su, her hatasının TR/EN `cue`'su ve gösterimi vardır. Gösterimi 2–3 m'deki kişi boyuna (görüntü yüksekliğinin %45'i) küçültülüp gauss gürültüsü (σ 0,0015, iki tohum) eklenince üç döngüde tekrar sayısı doğru kalır (test). Bu denetim `calibrated` yerine geçmez: o yalnız etiketli gerçek kayıtlarla verilir (yukarıda madde 6).
- AC-4.20: (T8.35) Her gösterim ve her adım gösterimi çöp adamla çizilir, boş kalmaz ve figür çerçevesinden taşmaz (uygulama testi).
- AC-4.21: (T8.37) Ekipmanlı her şablon: tam, kısa, tam dizide geçerli, `insufficient_depth` ile hatalı, geçerli; duran vücut hazır duruşu verir ve sayılmaz; tablodaki hatalar tetiklenir; set sonunda kolu bırakmak tekrar sayılmaz (sentetik test). `anchor`suz lastik ve `anchor`lu dambıl doğrulamadan geçmez.

## Açık sorular
1. ~~**Hoca onayı:** lean back, bob & weave ve check'in hata listesi ve cue metinleri~~ **Karar (2026-12-06):** onay kapısı kaldırıldı (00 açık soru 1). Hata listeleri ve cue'lar yaygın tekniğe göre yazılır. Açık kalan ölçüm sorusu: lean back'te çenenin içeride olması ve ağırlığın arka bacakta olması kameradan ölçülebilir mi? Kayıtlarla denenir.
2. Lunge'da "diz ayak ucunu geçmesin" yerine hangi form kuralı kullanılmalı (Vision'da ayak ucu yok)?
3. Jumping jack bacak kontrolü için `diffX` (yatay fark) metrik fonksiyonu eklensin mi?
4. `riseFromBaseline` (durumlu metrik) ip atlama için kabul edilebilir mi, yoksa ip atlama süre bazlı (hold benzeri, "zıplıyor/durdu") mu sayılmalı?
5. Bob & weave tek tekrar mı (alt noktada yana kayıp dön) yoksa U çizip karşı tarafta mı biter? Seçilen tanım tekrar metriğinin merkeze dönüşünü gerektirir; U hareketinde baş merkezden geçmeden karşı tarafta doğrulursa bu şablon yetmez. Ayrıca eğilme ile yana kayma aynı anda yapılırsa (önce eğil, sonra kay değil) baş deneme başlarken eşiğe yakın kaymış olur ve `weave_before_dip` (0,20) sınırda tetiklenir (T2.8 anlık görüntüsü `project_bob_weave_right`, 3. deneme); eşik kalibrasyonda etiketli kayıtlarla belirlenir.
6. ~~Önden duck için `chainHeight2d` yetmiyor~~ — **karar (2026-11-22): seçenek (a)**, yeni durumsuz fonksiyon `heightOverShoulders2d` (yukarıdaki tablo). Bulgu: önden duck öne eğilmedir; görüntüde parça uzunlukları yükseklikle birlikte kısaldığından `chainHeight2d` neredeyse sabit kalır (sentetik vücut: ayakta 0,957, derin duck 0,947; world `chainHeight` 0,955 → 0,814). Yeni fonksiyon aynı vücutta 4,32 → 3,73 (%14 düşüş, world'deki %15'e yakın). Kalan risk (kişiye bağlı ölçek) "Duck (`duck`, version 2)" altında; `chainHeight2d` yandan görünümde kullanılabilir kalır.
7. ~~AC-4.4'ün golden kısmı~~ — **karar (2026-11-24): seçenek (a)**, kapsam daraltıldı (AC-4.4). Bulgu (T1.2): dondurulmuş v2, kaynak golden'ın 24 `slip_left`/`duck` durumunun 17'sinde kaynakla aynı sonucu verir. Farklı olan 7 durum şunlardır:
   - `duck`, gürültü 0,006–0,008 olan diziler (`clean_noisy_seed7`, `mirrored_seed3`, `tracking_lost`, `low_visibility`, `oscillation`): fazladan `incomplete` denemeler çıkar. Bu, "Duck" altındaki gürültü riskinin golden'daki karşılığıdır.
   - `duck.faulty_2`: 125°'lik sığ eğilme kaynakta `attemptMinExcursion`'ın altında kalır, 2B ölçümde `incomplete` deneme olur.
   - `slip_left.oscillation` (eşikte salınım): ilk tekrar 2B'de `valid`, kaynakta `incomplete`.

   Eşik sınırındaki fark 2B/3B ölçüm farkıdır ve kalibrasyonla çözülür. Duck'ın gerçek gürültüsü kalibrasyonda ölçülür. Kapsam dışı durumlar testte gerekçeleriyle listelenir.
8. ~~Burpee'nin yer evresi~~ — **karar (2026-12-04):** burpee önce kayıt modunda (09) ölçülür. Pilot ölçütlerini sağlamazsa (AC-4.11) "Kapsam dışı hareketler" tablosuna geçer, `legs_push` yedeğiyle (06) çalışır. "Yarım burpee" gibi farklı bir hareketi aynı adla saymak yanıltıcı olur; yapılmaz ("Önce doğruluk", 00).
9. ~~Raunt formatlı kondisyonda tempo~~ — **karar (2026-12-04):** format değişmez. Şablonların zaten kendi `smoothing` alanı vardır. `knee_drive` ve `jump_rope`'un yumuşatması ve `attemptMinExcursion`'ı kayıt modundaki hızlı tempo kayıtlarıyla belirlenir (`solo-calibrate suggest` ve `report --sweep`, 03). Başlangıç değeri eskivlerin 2.0 / 0.7'sidir.
10. ~~Gard tutma ile raunt modunun gard yüzdesi~~ — **karar (2026-12-04):** iki gösterge aynı gard tanımını kullanır (05), ama ayrı adlarla gösterilir. `guard_hold`'da "Gard tutma süresi" (saniye), raunt modunda "Gard yüzdesi" (%). Biri süredir, öbürü orandır; aynı ad karışıklık yaratır.

