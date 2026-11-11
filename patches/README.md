# Uygulama bazında kaynak düzeltmeleri

Bu klasörde 37 proje için orijinal ZIP kaynaklarına göre üretilmiş, okunabilir `.patch` dosyaları bulunur. Bunlar `tools/android.py prepare` işleminin Dart/Android/pubspec kaynaklarına uyguladığı değişiklikleri gösterir. 37 patch'in tamamı, orijinal arşivlerden çıkarılan metin dosyaları üzerinde `git apply --check --ignore-space-change` ile doğrulandı.

Hazırlama aracını kullanıyorsanız patch'leri ayrıca uygulamayın; düzeltmeler zaten uygulanır. Manuel kullanımda, **henüz düzeltilmemiş** proje kökünü seçerek örneğin:

```bash
git apply --ignore-space-change --directory=orijinal-proje-klasoru patches/vtv_20_8.patch
```

GetWidget'ın Flutter 3.35 AppBarTheme uyumluluk düzeltmesi, Pub bağımlılıkları çözüldükten sonra uygulamaya özel `vendor/getwidget` kopyasında yapılır; üçüncü taraf paketin kendisi orijinal ZIP'te bulunmadığından bu patch dosyalarının parçası değildir. `tools/android.py build` bu ek adımı otomatik uygular.

APK üretimi ve cihaz üzerinde işlevsel test ayrı süreçlerdir. Bu kaynak değişiklikleri tek başına bütün işlevlerin çalıştığı garantisi değildir.
