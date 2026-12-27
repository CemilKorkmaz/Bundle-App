# Bundle Galeri — tek uygulamada 37 gerçek şablon

Bu proje, 37 bağımsız APK'yı başlatan bir launcher veya ekran görüntüsü galerisi değildir. Orijinal Flutter kaynakları ayrı Dart paketleri olarak **aynı APK içine derlenir**. Katalogdaki her kart, ilgili projenin gerçek `main()` fonksiyonuna bağlıdır.

## Kullanım

1. Galeride bir şablon seçin; arama ve kategori filtrelerini kullanabilirsiniz.
2. Şablonun kendi ekranlarını ve navigasyonunu gezin.
3. Sağ alttaki **Galeriye dön** düğmesiyle başka bir şablona geçin.
4. Beğendiğiniz şablonları favorilere ekleyin.

Uygulama kurmak veya APK indirmek için ek izin istenmez. Tüm şablon kaynakları ve yerel görseller APK'nın içindedir. Ağ görselleri, haritalar, hesap/ödeme ve diğer gerçek servis özellikleri kendi API yapılandırmalarını gerektirebilir. Harita anahtarı verilmediğinde harita servisinin gerçek döşemeleri kullanılamaz; şablon seçimi servis hesabı kurulmasına bağlı değildir.

## İzolasyon

- 37 özgün paket adı `bundle_template_00` … `bundle_template_36` olarak ayrılır. Aynı adlı sınıflar birbirinin yerine geçmez.
- Görseller ve fontlar `packages/<paket>/...` yollarıyla ayrılır.
- SharedPreferences anahtarları her şablon için farklı önek kullanır; `clear()` yalnızca kendi şablonunu temizler. Varsayılan GetStorage kutuları da ayrı adlandırılır.
- Önceki navigasyon ağacı kapatılır ve GetX kayıtları sıfırlanır.
- Geciken başlangıç callback'leri kimlik ve başlatma numarasıyla doğrulanır.
- Orijinal `exit(0)` / `SystemNavigator.pop()` çağrıları tüm uygulamayı öldürmek yerine galeriye döner.
- FlutterFlow şablonlarında tekrar açılışı bozan singleton-provider yaşam döngüsü uyarlanır.
- Workout şablonunun özel Android saat dilimi kanalı ve bildirim görseli ortak Android host'a taşınır.

`integration-manifest.json`, her galeri kaydının orijinal ZIP/proje kimliğini gösterir. `lib/generated_catalog.dart` gerçek giriş noktalarının listesidir. Üretilmiş paket kaynakları `.cache/gallery-packages/` altındadır; büyük görseller Git geçmişine tekrar eklenmez.

## Yeniden üretim

Flutter 3.35.1, JDK 17, Python 3.11+, Android SDK ve internet erişimi gerekir:

```bash
pip install 'PyYAML>=6,<7'
flutter create --no-pub --platforms=android --org com.cemil.bundle --project-name bundle_gallery gallery
python tools/assemble_gallery.py --android
python tools/build_gallery.py
```

Çıktı: `gallery/Bundle-Template-Gallery.apk`.

Android host minimum Android 8.0 kullanır. Ortak bağımlılık çözümünde eski şablon API'leri uyarlanır; GetWidget düzeltmesi lisansı korunan yerel vendor kopyasında uygulanır. Android WebView sürümleri ve konum platform arayüzü, kullanılan Flutter SDK ile uyumlu tutulur.

## Testler ve sınırlar

```bash
python -m unittest discover -s tools -p 'test_*.py'
cd gallery
flutter test test/gallery_test.dart
```

Testler 37 gerçek giriş noktasını, galeri aramasını ve şablonlar arası tercih verisi ayrımını kontrol eder. Kaynak/asset çakışmalarını gidermek bütün şablonların her iş akışının cihazda doğrulandığı anlamına gelmez. Gerçek ödeme veya gerçek hesap bilgileriyle test yapmadan önce ilgili sağlayıcıların sandbox ve güvenlik yapılandırmaları ayrıca tamamlanmalıdır.

GitHub Actions iş akışı: **Single APK Template Gallery**. Testler ve tek APK derlemesi başarılı olmadan yeni galeri APK'sı yayımlanmaz. Önceki 37 ayrı APK arşivi bu uygulamanın indirme bağlantısı değildir.
