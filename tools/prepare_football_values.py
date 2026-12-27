"""Prepare an attributed, dated Transfermarkt-derived snapshot for offline lookup.

Only name AND date-of-birth matches are used by the app. These are explicitly
archived estimates, not live valuations or transfer fees.
"""
import csv
import datetime
import gzip
import hashlib
import io
import json
from pathlib import Path
import urllib.request

URL = 'https://pub-e682421888d945d684bcae8890b0ec20.r2.dev/data/players.csv.gz'
root = Path(__file__).resolve().parents[1] / 'football'
req = urllib.request.Request(URL, headers={'User-Agent':'FutbolTakip/1.1'})
with urllib.request.urlopen(req, timeout=90) as response:
    content = response.read(50_000_001)
if len(content) > 50_000_000:
    raise SystemExit('Unexpectedly large valuation snapshot')
rows = csv.DictReader(io.StringIO(gzip.decompress(content).decode('utf-8-sig')))
players = []
for row in rows:
    value = row.get('market_value_in_eur')
    if not value or not row.get('date_of_birth') or not row.get('name'):
        continue
    try:
        amount = int(float(value))
    except ValueError:
        continue
    if amount <= 0:
        continue
    players.append({'id': row['player_id'], 'name': row['name'], 'birth': row['date_of_birth'][:10], 'eur': amount})
if len(players) < 1000:
    raise SystemExit('Valuation dataset contract failed; refusing an empty valuation feature')
result = {'source': 'dcaribou/transfermarkt-datasets (Transfermarkt-derived, CC0-1.0)',
          'source_url': 'https://github.com/dcaribou/transfermarkt-datasets',
          'snapshot': '2026-07-06', 'downloaded_at': datetime.datetime.now(datetime.timezone.utc).isoformat(),
          'source_sha256': hashlib.sha256(content).hexdigest(), 'players': players}
(root / 'assets/player_values.json').write_text(json.dumps(result, ensure_ascii=False, separators=(',', ':')))
print(f'Prepared {len(players)} dated archived valuations, exact identity matching required')
