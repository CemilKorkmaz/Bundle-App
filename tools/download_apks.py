#!/usr/bin/env python3
"""Download published test APKs into their corresponding app directories."""
import argparse
import json
from pathlib import Path
import subprocess
import sys

from android import ROOT, discover


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--release', default='test-apks-42905985977')
    parser.add_argument('--app', default='all')
    args = parser.parse_args()
    result = subprocess.run(['gh', 'release', 'view', args.release, '--repo',
                             'CemilKorkmaz/Bundle-App', '--json', 'assets'],
                            capture_output=True, text=True)
    if result.returncode:
        print('GitHub release could not be read. Check gh authentication and network access.', file=sys.stderr)
        return result.returncode
    available = {asset['name'] for asset in json.loads(result.stdout)['assets']}
    failures = 0
    count = 0
    for app in discover():
        if args.app != 'all' and args.app != app['id']:
            continue
        filename = app['id'] + '.apk'
        if filename not in available:
            print(f"Not published yet: {app['id']}")
            failures += 1
            continue
        directory = ROOT / 'apps' / app['id']
        directory.mkdir(parents=True, exist_ok=True)
        # Let gh handle authentication; do not store credentials in source files.
        result = subprocess.run(['gh', 'release', 'download', args.release, '--repo',
                                 'CemilKorkmaz/Bundle-App', '--pattern', filename,
                                 '--dir', str(directory), '--clobber'], capture_output=True, text=True)
        if result.returncode:
            print(f'Download failed: {filename}. Open the release in your browser or check network access.', file=sys.stderr)
            failures += 1
        else:
            count += 1
            print(directory / filename)
    print(f'Downloaded: {count}; unavailable or failed: {failures}')
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
