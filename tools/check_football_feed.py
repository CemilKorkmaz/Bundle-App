"""Hosted provider smoke test; store real responses as ephemeral contract fixtures."""
import datetime
import json
from pathlib import Path
import urllib.request

root = Path(__file__).resolve().parents[1] / 'football'
output = root / 'validation'
output.mkdir(exist_ok=True)
report = {'provider': 'ESPN public endpoints (unofficial)', 'checked_at': datetime.datetime.now(datetime.timezone.utc).isoformat(), 'checks': []}
base = 'https://site.api.espn.com'
for kind, path, field in [
    ('scoreboard', '/apis/site/v2/sports/soccer/all/scoreboard?limit=1000', 'events'),
    ('roster', '/apis/site/v2/sports/soccer/tur.1/teams/432/roster', 'athletes'),
    ('player', 'https://site.web.api.espn.com/apis/common/v3/sports/soccer/tur.1/athletes/217267/overview', 'statistics'),
    ('standings', '/apis/v2/sports/soccer/eng.1/standings', 'children'),
]:
    try:
        req = urllib.request.Request((path if path.startswith('https://') else base + path), headers={'User-Agent': 'FutbolTakip/1.0', 'Accept': 'application/json'})
        with urllib.request.urlopen(req, timeout=30) as response:
            data = json.load(response)
        if field not in data:
            raise ValueError('Provider contract missing ' + field)
        (output / f'{kind}.json').write_text(json.dumps(data))
        report['checks'].append({'endpoint': kind, 'passed': True})
    except Exception as e:
        report['checks'].append({'endpoint': kind, 'passed': False, 'error': str(e)})
(output / 'provider-check.json').write_text(json.dumps(report, indent=2))
print(json.dumps(report, indent=2))
if not all(check['passed'] for check in report['checks']):
    raise SystemExit('Provider verification failed; do not publish an unverified data integration')
