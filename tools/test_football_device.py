"""Run offline Android widget-coordinate integration, then check the release APK."""
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
logfile = root / 'football/validation/device-integration.log'
with logfile.open('w') as log:
    result = subprocess.run(['flutter', 'test', 'integration_test/navigation_test.dart', '-d', 'emulator-5554', '--no-pub', '--reporter', 'expanded'], cwd=root / 'football', stdout=log, stderr=subprocess.STDOUT, timeout=720)
if result.returncode:
    text = logfile.read_text()[-15000:]
    print(text)
    print('::error title=Football Android integration::' + text.replace('%', '%25').replace('\n', '%0A').replace('\r', '%0D'))
    raise SystemExit(result.returncode)
print('Offline fictional league/team/player/theme integration passed', flush=True)
subprocess.run(['python', 'tools/smoke_football.py'], cwd=root, check=True)
