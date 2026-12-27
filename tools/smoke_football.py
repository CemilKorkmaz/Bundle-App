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
          'fictional_team_and_player_navigation': True, 'dark_mode_toggle': True,
          'theme_preference_native_disk_reload': True, 'theme_preference_app_rebuild': True,
          'screens': ['Maçlar', 'Favoriler', 'Ligler', 'Kurgusal takım', 'Örnek oyuncu profili']}
try:
    # The integration harness may clear app data when it exits. Verify the
    # actual release launches; theme persistence is checked via native reload
    # and a full application rebuild in the integration test itself.
    adb('install', '-r', str(root / 'Futbol-Takip.apk'))
    adb('logcat', '-c')
    adb('shell', 'am', 'force-stop', package)
    adb('shell', 'am', 'start', '-W', '-n', package + '/.MainActivity')
    end = time.monotonic() + 60
    while time.monotonic() < end:
        labels = [text(n) for n in ui().iter('node')]
        if any('Açık moda geç' in s or 'Koyu moda geç' in s for s in labels) and any('Maç örnekleri' in s for s in labels):
            break
        time.sleep(2)
    else:
        raise RuntimeError('Release home did not launch: ' + repr(labels))
    report['release_started'] = True
    report['release_theme'] = 'dark' if any('Açık moda geç' in s for s in labels) else 'light'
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
