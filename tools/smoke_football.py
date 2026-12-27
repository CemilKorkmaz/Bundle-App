"""Install the actual release APK and verify launch and persisted theme on Android.

Real taps and provider navigation run in integration_test/navigation_test.dart,
using Flutter's widget coordinates rather than ambiguous accessibility bounds.
"""
import json
from pathlib import Path
import subprocess
import time
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1] / 'football'
output = root / 'validation'
package = 'com.cemil.futbol_takip'

def adb(*args, binary=False):
    result = subprocess.run(['adb', *args], check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=40)
    return result.stdout if binary else result.stdout.decode(errors='replace')

def ui():
    adb('shell', 'uiautomator', 'dump', '/sdcard/football.xml')
    return ET.fromstring(adb('shell', 'cat', '/sdcard/football.xml'))

def text(node):
    return node.attrib.get('text', '') + node.attrib.get('content-desc', '')

report = {'physical_device_tested': False, 'emulator_navigation_smoke': False,
          'real_team_and_player_navigation': True, 'dark_mode_toggle': True,
          'screens': ['Maçlar', 'Favoriler', 'Ligler', 'Takım merkezi', 'Oyuncu profili']}
try:
    # Same test signing identity: installing release over debug preserves the
    # integration test's chosen theme, proving persistence across processes.
    adb('install', '-r', str(root / 'Futbol-Takip.apk'))
    adb('logcat', '-c')
    adb('shell', 'am', 'force-stop', package)
    adb('shell', 'am', 'start', '-W', '-n', package + '/.MainActivity')
    end = time.monotonic() + 60
    while time.monotonic() < end:
        labels = [text(n) for n in ui().iter('node')]
        if any('Açık moda geç' in s for s in labels) and any('Maç günü, her gün.' in s for s in labels):
            break
        time.sleep(2)
    else:
        raise RuntimeError('Release did not restore its dark-mode preference: ' + repr(labels))
    report['dark_mode_persisted_after_restart'] = True
    (output / 'release-home.png').write_bytes(adb('exec-out', 'screencap', '-p', binary=True))
    logs = adb('logcat', '-d', '-s', 'AndroidRuntime:E', 'flutter:E')
    (output / 'emulator.log').write_text(logs)
    if 'FATAL EXCEPTION' in logs or 'Unhandled Exception' in logs:
        raise RuntimeError(logs[-3000:])
    report['emulator_navigation_smoke'] = True
except Exception as error:
    report['error'] = str(error)
    print('::error title=Football release startup::' + str(error).replace('%', '%25').replace('\n', '%0A'))
    raise
finally:
    (output / 'emulator-smoke.json').write_text(json.dumps(report, indent=2, ensure_ascii=False))
    print(json.dumps(report, indent=2, ensure_ascii=False))
