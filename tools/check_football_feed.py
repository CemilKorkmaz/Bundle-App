"""Offline content boundary audit, NOT a legal opinion or rights guarantee."""
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1] / 'football'
errors = []
for file in (root / 'lib').rglob('*.dart'):
    text = file.read_text()
    for token in ['https://', 'http://', 'Image.network', 'NetworkImage', 'package:http', 'dart:io', 'rootBundle']:
        if token in text:
            errors.append(f'{file.relative_to(root)} contains forbidden external-content mechanism: {token}')
if list((root / 'assets').glob('*')):
    errors.append('Unexpected bundled content asset; individual review required')
if (root / 'lib/template').exists() and list((root / 'lib/template').glob('*')):
    errors.append('Unverified template code remains')
if 'http:' in (root / 'pubspec.yaml').read_text():
    errors.append('HTTP dependency remains')
report = {'mode': 'offline fictional demo', 'external_sports_sources': [], 'external_media': [],
          'unverified_template_removed': True, 'legal_risk_guarantee': False, 'errors': errors}
output = root / 'validation'; output.mkdir(exist_ok=True)
(output / 'provider-check.json').write_text(json.dumps(report, indent=2))
print(json.dumps(report, indent=2))
if errors: raise SystemExit(1)
