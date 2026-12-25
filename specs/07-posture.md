# 07 — Postür Değerlendirmesi (v1.0)

İlk açılışta (atlanabilir) ve sonra 4 haftada bir önerilen, önden ve yandan **duruş gözlemi**. Sonuç haftalık programın mobilite ve kondisyon seçimlerini şekillendirir (06 kural 6). **Tıbbi teşhis değildir;** ölçülen şey kameranın gördüğü birkaç geometrik farktır.

## Dil kuralları (zorunlu)
Postür ekranlarında, seslerinde ve mağaza metninde:

| Kullanılır | Kullanılmaz |
|---|---|
| "duruş gözlemi", "hizalama", "fark", "eğilim", "alışkanlık", "programına şunu ekledik" | "teşhis", "bozukluk", "hastalık", "skolyoz", "kifoz", "lordoz", "düz boyun", "tedavi", "düzeltir", "iyileştirir", "ağrıyı giderir", "anormal" |
| "observation", "alignment", "difference", "tendency", "we added … to your plan" | "diagnosis", "disorder", "condition", "scoliosis", "kyphosis", "lordosis", "text neck", "treat", "cure", "fix", "corrects", "heals", "relieves pain", "abnormal" |

- Her sonuç ekranında: "Bu bir sağlık değerlendirmesi değildir. Ağrın, uyuşman ya da hareket kısıtlılığın varsa bir sağlık profesyoneline danış."
- Yasaklı ifade listesi String Catalog'a karşı otomatik test edilir (TR ve EN, büyük/küçük harf ve çekim ekleri dahil kök eşleşmesi). Kural 6 gereği test tüm katalogda çalışır (`ForbiddenPhraseTests`). Kökle başlayıp yasaklı kelime olmayan tek istisna "Conditioning"dir: ürünün antrenman türüdür (kondisyon), tıbbi "condition" değildir.

## Ölçüm protokolü
1. **Hazırlık ekranı:** dar ya da vücuda oturan kıyafet, saç toplu, ayakkabısız, 2–3 m mesafe, düz zemin, telefon bel hizasında ve dik. Bunlar kullanıcı onayıdır; kamera yalnız mesafe ve tüm vücudun göründüğünü denetler.
2. **Önden:** "Rahat dur, kollar yanda, karşıya bak." 3 sn hareketsizlik bekleme, ardından 3 sn ölçüm.
3. **Yandan:** "Sol yanını kameraya dön." (Yakın taraf sol; sağ yan isteğe bağlı ikinci ölçüm.) Aynı süreler.
4. **Kalite kapıları** (ölçüm penceresinin her karesi için): ilgili eklemlerin hepsi görünür (güven ≥ 0,3), görünüm doğru (`front`/`side`), hareketsizlik (aşağıda "Pencere"), kişi seçimi belirsiz değil. Karelerin < %80'i geçerse ölçüm tekrarlanır.
5. **Değer:** her ölçü için geçerli karelerin **medyanı**.
6. **Tekrarlanabilirlik:** önden ölçüm iki kez alınır (arada "bir adım at, geri gel"); iki ölçüm arasındaki fark ölçünün tolerans değerini aşarsa "Ölçümler tutarsız, bir kez daha deneyelim" ve üçüncü ölçüm; yine aşarsa o ölçü "belirsiz" sayılır ve programa etki etmez.

## Ölçüler (2B, Vision 19 eklem)
| Kod | Görünüm | Tanım | Bant (taslak) | Tolerans |
|---|---|---|---|---|
| `shoulder_tilt` | önden | Omuz çizgisinin yataydan açısı (°) | < 2 dengeli, 2–4 hafif, > 4 belirgin | 1,5° |
| `hip_tilt` | önden | Kalça çizgisinin yataydan açısı (°) | < 2 / 2–4 / > 4 | 1,5° |
| `head_tilt` | önden | Göz çizgisinin yataydan açısı (°) | < 3 / 3–6 / > 6 | 2° |
| `head_shift` | önden | Burnun omuz ortasına yatay uzaklığı / omuz genişliği | < 0,05 / 0,05–0,10 / > 0,10 | 0,03 |
| `knee_inward` | önden | `kneeInwardRatio` iki diz (ayakta) | < 0,03 / 0,03–0,06 / > 0,06 | 0,02 |
| `head_forward` | yandan | Kulağın omuza göre öne yatay uzaklığı / gövde boyu | < 0,10 / 0,10–0,20 / > 0,20 | 0,04 |
| `shoulder_forward` | yandan | Omzun kalçaya göre öne yatay uzaklığı / gövde boyu | < 0,08 / 0,08–0,15 / > 0,15 | 0,04 |
| `trunk_lean` | yandan | Kalça→omuz doğrusunun dikeyden açısı (°) | < 5 / 5–10 / > 10 | 2° |
| `knee_lock` | yandan | Dizin kalça–ayak bileği doğrusunun gerisinde kalması (`signedOffset`) | < 0,02 / 0,02–0,04 / > 0,04 | 0,015 |

- Bantlar **taslaktır**; literatürdeki klinik eşikler değildir ve öyle sunulmaz. Kayıt modu verisiyle (gönüllü katılımcılar, aynı kişinin tekrarlı ölçümü) tolerans ve bantlar yeniden belirlenir.
- Yan görünümde "ön" yönü burnun yakın kulağa göre bulunduğu taraftır (04 `sagittalLean2d` ile aynı tanım).
- Kamera eğikse (telefon dik değil) önden açılar yanılır: ölçüm başında telefonun eğimi hareket sensöründen (`CMMotionManager`, yerçekimi vektörü) okunur; eğim > 3° ise "Telefonu dik koy" uyarısı ve ölçülen açılar bu eğim kadar düzeltilir.

## Sonuç
- Her ölçü için bant: **dengeli / hafif fark / belirgin fark / belirsiz**. Sayılar "ayrıntı" altında gösterilir; ana ekranda yalnız metin + vücut çizimi (aşağıda; fotoğraf yok).
- **Bayraklar** (programa giden): yalnız "belirgin fark" ve tekrarlanabilir ölçüler bayrak üretir.

| Bayrak | Programa etkisi (06 kural 6) | Kullanıcıya metin (TR) |
|---|---|---|
| `head_forward` | Göğüs omurgası mobilitesi + `superman` (hold) öne alınır | "Başın omuz hizasının önünde duruyor. Programına üst sırt ve göğüs açıcı çalışmalar ekledik." |
| `shoulder_forward` | Göğüs ve omuz açıcılar, `guard_hold` öncesi omuz çevirme | "Omuzların öne doğru duruyor. Omuz açıcı çalışmalar ekledik." |
| `shoulder_tilt` / `hip_tilt` | Tek taraflı hareketlerde (lunge, tek ayak denge) iki taraf eşit hacim; mobilitede yan esneme | "Omuz/kalça yüksekliğinde fark görüldü. Tek taraflı çalışmaları iki tarafa eşit dağıttık." |
| `knee_inward` | `squat`/`reverse_lunge` öncesi kalça aktivasyonu; squat'ta `knee_valgus` uyarısı öncelikli | "Dizlerin içe doğru duruyor. Kalça çalışmaları ekledik." |
| `knee_lock` | Ayakta drillerde "dizleri hafif bük" ipucu sıklığı artar | "Ayakta dizlerini geriye kilitleme eğilimi var." |
| `head_tilt`, `head_shift`, `trunk_lean` | Program etkisi yok; yalnız bilgi | — |

### Vücut çizimi (T8.35, 2026-12-25)
- Duruş gözleminde çöp adam yerine **gerçek insan hatlı** bir vücut çizilir (`BodyFigure`): önden ve yandan, baş, gövde, kol ve bacak hatları, yumuşak gölge ve dar kıyafetle. Fotoğraf ya da kullanıcının görüntüsü değildir; hatlar uygulamadadır.
- **Kadın ve erkek vücudu** kullanıcının kendi seçimidir (`Profile.figure`, 11); P1'de sorulur, Ayarlar'dan değişir. Seçilmediyse ikisinin ortalaması çizilir. Apple Sağlık'taki cinsiyet bu iş için okunmaz (10).
- P3'te vücut, ölçülen değerlerle eğilir ya da kayar: önden omuz, kalça ve baş eğimi, baş kayması, dizin içe gelmesi; yandan başın ve omzun öne uzaklığı, dizin geride kalması. Fark büyütülmez. Çizimde açı en çok 12°, kayma en çok gövde boyunun (baş kaymasında omuz genişliğinin) %35'i, dizde bacak boyunun %12'si kadardır. Ölçü yoksa ("belirsiz") o bölge düz çizilir.
- Üstünde ölçü çizgileri vardır: önden göz, omuz ve kalça çizgisi, yanında kesikli yatay; yandan kulak, omuz, kalça, diz, bilek noktaları ve kesikli dikey. Çizgi ve nokta bandın rengindedir; aynı bilgi altında ikon ve metinle yazar.
- P2'de kamera görüntüsünün üstüne iskelet değil, yalnız ölçülen noktalar ve çizgiler çizilir.

## Veri ve gizlilik
- Görüntü, video ya da landmark dizisi saklanmaz; yalnız ölçü değerleri, bantlar, tarih ve kalite bilgisi (11 `PostureAssessment`).
- Kullanıcı tüm postür sonuçlarını silebilir; silince program bayrakları da kalkar.
- HealthKit'e postür verisi **yazılmaz**.

## Uygulama (T8.7, 2026-12-21)
- **Motor:** `SoloEngine/Posture` saf Swift'tir. Bir kareden ölçüler (`PostureMeasures.compute(frame, view:)`), kalite kapısı, pencere medyanı, bant, tekrarlanabilirlik ve bayraklar buradadır. Kamera ve hareket sensörü uygulamadadır.
- **Tanımlar** (2B, görüntü x'i en-boy düzeltmeli, 04 "En-boy düzeltmesi"):
  - Önden açılar: sağdan sola doğrunun yataydan açısı, işaretsiz büyüklük (°). `head_tilt` iki gözden (`left_eye`, `right_eye`).
  - `head_shift`: |burun.x − omuz ortası.x| / omuz genişliği. `knee_inward`: iki dizin `kneeInwardRatio`'sunun büyüğü (04 ile aynı tanım; içe doğru pozitif).
  - Yandan "ön" yönü burnun yakın kulağa göre tarafıdır (yukarıdaki kural). `head_forward` = (kulak.x − omuz.x)·ön / gövde boyu; `shoulder_forward` = (omuz.x − kalça.x)·ön / gövde boyu; `trunk_lean` = kalça→omuz doğrusunun dikeyden açısı; `knee_lock` = dizin kalça–ayak bileği doğrusundan geriye (ön yönün tersine) dik uzaklığı / kalça–ayak bileği uzunluğu. Yalnız geriye uzaklık sayılır, öne uzaklık 0'dır. Yakın taraf görünürlüğü yüksek taraftır.
  - Gövde boyu: omuz ortası ile kalça ortası arası 2B uzaklık (04 `diffY` ile aynı).
- **Pencere (düzeltme 2026-12-22):** 3 sn hareketsizlik beklenir, sonra 3 sn ölçülür. İlk sürümde (T8.7) ölçüm cihazda hiç tamamlanmıyordu; kurallar gerçek Vision verisine göre yeniden yazıldı:
  - **Hareketsizlik:** son 1 sn altı eşit dilime bölünür ve her eklemin dilim ortalaması alınır. Eklemin sapması, dilim ortalamaları arasındaki en büyük uzaklıktır. Eklem sapmalarının **medyanı** gövde boyunun %5'inden azsa kişi hareketsizdir. (Eski kural ham noktalarda %2 idi. 2,5 m'de bu ~3 pikseldir; Vision'ın titremesi ve ayakta doğal salınım bunu aşar.)
  - **Kısa kesinti:** bekleme sırasında 500 ms'ye kadar süren kapı hatası sayacı sıfırlamaz.
  - **Eklemler:** önden burun, omuzlar, kalçalar, dizler, bilekler; yandan burun ve yakın taraf kulak, omuz, kalça, diz, bilek. Gözler aranmaz; görünmezse yalnız `head_tilt` belirsiz olur. Güveni 0,3'ün altındaki eklem hiçbir ölçüde kullanılmaz. Bir ölçü, geçen karelerin en az yarısında hesaplanabiliyorsa değer alır.
  - **Görünüm:** en-boy düzeltmeli omuz genişliği / gövde boyu. Önden: iki omuz görünür ve oran ≥ 0,45. Yandan: uzak omuz görünmüyor ya da oran ≤ 0,35. (Vision örtülen omzu vermeyebilir; `detectView` bunu "önden" sayıyordu.)
  - Kapıdan geçen karelerin oranı < %80 ise ölçüm tekrarlanır (kullanıcıya "Kıpırdamadan dur" denir). Kişinin görünmediği ya da belirsiz olduğu kareler de geçmeyen karedir ve ipucu verir.
  - **Sesli ipucu:** aynı sorun 3 sn sürerse ipucu söylenir, en erken 8 sn sonra yinelenir (kural 5).
- **Eğim düzeltmesi:** uygulama telefonun dikeye göre yan eğimini (derece, saat yönü pozitif; yatay telefonda en yakın çeyrek dönüşe göre) **her karede** verir: ölçüm başlatılırken telefon henüz eldedir. Önden ve yandan ölçülerden önce görüntü noktaları bu açı kadar ters döndürülür. Eğim > 3° ise P1 ve P2'de "Telefonu dik koy" gösterilir.
- **Tekrarlanabilirlik:** önden ölçüm iki kez alınır. İki değer arasındaki fark toleransı aşan ölçüde üçüncü ölçüm alınır ve en yakın iki değerin ortalaması kullanılır. Yine fark varsa ölçü `null`'dur (belirsiz). Yandan ölçüm bir kez alınır; tolerans kuralı yandan uygulanmaz.
- **Bant sınırları:** alt sınır dahil üst banta girer (ör. `shoulder_tilt` 2,0° → hafif fark; 4,0° hafif; 4,0'ın üstü belirgin).
- **Ekranlar ve kayıt:** P1–P3 (12), sonuç `PostureAssessment`'tır (11). Giriş noktaları: İlerleme sekmesinde "Duruş gözlemi" kartı (son sonuç ya da "Ölç"), Ayarlar'da "Duruş gözlemi sonuçlarını sil". O8 ve 4 haftalık hatırlatma haftalık programla (T8.6) gelir. Program etkisi T8.6'ya kadar yalnız "Programına eklediklerimiz" metni yerine "Bulguların haftalık programın gelince kullanılacak" der.
- **Postür sonucu kimseye gitmez:** dışa aktarma dosyasına (10) ölçüler girer, görüntü girmez.

## Kabul kriterleri
- AC-7.1: Her ölçü sentetik vücutta (bilinen eğim, bilinen baş ofseti) ±tolerans/2 içinde hesaplanır (Swift sentetik vücut aracıyla).
- AC-7.2: Kalite kapısı: hareketli, kısmen görünen ya da yanlış görünümdeki dizi ölçüm üretmez.
- AC-7.3: Tekrarlanabilirlik kuralı: tolerans dışı iki ölçümde üçüncü istenir; yine tutarsızsa ölçü "belirsiz" olur ve bayrak üretmez.
- AC-7.4: Yasaklı ifade testi TR ve EN String Catalog'da sıfır eşleşme verir.
- AC-7.5: Telefon eğimi düzeltmesi: 5° eğik sentetik görüntüde düzeltme sonrası omuz açısı ±0,5° içinde.
- AC-7.6: Postür sonucu silinince program bir sonraki üretimde bayraksız üretilir.
- AC-7.7: (T8.7) Bant sınırları, yan görünümde ön yönü (sola ve sağa bakan sentetik vücut aynı sonucu verir), `knee_lock`'un yalnız geriye uzaklığı sayması ve bayrağın yalnız tekrarlanabilir "belirgin fark"tan çıkması birim testle kapsanır. Kayıt ve silme uygulama testindedir.

- AC-7.8: Gerçekçi veri: 2,5 m'deki kişi (gövde görüntü yüksekliğinin %14'ü), eklem başına gauss gürültüsü (σ 0,002) ve %1 salınımla önden ve yandan pencere 8 sn içinde biter; omuz açısı ±1,5° içindedir. Uzak taraf eklemleri hiç verilmediğinde de yandan ölçüm biter. 300 ms'lik kesinti beklemeyi sıfırlamaz. Kişi yokken ipucu vardır.
- AC-7.9: (T8.35) Vücut çizimi ölçüye uyar: omuz, kalça ve baş çizgisinin açısı ölçülen açıya ±0,5° içinde, yandan kulak ve omuz kayması ölçülen orana ±0,01 içinde eşittir; sınır üstü değer sınırda kalır. Kadın, erkek ve nötr çizim birbirinden farklıdır, çerçeveden taşmaz (uygulama testi).

## Açık sorular
1. Bantlar ve bayrak → program eşlemesi bir fizyoterapist ya da antrenörün görüşünden geçmeli mi? (Hoca dışında bir uzman.)
2. Sağ yan ölçümü zorunlu mu olmalı (iki yan karşılaştırması daha anlamlı ama süreyi uzatır)?
3. *(Karara bağlandı, 11 Bölüm 2: ölçüm ve sonuç ücretsiz, programa etkisi premium.)*
