# 12 — Ekranlar

SwiftUI, iPhone. Koyu tema varsayılan, açık tema seçilebilir. TR/EN (String Catalog). Dokunma hedefi ≥ 44 pt. Antrenman ekranları 2–3 m'den okunacak şekilde tasarlanır.

## Tasarım ilkeleri
- **Antrenman sırasında sesle yönetim:** kullanıcı ekrana dokunmadan bir antrenmanı baştan sona yapabilmeli (otomatik başlama, sesli geri sayım, otomatik geçiş). Dokunma yalnız seans başındaki alan onayı (S2), duraklatma ve bitirme için.
- **Tek odak:** antrenman ekranında kamera + bir büyük sayı (tekrar ya da son tepki süresi) + bir uyarı bandı. Başka bilgi yok.
- **Ciddi, sakin ton.** Oyun öğeleri (puan, rozet, maskot, konfeti) yok (00).
- **Renk tek başına bilgi taşımaz:** ikon + metin + ses.
- **Erişilebilirlik:** Dynamic Type (antrenman dışı ekranlarda), VoiceOver etiketleri, "Hareketi azalt" ayarında yanıp sönme yerine sabit vurgu.
- "Tıbbi tavsiye değildir" ibaresi 10'daki yerlerde.

### Görsel dil (2026-12-25, T8.33; renkler ve figür T8.35)
Antrenman dışındaki ekranlar (H, G, O, A) ve antrenman ekranlarının (S, T, R, Y) düğme, renk ve rakamları aynı dili kullanır. Antrenman ekranlarının okunabilirlik kuralları (aşağıda) değişmez.
- **Renk dünyası 80-90'lardır:** koyu temada mor-lacivert, açık temada krem zemin; parlak pembe (vurgu), sarı ve turkuaz. Üçü yalnız bir yerde yan yana gelir: Bugün ekranındaki figürün arkasından geçen **üç renkli şerit** (`RetroStripes`). Desen, parıltı ve ızgara eklenmez.
- **Figür içeriktir:** gösterim figürü (04, çöp adam) Bugün ekranında büyük, hareket kartlarında kartın üst yarısında oynar; başlangıç duruşu arkada soluk çizilir. "Hareketi azalt" açıksa ilk kare sabit kalır.
- **Vurgu rengi az kullanılır** (`Theme.accent`, pembe): ekran başına bir ana düğme, seçili sekme ve verideki güncel değer. İkonlar ve bölüm başlıkları metin rengindedir. Pembe yüzeyin üstündeki yazı koyudur (`Theme.onAccent`); pembe yazı gerekiyorsa temaya göre `Theme.accentText` kullanılır (AC-12.12). Turkuaz ikinci veri rengidir (`Theme.second`: şeritteki hareketler). Anlamsal renkler sürer: yeşil başarı, sarı uyarı, kırmızı güvenlik; bunların yazısı `Theme.successText` ve `warningText`'tir. Renk tek başına bilgi taşımaz.
- **Yüzeyler:** zemin, kart ve ikincil düğme için üç ton (`Theme.pageBackground`, `cardSurface`, `quietSurface`), koyu ve açık temada. Listeler zeminde ince ayraçla durur; kart yalnız kendi başına bir konu olan içerik içindir (refleks, hareket). Köşe yarıçapı 24 pt.
- **Büyük yazı:** sayfa başlıkları ve sayılar sistem yazı tipinin sıkışık (`compressed`), kalın genişliğiyle yazılır; antrenman sayacıyla aynı yazıdır. Sayının altında birimi ve açıklaması yazar.
- **Düğmeler:** ana düğme tam genişlikte, 60 pt yüksekliğinde; ikinci düğmeler 52 pt, `quietSurface` zeminli.
- **Sistem listeleri** (Ayarlar, oluşturucu, seçiciler) da temanın zeminini ve kart rengini kullanır.
- **Erişilebilirlik:**
  - kartlar tek VoiceOver öğesidir: ad, görünüm (önden/yandan), varsa "ölçüm denemede";
  - dokunma hedefi ≥ 44 pt;
  - Dynamic Type'ta kartlar uzar, metin kesilmez.
- Oyun öğesi yoktur (00): rozet, seri ateşi, konfeti, övgü metni yok. Ekranlar bilgi verir, kutlamaz.

## Gezinme
Alt sekme çubuğu (antrenman dışında): **Bugün** (H1) · **Hareketler** (H5) · **İlerleme** · **Ayarlar**. Antrenman akışı tam ekran modal olarak açılır, sekme çubuğu gizlenir.

## O) İlk açılış
| # | Ekran | İçerik |
|---|---|---|
| O1 | Karşılama | Ürün adı, tek cümle ("Sanal rakibinle eskiv ve refleks çalış"), dil seçimi (sistem dili öntanımlı), "Başla" |
| O2 | Güvenlik ve gizlilik | "Görüntün telefonda işlenir, kaydedilmez, gönderilmez"; tıbbi uyarı; "18 yaşından büyüğüm" onayı; kısa sağlık beyanı (3 soru, 10; yanıt saklanmaz) |
| O3 | Gard yönü | Orthodox (sol ayak önde) / southpaw (sağ ayak önde), basit çizimle; "emin değilim" → orthodox + "Ayarlar'dan değiştirebilirsin". |
| O4 | Seviye ve hedef | Kaç yıldır çalışıyorsun (0–1 / 1–3 / 3+), hedef (eskiv ve refleks / kondisyon / dengeli); v1.0'da haftalık gün ve süre |
| O5 | Kilo (isteğe bağlı) | "Kalori tahmini için"; "Sağlık'tan al" (son kiloyu gösterir, "Bu kiloyu kullan" alana yazar, 08 "Kilo") / elle gir / şimdi değil |
| O6 | Apple Sağlık | Ne yazılacağı, ne okunacağı; "İzin ver" (sistem iletişim kutusu) / "Şimdi değil" |
| O7 | Kamera | Neden gerektiği; "İzin ver" (sistem iletişim kutusu). Reddedilirse E1 |
| O8 | Postür (v1.0) | "2 dakikalık duruş gözlemi yapalım mı?" → P1 / "Sonra" |
| O9 | İlk antrenman önerisi | "Eskiv temeli" kartı + "Başla"; ya da ana sayfaya |

## H) Bugün ve Hareketler sekmeleri
| # | Ekran | İçerik |
|---|---|---|
| H1 | Bugün | Kaydırılan sayfa, gezinme başlığı yok. Sıra (2026-12-25): (1) **Bugünün antrenmanı** (v1.0: haftalık plandan; MVP: son yapılana göre): büyük ad, süre, nedeni ("Son yaptığın antrenman" / "İlk antrenman için iyi bir başlangıç"), yanında antrenmanın ilk hareketini oynatan büyük figür. Altında **antrenman şeridi**: blok başına bir parça, genişliği tahmini süresiyle orantılı; ısınma ve soğuma, hareketler, refleks ayrı tonda ve altında yazıyla açıklanır (tek harekette şerit yoktur). "Başla" tam genişlikte. (2) **Refleks** kartı: son setin seviyesi, medyan RT büyük rakamla, setteki her işaretin tepki süresi sırayla birer çubuk (sıfırdan başlar; tepkisiz işaret kısa ve soluk; medyana en yakın çubuk vurgulu). Kayıt yoksa sayı ve çubuk yoktur. "Refleks çalış" seviye seçimine götürür. (3) **Diğer antrenmanlar**: hazır antrenmanlar satır olarak (figür, ad, süre, blok sayısı); bugünün antrenmanı ve refleks burada tekrarlanmaz. (4) **Antrenmanlarım** (H8). Hareket grupları burada değil, Hareketler sekmesindedir. Kilitli içerik kilit ikonuyla (v1.0) |
| H2 | Eskiv seçimi | Şablon listesi: ad, kısa `howTo`, kamera yönü (önden/yandan) ikonu |
| H3 | Refleks seviyesi ve antrenman başı seçimleri | Seviye kartları (05 tablosu sade dille: "Tek işaret, yavaş", "2'li kombinasyon" …), önerilen seviye vurgulu. Antrenmanda eskiv seçimi varsa (06 "Seçim") önce o sorulur: listeden tam sayıda eskiv işaretlenir, sonra "Devam" |
| H5 | Hareketler | Kendi sekmesi. Bütün şablonlar iki sütunlu kart ızgarasında: arama (ad, TR/EN), grup düğmeleri (Hepsi, Eskiv, Vuruş ve blok, Bacak, İtme, Çekiş, Çekirdek, Kardiyo; boş grup gösterilmez), araç çubuğunda görünüm (Hepsi, Önden, Yandan) ve ekipman (Hepsi, Ekipmansız, Dambıl, Lastik; 04) süzgeci. Ekipmanlı kartta ekipmanın adı yazar. Kartta oynayan figür, ad, görünüm, 10 dakikalık kalori tahmini (08 "Gösterim"; kilo varsa), "ölçüm denemede" etiketi. `howTo` kartta yoktur, S2'de ve T1'de yazar. Şablonların hepsi `draft` olduğu sürece kart başına "taslak" etiketi bilgi taşımaz; yerine ızgaranın altında bir kez "Sayım eşikleri henüz gerçek kayıtlarla ayarlanmadı" yazar (en az bir `draft` şablon varsa). Karta dokunmak tek hareketlik antrenmanı açar (S2). Araç çubuğundaki "Antrenman oluştur" H6'yı açar. Sonuç yoksa "Hareket bulunamadı" |
| H6 | Antrenman oluşturucu (06 Bölüm 5) | H5'teki "Antrenman oluştur" ya da "Antrenmanlarım"dan açılır. Üstte ad alanı. Liste: her hareket satırında gösterim figürü, ad, "set × tekrar" (tutuşta "set × sn"), dinlenme, 10 dakikalık kalori tahmini (08); satıra dokununca ayar sayfası (set, tekrar/sn, dinlenme adımlayıcıları). Sürükleyerek sıralama, kaydırarak silme. "Hareket ekle" H5'i seçim kipinde açar: kartlar işaretlenir, "Ekle (N)" ile döner. Altta tahmini süre. "Kaydet" (geçersizse pasif, nedeni altında). Isınma ve soğuma listede sabit, gri satırlardır |
| H7 | Antrenman sihirbazı (06 Bölüm 5) | Adımlar: (1) boy ve kilo (profilden dolu; kilo HealthKit'ten öneri), VKİ sayısı ve açıklaması, "Tıbbi tavsiye değildir"; (2) seviye; (3) odak; (4) ekipman (Dambıl, Lastik; seçmemek ekipmansızdır), (5) süre. Sonra önizleme: blok listesi, tahmini süre, "Yeniden oluştur", "Düzenle" (H6'ya), "Kaydet". Adımlar arasında geri gidilebilir |
| H8 | Antrenmanlarım | H1'de "Antrenmanlarım" bölümü: kullanıcı antrenmanları satır olarak (ilk hareketin figürü, ad, süre, hareket sayısı, sihirbazdan geldiyse ikonu). "Başla", uzun basınca "Düzenle" ve "Sil" (onaylı). Bölüm başında "Oluştur" ve "Sihirbaz" düğmeleri. Antrenman yoksa yalnız bu iki düğme ve "Kütüphaneden kendi antrenmanını kur" metni |
| H4 | Haftalık plan (v1.0) | 7 gün şeridi, gün türü (teknik / kondisyon / mobilite / dinlenme), bugünün antrenmanı |

## S) Kurulum ve güvenlik (her antrenmanın başında, ilk bloktan önce; 06 `SETUP`)
Sıra: **S2 → S1 → S3**. Alan onayı, kullanıcı telefonu yerleştirirken (telefonun yanındayken) dokunarak verilir; ardından kullanıcı 2–3 m geri gider ve S1 kendiliğinden tamamlanır. Yalnız kamerasız bloklardan oluşan antrenmanda S1 atlanır, S2 atlanmaz.

| # | Ekran | İçerik |
|---|---|---|
| S1 | Kamera kurulumu | ref 08 A3'ün karşılığı: tam ekran önizleme (ön kamerada aynalı gösterim), hedef siluet, kılavuz çerçeve, sorunlu kenarlarda kırmızı bant, büyük ipucu, sesli ipucu. Kontroller ref 08 "A3 kurulum kontrolleri"ndeki gibi (tüm vücut, çok uzak/yakın değil, görünüm uygun, tek kişi) + **mesafe**: görünen vücut kutusunun yüksekliğinden ve kamera görüş açısından tahmin edilen mesafe 2–3 m aralığında değilse "Biraz yaklaş" / "Bir adım geri" (boy profilde varsa onunla, yoksa 1,70 m varsayımıyla). Telefon eğimi > 10° ise "Telefonu dik koy". Refleks modunda gereken landmark birleşimi (baştan ayağa). Kamera ipucunun altında `howTo` ve gösterim animasyonu (varsa, 04) |
| S2 | Alan onayı ve tıbbi uyarı | Seans başına bir kez, S1'den önce. Antrenmanın adı, "Alanın hazır mı?", kesikli çizgiyle çevrili alanda figür (tek harekette o hareket, yoksa gard). Altında satırlar: "En az 2×2 m boş alan" (kaygan zemin, eşya, evcil hayvan olmasın); telefonun yeri (`setupHint`, kameralı antrenmanda); tek harekette `howTo`. Altta sabit: "Tıbbi tavsiye değildir. Ağrı hissedersen dur." (10; her ekran boyunda kaydırmadan görünür) ve "Alan güvenli" düğmesine **dokunarak** onay. Sesle ya da duruşla onay yoktur: bilinçli bir kullanıcı eylemi olmalıdır. Kamera engelleri göremez; bu kullanıcı onayıdır |
| S3 | Isınma | Adım adım sesli rehber (06), adımın gösterim animasyonu (04 "Adım gösterimleri"), kalan süre büyük, "Atla" (atlanınca uyarı bir kez). Kamerayla sayım yapılmaz (06 `warmup`). Soğuma aynı yerleşimdedir. Rehberli hareket adımında (06) başlık "Uygulamayla birlikte"dir ve "Bu hareket sayılmıyor" yazar; aradaki `guided.rest` adımında başlık "Dinlenme"dir (T8.39) |

Kurulum hazır 1,5 sn kesintisiz sürerse sonraki adıma kendiliğinden geçilir (ref 08 "Otomatik başlama").

### S1 hesapları (`SoloEngine` `assessSetup`, T2.6)
Kaynak `assessSetup` (ref 08 A3: son ~1 sn'lik örneklerin ≥ %80'i geçer, ipucu sırası, sorunlu kenarlar) ve kişi seçimi (ref 07 "Seçim kuralları"; Vision gözlemleri güvene göre sıralanır, ilk 2 aday değerlendirilir) aynen çevrilir. Ekler:
- **Mesafe:** yalnız `camera.posture: standing` ve görüntünün dikey görüş açısı (`FOV_v`, kişinin dik göründüğü yönde; `SoloCapture` verir) biliniyorsa. `h` = görünür baş noktalarının (`nose`, gözler, kulaklar) en üstü ile görünür ayak bileklerinin en altı arasındaki dikey fark (görüntü yüksekliği oranı). Bu aralığın gerçek boyu `0,90 × boy` kabul edilir (göz–ayak bileği; boy profilde yoksa 1,70 m). `d = 0,90·boy / (2·tan(FOV_v/2)·h)`. Örnek başına: `d < 2,0 m` → `setup.hint.step_back`, `d > 3,0 m` → `setup.hint.move_closer`; baş ya da bilek görünmüyorsa mesafe hesaplanmaz. Mesafe hesaplanabildiğinde ref 08'in "kutu ≥ %45" kuralı **uygulanmaz**: dikey ön kamerada (~70° görüş) 3 m'deki kişi görüntünün yalnız ~%36'sını kaplar ve iki kural çelişir. Mesafe hesaplanamıyorsa (`horizontal` duruş, görüş açısı yok) %45 kuralı geçerlidir.
- **Telefon eğimi:** uygulama cihazın dikeyden sapmasını (derece, CoreMotion) verir; > 10° ise `setup.hint.phone_upright`. Son değere bakılır, örnek oranına girmez; kurulumu hazır saydırmaz. Açı, yerçekimi ile telefonun ona en yakın kenar yönü arasındadır: dik ve yan duran telefon 0°, yana ya da geriye yatan telefon yatıklığı kadar, masada düz duran 90°. Sensör yoksa kontrol yapılmaz.
- **Telefonu çevir:** `camera.posture: horizontal` ve `imageAspect < 1` (dikey görüntü) ise `setup.hint.rotate_phone` (ref 08 "Telefonu çevir"); kurulumu hazır saydırmaz.
- **Birden çok şablon (refleks modu, seviyenin `accept` şablonları):** gereken landmark'lar `minVisibleLandmarks` birleşimi, kabul edilen görünümler kesişimi, `minVisibility` en büyüğü; `activeFaults` şablon başına. Kesişim boşsa kurulum hazır olmaz (görünüm ipucu `adjust_angle`).
- **İpucu sırası:** `rotate_phone`, `phone_upright`, `multiple_people`, `show_full_body`, `step_back`, `move_closer`, ardından görünüm ipuçları (`turn_side`, `face_camera`, `adjust_angle`). Hazır değilse en az bir ipucu vardır; hazırsa ipucu yoktur.

## T) Teknik ve kondisyon seti
| # | Ekran | İçerik |
|---|---|---|
| T1 | Hazır / geri sayım | Hareket adı, `howTo`, gösterim animasyonu (varsa, 04 "Gösterim animasyonu"; küçük panelde döngüyle), set x/toplam; dambıl hareketinde "Tek dambıl: 8 kg" adımlayıcısı (son yazılan değerle açılır, 0 = yazma; 11 `MoveLoad`); hazır duruşla ya da "Başla" ile sesli 3-2-1 |
| T2 | Aktif set | Sol üstte küçük yazıyla hareket adı ve set, sağ üstte sayaç. Altta üç büyük düğme (64 pt): ses, duraklat, bitir; "bitir" sorar: "Seti bitir" / "Antrenmanı bitir". İskelet düğmesi kurulumda, hazırlıkta ve duraklatmadadır. Bunun dışında ref 08 A5 ile aynı yerleşim ve kurallar: kamera + iskelet (kapatılabilir), büyük sayaç (x / hedef, ekran yüksekliğinin ≥ %25'i), uyarı bandı, form hatasında eklem vurgusu, güvenlik duraklatmasında kırmızı kutu ve çerçeve. **Eskiv hedef dairesi, oklar ve balonlar** ref 08'deki gibi; eğilme çizgisi (`duck`, `bob_weave_*`) `ayak bileği ortası.y − headTarget.height · omuz genişliği` yüksekliğindedir (`heightOverShoulders2d`, 04); `bob_weave_*` için balon kesikli çizginin altında yana kayık; `lean_back` (yandan) için başın arkasında dikey kesikli çizgi ve balon. **Kondisyon şablonlarında hedef çizgisi** (`overlay.targetLine`, 04): ulaşılacak derinlikte yatay kesikli çizgi; "git"te sarı ve hareketli noktadan çizgiye ok, eşik geçilince yeşil. İskelet kapalıyken de çizilir. **Tutuş setinde** (`hold`, 06 "Tutuş seti", 2026-12-20) büyük sayaç tutulan süredir (`sn / hedef sn`, aynı boyut kuralı). Altında durum: "Pozisyonu al" (tutuş yok) ya da "Tut" (tutuşta, vurgu rengi). Hedef çizgisi yoktur. Düğmeler: ses, duraklat, seti bitir |
| T3 | Dinlenme | Geri sayım, set özeti (ref 05), sonraki set/hareket, "Hazırım" |

## R) Refleks seti
| # | Ekran | İçerik |
|---|---|---|
| R1 | Hazırlık | "Gard al, ortaya gel"; tüm aday tepkilerin hazır olduğu gösterilir (başın etrafında nötr daire: beyaz, kesikli; yön, ok, balon ya da hedef göstermez, yarıçapı omuz genişliğinin yarısı; hazırlıkta, geri sayımda ve "ortaya gel" beklenirken çizilir, tepkiler hazır sayılınca kalkar). Seviye, işaret sayısı. Bluetooth çıkışta "tepki süresi yaklaşık" notu (`screen` kanalında gösterilmez) |
| R2 | Aktif | Kamera + iskelet. İşaret anında ekranın ortasında **saldırının adı** büyük yazıyla 600 ms (ses asıl kanal; yazı yalnız destek, RT ölçümü sese göredir). İşaret kanalına göre (05 "İşaret kanalı"): `voice` kanalında ad gösterilmez; `screen` kanalında ad, tüm ekranı kaplayan sarı zeminde siyah yazılır (ekran işareti). Kombinasyonda görünme süresi `comboGap − 150` ms'ye kısalır. Tepki sonrası sonuç ikonu (✓ / ✗ / ⏱ kaçırıldı / ⚡ erken) + RT ms, 1 sn. Sağ üstte işaret sayacı (12/20). Form hatası olan doğru tepkide küçük uyarı bandı. Hedef balonları **yoktur** (yönü kullanıcı seçer; balon cevabı söylemiş olur) |
| R3 | Set özeti | `screen` kanalında "Ekran işareti" etiketi; isabet %, medyan ve p90 RT, saldırı bazında satırlar (isabet, medyan RT), tercih edilen tepki oranı, aldatma başarısı, en sık form hatası; seviye önerisi (05) |
| R4 | Raunt (v1.0) | R2 + üstte raunt saati ve raunt numarası; dinlenmede raunt özeti (isabet, RT, gard %, aktivite) |

## Y) Antrenman sonu
| # | Ekran | İçerik |
|---|---|---|
| Y1 | Özet | Süre, bloklar, tekrar/isabet, medyan RT (varsa), dinç ve yorgun refleks karşılaştırması (varsa, 06 "Dinç ve yorgun karşılaştırması"), "≈ kcal (tahmin)" ve yöntemi, "Sağlık'a kaydedildi" (izin varsa ve antrenman Sağlık'a yazıldıysa), 30 günlük video başlamışsa "Fotoğraf ekle" (15), "Bitir" |

## G) İlerleme sekmesi
| # | Ekran | İçerik |
|---|---|---|
| G1 | Genel | Üstte son refleks setinin medyan RT'si büyük rakamla; altında önceki 7 haftanın haftalık medyanlarının aralığı (aynı seviye ve aynı kanal, en az iki hafta varsa) cümleyle, yargısız. RT eğilimi (son 8 hafta, seviye bazında; ekran kanalının RT'si ayrı, kesikli seridir, 05 "İşaret kanalı"); son setin seviyesi vurgulu, önceki aralığı soluk renkli bant. Refleks kaydı yoksa bu bölüm yoktur. Sonra bu haftanın antrenman sayısı ve 8 haftalık sütunlar (antrenman başına bir parça), isabet oranı (Swift Charts) |
| G2 | Geçmiş | Antrenman listesi → detay (bloklar, setler, denemeler, hatalar); silme (08 Sağlık sorusuyla) |
| G3 | Eskiv detayı | Şablon bazında temiz tekrar oranı, en sık hatalar (son 30 gün) |
| G4 | 30 günlük video (15) | İlerleme sekmesindeki "30 günlük değişim" satırından açılır: kaçıncı gün, fotoğraf ızgarası (dokununca tarih ve silme), "Fotoğraf ekle", kalori ve yüz seçenekleri, "Video oluştur" (iki fotoğraftan azsa pasif). Oluşan video önizlemede oynar, altında "Paylaş" |

## P) Postür (v1.0)
| # | Ekran | İçerik |
|---|---|---|
| P1 | Hazırlık | Kart düzeni: önden ve yandan vücut çizimi (07) ve üç adımın özeti (önden, bir kez daha, yandan), kıyafet, saç, ayakkabı ve telefon onayları (dokununca işaretlenen satırlar), telefon eğimi göstergesi. Vücut çizimi seçilmemişse "Vücut çizimi" kartı (Kadın / Erkek; seçmek zorunlu değil). "Başla" altta sabittir |
| P2 | Ölçüm | Önden → yandan; üstte adım göstergesi (1/3, 2/3, 3/3) ve yönerge, altta ilerleme halkası ve tek satır kalite ipucu (07) |
| P0 | Giriş (T8.7) | İlerleme sekmesinde "Duruş gözlemi" kartı: son ölçümün tarihi ve belirgin farkların sayısı, yoksa "2 dakikalık duruş gözlemi" + "Başla". Kart grafiklerin altındadır ve P1'i açar; "Geçmiş ölçümler" bağlantısı sonuçların tarih listesini ayrı sayfada açar |
| P3 | Sonuç | "Önden" ve "Yandan" kartlarında ölçü başına bant + kısa metin; üstte önden ve yandan vücut çizimi, ölçü çizgileriyle (07; fotoğraf yok); "Programına eklediklerimiz"; sağlık uyarısı; "Ayrıntılar" (sayılar) |

## A) Ayarlar
Dil, tema, gard yönü, vücut çizimi (kadın/erkek, 07), seviye/hedef, kilo/boy, kamera (ön/arka), form uyarısı sesi ve sonuç tonları, işaret kanalı (ses ve ekran / yalnız ses / yalnız ekran; işaret kapatılamaz; arka kamerada "yalnız ekran" seçilemez, 05 "İşaret kanalı"), teknik tempo (yavaş/normal), Apple Sağlık (durum + sistem ayarlarına git), verilerimi dışa aktar, tüm verilerimi sil, satın alımları geri yükle (v1.0), gizlilik politikası, kullanım koşulları, tıbbi uyarı, sürüm. Beta: **Geliştirici** bölümü (tanı paneli, kayıt modu ve mod açıkken onun içinde Hareket Stüdyosu, sahte kamera — Debug).

## X) Kayıt modu (yalnız Beta, 09)
| # | Ekran | İçerik |
|---|---|---|
| X1 | Kayıtlar | Liste (tarih, katılımcı kodu, şablon/mod, süre, not sayısı), boş alan göstergesi, toplu sil |
| X2 | Katılımcılar | Kod listesi, rıza durumu ve sürümü, "Rızayı geri çek" |
| X3 | Rıza | Aydınlatma metni, 18+ kutusu, kabul (katılımcının kendisi işaretler) |
| X4 | Kayıt | Normal antrenman ekranı + kırmızı KAYIT bandı ve çerçeve, süre, "Durdur" |
| X5 | Oynatma | Video + çizim katmanı, zaman çizelgesi ve olay işaretleri, kare kare kontrol, hız, not ekle/düzenle (metin + etiket) |
| X6 | Yeniden oynat | Parametre/sürüm seçimi, değer taraması, sonuç tablosu ve eski/yeni olay şeritleri |
| X7 | Dışa aktar | Seçili kayıtlar → landmark JSON (video yok), paylaşım sayfası |
| X8 | Hareket Stüdyosu | Taslak listesi (ad, açı, kayıt ve işaretli deneme sayısı, taslak var/yok); "Yeni hareket": ad, açı, duruş (09 "Hareket Stüdyosu") |
| X9 | Taslak | Kayıtları (X5'e gider), "Kaydet" (katılımcı seçimi, X4), "Taslak oluştur" ve sonucu (seçilen metrik, ilk üç aday ve puanı, sayım doğruluğu, uyarılar), gösterim (taslak varsa: döngülü önizleme, "Gösterim çıkar" / "Düzenle" (X10), taslağın gösterimi sayıp saymadığı), "Dene", "Paylaş", "Sil" |
| X10 | Poz düzenleyici | Büyük çöp adam (seçili kare, ilk kare soluk), sürüklenebilir eklemler, zaman çubuğu, oynat/duraklat, yayılım seçimi (bu kare / yakın kareler / tüm döngü), hız, geri al, "Kayıttan yeniden çıkar", sayım durumu, "Kaydet" (09 "Gösterim") |

## E) Hata durumları
| # | Durum | İçerik |
|---|---|---|
| E1 | Kamera izni yok | Neden gerektiği + "Ayarlar'ı aç"; kamerasız antrenman yok (yalnız rehberli mobilite önerilir) |
| E2 | Kişi görünmüyor / birden fazla kişi / bölge görünmüyor | ref 08 A5 takip kaybı metinleri ve çizimi |
| E3 | Cihaz yetersiz | Spike'taki alt sınırın altında: "Bu cihazda kamera takibi yeterince hızlı değil". Alt sınır 02'deki 24 FPS'tir (spike cihaz listesini kesinleştirene kadar ölçülür): kamera açıldıktan 2 sn sonra başlayan 5 sn'de işlenen ortalama kare hızı bunun altındaysa. Karelerde 1 sn'den uzun ara ölçümü baştan başlatır; termal yavaşlatmadan (E4) sonra ölçülmez. Set sürerken gösterilmez, set bitince gösterilir; seans `ABORTED` kapanır |
| E4 | Termal | Kademeli çalışmada kullanıcıya bir şey gösterilmez; ciddi ısınmada (`critical`) "Telefon çok ısındı, kısa bir mola" ve seans `PAUSED` |
| E6 | Yarım kalan antrenman (06 E4) | Açılışta uyarı: "Yarım kalan antrenman", antrenmanın adı; "Antrenmana devam et" (seans duraklatılmış açılır, "Devam" ile sürer) / "Bitir" |
| E5 | Depolama dolu | Kayıt yazılamazsa: "Antrenman kaydedilemedi, telefonunda yer aç" (antrenman kesilmez). Uyarı bandı seansta bir kez, 6 sn görünür; form uyarısı onu silmez. Sonraki kayıt başarılı olursa eksikler de yazılır; son kayıt yazılamadıysa aynı yazı Y1'de durur |

## Yönlendirme ve yerleşim
| Ekran | Telefon yatay (önerilen) | Telefon dikey |
|---|---|---|
| S1, T2, R2, X4 | Kamera tam ekran (`contain`, kırpma yok, ref 08); panel sağda yarı saydam | Kamera tam ekran; ipucu üstte, panel altta |
| Diğer | Dikey öncelikli; yatayda tek sütun ortalanmış | Tek sütun |
- **Sayaç ve saldırı adının boyutu (T3.5, 2026-11-25):** ikisi de sistem yazı tipinin sıkışık (`compressed`) genişliğiyle, kalın yazılır. Oranın paydası ekranın tam yüksekliğidir (güvenli alan dahil). Ölçü satır yüksekliğidir: sayaçta ≥ %25, saldırı adında ≥ %20 (AC-12.2).
  - Sayaçta x bu boyutta yazılır; "/hedef" her ekranda altında daha küçük durur (2026-12-25: tek bakışta yalnız sayı okunur).
  - Saldırı adı tek satıra sığmazsa sözcük sınırından en çok iki satıra bölünür.
  - Kullanılabilir genişlik, ekran genişliğinden iki yandaki güvenli alan (yatayda 62 pt) ve 24 pt kenar boşlukları düşülerek bulunur.
  - Testler 375×667 (en küçük, iPhone SE) ve 440×956 (en büyük) ekranlarda, iki yönde ölçer: hedef 30'a kadar her sayaç değeri ve TR/EN her saldırı metni (AC-12.1, AC-12.2). Ekranlar `SNAPSHOT_DIR` verilirse PNG olarak da yazılır; bu görüntüler insan gözüyle bakmak içindir.
- Kurulumda dikey tutulan telefona "Önden eskiv için telefonu yan çevir" önerilir (zorunlu değil).

## Kabul kriterleri
- AC-12.1: T2 ve R2, en küçük desteklenen iPhone ekranında ve en büyük ekranda, yatay ve dikey, taşmasız (snapshot testleri).
- AC-12.2: T2 sayacı ekran yüksekliğinin ≥ %25'i; R2 saldırı adı ≥ %20'si.
- AC-12.3: Bir hazır antrenman, seans başındaki tek alan onayı dokunuşu (S2) dışında ekrana dokunmadan (kurulum + otomatik başlama + sesli geçişler) tamamlanabilir (UI testi, sahte kamera).
- AC-12.4: S2 alan onayı seans başına bir kez, ilk bloktan (ısınma dahil) önce istenir ve onaysız hiçbir blok başlamaz.
- AC-12.5: TR/EN, koyu/açık tema geçişi tüm ekranlarda çalışır; String Catalog'da eksik çeviri yok (test).
- AC-12.6: VoiceOver ile O1–O7, O9 (MVP), O8 (v1.0) ve A tamamlanabilir.
- AC-12.7: R2'de hedef balonu çizilmez; T2'de eskiv şablonlarında çizilir; `overlay.targetLine` taşıyan kondisyon şablonlarında hedef çizgisi çizilir.
- AC-12.10: (T8.4) Tutuş setinde sayaç `sn / hedef sn` biçimindedir ve durum metinleri (`training.hold.get_ready`, `training.hold.holding`, `hold.started`, `hold.broken`) TR ve EN String Catalog'dadır (test).
- AC-12.11: (06 Bölüm 5, 07) H6, H7, H8 ve P0–P3 metinleri TR ve EN String Catalog'dadır ve yasaklı ifade testinden geçer; H5'in seçim kipinde seçilen hareketler oluşturucuya sırasıyla eklenir (test).
- AC-12.12: (T8.33, T8.35) Pembe yüzeydeki yazı, pembe yazı, soluk yazı, uyarı ve başarı yazısı, zemin ve kart üstünde, koyu ve açık temada en az 4,5:1 kontrast taşır (uygulama testi).
- AC-12.13: (T8.33) H1'de bugünün antrenmanı ve refleks "Diğer antrenmanlar"da tekrarlanmaz, her hazır antrenman H1'de tam bir kez başlatılabilir; şeritte blok sayısı kadar parça vardır; her hazır antrenmanın ve hareketin figürü vardır (uygulama testi).
- AC-12.14: (T8.33) G1'deki önceki aralık yalnız aynı seviye ve aynı işaret kanalından, bu hafta hariç hesaplanır; iki haftadan az veri varsa gösterilmez (uygulama testi).
- AC-12.15: (T8.34) Temanın bütün renkleri arka plandaki bir iş parçacığından da çözülebilir: SwiftUI animasyon sürerken rengi ana iş parçacığının dışında sorar (uygulama testi).
- AC-12.16: (T8.39) Rehberli hareket adımında ekranda adım metni ve "Bu hareket sayılmıyor" görünür; dinlenme ve soğuma adımında bu yazı yoktur (uygulama testi, TR ve EN).
- AC-12.17: (PR-03) Telefon 10°'den fazla yatıkken S1 hazır olmaz ve "Telefonu dik koy" görünür; düzelince kurulum tamamlanır. R1'de nötr daire vardır, işaret beklenirken ve R2'de yoktur (uygulama testi, sahte kamera).
- AC-12.18: (PR-03) Kare hızı alt sınırın altındaysa E3 gösterilir ve set ortasında kesilmez. Kayıt yazılamayınca antrenman sürer ve E5 görünür; yer açılınca eksik kayıtlar yazılır (uygulama testi).
- AC-12.19: (PR-03) "Sağlık'a kaydedildi" yalnız antrenman Sağlık'a yazıldıysa Y1'de görünür (uygulama testi, TR ve EN).
- AC-12.9: H5'te her şablon tam bir kez listelenir ve tam bir gruba aittir; grup ve görünüm süzgeçleri ile arama (TR ve EN adlarında, büyük/küçük harf ve Türkçe harf duyarsız) doğru alt kümeyi verir; `trial` şablonları "ölçüm denemede" etiketi taşır (uygulama testi).
- AC-12.8: H5'in grup düğmelerinin kapsadığı şablonların toplamı bütün şablonların sayısıdır; her şablon tam bir gruptadır, boş grup gösterilmez; sıra Eskiv, Vuruş ve blok, Bacak, İtme, Çekiş, Çekirdek, Kardiyo'dur. Kondisyon grupları 04 tablosuna uyar (uygulama testi). Kart metinleri yasaklı ifade testinden geçer.

## Açık sorular
1. Arka kamera öntanımlı olmalı mı? Daha geniş görüş ve daha iyi kalite, ama kullanıcı ekranı göremez (ses yeterli olabilir).
2. ~~R2'de saldırı adının ekranda gösterilmesi bazı kullanıcılar için görsel ipucu olup sesi gereksiz kılar mı? Yalnız ses modu (ekran yazısı kapalı) seçeneği gerekli mi?~~ **Karar (2026-12-05):** işaret kanalı ayarı: ses ve ekran (öntanımlı), yalnız ses, yalnız ekran (05 "İşaret kanalı").
3. İlerleme ekranında RT eğilimi seviye değişince karşılaştırılamaz; seviye başına ayrı çizgi mi, normalize bir skor mu?
