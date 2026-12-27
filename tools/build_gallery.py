#!/usr/bin/env python3
"""Build the one-APK source-integrated gallery and expose actionable CI diagnostics."""
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
from urllib.parse import urlparse, unquote
import yaml

from assemble_gallery import GALLERY


def main():
    output = GALLERY / 'validation'
    output.mkdir(exist_ok=True)
    status = {'templates': 37, 'integration': 'source packages, one Flutter host, no external APK installation',
              'stages': {}, 'apk': None, 'device_tested': False}
    target = GALLERY / 'Bundle-Template-Gallery.apk'
    target.unlink(missing_ok=True)
    def run(name, command):
        print(name, flush=True)
        with (output / (name + '.log')).open('w') as log:
            code = subprocess.run(command, cwd=GALLERY, stdout=log, stderr=subprocess.STDOUT).returncode
        status['stages'][name] = code
        (output / 'status.json').write_text(json.dumps(status, indent=2) + '\n')
        if code:
            text = (output / (name + '.log')).read_text()
            print(text[-16000:])
            errors = [line for line in text.splitlines() if 'error' in line.lower() or 'Error:' in line or 'Because ' in line or 'depends on' in line or 'version solving' in line or 'What went wrong' in line or line.startswith('e:') or 'Caused by:' in line or 'metadata' in line]
            message = ('\n'.join(errors)[:4000] + '\n' + text[-1800:]).replace('%', '%25').replace('\r', '%0D').replace('\n', '%0A')
            print(f'::error title={name}::{message}', flush=True)
        return code
    if run('dependencies', ['flutter', 'pub', 'get']):
        return 1
    config = json.loads((GALLERY / '.dart_tool/package_config.json').read_text())
    for package in config['packages']:
        if package['name'] != 'getwidget':
            continue
        uri = urlparse(package['rootUri'])
        source = Path(unquote(uri.path)) if uri.scheme == 'file' else (GALLERY / '.dart_tool' / unquote(package['rootUri'])).resolve()
        old = 'final AppBarTheme appBarTheme = AppBarTheme.of(context);'
        filename = 'lib/components/appbar/gf_appbar.dart'
        if old in (source / filename).read_text():
            vendor = GALLERY / 'vendor/getwidget'
            shutil.copytree(source, vendor, dirs_exist_ok=True)
            patched = vendor / filename
            patched.write_text(patched.read_text().replace(old, 'final AppBarThemeData appBarTheme = AppBarTheme.of(context);'))
            spec = yaml.safe_load((GALLERY / 'pubspec.yaml').read_text())
            spec.setdefault('dependency_overrides', {})['getwidget'] = {'path': 'vendor/getwidget'}
            (GALLERY / 'pubspec.yaml').write_text(yaml.safe_dump(spec, sort_keys=False, allow_unicode=True))
            if run('vendored-dependencies', ['flutter', 'pub', 'get']):
                return 1
    run('analyze', ['flutter', 'analyze', '--no-pub', '--no-fatal-infos', '--no-fatal-warnings'])
    tests = run('gallery-tests', ['flutter', 'test', '--no-pub', 'test/gallery_test.dart', '--reporter', 'expanded'])
    built = run('apk', ['flutter', 'build', 'apk', '--release', '--no-tree-shake-icons', '--no-pub'])
    if built == 0:
        shutil.copy2(GALLERY / 'build/app/outputs/flutter-apk/app-release.apk', target)
        status.update(apk=target.name, sha256=hashlib.sha256(target.read_bytes()).hexdigest(), size_bytes=target.stat().st_size)
    (output / 'status.json').write_text(json.dumps(status, indent=2) + '\n')
    return 0 if built == 0 and tests == 0 else 1


if __name__ == '__main__':
    raise SystemExit(main())
