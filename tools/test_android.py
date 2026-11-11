import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import android


class AndroidTemplateTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.app = {'id': 'example', 'archives': ['example.zip'], 'root': 'project/'}
        self.root_patch = patch.object(android, 'ROOT', self.root)
        self.root_patch.start()

    def tearDown(self):
        self.root_patch.stop()
        self.temp.cleanup()

    def fixture(self, extra=None):
        files = {
            'pubspec.yaml': 'name: example\n',
            'lib/main.dart': "import 'Helper.dart';\nfinal theme = ThemeData(dialogTheme: DialogTheme());\n",
            'lib/helper.dart': '',
            'android/app/src/main/AndroidManifest.xml': '<manifest><application /></manifest>',
            'android/app/build.gradle': 'android {\n compileSdk = 35\n applicationId "com.example.app"\n compileOptions {\n }\n}\ndependencies {\n coreLibraryDesugaring "example:lib:1"\n}\n',
            'android/gradle.properties': 'org.gradle.jvmargs=-Xmx1536M\nandroid.enableJetifier=true\n',
            'assets/empty/': '',
            '.dart_tool/stale': 'stale',
            'android/local.properties': 'old path',
        }
        files.update(extra or {})
        with zipfile.ZipFile(self.root / 'example.zip', 'w') as archive:
            for name, data in files.items():
                archive.writestr('project/' + name, data)

    def test_import_theme_manifest_sdk_and_heap_fixes(self):
        self.fixture()
        directory = android.prepare(self.app)
        source = (directory / 'lib/main.dart').read_text()
        self.assertIn("import 'helper.dart';", source)
        self.assertIn('dialogTheme: DialogThemeData()', source)
        self.assertIn('android.permission.INTERNET', (directory / 'android/app/src/main/AndroidManifest.xml').read_text())
        gradle = (directory / 'android/app/build.gradle').read_text()
        self.assertIn('compileSdk = 36', gradle)
        self.assertIn('coreLibraryDesugaringEnabled true', gradle)
        properties = (directory / 'android/gradle.properties').read_text()
        self.assertIn('org.gradle.jvmargs=-Xmx4G', properties)
        self.assertIn('android.enableJetifier=false', properties)
        self.assertEqual(properties.count('org.gradle.jvmargs='), 1)
        self.assertTrue((directory / 'assets/empty').is_dir())
        self.assertFalse((directory / '.dart_tool').exists())
        self.assertFalse((directory / 'android/local.properties').exists())

    def test_does_not_overwrite_user_changes(self):
        self.fixture()
        android.prepare(self.app)
        with self.assertRaises(ValueError):
            android.prepare(self.app)

    def test_ambiguous_or_missing_import_fails(self):
        self.fixture({'lib/main.dart': "import 'missing.dart';"})
        with self.assertRaises(ValueError):
            android.prepare(self.app)

    def test_traversal_rejected(self):
        self.fixture({'../../outside': 'bad'})
        with self.assertRaises(ValueError):
            android.prepare(self.app)

    def test_duplicate_templates_get_independent_package_ids(self):
        self.fixture()
        self.app['id'] = 'home_service'
        directory = android.prepare(self.app)
        self.assertIn('com.example.app.bundle.homeservice', (directory / 'android/app/build.gradle').read_text())

    def test_legacy_service_theme_toast_and_removed_gradle_option(self):
        self.fixture({'pubspec.yaml': 'name: example\ndependencies:\n  fluttertoast: ^8.2.8\n',
                      'lib/main.dart': 'final theme = ThemeData(bottomAppBarTheme: BottomAppBarTheme());',
                      'android/gradle.properties': 'android.enableR8=true\n',
                      'android/build.gradle': 'kotlinOptions {\n jvmTarget = "1.8"\n}\n'})
        self.app['id'] = 'home_service'
        directory = android.prepare(self.app)
        self.assertIn('BottomAppBarThemeData()', (directory / 'lib/main.dart').read_text())
        self.assertIn('fluttertoast: ^8.2.12', (directory / 'pubspec.yaml').read_text())
        self.assertNotIn('android.enableR8', (directory / 'android/gradle.properties').read_text())
        self.assertNotIn('jvmTarget', (directory / 'android/build.gradle').read_text())

    def test_new_slider_enum_cases(self):
        self.fixture({'lib/main.dart': 'switch (value) {\n case ShowValueIndicator.always:\n return true;\n}'})
        directory = android.prepare(self.app)
        text = (directory / 'lib/main.dart').read_text()
        self.assertIn('case ShowValueIndicator.onDrag:', text)
        self.assertIn('case ShowValueIndicator.alwaysVisible:', text)
        self.assertIn('case ShowValueIndicator.always:', text)

    def test_build_failure_has_no_stale_apk(self):
        self.fixture()
        directory = android.prepare(self.app)
        (directory / 'example.apk').write_bytes(b'old apk')
        with patch('android.subprocess.run', side_effect=FileNotFoundError('Flutter unavailable')):
            self.assertEqual(android.build(self.app), 1)
        self.assertFalse((directory / 'example.apk').exists())
        status = json.loads((directory / 'validation/status.json').read_text())
        self.assertIsNone(status['apk'])
        self.assertFalse(status['device_tested'])
        self.assertEqual(status['stages']['pub-get'], 127)


if __name__ == '__main__':
    unittest.main()
