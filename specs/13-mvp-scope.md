# 13 — MVP ve v1.0 Kapsamı

## Amaç
**MVP:** kurucunun salonunda hoca ve 5–10 öğrenciyle, TestFlight üzerinden 4–6 hafta denenecek, ürünün kalbini (eskiv + refleks) kanıtlayan en küçük sürüm. Para kazanmak değil, doğru ölçtüğünü ve işe yaradığını göstermek.

**v1.0:** App Store'da ücretli (freemium) ilk sürüm.

## MVP — dahil
- **Muay Thai eskiv şablonları** (04): `slip_left`, `slip_right`, `slip` (teknik), `duck`, `bob_weave_left`, `bob_weave_right`; `lean_back` teknik modunda yandan (deneysel); önden refleks sürümü `lean_back_front` yalnız 03 H1 doğrulanırsa.
- **Teknik modu** (05): set, tekrar, form uyarısı, güvenlik duraklatması, hedef dairesi.
- **Refleks modu** (05): taslak işaret kataloğu (jab, cross, sol/sağ kroşe, `stop` aldatması; `high_kick` koşullu), seviye 1–6, kombinasyonlar, tepki süresi, set özeti.
- **Orthodox / southpaw** (05 eşleme aynalaması). Şablonlarda `lead_`/`rear_` yok (v1.0).
- **Kondisyon hareketleri** (04, 06): `squat`, `pushup` (yandan, 2B'ye uyarlanmış), `reverse_lunge`, `jumping_jack`. Bu liste dövüş destek kararıyla (2026-12-04) değişmez.
- **Seans motoru ve 4 hazır antrenman** (06): ısınma, soğuma, rehberli mobilite adımları.
- **Kurulum ve güvenlik** (12 S1–S3): mesafe, tüm vücut, alan onayı, ısınma.
- **HealthKit ve kalori tahmini** (08): iPhone'da antrenman oturumu, blok bazında etkinlik, MET tahmini, varsa nabız.
- **Kayıt modu** (09): yalnız Beta; rıza, kayıt, oynatma, not, yeniden oynatma, landmark dışa aktarma.
- **Motor:** Swift motoru + kaynak uyumluluğu (03); format eklemeleri (`formatVersion 2`, `vision19`, 2B metrik fonksiyonları, `min`, `derivedFrom`); `solo-calibrate` aracı.
- **Yerel veri, geçmiş, basit ilerleme** (11, 12 G1–G3), dışa aktarma ve silme (10).
- **TR/EN**, koyu/açık tema.
- Her şey açık (ödeme yok).

## MVP — hariç (v1.0'a)
Raunt modu · haftalık program motoru · postür değerlendirmesi · StoreKit ve kilitler · `check` ve `low_kick` · teep sıralama hatası (`sequence:`) · `lead_`/`rear_` · `hold` tipi (plank, tek ayak denge, gard tutma) · `knee_strike` · `burpee`, `jump_rope` · App Store yayını.

## v1.0 kapsam kilidi (karar: PM, 2027-01-01)
v1.0 tam kapsamla çıkar. İş sırası `docs/pm/v1-delivery-plan.md`'dedir (`PR-00` → `PR-16`).
- **Dahil:** çekirdek eksikler, raunt modu (05), dövüş destek setleri (06 Bölüm 4), haftalık program (06 Bölüm 3), postür ve programa etkisi (07), StoreKit 2 ve kilitler (11), pilot ve kalibrasyon (bu dosya), App Store yayını.
- **v1.1'e ertelenen:** `keytel.json` nabız kalorisi (v1.0 yalnız MET, 08), `standing_rotation` (04), barfiks ve asılı kalma (14 T8.38), görsel rakip (14 T9.1), Apple Watch uygulaması, iCloud eşitlemesi.

## v1.0 — dövüş destek antrenman setleri (2026-12-04)
Ürün v1.0'da dövüşü destekleyen dayanıklılık, kondisyon ve mobilite antrenmanını ana çizgiye alır (00 "Problem"). **MVP pilotu değişmez:** pilot yalnız eskiv ve refleksin doğru ölçüldüğünü kanıtlar. MVP'ye yeni hareket ya da set eklenmez.

v1.0'a girenler:
- **Setler** (06 Bölüm 4):
  - "Raunt kondisyonu" (`round_conditioning`);
  - "Çekirdek ve gard dayanıklılığı" (`core_guard`);
  - "Bacak ve itme dayanıklılığı" (`legs_push`);
  - "Mobilite ve ısınma" (`mobility`).
- **Yeni hareketler** (04 "Dövüş destek şablonları"):
  - `knee_drive`;
  - `hold` tipiyle `plank`, `single_leg_balance`, `guard_hold`;
  - koşullu olarak `burpee` ve `jump_rope`: kayıt modunda ölçülebilirlik gösterilmeden sete girmezler (AC-4.11).
- **Format:** devrede `roundTimer` ve aynı görünüm kuralı (06).
- **Dinlenme ekranı:** reklam ve teklif yok; sonraki raundun özeti ve önceki raunda göre sayısal değişim gösterilir (06).
- **Haftalık programda:** K günleri bu setlerden, M günü mobilite seti (06).
- **Kilitler:** "Mobilite ve ısınma" ücretsiz, diğer üç set premium (11).

## Pilot derlemesine eklenenler (2026-12-05)
"Çok geniş kaçış" uyarısı (04) ve "Yorgunken refleks" antrenmanı (06) pilot derlemesinde bulunur. Var olan hareketleri kullanırlar; yeni hareket eklemezler. Pilot ölçütlerine girmezler: `too_wide` taslaktır ve pilot kayıtlarıyla kalibre edilir.

## v1.0 — temel vücut ağırlığı hareketleri (2026-12-06)
Ekipmansız temel hareketlerin hepsi (koşu ve barfiks hariç) v1.0'a girer: 04 "Temel vücut ağırlığı hareketleri". Ölçülebilir olanlar sayımlıdır; yerde ve yatay gövdeli olanlar kayıtlarla ölçülebilirliği gösterilene dek rehberlidir (06 "Rehberli hareket adımı"). Hareketler hazır oldukça Beta derlemelerinde de bulunur ama pilot ölçütlerine girmez; MVP hareket listesi (yukarıda) değişmez.

**Onay kapısı yok (2026-12-06, 00 açık soru 1):** içerik hoca onayı beklemez. Şablonun `calibrated`, kataloğun `approved` olması yalnız etiketli kayıtlara ve pilot ölçütlerine bağlıdır.

## v1.0 — işaret kanalı (2026-12-05)
Refleks işareti ses, ekran ya da ikisiyle verilebilir (05 "İşaret kanalı"). Öntanımlı kanal (ses ve ekran) MVP davranışıdır; ayar pilot derlemesinde de bulunur. Pilot ölçütleri (RT doğrulaması, isabet) ses kanalıyla ölçülür; ekran kanalının denemeleri ayrı raporlanır.

Kapsam dışı kalanlar (04 "Kapsam dışı hareketler", 00): halter ve makineyle ağırlık antrenmanı (dambıl ve lastik kapsamda, 04), yer çalışması, gerçek koşu ve ip hızı, kuvvet ve hız ölçümü.

## v1.0 sonrası (14)
**Ana yön (2026-12-05): görsel rakip** (05 "Görsel rakip"). Ekranda eklem noktalarından oluşan bir rakip figürü yumruk atar; zorluk, görünen hareketin miktarıyla artar. Amaç önceden okumayı çalıştırmaktır. Diğer v1.0 sonrası işler bunun önüne geçmez.

Apple Watch uygulaması (canlı nabız, bilekte titreşimli işaret) · kickboks ve boks paketleri · iCloud eşitlemesi · hocanın sesiyle işaret paketi · uzaktan şablon güncellemesi (karar gerektirir, 10).

## Pilot planı
| Hafta | Ne | Kim |
|---|---|---|
| 0 | Kalibrasyon kayıtları: her eskiv için teknik + refleks setleri, bilinçli hatalı tekrarlar (09 "Salon pilotu akışı") | Hoca + 3–5 öğrenci |
| 1 | Eşik taraması, şablon ve katalog güncellemesi; RT doğrulaması (05) | Geliştirici |
| 2–5 | Öğrenciler evde kullanır; haftada bir salonda kısa görüşme ve hocanın kayıt inceleme oturumu | 5–10 öğrenci |
| 6 | Ölçütlerin değerlendirilmesi, v1.0 kapsamının güncellenmesi | Geliştirici + hoca |

## Pilot kabul ölçütleri
| Ölçüt | Hedef | Nasıl ölçülür |
|---|---|---|
| Tepki sınıflandırma doğruluğu | ≥ %90 | Kayıt modu etiketleri vs. uygulama sonucu (`correct`/`wrong`/`missed` …) |
| Tepki süresi ölçüm hatası | medyan ≤ 50 ms, p95 ≤ 100 ms | 05 "Doğrulama" (ağır çekim karşılaştırma) |
| Teknik modunda sayım doğruluğu | ≥ %95 | ref 09 tanımı, etiketli kayıtlar |
| Yanlış form uyarısı | ≤ %10 | ref 09 tanımı |
| Form uyarısı gecikmesi (p95) | ≤ 250 ms | cihaz ölçümü |
| Çökmesiz antrenman | ≥ %99 | TestFlight çökme raporları + yerel seans durumu (`aborted` sebebi) |
| Tutunma | Katılımcıların ≥ %60'ı 3 hafta boyunca haftada ≥ 2 antrenman | Katılımcıların gönüllü dışa aktardığı veri (10 "Kullanıcı hakları") ya da görüşme |
| Katılımcı değerlendirmesi | Katılımcıların çoğu "Arkadaşıma önerirdim" der | Görüşme |

**Telemetri yok:** tutunma ve kullanım verisi uygulamadan otomatik gönderilmez (10). Pilot katılımcısı isterse Ayarlar → Verilerim → "Dışa aktar (JSON)" ile verisini (görüntü ve landmark içermez, 10) paylaşır; görüşmeler ana kaynaktır.

## Pilot geri bildirim listesi
Kayıt notlarından ve görüşmelerden gelen her bulgu: tarih, kaynak (hoca/öğrenci/kayıt), ilgili spec (04, 05, 12 …), önem (engelleyici / önemli / küçük), karar. Liste bu dosyanın sonuna eklenir; v1.0 kapsamı buna göre güncellenir.

## Varsayımlar ve riskler
| Risk | Etki | Azaltma |
|---|---|---|
| Vision 2B ile önden baş yatışı ve eğilme yeterince kararlı değil | Eskiv sayımı ve refleks sınıflandırması bozulur | Spike T0.2; kalibrasyon; gerekirse 3B (H1) ya da MediaPipe'ın yeniden değerlendirilmesi (03 açık soru 3) |
| Ses çıkış gecikmesi (özellikle Bluetooth) RT'yi bozar | RT anlamsızlaşır | Hoparlörü öner; Bluetooth'ta "yaklaşık" etiketi |
| Bob & weave ve duck ayrımı belirsiz | Kroşelerde yanlış "doğru/yanlış" | Özgüllük kuralı, `no_weave` eşiği, etiketli kayıtlarla kalibrasyon |
| Lean back önden ölçülemez | `high_kick` MVP'de yok | Katalogdan çıkarılır, v1.0'da yeniden değerlendirilir |
| Ev ortamında alan dar, ışık zayıf | Takip kaybı, güvenlik | Kurulum ipuçları, alan onayı, ışık uyarısı (açık soru) |
| Etiketleyenin (hoca, geliştirici) zamanı sınırlı | Etiketleme gecikir | Pilot hafta 0'ı tek oturumda planla; etiketleme oynatma ekranında hızlı |

## Açık sorular
1. Pilot katılımcı sayısı ve seçimi (seviye karışımı, en az bir southpaw).
2. Düşük ışık uyarısı: Vision güven ortalaması düşükse "Ortamı aydınlat" ipucu MVP'ye girsin mi?
3. MVP'nin TestFlight dış test grubu için Apple'ın Beta incelemesi gerekecek; inceleme notunda kayıt modunun nasıl açıklanacağı.
