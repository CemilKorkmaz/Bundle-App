# Futbol Takip

Car Rental şablonundan uyarlanmış, galeri uygulamasından **ayrı** Flutter uygulaması.
Paket: `com.cemil.futbol_takip`. Galeri, kaynak ZIP dosyaları ve eski Releases çıktıları korunur.

## Car Rental'dan neler kullanıldı?

- `lib/template/car_rental_theme.dart`: ZIP içindeki gerçek `flutter_flow_theme.dart` sınıfları, renk paleti ve tipografi; font indirme bağımlılığı offline-safe `TextStyle` ile değiştirildi.
- `lib/template/rental_card.dart`: `CarComponetWidget` kartının 12px köşesi, gölgesi, iç boşluğu ve dokunulabilir yapısı; `HomeWidget` açık kırmızı başlığı ve 24px alt köşeleri futbol ekranlarına uyarlandı.
- Araç kataloğu → maç listesi; marka filtreleri → ligler; araç detayı → maç merkezi; favoriler → kaydedilmiş maçlar. Araç kiralama ödeme/giriş akışları bu uygulamanın parçası değildir.

## İşlevler

- Genel günlük maç listesi, sekiz lig/organizasyon filtresi, tarih seçimi ve takım araması. Oynanan maçlarda dakika ve CANLI etiketi.
- ESPN'in sağladığı skorlar, maç durumu, saat ve stat bilgisi.
- Kalıcı favoriler, manuel sonuç yenileme; maç olayları, istatistik ve kadro (sağlayıcıda mevcutsa).
- Lig puan durumu, yatay kaydırılabilir tam tablo.
- Ön planda bugünün maçlarına 60 saniyelik yenileme; pull-to-refresh.
- Son 40 sorguya kadar disk önbelleği. Çevrimdışı veriler güncelleme tarihi ve uyarıyla gösterilir. Uydurma/demo skor yoktur.
- Favoriler eklenme anındaki maç bilgisini saklar; Favoriler ekranından aşağı çekerek yenilenir. Bildirim veya arka plan canlı takip yoktur.

## Veri kaynağı ve sınırlar

Anahtar gerektirmeyen, **resmi entegrasyon garantisi olmayan** ESPN herkese açık uç noktaları:

- `https://site.api.espn.com/apis/site/v2/sports/soccer/{league}/scoreboard?dates=YYYYMMDD`
- `https://site.api.espn.com/apis/v2/sports/soccer/{league}/standings`
- `https://site.api.espn.com/apis/site/v2/sports/soccer/{league}/summary?event={id}`

ESPN veya Maçkolik ile resmi bağlantı yoktur. Servis değişebilir, erişimi kısıtlayabilir veya eksik/gecikmeli veri sunabilir. Türkiye ligi kapsamı ve geçmiş/gelecek sezonlar garanti edilmez. Boş/eksik kadro ve istatistik açık durum mesajıyla gösterilir. Genel akış ESPN kapsamındaki maçları listeler; dünyadaki tüm amatör/profesyonel maçların eksiksizliği garanti edilmez. Saatler cihazın yerel saatine dönüştürülür. Yayın/üretim kullanımı öncesi veri lisanslama şartları ayrıca incelenmelidir.

## Derleme

Flutter 3.35.1, JDK17, Android SDK, Python/Pillow gerekir:

```sh
flutter create --no-pub --platforms=android --org com.cemil --project-name futbol_takip football
rm -f football/test/widget_test.dart
pip install Pillow
python tools/configure_football.py
python tools/check_football_feed.py
python tools/prepare_football_values.py
python tools/build_football.py
```

Çıktı: `football/Futbol-Takip.apk`. Android 6.0+; geliştirme/test imzalı release. Play Store üretim imzası değildir.

GitHub Actions: **Futbol Takip APK**. Gerçek sağlayıcı sözleşme kontrolü, Flutter analyze, birim/widget testleri ve APK derlemesi başarılı olmadan yayımlanmaz. Bunlar bütün akışların fiziksel cihazda test edildiği anlamına gelmez. Raporlar APK ile aynı sürümde yayımlanır.

## v1.1 değişiklikleri

- Açılışta ESPN `soccer/all/scoreboard` genel günlük akışı; canlı maçlar üstte, dakika ve CANLI etiketi kartta. Ayrı Canlı sekmesi kaldırıldı. Tüm ligler varsayılan; seçim maçları filtreler. Kapsam ESPN'in listelediği maçlarla sınırlıdır; dünyadaki her amatör maç garanti edilmez.
- Lig tablosunda takım satırına dokun → Oyuncular / Piyasa değerleri → oyuncu profili ve ESPN'den organizasyon bazlı sezon istatistikleri.
- Sağ üst güneş/ay düğmesi açık/koyu modu değiştirir; tercih diskte saklanır. Takım, oyuncu, detay ve tablo ekranları da temaya uyar.
- Piyasa değerleri: `dcaribou/transfermarkt-datasets` CC0-1.0 açık veri arşivi. Kaynağın yayını **6 Temmuz 2026** tarihinde durmuştur. Veriler canlı/güncel piyasa fiyatı veya transfer ücreti değildir. Arşiv tarihi uygulamanın ilgili ekranlarında açıkça belirtilir. Derleme sırasında indirilen `players.csv.gz` dosyasından yalnızca kimlik/ad/doğum tarihi/Euro tahmini alınır. Kaynak URL ve SHA-256 asset metadatasında tutulur. Oyuncu adının normalize edilmiş biçimi VE doğum tarihi tekil eşleşmeden değer atanmaz; eksik eşleşmeler “Değer bulunamadı” olur.
- Kadro/oyuncu istatistikleri ESPN'den açılışta çekilir; bağlantı kesilirse tarihli önbellek kullanılır.

Yeni hazırlık adımı: `python tools/prepare_football_values.py` (build öncesi). Kaynak: https://github.com/dcaribou/transfermarkt-datasets . Kaynak proje lisansı CC0-1.0 olsa da ticari yayından önce veri kullanım haklarını ayrıca değerlendirin.

### Test APK güncellemeleri

Yeni derlemeler için geliştirme imzası Actions önbelleğinde korunur. Önbellek kalıcı üretim anahtarı deposu değildir; silinir/sona ererse test imzası değişebilir. v1.0 önceki geçici runner anahtarıyla imzalanmıştır; v1.1 kurulumu için önce eski sürümü kaldırmak gerekebilir. Kaldırma yerel favorileri ve tercihleri siler. Üretim yayını için ayrı kalıcı, güvenli imzalama yapılandırılmalıdır.
