#!/usr/bin/env python3
"""Record actual published APKs, their download links and GitHub-provided digests."""
import json
from pathlib import Path
import subprocess
from datetime import datetime, timezone

from android import ROOT, discover

REPO = 'CemilKorkmaz/Bundle-App'
TAG = 'test-apks-42905985977'


def main():
    result = subprocess.run(['gh', 'api', f'repos/{REPO}/releases/tags/{TAG}'],
                            check=True, capture_output=True, text=True)
    release = json.loads(result.stdout)
    assets = {asset['name']: asset for asset in release['assets'] if asset.get('state') == 'uploaded'}
    bundle = assets.get('Bundle-App-37-test-APKs.zip')
    records = []
    for app in discover():
        apk = assets.get(app['id'] + '.apk')
        folder = assets.get(app['id'] + '.zip')
        records.append({'id': app['id'], 'built': bool(apk),
                        'apk_url': apk['browser_download_url'] if apk else None,
                        'folder_zip_url': folder['browser_download_url'] if folder else None,
                        'size_bytes': apk['size'] if apk else None,
                        'digest': apk.get('digest') if apk else None,
                        'device_tested': False})
    ready = sum(record['built'] for record in records)
    manifest = {'release_url': release['html_url'],
                'checked_at': datetime.now(timezone.utc).isoformat(),
                'total': len(records), 'built': ready, 'apps': records,
                'combined_zip_url': bundle['browser_download_url'] if bundle else None,
                'combined_zip_size_bytes': bundle['size'] if bundle else None,
                'combined_zip_digest': bundle.get('digest') if bundle else None}
    (ROOT / 'apk-manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    lines = ['# Android APK indirme listesi', '',
             f"**{ready}/{len(records)} APK yayımlandı.** [Tüm dosyalar]({release['html_url']})", '',
             'APK dosyasını Android telefonunuza indirip yükleyebilirsiniz. ZIP içinde uygulamanın kendi klasörü, APK ve doğrulama logları vardır.', '',
             '**Not:** Paketler test imzalı release derlemeleridir. Cihaz/emülatör veya bütün ekranların işlev testleri yapılmadı. Gerçek servis/ödeme/giriş özellikleri ek yapılandırma gerektirebilir.', '',
             '| Uygulama | APK | Klasör ZIP | Boyut |', '|---|---|---|---|']
    if bundle:
        lines[4:4] = [f"**[37 uygulamanın tamamını tek ZIP olarak indir]({bundle['browser_download_url']})** ({bundle['size'] / 1024**3:.2f} GB)", '']
    for record in records:
        if record['built']:
            apk = f"[İndir]({record['apk_url']})"
            folder = f"[İndir]({record['folder_zip_url']})" if record['folder_zip_url'] else 'Yok'
            size = f"{record['size_bytes'] / 1024 / 1024:.1f} MB"
        else:
            apk, folder, size = 'Henüz yayımlanmadı', '—', '—'
        lines.append(f"| {record['id']} | {apk} | {folder} | {size} |")
    lines += ['', 'APK SHA-256 değerleri ve makine tarafından okunabilir indirme listesi: `apk-manifest.json`.', '',
              'Kendi bilgisayarınızda APK’ları ilgili kaynak klasörlerine indirmek için: `python tools/download_apks.py`.']
    (ROOT / 'APKLER.md').write_text('\n'.join(lines) + '\n')
    print(f'Published APKs: {ready}/{len(records)}')
    return 0 if ready == len(records) else 1


if __name__ == '__main__':
    raise SystemExit(main())
