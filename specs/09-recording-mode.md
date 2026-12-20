# 09 — Kayıt Modu (Geliştirici Aracı)

Prototipi salonda hoca ve arkadaşlarla denemek, hocanın yorumlarını hareketin tam anına bağlamak, eşikleri Vision verisiyle kalibre etmek ve motor için gerçek test verisi üretmek için. 00 değişmez kural 1'in **tek ve dar istisnası**dır.

## Erişim
- Yalnız **Beta** yapılandırmasında derlenir (`RECORDING_MODE`, 02). App Store derlemesinde kod yoktur (AC-2.3).
- Beta'da bile öntanımlı kapalıdır: Ayarlar → Geliştirici → "Kayıt modu"nu açmak bir onay ekranı gerektirir ("Bu mod video kaydeder. Yalnız açık rıza veren kişileri kaydet.").
- Kayıt sürerken ekranın üstünde sürekli kırmızı "● KAYIT" bandı ve geçen süre görünür; kamera önizlemesinin çevresi kırmızıdır.
- Kayıt modu, normal kullanıcı antrenmanlarında **asla** kendiliğinden açılmaz; her kayıt elle başlatılır.

## Rıza (KVKK)
Kaydedilecek her kişi için, **o kişiden**, kayıttan önce:
1. **Aydınlatma ve açık rıza ekranı** (TR/EN, sürümlü `recordingConsentVersion`): ne kaydedilir (video, eklem koordinatları, motor çıktısı, notlar), amaç (uygulama geliştirme ve kalibrasyon), nerede saklanır (yalnız bu telefonda), ne paylaşılır (yalnız takma adlı eklem verisi, video asla), ne kadar süre (en çok 12 ay), nasıl geri çekilir (operatöre söyleyerek; tüm kayıtları silinir), veri sorumlusu ve iletişim.
2. Kişi "18 yaşından büyüğüm" kutusunu ve "Okudum, kabul ediyorum" düğmesini **kendisi** işaretler. 18 yaş altı kayıt yapılamaz.
3. **Takma ad:** operatör bir katılımcı kodu verir (ör. `P07`); gerçek isim uygulamaya girilmez. Kod ile kişi arasındaki eşleme uygulama dışında (operatörün kendi notunda) tutulur.
4. Rıza kaydı: `RecordingConsent { id, participantRef, consentVersion, consentedAt, withdrawnAt? }`. Rıza sürümü değişince aynı katılımcıdan yeniden rıza istenir.
5. **Geri çekme:** Kayıt modu → Katılımcılar → `P07` → "Rızayı geri çek": bu katılımcının tüm kayıtları (video, poz, notlar, dışa aktarım geçmişi) cihazdan silinir. Daha önce dışa aktarılmış landmark dosyalarının da silinmesi gerektiği operatöre hatırlatılır (repoya girmişse kaldırılır, 10).

## Ne kaydedilir
Bir kayıt, kamera akışının tek bir kesintisiz parçasıdır (bir set, bir refleks seti ya da serbest kayıt).

| Akış | İçerik | Biçim |
|---|---|---|
| Video | Kamera kareleri, **sessiz** (mikrofon yok), 1280×720, 30 FPS, HEVC | `video.mov` (`AVAssetWriter`) |
| Poz | Her kare: PTS, Vision 2B 19 eklem (x, y, güven), Vision 3B 17 eklem (varsa), seçilen kişi kimliği, aday kişi sayısı | `poses.jsonl` |
| Motor | Her kare: aktif şablonların ham ve yumuşatılmış metrikleri, rep sayıcı durumu, görünüm, yakın taraf; olaylar (`REP_STARTED`, `REP_COMPLETED`, `FAULT_DETECTED`, `SAFETY_PAUSE`, `TRACKING_*`, `READY_POSE_HELD`) | `engine.jsonl` |
| Uygulama | Seans/refleks olayları: işaret planlama ve çıkış zamanları (`t_cue`), deneme sonuçları, kullanıcı eylemleri, kademeli çalışma değişiklikleri | `app.jsonl` |
| Meta | Kayıt kimliği, katılımcı kodu, rıza kimliği, cihaz modeli, iOS sürümü, uygulama sürümü, şablonlar ve sürümleri (tam JSON kopyaları), gard yönü, kamera (ön/arka), mod, 03 H1/H2 durumu | `meta.json` |
| Notlar | Oynatma ekranında eklenen notlar (aşağıda) | `notes.json` |

- **Eş zaman:** video yazıcısı ve poz akışı **aynı `CMSampleBuffer`'ları** kullanır; her kayıt satırı karenin PTS'sini taşır. Videodaki kare ile poz satırı PTS ile birebir eşlenir. Vision'ın atladığı kare (kuyrukta atılan) videoda vardır, pozda `"skipped": true` satırı olarak yer alır.
- Kayıt paketi: `Recordings/<recordingId>.gsrec/` (yukarıdaki dosyalar). `recordingId` UUID.
- **Poz satırı (T5.1, 2026-11-25):** `{ "ptsValue", "ptsScale", "t", "videoValue", "videoScale", "people", "selected", "joints": { "<eklem>": [x, y, güven] } }`. Atlanan karede `"skipped": true` olur. `pts*` karenin host saatindeki zamanıdır. `video*` ise aynı karenin videodaki zamanıdır (ilk kareden itibaren, yuvarlamasız; video ve parça zaman ölçeği kameranınkidir). İşlenen her karenin satırı yazılır; böylece her video karesinin bir satırı olur (AC-9.3). Video yazıcısının alamadığı kare `"inVideo": false` ile işaretlenir ve yeniden oynatmaya yine girer, çünkü canlı motor da o kareyi görmüştür (AC-9.5).
- Boyut: dakikada yaklaşık 4–6 MB video + 1 MB poz/motor. Boş alan < 2 GB ise kayıt başlamadan uyarı; < 500 MB ise kayıt başlatılmaz.

## Depolama ve güvenlik
- Uygulama kapsayıcısında, `NSFileProtectionComplete` (cihaz kilitliyken okunamaz).
- iCloud/iTunes yedeğinden hariç (`isExcludedFromBackup`). Fotoğraflar'a yazılmaz. `UIFileSharingEnabled` ve "Dosyalar'da göster" kapalı: video Dosyalar uygulamasından görünmez.
- 11 aydan eski kayıtlar uygulama açılışında listelenir ve silinmesi önerilir. 12 ayı dolduran kayıt (rıza metnindeki en uzun süre) uygulama açılışında ya da arka plan görevinde (`BGAppRefreshTask`) otomatik silinir; süre hiçbir durumda bilerek aşılmaz.

## Oynatma ekranı
- Video (`AVPlayer`) ve üstünde PTS'ye göre eşlenmiş çizim katmanı: iskelet (2B), seçilen şablonun hedef dairesi/çizgileri, metrik paneli (seçilen metriklerin anlık değeri ve start/target bölgeleri), rep sayıcı durumu.
- **Zaman çizelgesi:** altta olay işaretleri: işaret (`t_cue`), `REP_STARTED`, `REP_COMPLETED` (sonuç rengiyle), form uyarısı, güvenlik duraklatması, takip kaybı, not.
- Kontroller: oynat/durdur, kare kare ileri–geri, 0,25×/0,5×/1× hız, işaretten işarete atlama, sürükleyerek sarma.
- **Not ekleme:** o anki zamana not. Alanlar: metin (TR/EN serbest), isteğe bağlı **etiket**: deneme sonucu (`valid`/`faulty`/`incomplete`; refleks denemesinde doğru tepki şablonu) ve hata kimlikleri (o kaydın şablonlarındaki hatalardan seçilir). Not, zamanına en yakın denemeye bağlanır (deneme aralığındaysa). Notlar düzenlenip silinebilir.
- Hoca telefonu eline alıp not ekleyebilir; notun yazarı için "hoca / geliştirici" seçimi tutulur (isim değil).
- **Not düzenleme (T5.2, 2026-11-25):** listedeki nota dokunmak videoyu o zamana sarar ve notu forma yükler. "Kaydet" metni, yazarı ve etiketi değiştirir; zamanı değişmez. "Vazgeç" formu boşaltır.
- **Deneme işaretleme (T5.2, 2026-11-27; 03 açık soru 4 kararı):** teknik kaydında hoca denemeyi motorun bulmasına bakmadan kendisi işaretleyebilir.
  - "Başlangıç" o anki kareyi denemenin başı yapar, "Bitiş" sonu yapar. Sonuç (`valid`/`faulty`/`incomplete`) ve hata kimlikleri işaretle birlikte seçilir.
  - İşaretler `marks.json`'da tutulur: `[{ "id", "start", "end", "label": { "outcome", "faults" } }]`. Zamanlar host ms'dir.
  - Başı sonundan önce olmalıdır. İşaretler çakışamaz; çakışan işaret kaydedilmez.
  - İşarete dokunmak videoyu başına sarar ve etiketi forma yükler. Etiket düzenlenebilir, işaret silinebilir.
  - Zaman çizelgesinde işaretler yarı saydam şerit olarak görünür.
  - Kayıtta en az bir işaret varsa dışa aktarımdaki `labels.reps` işaretlerden gelir (zaman sırasıyla, her birinde `span`, 03); not etiketleri o zaman kullanılmaz. İşaret yoksa not etiketleri eskisi gibi motorun denemelerine bağlanır.
  - Refleks kaydında işaretleme yoktur; denemeler deneme satırlarıdır.
- **Refleks kaydı (T5.2, 2026-11-25):** X4'te kayıt türü "teknik" (bir şablon) ya da "refleks" (seviye seçilir; bir refleks seti) olur. Refleks kaydının `meta.json`'ında `mode: "reflex"`, `reflexCatalog` (katalog kimliği), `reflexLevel` ve `templates` olarak katalogdaki bütün tepki şablonları bulunur; duruş kullanıcının profilindendir. Denemeler `app.jsonl`'ın `trial` satırlarıdır: deneme aralığı işaretin çıktığı an (`cueAt`) ile deneme satırının zamanı arasıdır. Refleks notunun etiketi **doğru tepki**dir: katalogdaki tepki şablonlarından biri ya da "tepki yok" (çalım; JSON'da `null`), isteğe bağlı hata kimlikleriyle (o tepki şablonunun hatalarından). Zaman çizelgesi refleks kaydında işaretleri ve deneme sonuçlarını gösterir; X6 yeniden oynatma refleks kaydında henüz yoktur.

## Yeniden oynatma (yeni eşiklerle)
- Bir kayıt ya da kayıt grubu seçilir, bir şablon parametresi değiştirilir (ref 09'daki `--sweep` yol sözdizimi: `rep.target.enter`, `faults.<id>.threshold`) ya da şablonun başka bir sürümü seçilir.
- Swift motoru `poses.jsonl` üzerinden yeniden koşar (03 kalibrasyon katmanının Swift karşılığı). Çıktı:
  - Olay farkı: eklenen/kaybolan tekrarlar ve uyarılar, zaman çizelgesinde iki şerit (eski/yeni).
  - Etiketli kayıtlarda: ref 09 tanımlarıyla sayım doğruluğu, yanlış alarm oranı, hata bazında isabet/kaçırma; refleks kayıtlarında tepki sınıflandırma doğruluğu.
  - Değer taraması: aynı parametre için 3–7 aday değer, sonuç tablosu.
- Sonuçlar kayda ek dosya olarak saklanmaz (her seferinde yeniden hesaplanır); "Kopyala (JSON)" ile alınabilir.

## Dışa aktarma
- **Yalnız landmark verisi** dışa aktarılır: `LandmarkSequence` `formatVersion: 2`, `skeleton: "vision19"`, `source: "team"` (03), notlardaki etiketler `labels.reps` olarak, `meta` (şablon kimlikleri/sürümleri, cihaz, katılımcı kodu, rıza sürümü). Ek olarak refleks kayıtlarında `app.jsonl`'ın işaret ve deneme satırları. Biçimi 03'teki `reflex` alanıdır (T5.2); refleks dizisinin `exerciseId`'si katalog kimliğidir, dosya adındaki şablon da odur.
- Paylaşım sayfası (Dosyalar, AirDrop) ile tek `.json` dosyası (gzip'li). **Video ve kare görüntüsü dışa aktarılamaz** (paylaşım sayfasına hiç verilmez).
- Her dışa aktarım meta veriye yazılır (ne zaman, hangi dosya adı); rıza geri çekilince operatöre bu liste gösterilir.
- `meta` alanının katı şeması (yalnız yukarıdaki alanlar; isim ya da serbest metin yok) 03'teki dizi şemasındadır (T5.4). Dışa aktarılan dosya gzip'lidir: `<şablon>-<katılımcı>-<kayıt kimliğinin ilk 8 hanesi>.json.gz`. Dışa aktarımda poz satırının seçilen kişisi dizinin karesi olur. Atlanan karelerde eklemler görünürlük 0 yazılır. Notlardaki etiketler oynatma ekranıyla (T5.2) gelir.
- Repo kullanımı: dışa aktarılan diziler `fixtures/recordings/<şablon>/` altına **açılmış** (gzip'siz) `.json` olarak girer; anlık görüntülere (03) ve kalibrasyon raporuna (`solo-calibrate report --files`) kaynak olur. Repoya girmeden önce dosyada isim, yüz ya da görüntü olmadığı şema ile doğrulanır (katı şema, ref 07 ilkesi).

## Salon pilotu akışı
1. Operatör (geliştirici) katılımcı kodu oluşturur, katılımcı rızayı verir.
2. Her eskiv için: teknik modunda 2 set (biri bilinçli hatalı: gard düşük, boyunla kaçma), refleks modunda seviye 1–3 birer set.
3. Hoca oynatmada denemeleri etiketler ve yorum ekler.
4. Kayıtlar dışa aktarılır, kalibrasyon raporu çalıştırılır, eşikler ve spec (04, 05) güncellenir.
5. Notlardaki ürün geri bildirimleri (ekran, ses, akış) 13'teki pilot geri bildirim listesine aktarılır.

## Hareket Stüdyosu (2026-12-09)
Yeni bir hareketin taslak şablonunu telefonda, kayıttan üretmek için. Kayıt modunun üstüne kurulur ve onunla aynı kurallara uyar: yalnız Beta'da derlenir (`RECORDING_MODE`), kayıt modu açık olmadan görünmez, her kayıt rızası olan bir katılımcıyla yapılır, video telefondan çıkmaz. Stüdyo hareket tasarımının **yerini almaz**: form hataları ve metinler (`howTo`, `cue`) yine elle yazılır (04). Stüdyo tekrar ölçüsünü seçer, eşikleri önerir ve gösterim animasyonunun ilk hâlini kayıttan çıkarır (aşağıda "Gösterim"); taslak ve gösterim repoya insan onayıyla girer (03 "Şablon önerisi").

### Akış
1. **Yeni hareket** (X8): ad (serbest metin; taslağın hem `tr` hem `en` adı olur), kamera açısı (`side`/`front`), duruş (`standing`/`horizontal`). Taslak kimliği `studio_<ad>`'dır: ad küçük harfe çevrilir, Türkçe harfler ASCII karşılığına (ç→c, ğ→g, ı→i, ö→o, ş→s, ü→u), harf ve rakam dışı her dizi `_` olur; boşsa `studio_move`. Aynı kimlik varsa `_2`, `_3` … eklenir.
2. **Kayıt:** X4 ile aynı ekran, aynı kurulum (alan onayı, 2–3 m, tüm vücut; 00 kural 7). Kayıt şablonu **kayıt yer tutucusudur**: taslağın kimliği, adı, açısı ve duruşu, aday metriklerin hepsi; hiçbir zaman sayım yapmayan bir `rep` ve görünür olduğu sürece hemen tutulan bir hazır duruş. Böylece kayıt sırasında sayım ve form uyarısı çıkmaz; kişi hareketi 8–10 kez yapar, "Durdur" ile biter. Kaydın `meta.templates`'i yer tutucuyu taşır; kayıt taslağa bu kimlikle bağlıdır.
3. **İşaretleme:** X5'te her deneme "Deneme işaretleme" ile işaretlenir (başlangıç, bitiş, sonuç). Taslak için yalnız işaretli denemeler sayılır.
4. **Taslak oluştur** (X9): taslağın bütün kayıtları dışa aktarımdaki gibi diziye çevrilir (`RecordingExport.sequence`) ve aşağıdaki seçim ile öneri çalışır. Sonuç ekranı seçilen metriği, ilk üç adayı puanıyla, aynı kayıtlardaki sayım doğruluğunu ve 03'teki uyarıları gösterir. Metrik adları ve uyarılar TR/EN'dir; bunun için öneri, uyarılarının türünü de verir (`small_movement`, `no_return`, `incomplete_deeper`). Taslak cihaza kaydedilir; yeni kayıt ekleyip yeniden oluşturmak taslağın yerine yenisini yazar.
5. **Dene:** taslak tek hareketlik antrenman olarak açılır (normal antrenman ekranı, kayıt yok). Sayım taslağın eşikleriyle yapılır.
6. **Paylaş:** paylaşım sayfasıyla taslak JSON'u (`<kimlik>.json`), varsa gösterimi (`<kimlik>.demo.json`) ve taslağın kayıtlarının landmark dosyaları (yukarıdaki "Dışa aktarma" kuralları, her biri dışa aktarım listesine yazılır). Video ve kare paylaşılamaz.
7. **Sil:** taslak dosyası ve gösterimi silinir. Kayıtlar kayıt kitaplığında kalır ve onun kurallarına (12 ay, rızanın geri çekilmesi) uyar.

### Aday metrikler
Açıya göre sabit bir liste; her aday 04'teki metrik türleriyle yazılır, yeni metrik türü yoktur.

| Açı | Aday | Tanım |
|---|---|---|
| side | `knee` | `angle2d(near_hip, near_knee, near_ankle)` |
| side | `hip` | `angle2d(near_shoulder, near_hip, near_knee)` |
| side | `elbow` | `angle2d(near_shoulder, near_elbow, near_wrist)` |
| side | `shoulder` | `angle2d(near_hip, near_shoulder, near_elbow)` |
| side | `body_line` | `angle2d(near_shoulder, near_hip, near_ankle)` |
| side | `torso_lean` | `angleFromVertical(near_hip, near_shoulder)` |
| side | `wrist_up` | `diffY(near_wrist, near_shoulder)` |
| side | `knee_up` | `diffY(near_knee, near_hip)` |
| front | `knee_min`, `knee_max` | iki dizin `angle2d(hip, knee, ankle)` değerinin `min`/`max`'ı |
| front | `hip_min`, `hip_max` | iki taraf `angle2d(shoulder, hip, knee)` |
| front | `elbow_min`, `elbow_max` | iki taraf `angle2d(shoulder, elbow, wrist)` |
| front | `shoulder_min`, `shoulder_max` | iki taraf `angle2d(hip, shoulder, elbow)` |
| front | `arm_up_min`, `arm_up_max` | iki taraf `diffY(wrist, nose)` |
| front | `foot_up` | `max(diffY(left_ankle, right_ankle), diffY(right_ankle, left_ankle))` |
| front | `knee_up` | iki taraf `diffY(knee, hip)`'in `max`'ı |

Yardımcı metrikler (`knee_l`, `knee_r` …) adayın tanımıyla birlikte taslağa girer.

### Metrik seçimi
- **Girdi:** taslağın dizileri. Her dizide etiket olmalı ve **her etiket `span` taşımalı** (işaretli denemeler). Toplam en az **5 `valid`** deneme gerekir; yoksa "En az 5 doğru deneme işaretle" hatası.
- **Seri:** her dizi, aday metriklerin hepsini taşıyan yer tutucuyla motordan geçirilir; her adayın motorun gördüğü (yumuşatılmış) değeri kare kare alınır, `NaN` kareler atlanır.
- **Her aday için** (bütün dizilerin kareleri birlikte):
  - Dinlenme `R`: hiçbir işaretin içinde olmayan karelerin ortancası. Dinlenme yayılımı `S`: aynı karelerin ortanca mutlak sapması × 1,4826. Gürültü `σ`: 03'teki gibi.
  - Her `valid` denemenin sapması `e`: aralığındaki karelerden `R`'den en uzak olanın `değer − R`'si.
  - Yön: `e` değerlerinin ortancasının işareti. Bir `valid` denemenin `e`'si sıfır ya da ters işaretliyse aday elenir (hareketi tutarlı göstermiyor).
  - `D`: en küçük `|e|` (en zayıf doğru deneme).
  - Yanlış alarm: işaret dışı karelerin %5'inden fazlası yön doğrultusunda `0,5·D`'ye ulaşıyorsa aday elenir.
  - Puan: `D / max(S, 3σ, 10⁻⁶)`.
- En yüksek puanlı aday seçilir; eşitlikte tablodaki sıra. Hiçbir aday kalmazsa ya da en iyi puan 4'ten küçükse "Hareket ayırt edilemedi" hatası (kamera açısı yanlış ya da hareket küçük).

### Taslak şablon
- `id`, `name` (1. adım), `version: 1`, `status: "draft"`, `type: "reps"`.
- `camera`: `views` tek açı, `minVisibleLandmarks` seçilen metriğin kullandığı noktalar (tanımdaki sırayla, tekrarsız), `minVisibility: 0.5`, `posture`, `setupHint` (şema zorunlu kılar; açıya göre sabit metin: "Kamerayı yanına / karşına, kalça hizasına koy; 2–3 metre uzaklaş, tüm vücudun görünsün.", EN karşılığıyla).
- `metrics`: seçilen aday ve yardımcıları.
- `rep`: önce seçilen metrikle yönü doğru bir başlangıç (`start` = `R + 0,2·D`/`0,3·D`, `target` = `R + 0,8·D`/`0,7·D`, yönle çarpılmış), sonra 03 "Şablon önerisi" bu taslağa ve aynı dizilere uygulanır; önerinin `rep`'i taslağa girer, sürüm 1 kalır.
- `readyPose`: `<metrik> < <start.enter> for 1000ms` (hedef büyükse) ya da `>` (hedef küçükse).
- `faults: []`, `smoothing` `one_euro` (`minCutoff` 2,0, `beta` 0,7). `howTo` ve `overlay` yoktur.
- Taslak `RulePackLoader`'dan geçmelidir; geçmezse kaydedilmez.

### Gösterim (2026-12-20)
Taslağın gösterim animasyonu (04 "Gösterim animasyonu", S1 ve T1'deki döngülü çöp adam) önce kayıttan otomatik çıkarılır, sonra poz düzenleyicide (X10) elle düzeltilir. Yalnız landmark noktaları kullanılır, video kullanılmaz. Gösterim taslaktan sonra yapılır: çıkarma ve kontrol taslağın `rep` metriğini kullanır.

**Otomatik çıkarma:**
1. **Adaylar:** bütün `valid` işaretli denemeler. Her dizi taslakla motordan geçirilir; denemenin sapması `e`, aralığındaki rep metriği değerlerinden dinlenmeye (işaret dışı karelerin ortancası) en uzak olanın farkıdır ("Metrik seçimi"ndeki gibi). Adaylar `|e − ortanca(e)|` küçükten büyüğe sıralanır (en tipik deneme önce); eşitlikte kayıt ve zaman sırası.
2. **Pencere:** denemenin işaret aralığı `[başlangıç, bitiş]`. 500 ms'den kısa pencere atlanır.
3. **Eksik noktalar:** görünürlüğü 0,5'ten düşük nokta o karede eksiktir ve zamanda komşu karelerden doğrusal doldurulur (pencerenin başında ve sonunda en yakın değer). Bir eklemi pencerenin karelerinin %20'sinden fazlasında eksik olan deneme atlanır.
4. **Yandan:** uzak tarafın eklemleri yakın tarafınkine eşitlenir (yakın taraf `chooseNearSide`); mevcut yan gösterimler gibi tek çizgi çizilir.
5. **Örnekleme:** pencere 100 ms aralıkla doğrusal ara değerle örneklenir (`frameMs: 100`).
6. **Dikiş:** son kareyle ilk kare arasındaki fark `d = f₀ − fₙ₋₁` kareler boyunca doğrusal dağıtılır (`fᵢ += d · i/(n−1)`); son kare ilk kareye eşit olur ve atılır. Sonra her koordinat dairesel 3 karelik ortalamayla yumuşatılır.
7. **Koordinat:** `x` görüntü oranıyla (`imageAspect`) çarpılır, `aspect: 1` yazılır. Döngünün bütün karelerini kapsayan kutu ortalanır (merkez 0,5; 0,5) ve uzun kenarı 0,8 olacak biçimde tek ölçekle büyütülür ya da küçültülür. Açılar ve oranlar değişmez.
8. **Kontrol:** gösterim, AC-4.10'daki gibi iki döngü taslakla motordan geçirilir. Döngü başına tam 1 `valid` tekrar ve hiç hata varsa kabul edilir; yoksa sıradaki aday denenir. Hiçbiri tutmazsa "Gösterim çıkarılamadı" hatası.

Sonuç `exercise` olarak taslağın kimliğini, `view` olarak taslağın açısını taşır; `extra` yoktur.

**Poz düzenleyici (X10):**
- Gösterim döngüyle oynar; zaman çubuğuyla kare seçilir, oynat/duraklat vardır. Seçili kare büyük çizilir, eklemler tutulabilir noktalardır; ilk kare soluk arka plan olarak görünür.
- Seçili karede bir eklem sürüklenir. **Yayılım** seçilir: "Bu kare" (yalnız o kare), "Yakın kareler" (`k` kare uzaklıktaki kareye farkın `½(1 + cos(πk/4))` katı, `|k| ≤ 3`, döngü dairesel) ve "Tüm döngü" (aynı fark her kareye).
- Yandan gösterimde bir eklem ikiziyle (sol/sağ) birlikte taşınır; tek çizgi bozulmaz.
- **Hız:** `frameMs` 50–200 ms arasında, 10 ms adımla.
- **Geri al** (son 20 düzenleme) ve **"Kayıttan yeniden çıkar"** (onayla; düzenlemeler gider).
- Her düzenlemeden sonra kontrol (8. madde) yeniden çalışır ve sonuç görünür: "Taslak bunu 1 doğru tekrar sayıyor" ya da "Taslak bunu saymıyor". Sayılmayan gösterim de kaydedilebilir; X9 durumu gösterir. Repoya girmesi için AC-4.10 geçmelidir.
- **Kaydet:** `Studio/<kimlik>.demo.json`. Taslak yeniden oluşturulunca gösterim kalır, kontrol yeni taslakla yeniden çalışır.
- **Dene:** taslak denenirken S1 ve T1'de bu gösterim, taslağın izleriyle oynar.

### Depolama ve sınırlar
- Taslaklar uygulama kapsayıcısında, `Studio/` dizininde: taslak tanımı (ad, açı, duruş, oluşturma zamanı), varsa üretilen şablon ve gösterim. Kayıt kitaplığıyla aynı koruma (`NSFileProtectionComplete`, yedekten hariç).
- Taslaklar **yalnız stüdyo ekranından** açılır: ana sayfa, programlar, istatistik ve HealthKit onları görmez; `ExerciseCatalog` yalnız uygulama paketindeki şablonları yükler. Stüdyo ekranları ve taslak deposu `SoloRecording`'dedir; App Store derlemesinde yoktur (AC-2.3). Motordaki seçim, öneri, gösterim çıkarma ve düzenleme hesabı saf hesaptır, dosya ya da kamera kullanmaz.
- "Dene" antrenmanı istatistiğe ve seans kaydına yazılmaz.

## Kabul kriterleri
- AC-9.1: Release derlemesinde kayıt modu yoktur (AC-2.3); Beta'da ayardan açılmadan kayıt başlatılamaz.
- AC-9.2: Rıza kaydı olmayan ya da rızası geri çekilmiş katılımcıyla kayıt başlatılamaz; 18 yaş kutusu işaretlenmeden rıza tamamlanamaz (UI testi).
- AC-9.3: Videonun her karesi için `poses.jsonl`'da aynı PTS'li bir satır vardır (atlanmış kare satırları dahil); 10 dk kayıtta eşleşme %100 (cihaz testi + birim testi sahte kamerayla).
- AC-9.4: Oynatmada iskelet katmanı ile video arasındaki kayma 0 karedir (kare kare ilerletmede doğrulanır).
- AC-9.5: Yeniden oynatma, değiştirilmemiş eşiklerle kayıttaki olayların aynısını üretir (deterministiklik).
- AC-9.6: Dışa aktarılan dosya `LandmarkSequenceSchema` v2'ye uyar; görüntü/video alanı içeremez; `solo-calibrate` tarafından okunur (CI'da örnek dosyayla).
- AC-9.7: Rıza geri çekilince o katılımcının tüm kayıt paketleri silinir; dosya sisteminde kalıntı yoktur (test).
- AC-9.8: Kayıt dosyaları yedekten hariçtir ve `NSFileProtectionComplete` sınıfındadır (test).
- AC-9.9: Mikrofon izni istenmez; video dosyasında ses izi yoktur.
- AC-9.10: Stüdyo metrik seçimi (sentetik, işaretli, gürültülü diziler, iki tohum): seçilen aday hareketin çalıştırdığı eklemdendir: yandan squat → `knee` ya da `hip`; yandan şınav → `elbow`, `shoulder` ya da `wrist_up` (omzun ellere göre yüksekliği de şınavın derinliğidir); önden yana lunge → `knee_min` ya da `hip_min`; önden jumping jack → `arm_up_min`, `arm_up_max`, `shoulder_min` ya da `shoulder_max`. Üretilen taslak `RulePackLoader`'dan geçer, aynı dizilerde ve başka tohumla üretilmiş dizilerde `valid` denemeleri %100 sayar (test).
- AC-9.11: 5'ten az `valid` işaretli deneme, `span`'sız etiketli dizi ya da hareketsiz (yalnız gürültü) dizi taslak üretmez; her biri kendi hatasını verir (test). Taslak kimliği kuralı (Türkçe harfler, boş ad, çakışma) testlidir.
- AC-9.12: Stüdyo yalnız Beta'dadır ve kayıt modu kapalıyken görünmez; taslaklar `ExerciseCatalog`'a girmez; taslak paylaşımında yalnız şablon JSON'u, gösterim ve landmark dosyaları vardır (uygulama testi).
- AC-9.13: Gösterim çıkarma (sentetik, işaretli diziler): yandan squat ve önden jumping jack taslağından çıkan gösterim `ExerciseDemo.parse`'tan geçer, taslakla iki döngüde döngü başına 1 `valid` tekrar verir ve hata vermez; `aspect` 1, kutu merkezi (0,5; 0,5), uzun kenarı 0,8; yandan sol ve sağ eklemler eşit; ilk kareyle son kare arasındaki atlama, komşu kareler arasındaki en büyük atlamadan büyük değildir. Bir eklemi %20'den fazla eksik deneme atlanır; tipik deneme önce seçilir; hiçbir aday tutmazsa hata (test).
- AC-9.14: Poz düzenleyici: "Bu kare" yalnız o kareyi, "Yakın kareler" yalnız ±3 kareyi ağırlıklarla (döngü sınırında sarılarak), "Tüm döngü" her kareyi aynı farkla değiştirir; yandan ikiz eklem birlikte taşınır; hız 50–200 ms'ye sınırlanır; geri al önceki hâle döner. Gösterim taslakla kaydedilir, yüklenir, silinir ve paylaşıma girer (test).

## Açık sorular
1. **Hukuki metin:** KVKK aydınlatma ve açık rıza metni bir hukukçuya okutulmalı. Bireysel geliştirici olarak veri sorumlusu kimdir, VERBİS kaydı gerekir mi?
2. Hoca videoyu kendi telefonunda/bilgisayarında izlemek isterse? Şu anki karar: video telefondan çıkmaz; hoca oynatmayı aynı telefonda yapar. Gerekirse ikinci bir rıza maddesiyle "videoyu hocayla AirDrop ile paylaşma" eklenebilir.
3. Notları sesle eklemek (dikte) için klavyenin sistem diktesi yeterli mi? Uygulama mikrofonu kendisi kullanmaz.
4. 12 aylık saklama süresi uygun mu, yoksa pilot bitince (3 ay) tüm videolar silinmeli mi?
