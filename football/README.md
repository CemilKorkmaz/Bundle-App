# Futbol Takip v1.2 — çevrimdışı, kurgusal arayüz demosu

Bu sürüm **gerçek maç takip hizmeti değildir**. Takımlar, ligler, oyuncular,
skorlar ve istatistikler bu proje için üretilmiş kurgusal örneklerdir. Gerçek
organizasyonlarla ilişki veya kimlik iddiası yoktur; benzerlik tesadüfidir.

## Temizlik kapsamı

- ESPN entegrasyonu, Transfermarkt-türevli arşiv ve bunları indiren araçlar kaldırıldı.
- Dış takım logoları, oyuncu portreleri, font indirme ve HTTP istemcisi yoktur.
- Car Rental'dan kopyalanmış tema/kart dosyaları kaldırıldı. Yeni arayüz özgün
  olarak yeniden yazıldı; eski şablonun yayın hakkı varmış gibi davranılmıyor.
- İlk açılışta `football.cache.*` ve gerçek olayları içeren eski
  `football.favorites` temizlenir. Tema tercihi ve yeni demo favorileri korunur.
- Yayın APK'sında INTERNET izni olmadığı binary üzerinde doğrulanır.
- Hesap, reklam, analitik, uzaktan bildirim ve dış veri servisi yoktur.
- Maçlar, lig filtreleri, favoriler, koyu mod, lig/takım/oyuncu sayfaları yalnızca
  örnek içerikle çalışır. Gerçek oyuncu piyasa değeri özelliği kapalıdır.
- Önceki 37 şablonlu galeri ve orijinal ZIP dosyaları ayrı çalışmadır, değişmedi.
  Bu sürümün teknik denetimi o dosyalar için hak doğrulaması anlamına gelmez.

## Hak ve bağımlılık sınırları

Bu bir hukuki uygunluk belgesi veya **sıfır hukuki risk garantisi değildir**.
Ücretsiz ve erişilebilir olmak lisans yerine geçmez. Gerçek veriye dönüş için
mobil gösterim, ticari kullanım, depolama, yeniden dağıtım, görsel hakları ve
abonelik sonlandırma şartları belgelendirilmeden yeni kaynak bağlanmamalıdır.

Runtime bağımlılıkları Flutter/Material bileşenleri, flutter_localizations ve
shared_preferences'tır; kendi açık kaynak lisansları geçerlidir. Bu lisanslar
üçüncü taraf futbol verisi veya marka kullanım hakkı vermez. Flutter'ın derleme
araçlarının ürettiği `NOTICES` lisans envanteri APK içinde korunur.

## Derleme ve kontroller

Flutter 3.35.1 / JDK17 / Android SDK / Python + Pillow:

```sh
flutter create --no-pub --platforms=android --org com.cemil --project-name futbol_takip football
rm -f football/test/widget_test.dart
python tools/configure_football.py
python tools/check_football_feed.py
python tools/build_football.py
```

Actions ayrıca emülatörde çevrimdışı takım/oyuncu geçişi ve tema kaydını test eder.
APK test imzalıdır; mağaza yayını için ayrı imzalama ve yayın değerlendirmesi gerekir.
Eski test sürümü üzerine kurulum imza nedeniyle mümkün değilse kaldırma yerel
ayarları siler. Tarih denetimleri yalnızca arayüz örneğidir, gerçek fikstür değildir.
