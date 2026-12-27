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
status.update(apk=target.name, size_bytes=target.stat().st_size, sha256=hashlib.sha256(target.read_bytes()).hexdigest())
(output / 'status.json').write_text(json.dumps(status, indent=2) + '\n')
print(json.dumps(status, indent=2))
