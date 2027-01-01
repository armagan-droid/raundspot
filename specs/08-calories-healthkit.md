# 08 — Kalori Tahmini ve HealthKit

`SoloEngine/Energy` (saf hesap) ve `SoloHealth` (HealthKit). Kalori her yerde **tahmin** olarak sunulur.

## Kalori formülü
```
brüt kcal = MET × kilo (kg) × süre (saat)
net (aktif) kcal = (MET − 1) × kilo (kg) × süre (saat)
```
- 1 MET = 3,5 mL O₂/kg/dk (2024 Adult Compendium of Physical Activities, 18–59 yaş).
- **HealthKit'e net değer yazılır** (`activeEnergyBurned`, dinlenme metabolizması hariç); kullanıcıya da net değer gösterilir ("aktif kalori"). Brüt değer gösterilmez (iki sayı kafa karıştırır).
- Hesap **segment bazlıdır**: seans, set/deneme süreleri ve dinlenmelerden oluşan zaman çizelgesidir; her segment kendi MET değeriyle hesaplanır. Duraklatılan süre sayılmaz.

## MET tablosu
| Segment | MET | Kaynak | Durum |
|---|---|---|---|
| Teknik modu seti (yavaş, kontrollü) | 5,3 | Compendium 15425: dövüş sanatları, yavaş tempo, acemi, pratik | doğrulandı |
| Refleks seti | 7,8 | 15425 ile 15430'un ortası (deneme aralıkları ve hazırlık beklemesi dahil) | **varsayım**, nabız verisiyle gözden geçirilecek |
| Raunt (v1.0) | 10,3 | Compendium 15430: dövüş sanatları, orta tempo (kickboks, Muay Thai dahil) | doğrulandı |
| Kondisyon seti (squat, şınav, lunge, jumping jack) | 7,5 | Compendium 2024, 02020: kalistenik, yüksek efor (şınav, mekik, barfiks, jumping jack, burpee) | doğrulandı (T6.1; 2011'de 8,0'dı) |
| Isınma | 2,8 | Compendium 2024, 02024: kalistenik, hafif efor | doğrulandı (T6.1) |
| Soğuma, mobilite | 2,3 | Compendium 2024, 02101: esneme, hafif | doğrulandı (T6.1) |
| Setler arası dinlenme | 1,5 | ayakta hafif hareket | **doğrulanacak** (T6.1'de 2024 tablosunda karşılığı bulunamadı) |
- Tablo veridir (`exercises/energy/met.json`); her satır Compendium kodunu taşır. "Doğrulanacak" satırlar T6.1'de Compendium'un 2024 tablosundan kontrol edilip kodlarıyla güncellenir.
- 60 yaş ve üstü için 2024 Older Adult Compendium farklı bir taban (2,7 mL/kg/dk) kullanır; MVP'de ayrıca ele alınmaz (açık soru).

### Hareket başına MET (T8.31, 2026-12-23)
`met.json` içindeki `moves` tablosu her şablona kendi MET değerini verir. Hareketin seti (`technique`, `conditioning`) bu değerle hesaplanır; hareketin satırı yoksa segmentin değeri kullanılır. Böylece kütüphanede görünen değer ile seans sonundaki tahmin aynı tabloya dayanır (önceden plank da burpee de 7,5 sayılıyordu). Dinlenme, ısınma, soğuma, refleks ve raunt değişmez.

| MET | Compendium 2024 | Satırda adı geçen (`verified`) | En yakın satıra konan (`assumption`) |
|---|---|---|---|
| 7,5 | 02020 kalistenik, yüksek efor | `jumping_jack`, `burpee` | `jump_squat`, `tuck_jump`, `knee_drive`, `butt_kick`, `skater`, `mountain_climber` |
| 5,3 | 15425 dövüş sanatları, yavaş tempo | eskivler, `teep`, `knee_strike`, `check` | — |
| 3,8 | 02022 kalistenik, orta efor | `pushup`, `situp`, `forward_lunge`, `reverse_lunge` | `squat`, `sumo_squat`, `split_squat`, `side_lunge`, `curtsy_lunge`, `decline_pushup`, `pike_pushup`, `chair_dips` |
| 5,0 | 02052 dirençle squat ve deadlift | `goblet_squat`, `db_rdl` | `band_squat` |
| 3,5 | 02054 ağırlık antrenmanı, çeşitli hareketler | — | `db_shoulder_press`, `db_curl`, `db_row`, `band_row`, `band_chest_press`, `band_lateral_raise`, `band_pulldown` |
| 3,0 | 02056 vücut ağırlığıyla direnç, genel | — | `incline_pushup`, `knee_pushup` |
| 2,8 | 02024 kalistenik, hafif efor | `crunch`, `plank` | `side_plank`, `leg_raise`, `superman`, `glute_bridge`, `donkey_kick`, `good_morning`, `wall_sit` |
| 2,3 | 02101 esneme, hafif | — | `single_leg_balance`, `guard_hold` |
- Compendium tek tek hareketleri değil, efor sınıflarını ölçer; aynı sınıftaki hareketler aynı değeri alır. Hareketin tablosu tekrar hızını bilmez.
- Compendium lastiği ve dambılı ayrıca saymaz; en yakın direnç satırı kullanılır, kaldırılan ağırlık hesaba girmez.
- `burpee`, `mountain_climber` ve sıçramalı squat 02214'te (11,0; Tabata, yüksek efor) de geçer. O satır yüksek yoğunluklu aralıklı antrenmanı anlatır; fazla göstermemek için 02020 seçildi.
- Yeni şablon, `moves` satırı olmadan doğrulamadan geçmez (`solo-calibrate validate`).

### Rehberli hareketler (T8.39, 2026-12-27)
`met.json` içindeki `steps` tablosu hazır antrenmanlardaki her `guided.*` adımına kendi MET değerini verir; rehberli hareket soğuma gibi sayılmaz. Kullanıcının adımı gerçekten yaptığı ölçülmez, süre esas alınır.

| MET | Compendium 2024 | Adımlar |
|---|---|---|
| 7,5 | 02020 | `guided.jump_rope` (ipsiz; `jumping_jack` ile aynı satır, varsayım) |
| 5,3 | 15425 | `guided.combo_*`, `guided.switch_stance`, `guided.shadow`, `guided.box_shadow` (varsayım; 15110 kum torbası 5,8 ve 15125 simüle raunt 9,3'tür, fazla göstermemek için düşük olan seçildi) |
| 2,8 | 02024 | `guided.crunch` (doğrulandı); `guided.leg_raise`, `guided.bicycle_crunch` (varsayım) |
| 1,5 | — | `guided.rest` (setler arası dinlenmeyle aynı) |

## Kilo
1. HealthKit'te `bodyMass` okuma izni varsa son kayıt (90 günden yeni) kullanılır. Değer her hesapta HealthKit'ten okunur ve uygulamada saklanmaz (10 veri envanteri); profile kendiliğinden kopyalanmaz. İlk açılışta (12 O5) "Sağlık'tan al" son kiloyu gösterir; profile ancak kullanıcı "Bu kiloyu kullan" derse, elle girilmiş gibi yazılır.
2. Yoksa profilde kullanıcının girdiği kilo (isteğe bağlı, ilk açılışta sorulur, "şimdi değil" denebilir).
3. İkisi de yoksa kalori **gösterilmez** ve HealthKit'e enerji örneği yazılmaz; antrenman yine yazılır. Ekranda "Kilonu girersen kalori tahmini görürsün."
- Birim: kg/lb, bölge ayarına göre; içeride her zaman kg.

## Nabızla iyileştirme
**Karar (PM, 2027-01-01): nabız tabanlı kalori v1.1'e ertelendi.** v1.0'da kalori yalnız MET ile hesaplanır; `exercises/energy/keytel.json` `verified: false` kalır ve nabız yöntemi seçilmez. Keytel katsayılarının doğrulanması v1.1 işidir (14 "v1.1'e ertelenenler"). Aşağıdaki kurallar v1.1 için geçerliliğini korur; yöntem seçimi testi (AC-8.3) yeşil kalır.

Nabız verisi **yeterliyse** MET yerine nabız tabanlı tahmin kullanılır.
- **Kaynaklar:**
  - **Canlı:** iOS 26'da iPhone'da çalışan `HKWorkoutSession` + `HKLiveWorkoutBuilder`, eşleşmiş Bluetooth nabız sensörlerinden (göğüs bandı, nabız ölçen kulaklık) nabzı kendisi toplar. iPhone'un nabız sensörü yoktur.
  - **Sonradan:** antrenman bitince HealthKit'ten aynı zaman aralığındaki `heartRate` örnekleri okunur (ör. Apple Watch'un o sırada kaydettiği). Watch'ta antrenman açık değilse örnekler seyrek olur ve çoğu zaman yeterlilik eşiğini geçmez.
  - **Apple Watch uygulaması** (canlı nabız, 14 yol haritası) MVP'de yok.
- **Yeterlilik:** aktif süre, başından itibaren tam dakikalara bölünür. En az bir nabız örneği içeren dakikaların oranı ≥ %70 olmalıdır (T6.1 yorumu; AC-8.3 bu orana göre test edilir).
- **Formül:** Keytel ve ark. (2005) nabız → enerji denklemleri (cinsiyet, yaş, kilo, ortalama nabız). Yaş ve cinsiyet HealthKit'ten (`dateOfBirth`, `biologicalSex`) okunur; okunamazsa nabız tahmini yapılmaz, MET kullanılır. Denklem katsayıları uygulamadan önce kaynağından doğrulanır (T6.1).
  - **T6.1 durumu (2026-11-25):** katsayılar `exercises/energy/keytel.json`'da veri olarak tutulur. Erkek denklemi yalnız ikincil kaynakta görüldü, kadın katsayıları doğrulanamadı; makalenin tam metni (J Sports Sci 2005; 23(3): 289–297) gerekir. Dosya `verified: false` olduğu sürece nabız yöntemi seçilmez ve MET kullanılır.
  - Denklemin biçimi: EE (kJ/dk) = a + b × nabız + c × kilo + d × yaş, cinsiyete göre katsayılarla. kcal = kJ / 4,184.
- Sonuç ekranında hangi yöntemin kullanıldığı yazılır: "Tahmin: hareket türü ve süre" ya da "Tahmin: nabız verisi".

## HealthKit'e yazma
- **Antrenman:** her seans tek bir `HKWorkout`. Bloklar `HKWorkoutActivity` olarak eklenir; tür eşlemesi:

| Blok | `HKWorkoutActivityType` |
|---|---|
| teknik, refleks, raunt; kombinasyon çağrılı ya da gölge boksu olan rehberli blok (T8.40) | `.martialArts` (spor paketlerinde: kickboks `.kickboxing`, boks `.boxing`) |
| kondisyon | `.functionalStrengthTraining` (jumping jack devresi `.mixedCardio`) |
| öteki rehberli hareket blokları (`guided.<id>` adımı olan) | kondisyonla aynı |
| ısınma, soğuma, mobilite | `.preparationAndRecovery` / `.flexibility` |
| seansın ana türü | planda en çok süre tutan tür |
- **Ana tür başta seçilir (PR-02):** HealthKit oturumun türünü başlarken sabitler. Blokların tahmini süreleri (06 Bölüm 5 `estimatedMinutes` hesabıyla) türe göre toplanır, en uzunu seçilir; eşitlikte planda önce gelen. Toplama gerekir: devreler tek setlik kısa bloklara açılır (06), tek tek bakılsa kondisyon antrenmanının en uzun bloğu ısınma çıkardı.
- Kapalı alan: `HKMetadataKeyIndoorWorkout = true`.
- **Enerji:** her blok için bir `activeEnergyBurned` örneği (net kcal), antrenmana bağlı. `HKLiveWorkoutBuilder`'ın kendi enerji toplaması **kapatılır** (veri kaynağında yalnız nabız etkin) ki çift sayım olmasın; davranış spike'ta doğrulanır (açık soru).
- **Yazılmayanlar:** tekrar sayıları, form hataları, tepki süreleri, postür. Bunlar uygulamaya özgüdür ve HealthKit'te karşılığı yoktur; yalnız yerel veride kalır (11).
- **Yaşam döngüsü:** seansın ilk bloğu başladığında (`SETUP` bitip `WARMUP`'a, ısınma yoksa ilk bloğa geçilince) oturum başlar (`.running`); kurulum süresi antrenmana girmez. Her blok başında yeni bir `HKWorkoutActivity` açılır, blok bitince kapanır (dinlenme ait olduğu bloğun içindedir). `PAUSED` ile `.paused`, `SESSION_DONE` ile `finishWorkout`. `ABORTED` seans, aktif süresi ≥ 3 dk ise yazılır ("Yarım kaldı" bilgisi yerel kayıtta), değilse oturum atılır (`discardWorkout`).
- Kaydedilen `HKWorkout`'un UUID'si seans kaydına yazılır (11 `healthKitWorkoutUUID`); seans yazılmadıysa boş kalır.
- Uygulamadan bir seans silinince, UUID'si varsa kullanıcıya "Sağlık'taki kaydı da sil?" sorulur; evetse uygulamanın yazdığı `HKWorkout` ve örnekleri silinir. "Tüm verilerimi sil" aynı seçeneği bütün antrenmanlar için sunar (10).
- Önce Sağlık'tan silinir. Bu başarısız olursa (ör. yazma izni kaldırılmış) uygulamadaki kayıt da durur ve kullanıcıya söylenir; "Yalnız uygulamadan sil" her zaman çalışır. Sağlık'ta artık bulunmayan kayıt hata sayılmaz.

## İzinler
- İlk HealthKit kullanımında (ilk antrenman sonu ya da ilk açılış adımı 12 O6) istenir; reddedilirse uygulama tam çalışır, yalnız Sağlık'a yazmaz.
- **Yazma:** `workoutType`, `activeEnergyBurned`, `heartRate` (canlı sensör verisi oturum üzerinden yazılır).
- **Okuma:** `bodyMass`, `heartRate`; okuma izni olmadan ilgili özellik sessizce devre dışı kalır. O5'teki "Sağlık'tan al" yalnız `bodyMass` ister.
  - **Karar (PM, 2027-01-01, App Store HealthKit incelemesi):** `dateOfBirth` ve `biologicalSex` v1.0'da istenmez; onları yalnız nabız kalorisi kullanır, o da v1.1'dedir. İzinler v1.1'de nabız kalorisiyle birlikte geri gelir.
- `NSHealthShareUsageDescription` ve `NSHealthUpdateUsageDescription` TR/EN, yalnız istenen verileri ve ne için kullanıldıklarını kısaca söyler.
- HealthKit verisi reklam, analitik ya da üçüncü tarafla paylaşım için kullanılmaz; uygulama dışına çıkmaz (10).

## Gösterim
- "≈ 135 kcal (tahmin)" — 5'e yuvarlanır. Altında yöntem. Dokununca açıklama: "Kalori; hareket türü, süre ve kilona göre tahmin edilir. Gerçek değer kişiden kişiye değişir."
- **Hareket başına (T8.31):** H5 kartlarında ve H6/H7 hareket satırlarında "10 dk ≈ 35 kcal (tahmin)": hareketin on aktif dakikası için net değer, `(MET − 1) × kilo / 6`, 5'e yuvarlanır (en az 5). Dinlenme dahil değildir. "kcal/dk" yazılmaz (AC-6.12: hız birimi gösterilmez). Kilo "Kilo" bölümündeki sırayla alınır; H7 önizlemesinde sihirbaza girilen kilo kullanılır. Kilo yoksa satırda değer yoktur; H5 listesinin altında bir kez "Kilonu girersen kalori tahmini görürsün." yazar. Kilo varsa aynı yerde kalori açıklaması yazar.
- Haftalık özette toplam aktif kalori; grafik yok (MVP).

## Kabul kriterleri
- AC-8.1: Segment bazlı hesap: bilinen zaman çizelgesi ve kilo için net kcal beklenen değerle (± 0,5 kcal) aynı; duraklatma süresi sayılmaz (birim testi).
- AC-8.2: Kilo yoksa enerji örneği yazılmaz, antrenman yazılır (HealthKit sahte nesnesiyle test).
- AC-8.3: Nabız yeterlilik kuralı: %69 kapsamada MET, %70'te nabız yöntemi seçilir; yaş/cinsiyet yoksa MET (test).
- AC-8.4: Karma seans, blok başına doğru `HKWorkoutActivityType` ile tek `HKWorkout` olarak yazılır; enerji çift sayılmaz (cihaz testi: Sağlık uygulamasındaki toplam = uygulamanın gösterdiği).
- AC-8.5: 3 dk'dan kısa iptal edilen seans HealthKit'e yazılmaz.
- AC-8.12: (PR-02) Kaydedilen antrenmanın UUID'si seansa yazılır. Seans silinirken "evet" denirse Sağlık deposuna o UUID'nin, "Tüm verilerimi sil"de bütün UUID'lerin silme isteği gider; Sağlık'tan silme başarısızsa yerel kayıt durur (sahte depoyla test).
- AC-8.13: (PR-02) Ana tür seans başlarken planın blok sürelerinden seçilir (birim testi); okuma izinleri yalnız kilo ve nabızdır (test).
- AC-8.6: HealthKit izni reddedilince hiçbir akış kesilmez (UI testi).
- AC-8.7: Her kalori gösteriminde "tahmin" ibaresi vardır (snapshot testi).
- AC-8.8: Her şablonun `moves` tablosunda bir satırı vardır ve tabloda şablonsuz satır yoktur (`validate` ve test). Hareketli bir set kendi MET değeriyle, satırı olmayan hareket segmentin değeriyle hesaplanır; dinlenmesiz art arda gelen iki farklı hareket ayrı segmenttir (birim testi).
- AC-8.11: (T8.40) Kombinasyon çağrılı ve gölge boksu olan rehberli bloklar spor etkinliği sayılır (`boxing` antrenmanda `.boxing`); öteki rehberli hareketler kondisyondur (birim testi).
- AC-8.10: (T8.39) Hazır antrenmanlardaki her `guided.*` adımının `steps` tablosunda satırı vardır, kullanılmayan satır yoktur (`validate` ve test). Adım kendi değeriyle, `guided.rest` dinlenme değeriyle hesaplanır (birim testi).
- AC-8.9: H5 kartı kilo varken "10 dk ≈ … kcal (tahmin)" / "10 min ≈ … kcal (estimate)" gösterir ve VoiceOver'da okur; kilo yokken değer göstermez (uygulama testi, TR ve EN).

## Açık sorular
1. Refleks seti MET değeri (7,8) varsayımdır; pilotta nabız bandı takan birkaç kullanıcıyla kontrol edilmeli.
2. 60 yaş ve üstü kullanıcılar için Older Adult Compendium kullanılsın mı?
3. `HKLiveWorkoutBuilder`'da enerji toplamasını kapatmak iPhone'da beklendiği gibi çalışıyor mu (iOS 26'da builder'ın enerji hesabıyla ilgili hata raporları var)? Çalışmazsa `HKWorkoutBuilder` (canlı olmayan) ile seans sonunda yazmak yedek plan.
4. Apple Watch uygulaması (canlı nabız ve bilekten işaret titreşimi) v1.x'te mi yapılmalı? *v1.0'da yok, v1.1'e ertelendi (karar: PM, 2027-01-01).* Watch'tan titreşimli işaret, sesin yerine geçebilir.
