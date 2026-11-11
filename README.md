# Bundle-App — Android test APK'ları

35 ZIP içindeki **37 Flutter projesi** için gerçek Android derlemeleri GitHub Actions'ta tamamlandı ve **37/37 test APK'sı yayımlandı**.

## APK indirme

Uygulama bazında doğrudan bağlantılar: **[APKLER.md](APKLER.md)**. Dosya boyutları ve SHA-256 değerleri: `apk-manifest.json`.

**[37 uygulamanın tamamını tek ZIP olarak indir (~1,4 GB)](https://github.com/CemilKorkmaz/Bundle-App/releases/download/test-apks-42905985977/Bundle-App-37-test-APKs.zip)**

**[APK ve uygulama klasörlerini tek tek indir](https://github.com/CemilKorkmaz/Bundle-App/releases/tag/test-apks-42905985977)**

- `<uygulama>.apk`: telefona indirip yükleyebileceğiniz APK.
- `<uygulama>.zip`: uygulamanın kendi klasörü içinde APK, uygulanan kaynak düzeltmeleri listesi ve doğrulama logları.
- Yalnızca başarıyla derlenen APK'lar yayımlanır. Başarısız veya henüz bitmemiş bir derleme için sahte/boş APK oluşturulmaz.
- APK'lar release modunda, **test imzasıyla** paketlenir. Mağaza yayını için değildir. Daha önce farklı imzalı bir sürümü kurduysanız Android yeni APK'yı reddedebilir; önce eski test sürümünü kaldırmanız gerekebilir.
- APK üretimi, bütün ekranların ve sunucu gerektiren işlevlerin çalıştığının doğrulanması anlamına gelmez. Cihaz/emülatör testleri yapılmadı. Şablonlardaki örnek sayaç testleri gerçek arayüzlerle uyuşmayabilir; sonuçları ZIP içindeki `validation/` klasöründe korunur.

### APK'ları kaynak uygulama klasörlerine indirme

GitHub CLI (`gh`) kurulu ve GitHub erişimi olan kendi bilgisayarınızda:

```bash
python tools/android.py prepare
python tools/download_apks.py
```

Bu işlem APK'ları `apps/<uygulama>/<uygulama>.apk` konumuna indirir. Proje klasörü zaten varsa `prepare` üzerine yazmaz; yalnızca APK indirmek için ikinci komutu çalıştırın.

Bu geliştirme ortamının ağ kuralları GitHub'ın binary indirme alan adına erişime izin vermediği için APK'lar burada dosya olarak indirilemiyor. APK dosyaları yukarıdaki GitHub Release sayfasında tutuluyor; tarayıcınızdan doğrudan indirebilirsiniz. Büyük binary dosyalar Git geçmişine eklenmez.

## Yapılan düzeltmeler

`tools/android.py`, orijinal ZIP'leri değiştirmeden projeleri çıkarır ve düzeltmeleri kaynaklara uygular:

- Yanlış ve büyük/küçük harf uyuşmazlığı olan yerel Dart import yolları.
- Ana Android manifestindeki eksik internet izinleri.
- Flutter 3.35 `DialogThemeData`, `CardThemeData`, `TabBarThemeData` ve `BottomAppBarThemeData` API uyumluluğu.
- Güncel Android bağımlılıkları için compile SDK 36.
- Java desugaring ayarları, yetersiz Gradle belleği ve eski R8 seçeneği.
- Eklentilerin Java 11/17 hedeflerini bozan, bütün alt projelere zorla Kotlin 1.8 uygulayan ayarın kaldırılması.
- Birbirinin üzerine kurulan Grocery, Cairo ve Service Hub şablonları için ayrı uygulama kimlikleri.
- LearnVern video dosyasındaki `.MP4`/`.mp4` uyuşmazlığı.
- GetWidget 6'nın eski AppBarTheme tipinin, lisansı korunan uygulama içi vendor kopyasında düzeltilmesi.

Her projedeki başlangıç düzeltmeleri `applied-fixes.json` dosyasına yazılır. GetWidget uyumluluk düzeltmesi bağımlılıklar çözüldükten sonra `vendor/getwidget` içine uygulanır ve `pub-get-vendored.log` ile kaydedilir. Orijinal arşivler korunur.

## Tekrar derleme

Flutter 3.35.1, JDK 17 ve Android SDK bulunan, internet erişimli bir bilgisayarda:

```bash
python tools/android.py list
python tools/android.py build --app vtv_20_8
# Birden fazla proje:
python tools/android.py build --app vtv_20_8,pet_shop_20_8_25
```

Başarılı çıktı: `apps/<id>/<id>.apk`.
Aşama sonuçları ve loglar: `apps/<id>/validation/`.
Araç önceki APK'yı kaldırarak başarısız derlemenin eski bir çıktıyı yeniymiş gibi göstermesini önler. Analiz/test hataları raporda saklanır; APK paketlemesi ayrıca denenir.

GitHub Actions → **Android APKs** → **Run workflow** üzerinden de aynı çalışma dalında `app=all` veya virgülle ayrılmış proje kimlikleri seçilebilir. Mevcut indirme sayfasına eklemek için `release=test-apks-42905985977` kullanılır; boş bırakılırsa yeni bir test release'i oluşturulur.

## Araç testleri

```bash
python -m unittest discover -s tools -p 'test_*.py' -v
```

Yol güvenliği, import/tema/derleme ayarı düzeltmeleri, bağımsız paket kimlikleri, mevcut projelerin korunması ve başarısız derlemede eski APK'nın silinmesi kontrol edilir.
