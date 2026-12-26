# 15 — 30 Günlük Fotoğraf Videosu

Kullanıcı kendi ilerlemesini kendisiyle kıyaslar: Gün 1'den bugüne fotoğraflarından kısa, dikey bir video oluşturur ve isterse paylaşır. Rakip, sıralama, puan ve ödül yoktur (karar: kullanıcı, 2026-12-26).

## Kurallar
- **Fotoğrafı kullanıcı seçer.** Sistem fotoğraf seçicisi kullanılır; uygulama fotoğraf kitaplığına erişim istemez, yalnız seçileni görür. Antrenman kamerasının görüntüsü buraya **asla** girmez (00 kural 1 değişmez).
- **Kopya:** seçilenin en çok 2160 piksellik JPEG kopyası uygulamanın kendi klasöründe (`Application Support/Photos`) saklanır. Konum ve öteki üst veriler kopyaya geçmez. Dosyalar `NSFileProtectionComplete` ile korunur ve telefon yedeğine **girmez** (asılları kullanıcının galerisindedir).
- **Dışarı çıkış:** yalnız kullanıcının oluşturduğu video, yalnız kullanıcının açtığı paylaşım sayfasından çıkar. JSON dışa aktarma (10) fotoğraf içermez.
- **Silme:** tek tek ya da hepsi birden silinir; "Tüm verilerimi sil" fotoğrafları ve geçici videoyu da siler. Geçici video önizleme kapanınca silinir.
- **Yorum yok:** uygulama vücut hakkında hiçbir şey söylemez (zayıflama, kas, görünüm). Yalnız gün, antrenman sayısı, kalori tahmini, tekrar ve tepki süresi yazar. 07 yasaklı ifade listesi geçerlidir.

## Gün sayımı
- Gün 1, en eski fotoğrafın takvim günüdür. Bir fotoğrafın günü = ilk günden bu yana geçen takvim günü + 1.
- Fotoğrafın tarihi, dosyasındaki çekim tarihidir; yoksa ya da gelecekteyse eklendiği andır. Kullanıcı tarihi değiştirebilir.
- Hedef 30 gündür. Her gün fotoğraf gerekmez, gün atlanması bir şey bozmaz ve uyarılmaz. 30. günden sonra da eklenebilir.

## Video
- 1080 × 1920, 30 kare/sn, H.264, sessiz, en çok 15 sn. En az iki fotoğraf gerekir.
- **Seçim:** 30'dan çok fotoğraf varsa ilk ve son korunarak eşit aralıklı 30'u alınır. Fotoğraf başına süre 9 sn / sayı, 0,3–2 sn arasında; geçişler yumuşaktır. Sonra 3,5 sn kapanış.
- **Hizalama:** her fotoğrafta gövde (boyun ve kalça ortası) telefonda Vision ile bulunur; gövdeler aynı yere ve aynı boya getirilir. Ölçek, çerçeveyi dolduran ölçeğin 0,6–1,8 katıyla sınırlıdır. Gövde bulunamazsa fotoğraf ortalanıp çerçeveyi doldurur. Boş kalan kenarlar aynı fotoğrafın bulanık ve koyu hâliyle dolar.
- **Yazı:** fotoğrafın üstünde "GÜN 12", ince ilerleme çubuğu ve küçük ürün adı.
- **Kapanış:** ilk ve son fotoğraf yan yana, günleriyle; altında özet satırları.
- **Yüzü gizle** (isteğe bağlı, kapalı): bulunan bütün yüzler düz renkle örtülür. Yüz bulunamazsa baş eklemleri kullanılır; o da yoksa fotoğraf "yüz bulunamadı" sayılır ve önizlemede sayısı söylenir. Kullanıcı videoyu paylaşmadan önce her zaman izler.

## Özet satırları
İlk fotoğrafın gününden son fotoğrafın gününün sonuna kadar, yalnız biten (`done`) antrenmanlar:
- **Antrenman:** "30 günde 18 antrenman". Art arda gün (seri) sayılmaz. Antrenman yoksa satır yoktur.
- **Kalori:** kalorisi kayıtlı antrenmanların ortalaması, "tahmin" sözüyle; kullanıcı kapatabilir. Kayıt yoksa satır yoktur.
- **Tekrar:** eskiv olmayan bir harekette, dönemdeki ilk ve son antrenmanın en iyi setindeki geçerli tekrar. En çok artan hareket; artan yoksa satır yoktur.
- **Tepki süresi:** son sesli refleks antrenmanının seviyesinde, o seviyedeki ilk ve son antrenmanın medyanı; yalnız kısaldıysa yazılır. Ekran işareti karışmaz (05).

## Kabul kriterleri
- AC-15.1: Gün sayımı takvim gününe göredir (yaz saati geçişinde de); sıra eklenme sırasına değil tarihe göredir.
- AC-15.2: Saklanan kopyada konum bilgisi yoktur, uzun kenar ≤ 2160 pikseldir, klasör yedekten hariçtir. "Tüm verilerimi sil" klasörü boşaltır.
- AC-15.3: Özet, tanımdaki dönem ve kurallara uyar; kalorisiz kayıt ortalamaya sıfır olarak girmez.
- AC-15.4: Farklı boy ve konumdaki gövdeler hizalamadan sonra ±1 piksel aynı yerdedir; gövdesiz fotoğraf çerçeveyi doldurur.
- AC-15.5: Üretilen dosya 1080 × 1920'dir, süresi plana ±0,1 sn uyar ve 15 sn'yi geçmez; ses izi ve konum bilgisi yoktur.
- AC-15.6: Yüzü gizle açıkken bulunan yüz bölgesi örtülüdür (hem fotoğrafta hem bulanık zeminde); bulunamayan fotoğraf sayılır.
- AC-15.7: Biten antrenmanın kalori tahmini seans kaydına yazılır (08, 11).
