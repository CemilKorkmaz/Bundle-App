"""Install the release APK and check all navigation destinations on an emulator.

This is a navigation/startup smoke test, not exhaustive real-match testing.
"""
import json
from pathlib import Path
import re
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

def wait_for(needle):
    end = time.monotonic() + 60
    while time.monotonic() < end:
        try:
            nodes = list(ui().iter('node'))
            if any(needle in text(n) for n in nodes):
                report['last_successful_ui'] = needle
                return nodes
        except (subprocess.SubprocessError, ET.ParseError):
            pass
        time.sleep(2)
    raise RuntimeError('UI text not found: ' + needle)

def tap(nodes, needle):
    matches = [n for n in nodes if needle in text(n)]
    if not matches:
        raise RuntimeError('Navigation destination not found: ' + needle)
    # Do not confuse the Favoriler destination with Favorilere ekle/çıkar.
    exact = [n for n in matches if text(n) == needle or text(n).startswith(needle + '\n')]
    matches = exact or matches
    actionable = [n for n in matches if n.attrib.get('clickable') == 'true']
    node = min(actionable or matches, key=lambda n: int(re.findall(r'\d+', n.attrib['bounds'])[1]))
    report['last_tap'] = {'label': needle, 'selected': text(node), 'bounds': node.attrib['bounds']}
    x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.attrib['bounds']))
    adb('shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2))

report = {'physical_device_tested': False, 'emulator_navigation_smoke': False, 'screens': []}
try:
    adb('install', '-r', str(root / 'Futbol-Takip.apk'))
    adb('logcat', '-c')
    adb('shell', 'am', 'start', '-W', '-n', package + '/.MainActivity')
    nodes = wait_for('Futbol Takip')
    for index, (label, title) in enumerate([('Maçlar', 'Maç günü, her gün.'), ('Favoriler', 'Senin maçların.'), ('Ligler', 'Zirve yarışı.')]):
        if index:
            tap(nodes, label)
        nodes = wait_for(title)
        time.sleep(2)
        (output / f'screen-{index}.png').write_bytes(adb('exec-out', 'screencap', '-p', binary=True))
        report['screens'].append(label)
    # Exercise the real league -> team -> player path, including the bundled
    # valuation asset and real network calls (widget tests use injected values).
    wait_for('ESPN · Son güncelleme')
    nodes = []
    dimensions = re.findall(r'(\d+)x(\d+)', adb('shell', 'wm', 'size'))[-1]
    width, height = map(int, dimensions)
    for attempt in range(12):
        nodes = list(ui().iter('node'))
        if any('Galatasaray' in text(n) for n in nodes):
            break
        adb('shell', 'input', 'swipe', str(width // 2), str(int(height * .78)), str(width // 2), str(int(height * .42)), '400')
        time.sleep(1)
    else:
        raise RuntimeError('Galatasaray row not found after scrolling standings')
    tap(nodes, 'Galatasaray')
    wait_for('Oyuncular')
    roster = json.loads((output / 'roster.json').read_text())
    athlete = roster['athletes'][0]
    if 'items' in athlete:
        athlete = athlete['items'][0]
    nodes = wait_for(athlete['displayName'])
    tap(nodes, athlete['displayName'])
    wait_for('Oyuncu profili')
    wait_for('ESPN · Son güncelleme')
    report['real_team_and_player_navigation'] = True
    (output / 'player-profile.png').write_bytes(adb('exec-out', 'screencap', '-p', binary=True))
    adb('shell', 'input', 'keyevent', '4')
    wait_for('Takım merkezi')
    adb('shell', 'input', 'keyevent', '4')
    wait_for('Zirve yarışı.')
    nodes = wait_for('Koyu moda geç')
    tap(nodes, 'Koyu moda geç')
    nodes = wait_for('Açık moda geç')
    report['dark_mode_toggle'] = True
    adb('shell', 'am', 'force-stop', package)
    adb('shell', 'am', 'start', '-W', '-n', package + '/.MainActivity')
    wait_for('Açık moda geç')
    report['dark_mode_persisted_after_restart'] = True
    logs = adb('logcat', '-d', '-s', 'AndroidRuntime:E', 'flutter:E')
    (output / 'emulator.log').write_text(logs)
    if 'FATAL EXCEPTION' in logs or 'Unhandled Exception' in logs:
        raise RuntimeError(logs[-4000:])
    report['emulator_navigation_smoke'] = True
except Exception as error:
    report['error'] = str(error)
    try:
        report['visible_text'] = [text(n) for n in ui().iter('node') if text(n)]
        report['runtime_log'] = adb('logcat', '-d', '-s', 'AndroidRuntime:E', 'flutter:E')[-2500:]
    except Exception:
        pass
    details = json.dumps(report, ensure_ascii=False).replace('%', '%25').replace('\n', '%0A').replace('\r', '%0D')
    print('::error title=Football emulator smoke::' + details, flush=True)
    raise
finally:
    (output / 'emulator-smoke.json').write_text(json.dumps(report, indent=2, ensure_ascii=False))
    print(json.dumps(report, indent=2, ensure_ascii=False))
