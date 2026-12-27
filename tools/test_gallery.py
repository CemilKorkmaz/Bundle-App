import json
from pathlib import Path
import unittest

import android
try:
    from assemble_gallery import remove_dotted_options
except ImportError:
    remove_dotted_options = None

ROOT = Path(__file__).resolve().parents[1]


class GalleryIntegrationTests(unittest.TestCase):
    def test_every_original_template_has_one_real_entrypoint(self):
        manifest = json.loads((ROOT / 'gallery/integration-manifest.json').read_text())
        self.assertEqual(len(manifest), 37)
        self.assertEqual({row['source'] for row in manifest}, {app['id'] for app in android.discover()})
        self.assertEqual(len({row['id'] for row in manifest}), 37)
        self.assertEqual(len({row['title'] for row in manifest}), 37)
        catalog = (ROOT / 'gallery/lib/generated_catalog.dart').read_text()
        for index, row in enumerate(manifest):
            self.assertIn(f"package:{row['id']}/main.dart", catalog)
            self.assertIn(f'launch: t{index}.main', catalog)
            self.assertEqual(row['asset_prefix'], f"packages/{row['id']}/assets/")

    def test_native_workout_channel_is_kept_in_the_shared_host(self):
        source = (ROOT / 'gallery/native/MainActivity.kt').read_text()
        self.assertIn('package com.cemil.bundle.gallery', source)
        self.assertIn('dexterx.dev/workout', source)
        self.assertIn('getTimeZoneName', source)
        self.assertIn('super.configureFlutterEngine', source)

    @unittest.skipIf(remove_dotted_options is None, 'Install PyYAML for generator tests')
    def test_dotted_border_migration_preserves_child_and_custom_path(self):
        source = 'DottedBorder(options: CustomPathDottedBorderOptions(color: Colors.red, customPath: (s) => Path()..moveTo(0, s.height),), child: Text("Hi"))'
        result = remove_dotted_options(source)
        self.assertNotIn('CustomPathDottedBorderOptions', result)
        self.assertIn('DottedBorder(color: Colors.red, customPath:', result)
        self.assertIn('child: Text("Hi")', result)
        self.assertNotIn(',,', result)

    @unittest.skipIf(remove_dotted_options is None, 'Install PyYAML for generator tests')
    def test_dotted_border_migration_ignores_parentheses_inside_comments(self):
        source = 'DottedBorder(options: CustomPathDottedBorderOptions(\n// comment )\ncolor: Colors.red,\n), child: Text("("))'
        result = remove_dotted_options(source)
        self.assertIn('child: Text("(")', result)
        self.assertNotIn('options:', result)


if __name__ == '__main__':
    unittest.main()
