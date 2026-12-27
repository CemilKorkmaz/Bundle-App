#!/usr/bin/env python3
"""Integrate the 37 real Flutter template sources into one namespaced application."""
import json
import os
from pathlib import Path
import re
import shutil
import sys
import yaml

import android

ROOT = android.ROOT
PACKAGES = ROOT / '.cache/gallery-packages'
GALLERY = ROOT / 'gallery'
CATALOG = [
 ('Learn Management', 'Eğitim', 'Kurslar, dersler ve öğrenme paneli', 'school'),
 ('AI Assistant', 'Yaşam', 'Yapay zekâ sohbet arayüzü', 'auto_awesome'),
 ('Bag Store', 'Mağaza', 'Çanta mağazası ve alışveriş akışı', 'shopping_bag'),
 ('Bus Tracking', 'Hizmet', 'Otobüs, güzergâh ve bilet ekranları', 'directions_bus'),
 ('Grocery Delivery', 'Hizmet', 'Market siparişleri için kurye uygulaması', 'local_shipping'),
 ('Grocery Store', 'Mağaza', 'Market ürünleri, sepet ve siparişler', 'local_grocery_store'),
 ('Car Rental', 'Hizmet', 'Araç keşfetme ve kiralama ekranları', 'directions_car'),
 ('Dating', 'Yaşam', 'Profil keşfetme ve eşleşme arayüzü', 'favorite'),
 ('Doctor', 'Hizmet', 'Doktorlar, randevular ve sağlık ekranları', 'medical_services'),
 ('Recipe & Diet', 'Yaşam', 'Tarifler, beslenme ve diyet planları', 'restaurant'),
 ('Eco Shop', 'Mağaza', 'Sürdürülebilir ürünler ve mağaza', 'eco'),
 ('Cairo Delivery', 'Hizmet', 'Cairo mağazası için teslimat uygulaması', 'delivery_dining'),
 ('Cairo Shopping', 'Mağaza', 'Ürün keşfetme ve alışveriş ekranları', 'storefront'),
 ('Car Wash', 'Hizmet', 'Araç yıkama ve hizmet rezervasyonu', 'local_car_wash'),
 ('Crypto', 'Finans', 'Kripto varlıklar ve portföy ekranları', 'currency_bitcoin'),
 ('Parcel Delivery', 'Hizmet', 'Kargo gönderme ve takip arayüzü', 'inventory_2'),
 ('Pet Shop Classic', 'Mağaza', 'Evcil hayvan ürünleri mağazası', 'pets'),
 ('Salary Management', 'Finans', 'Maaş, bütçe ve ödeme yönetimi', 'account_balance_wallet'),
 ('Yoga & Workout', 'Yaşam', 'Yoga, egzersiz ve antrenman ekranları', 'self_improvement'),
 ('Bakery', 'Mağaza', 'Fırın ve pastane sipariş ekranları', 'bakery_dining'),
 ('LearnVern', 'Eğitim', 'Video eğitimleri ve sertifikalar', 'menu_book'),
 ('Furniture', 'Mağaza', 'Mobilya ürünleri ve dekorasyon', 'chair'),
 ('Game Store', 'Medya', 'Oyun keşfi, indirmeler ve profil', 'sports_esports'),
 ('Hair & Wig', 'Mağaza', 'Saç ve peruk ürünleri mağazası', 'content_cut'),
 ('Home Service', 'Hizmet', 'Ev hizmetleri ve rezervasyonlar', 'home_repair_service'),
 ('Investment', 'Finans', 'Yatırım, grafikler ve portföy', 'trending_up'),
 ('Jewellery', 'Mağaza', 'Takı koleksiyonları ve alışveriş', 'diamond'),
 ('Mood Tracker', 'Yaşam', 'Duygu günlüğü ve kişisel istatistikler', 'mood'),
 ('Music', 'Medya', 'Müzik, çalma listeleri ve oynatıcı', 'headphones'),
 ('NFT Marketplace', 'Finans', 'Dijital koleksiyon ve pazar yeri', 'collections'),
 ('Pet Shop Modern', 'Mağaza', 'Modern evcil hayvan mağazası', 'pets'),
 ('Plant Shop', 'Mağaza', 'Bitkiler, ürün detayları ve sepet', 'local_florist'),
 ('Podcast', 'Medya', 'Programlar, bölümler ve oynatıcı', 'podcasts'),
 ('Service Hub', 'Hizmet', 'Hizmet sağlayıcıları ve sipariş akışı', 'handyman'),
 ('Tailor', 'Hizmet', 'Terzi, ölçü profili ve siparişler', 'checkroom'),
 ('Truck Booking', 'Hizmet', 'Nakliye ve kamyon rezervasyonu', 'local_shipping'),
 ('Video & TV', 'Medya', 'Diziler, videolar ve izleme listeleri', 'live_tv'),
]


def version_key(value):
    return tuple(int(n) for n in re.findall(r'\d+', value))


def remove_dotted_options(text):
    """One template uses dotted_border 3; express its custom path with v2's API."""
    marker = 'options: CustomPathDottedBorderOptions('
    while marker in text:
        start = text.index(marker)
        opening = start + len(marker) - 1
        depth = 1
        i = opening + 1
        quote = None
        while i < len(text) and depth:
            char = text[i]
            if quote:
                if char == '\\':
                    i += 2
                    continue
                if char == quote:
                    quote = None
            elif text.startswith('//', i):
                newline = text.find('\n', i)
                i = len(text) if newline < 0 else newline
                continue
            elif text.startswith('/*', i):
                end = text.find('*/', i + 2)
                i = len(text) if end < 0 else end + 2
                continue
            elif char in "'\"":
                quote = char
            elif char == '(':
                depth += 1
            elif char == ')':
                depth -= 1
            i += 1
        if depth:
            raise ValueError('Unbalanced DottedBorder options')
        end = i
        while end < len(text) and text[end].isspace():
            end += 1
        if end < len(text) and text[end] == ',':
            end += 1
        text = text[:start] + text[opening + 1:i - 1] + text[end:]
    return text


def generate():
    apps = android.discover()
    if len(apps) != len(CATALOG):
        raise ValueError('Catalog must match all original templates')
    specs = []
    versions = {}
    direct = {}
    for app in apps:
        source = ROOT / 'apps' / app['id']
        if not source.exists():
            source = android.prepare(app)
        spec = yaml.safe_load((source / 'pubspec.yaml').read_text())
        lock = yaml.safe_load((source / 'pubspec.lock').read_text()) if (source / 'pubspec.lock').exists() else {}
        for key, value in spec.get('dependencies', {}).items():
            direct[key] = value
        # Generated apps pin platform interfaces directly. Their newest required
        # versions may only appear transitively in another template's lockfile.
        for key, package in lock.get('packages', {}).items():
            locked = package.get('version')
            if locked and (key not in versions or version_key(locked) > version_key(versions[key])):
                versions[key] = locked
        specs.append((app, source, spec))
    dependencies = {}
    for key, value in direct.items():
        dependencies[key] = value if isinstance(value, dict) else versions.get(key, value or 'any')
    # These represent genuine cross-template version conflicts. Migrate the one
    # v3 DottedBorder call rather than shipping incompatible widget constructors.
    dependencies.update({'flutter_html': '3.0.0', 'dotted_border': '2.1.0', 'go_router': '^15.0.0',
                         'syncfusion_flutter_gauges': '^30.2.6',
                         'syncfusion_flutter_core': '^30.2.6',
                         'fluttertoast': '^8.2.12', 'get': '^4.7.2',
                         'shared_preferences': '^2.5.3'})
    dependencies['bundle_runtime'] = {'path': 'runtime'}
    PACKAGES.mkdir(parents=True, exist_ok=True)
    records = []
    imports = []
    declarations = []
    for index, (app, source, spec) in enumerate(specs):
        name = f'bundle_template_{index:02d}'
        destination = PACKAGES / name
        if destination.exists():
            shutil.rmtree(destination)
        destination.mkdir()
        shutil.copytree(source / 'lib', destination / 'lib')
        asset_roots = {'assets'}
        flutter = spec.get('flutter', {})
        for asset in flutter.get('assets', []):
            asset = asset if isinstance(asset, str) else asset['path']
            asset_roots.add(Path(asset).parts[0])
        for font in flutter.get('fonts', []):
            for item in font['fonts']:
                asset_roots.add(Path(item['asset']).parts[0])
        for folder in asset_roots - {'lib'}:
            if (source / folder).is_dir():
                shutil.copytree(source / folder, destination / folder)
            elif (source / folder).is_file():
                shutil.copy2(source / folder, destination / folder)
        for filename in ('LICENSE', 'LICENSE.md', 'LICENSE.txt', 'NOTICE'):
            if (source / filename).is_file():
                shutil.copy2(source / filename, destination / filename)
        original_name = spec['name']
        families = [item['family'] for item in flutter.get('fonts', [])]
        for path in (destination / 'lib').rglob('*.dart'):
            text = path.read_text()
            text = text.replace('package:' + original_name + '/', 'package:' + name + '/')
            # FlutterFlow generated imports start at the original app's lib root.
            text = re.sub(r'''((?:import|export|part)\s+['"])/''', r'\1package:' + name + '/', text)
            # Asset strings (including dynamic path prefixes) belong to a package,
            # so identical filenames cannot replace another template's images.
            text = re.sub(r'''(['"])assets/''', r'\1packages/' + name + '/assets/', text)
            text = re.sub(r'''(['"])assets\1''', r'\1packages/' + name + r'/assets\1', text)
            for family in sorted(families, key=len, reverse=True):
                text = re.sub(r'''(['"])''' + re.escape(family) + r'''\1''', lambda m: m[1] + 'packages/' + name + '/' + family + m[1], text)
            # GoogleFonts takes a font name, not a Flutter package font key.
            text = re.sub(r'''(GoogleFonts\.getFont\(\s*['"])packages/''' + name + r'''/([^'"]+)(['"])''', r'\1\2\3', text)
            if re.search(r'\bSharedPreferences\b', text):
                text = text.replace('package:shared_preferences/shared_preferences.dart', 'package:bundle_runtime/preferences.dart')
                text = text.replace('SharedPreferences.getInstance()', f"BundlePreferences.forTemplate('{name}')")
                text = re.sub(r'\bSharedPreferences\b', 'BundlePreferences', text)
                if not re.search(r'^\s*part of\b', text, re.M):
                    text = "import 'package:bundle_runtime/preferences.dart';\n" + text
            if app['id'] in {'car_rent_mobile_app', 'mood_tracker_app_20_8'} and path.name == 'main.dart':
                # FlutterFlow's FFAppState is a singleton. A normal provider would
                # dispose it on gallery return and break the second visit.
                text = re.sub(r'ChangeNotifierProvider\(\s*create: \(context\) => appState,', 'ChangeNotifierProvider.value(\n    value: appState,', text)
                text = text.replace('class _MyAppState extends State<MyApp> {', 'class _MyAppState extends State<MyApp> {\n  @override\n  void dispose() { _router.dispose(); super.dispose(); }\n')
            text = text.replace('GetStorage()', f"GetStorage('{name}')")
            text = text.replace('GetStorage.init()', f"GetStorage.init('{name}')")
            text = remove_dotted_options(text)
            if app['id'] == 'flutter_pet_shop_20_8_25' and path.name == 'CountryCodePicker.dart':
                # The archive already ships its own compatible dialog. Use it
                # instead of an internal constructor from the newer dependency.
                text = text.replace("import 'package:country_code_picker/country_code_picker.dart';", "import 'package:country_code_picker/country_code_picker.dart' hide SelectionDialog;\nimport 'SelectionDialog.dart';")
            # Do not launch nested engines, external APKs or an Android installer.
            # The real template main() mounts its widget inside the gallery shell.
            uses_runtime = bool(re.search(r'\brunApp\s*\(|\bexit\(0\)|SystemNavigator\.pop|invokeMethod\([\'\"]SystemNavigator.pop', text))
            text = text.replace('exit(0)', 'bundle_runtime.exitTemplate()')
            text = text.replace('SystemNavigator.pop', 'bundle_runtime.returnToGallery')
            text = re.sub(r'''SystemChannels\.platform\.invokeMethod\(['"]bundle_runtime\.returnToGallery['"]\)''', 'bundle_runtime.returnToGallery()', text)
            if uses_runtime:
                text = re.sub(r'\brunApp\s*\(', f"bundle_runtime.mountTemplate('{name}', ", text)
                text = "import 'package:bundle_runtime/runtime.dart' as bundle_runtime;\n" + text
            path.write_text(text)
        module_deps = {k: v for k, v in dependencies.items() if k != 'bundle_runtime'}
        # A module's dependencies remain explicit, but all use the host's single
        # resolved versions. The SDK and package can only have one version each.
        module_deps = {k: dependencies[k] for k in spec.get('dependencies', {})}
        module_deps['bundle_runtime'] = {'path': os.path.relpath(GALLERY / 'runtime', destination)}
        module_spec = {'name': name, 'publish_to': 'none', 'version': '1.0.0',
                       'environment': {'sdk': '>=3.9.0 <4.0.0'},
                       'dependencies': module_deps, 'flutter': flutter}
        (destination / 'pubspec.yaml').write_text(yaml.safe_dump(module_spec, sort_keys=False, allow_unicode=True))
        dependencies[name] = {'path': os.path.relpath(destination, GALLERY)}
        title, category, subtitle, icon = CATALOG[index]
        if app['id'].endswith('__fluttershoppingapp'):
            title, category, subtitle, icon = 'Cairo Shopping', 'Mağaza', 'Ürün keşfetme ve alışveriş ekranları', 'storefront'
        elif app['id'].endswith('__flutterdeliverymenapp'):
            title, category, subtitle, icon = 'Cairo Delivery', 'Hizmet', 'Cairo mağazası için teslimat uygulaması', 'delivery_dining'
        records.append({'id': name, 'source': app['id'], 'title': title,
                        'category': category, 'subtitle': subtitle, 'icon': icon,
                        'asset_prefix': f'packages/{name}/assets/'})
        imports.append(f"import 'package:{name}/main.dart' as t{index};")
        declarations.append(f"  TemplateEntry(id: '{name}', title: {json.dumps(title, ensure_ascii=False)}, category: '{category}', description: {json.dumps(subtitle, ensure_ascii=False)}, icon: Icons.{icon}, launch: t{index}.main),")
    host_spec = {'name': 'bundle_gallery', 'description': '37 gerçek Flutter şablonu, tek uygulama.',
                 'publish_to': 'none', 'version': '1.0.0+1',
                 'environment': {'sdk': '>=3.9.0 <4.0.0'},
                 'dependencies': dependencies,
                 'dependency_overrides': {'webview_flutter_android': '4.3.5', 'location_platform_interface': '6.0.0',
                                          'google_maps_flutter_android': '2.14.10',
                                          'google_maps_flutter_platform_interface': '2.9.5',
                                          'google_maps_flutter_ios': '2.13.1',
                                          'google_maps_flutter_web': '0.5.10'},
                 'dev_dependencies': {'flutter_test': {'sdk': 'flutter'}},
                 'flutter': {'uses-material-design': True}}
    GALLERY.mkdir(exist_ok=True)
    (GALLERY / 'pubspec.yaml').write_text(yaml.safe_dump(host_spec, sort_keys=False, allow_unicode=True))
    code = "// Generated by tools/assemble_gallery.py; all entries call real source main().\nimport 'package:flutter/material.dart';\nimport 'template_entry.dart';\n" + '\n'.join(imports) + '\n\nfinal templates = <TemplateEntry>[\n' + '\n'.join(declarations) + '\n];\n'
    (GALLERY / 'lib/generated_catalog.dart').write_text(code)
    (GALLERY / 'test/widget_test.dart').unlink(missing_ok=True)
    (GALLERY / 'integration-manifest.json').write_text(json.dumps(records, indent=2, ensure_ascii=False) + '\n')
    print(f'Integrated {len(records)} real Flutter packages, {len(dependencies)} direct dependencies')


def configure_android():
    directory = GALLERY / 'android'
    app_gradle = directory / 'app/build.gradle.kts'
    app_gradle.write_text('''plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}
android {
    namespace = "com.cemil.bundle.gallery"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }
    kotlinOptions { jvmTarget = "17" }
    defaultConfig {
        applicationId = "com.cemil.bundle.gallery"
        minSdk = maxOf(26, flutter.minSdkVersion)
        targetSdk = 35
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}
flutter { source = "../.." }
dependencies { coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5") }
''')
    settings = directory / 'settings.gradle.kts'
    text = settings.read_text()
    text = re.sub(r'(id\("com.android.application"\) version ")[^"]+', r'\g<1>8.12.1', text)
    text = re.sub(r'(id\("org.jetbrains.kotlin.android"\) version ")[^"]+', r'\g<1>2.1.0', text)
    settings.write_text(text)
    wrapper = directory / 'gradle/wrapper/gradle-wrapper.properties'
    wrapper.write_text(re.sub(r'gradle-[\d.]+-', 'gradle-8.13-', wrapper.read_text()))
    (directory / 'build.gradle.kts').unlink(missing_ok=True)
    (directory / 'build.gradle').write_text('''allprojects { repositories { google(); mavenCentral() } }
rootProject.buildDir = '../build'
subprojects {
    project.buildDir = "${rootProject.buildDir}/${project.name}"
    afterEvaluate { project ->
        if (project.hasProperty('android')) {
            project.android {
                compileSdkVersion 36
                if (namespace == null) { namespace project.group }
            }
        }
    }
}
subprojects { project.evaluationDependsOn(':app') }
tasks.register('clean', Delete) { delete rootProject.buildDir }
''')
    (directory / 'gradle.properties').write_text('''org.gradle.jvmargs=-Xmx4G -XX:MaxMetaspaceSize=1G -XX:+HeapDumpOnOutOfMemoryError
org.gradle.workers.max=2
kotlin.compiler.execution.strategy=in-process
android.useAndroidX=true
android.enableJetifier=false
''')
    for activity in (directory / 'app/src/main/kotlin').rglob('MainActivity.kt'):
        activity.write_text((GALLERY / 'native/MainActivity.kt').read_text())
    drawable = directory / 'app/src/main/res/drawable'
    drawable.mkdir(parents=True, exist_ok=True)
    shutil.copy2(ROOT / 'apps/flutter_yoga_workout_ui_20_8_25/android/app/src/main/res/drawable/logo.png', drawable / 'logo.png')
    manifest = directory / 'app/src/main/AndroidManifest.xml'
    text = manifest.read_text().replace('android:label="bundle_gallery"', 'android:label="Bundle Galeri"')
    permissions = ['INTERNET', 'ACCESS_NETWORK_STATE', 'CAMERA', 'RECORD_AUDIO', 'ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION', 'POST_NOTIFICATIONS', 'VIBRATE']
    text = text.replace('<application', '\n'.join(f'<uses-permission android:name="android.permission.{p}" />' for p in permissions) + '\n<application', 1)
    text = text.replace('</application>', '''<meta-data android:name="com.google.android.gms.ads.APPLICATION_ID" android:value="ca-app-pub-3940256099942544~3347511713" />
<meta-data android:name="com.google.android.geo.API_KEY" android:value="DEMO_MAPS_KEY_NOT_CONFIGURED" />
<meta-data android:name="com.facebook.sdk.AutoInitEnabled" android:value="false" />
</application>''')
    manifest.write_text(text)


if __name__ == '__main__':
    generate()
    if '--android' in sys.argv:
        configure_android()
