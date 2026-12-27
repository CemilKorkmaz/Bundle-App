"""Build the independent football APK, with strict test gates and diagnostics."""
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

root = Path(__file__).resolve().parents[1] / 'football'
output = root / 'validation'
output.mkdir(exist_ok=True)
status = {'app': 'Futbol Takip', 'device_tested': False, 'stages': {}, 'apk': None}
for name, args in [
    ('dependencies', ['flutter', 'pub', 'get']),
    ('analyze', ['flutter', 'analyze', '--no-pub', '--no-fatal-infos']),
    ('tests', ['flutter', 'test', '--no-pub', '--reporter', 'expanded']),
    ('apk', ['flutter', 'build', 'apk', '--release', '--no-pub']),
]:
    with (output / f'{name}.log').open('w') as log:
        if name == 'apk':
            # Flutter 3.35 can leave the integration-test-only Android plugin
            # in GeneratedPluginRegistrant while excluding it from release
            # Gradle dependencies. Keep it out of the production pub graph,
            # then restore the test graph for the emulator integration step.
            spec = root / 'pubspec.yaml'
            full_spec = spec.read_text()
            spec.write_text(full_spec.replace('  integration_test:\n    sdk: flutter\n', ''))
            try:
                deps = subprocess.run(['flutter', 'pub', 'get'], cwd=root, stdout=log, stderr=subprocess.STDOUT)
                result = deps if deps.returncode else subprocess.run(args, cwd=root, stdout=log, stderr=subprocess.STDOUT)
            finally:
                spec.write_text(full_spec)
                restored = subprocess.run(['flutter', 'pub', 'get'], cwd=root, stdout=log, stderr=subprocess.STDOUT)
            if restored.returncode and not result.returncode:
                result = restored
        else:
            result = subprocess.run(args, cwd=root, stdout=log, stderr=subprocess.STDOUT)
    status['stages'][name] = result.returncode
    (output / 'status.json').write_text(json.dumps(status, indent=2))
    if result.returncode:
        text = (output / f'{name}.log').read_text()[-14000:]
        print(text)
        escaped = text.replace('%', '%25').replace('\n', '%0A').replace('\r', '%0D')
        print(f'::error title=Football {name}::{escaped}')
        raise SystemExit(1)
    print(name, 'passed', flush=True)
target = root / 'Futbol-Takip.apk'
shutil.copyfile(root / 'build/app/outputs/flutter-apk/app-release.apk', target)
# Verify the binary, not just source manifests. Debug test runners may use
# networking, but the published release must not request INTERNET.
import os
sdk = Path(os.environ.get('ANDROID_HOME', os.environ.get('ANDROID_SDK_ROOT', '/usr/local/lib/android/sdk')))
aapts = sorted((sdk / 'build-tools').glob('*/aapt'))
if not aapts:
    raise SystemExit('Cannot verify final APK permissions: Android aapt missing')
permissions = subprocess.check_output([str(aapts[-1]), 'dump', 'permissions', str(target)], text=True)
if 'android.permission.INTERNET' in permissions:
    raise SystemExit('Refusing publication: offline APK requests INTERNET')
status.update(mode='offline fictional demo', internet_permission=False, legal_risk_guarantee=False)
status.update(apk=target.name, size_bytes=target.stat().st_size, sha256=hashlib.sha256(target.read_bytes()).hexdigest())
(output / 'status.json').write_text(json.dumps(status, indent=2) + '\n')
print(json.dumps(status, indent=2))
