#!/usr/bin/env python3
"""Extract, repair and build bundled Flutter templates without changing source ZIPs."""
import argparse
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import zipfile
from urllib.parse import unquote, urlparse

ROOT = Path(__file__).resolve().parents[1]
IMPORT = re.compile(r'''^(\s*(?:import|export|part)\s+['"])([^'"]+)(['"])''', re.M)
SKIP = {'.git', '.idea', '.dart_tool', 'build', '__MACOSX', '.gradle', '.symlinks', 'Pods', 'ephemeral'}


def discover():
    apps = []
    def visit(data, chain, label):
        with zipfile.ZipFile(data) as archive:
            for name in archive.namelist():
                if name.startswith('__MACOSX/'):
                    continue
                if name.endswith('/pubspec.yaml'):
                    apps.append({'id': re.sub(r'[^a-zA-Z0-9._-]+', '_', label),
                                 'archives': chain, 'root': name[:-len('pubspec.yaml')]})
                if name.endswith('.zip'):
                    visit(io.BytesIO(archive.read(name)), chain + [name], label + '__' + Path(name).stem)
    for source in sorted(ROOT.glob('*.zip')):
        visit(source, [source.name], source.stem)
    return apps


def prepare(app):
    dest = ROOT / 'apps' / app['id']
    if dest.exists():
        raise ValueError(f'Refusing to overwrite {dest}')
    data = ROOT / app['archives'][0]
    for member in app['archives'][1:]:
        with zipfile.ZipFile(data) as archive:
            data = io.BytesIO(archive.read(member))
    with zipfile.ZipFile(data) as archive:
        for item in archive.infolist():
            if not item.filename.startswith(app['root']):
                continue
            relative = PurePosixPath(item.filename[len(app['root']):])
            if relative.is_absolute() or '..' in relative.parts or '\\' in str(relative):
                raise ValueError('Unsafe ZIP path')
            if not relative.parts or any(p in SKIP for p in relative.parts) or relative.name.startswith('._') or relative.name in {'.DS_Store', 'local.properties', 'key.properties'}:
                continue
            path = dest.joinpath(*relative.parts)
            if item.is_dir():
                path.mkdir(parents=True, exist_ok=True)
            else:
                # Do not recreate symlinks from another developer's machine.
                if (item.external_attr >> 16) & 0o170000 == 0o120000:
                    continue
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(archive.read(item))
                if path.name == 'gradlew':
                    path.chmod(0o755)
    fixes = []
    package = re.search(r'^name:\s*(\S+)', (dest / 'pubspec.yaml').read_text(), re.M).group(1)
    files = list((dest / 'lib').rglob('*.dart'))
    for path in files:
        text = path.read_text()
        def repair(match):
            uri = match[2]
            if uri.startswith('dart:'):
                return match[0]
            if uri.startswith('package:'):
                if not uri.startswith('package:' + package + '/'):
                    return match[0]
                target = dest / 'lib' / unquote(uri.split('/', 1)[1])
            elif uri.startswith('/'):
                target = dest / 'lib' / unquote(uri.lstrip('/'))
            else:
                target = path.parent / unquote(uri)
            if target.is_file():
                return match[0]
            candidates = [f for f in files if f.name.lower() == Path(uri).name.lower()]
            if len(candidates) != 1:
                raise ValueError(f'Unresolved import: {path}: {uri}')
            new = ('package:' + package + '/' + candidates[0].relative_to(dest / 'lib').as_posix()
                   if uri.startswith('package:') else os.path.relpath(candidates[0], path.parent))
            fixes.append({'file': str(path.relative_to(dest)), 'old': uri, 'new': new})
            return match[1] + new + match[3]
        updated = IMPORT.sub(repair, text)
        for prop, old, new in [('dialogTheme', 'DialogTheme', 'DialogThemeData'), ('cardTheme', 'CardTheme', 'CardThemeData'), ('tabBarTheme', 'TabBarTheme', 'TabBarThemeData'), ('bottomAppBarTheme', 'BottomAppBarTheme', 'BottomAppBarThemeData')]:
            updated, count = re.subn(r'(' + prop + r'\s*:\s*)(?:const\s+)?' + old + r'\(', r'\1' + new + '(', updated)
            if count:
                fixes.append({'file': str(path.relative_to(dest)), 'fix': old + ' to ' + new})
        if 'case ShowValueIndicator.always:' in updated and 'case ShowValueIndicator.onDrag:' not in updated:
            updated = updated.replace('case ShowValueIndicator.always:', 'case ShowValueIndicator.onDrag:\n      case ShowValueIndicator.alwaysVisible:\n      case ShowValueIndicator.always:')
            fixes.append({'file': str(path.relative_to(dest)), 'fix': 'Handle new slider indicator enum values'})
        if updated != text:
            path.write_text(updated)
    manifest = dest / 'android/app/src/main/AndroidManifest.xml'
    text = manifest.read_text()
    if 'android.permission.INTERNET' not in text:
        text = re.sub(r'(<manifest\b[^>]*>)', r'\1\n    <uses-permission android:name="android.permission.INTERNET" />', text, count=1, flags=re.S)
        manifest.write_text(text)
        fixes.append({'file': str(manifest.relative_to(dest)), 'fix': 'INTERNET permission'})
    gradle = dest / 'android/app/build.gradle'
    if gradle.exists():
        text = gradle.read_text()
        text = re.sub(r'^(\s*compileSdk(?:Version)?\s*(?:=\s*)?)(?:flutter\.compileSdkVersion|\d+)', r'\g<1>36', text, flags=re.M)
        # Give independently installable IDs to templates that share a package ID.
        if app['id'].startswith(('cairo_grocery_', 'flutter_cairo_')) or app['id'] in {'home_service', 'service_hub_app._20_8zip'}:
            suffix = '.bundle.' + re.sub(r'[^a-z0-9]', '', app['id'].lower())
            text = re.sub(r'(applicationId\s*(?:=\s*)?[\'\"])([^\'\"]+)([\'\"])', lambda m: m[1] + m[2] + suffix + m[3], text)
        gradle.write_text(text)
        active = '\n'.join(line for line in text.splitlines() if not line.strip().startswith('//'))
        if 'coreLibraryDesugaring ' in active and 'coreLibraryDesugaringEnabled' not in active:
            text = re.sub(r'(compileOptions\s*\{)', r'\1\n        coreLibraryDesugaringEnabled true', text, count=1)
            gradle.write_text(text)
            fixes.append({'file': str(gradle.relative_to(dest)), 'fix': 'Enable desugaring'})
    root_gradle = dest / 'android/build.gradle'
    if root_gradle.exists():
        text = root_gradle.read_text()
        # The template's global 1.8 override breaks plugins targeting Java 11/17.
        # Preserve each plugin's own, matching Java/Kotlin target configuration.
        text, count = re.subn(r'^\s*jvmTarget\s*=\s*[\'\"]1\.8[\'\"]\s*$', '', text, flags=re.M)
        if count:
            root_gradle.write_text(text)
            fixes.append({'file': 'android/build.gradle', 'fix': 'Remove incompatible global Kotlin 1.8 override'})
    properties = dest / 'android/gradle.properties'
    text = properties.read_text() if properties.exists() else ''
    text = re.sub(r'^android\.enableR8=.*\n?', '', text, flags=re.M)
    settings = {'org.gradle.jvmargs': '-Xmx4G -XX:MaxMetaspaceSize=1G -XX:+HeapDumpOnOutOfMemoryError', 'org.gradle.workers.max': '2', 'kotlin.compiler.execution.strategy': 'in-process', 'android.enableJetifier': 'false'}
    for key, value in settings.items():
        text = re.sub(r'^' + re.escape(key) + r'=.*\n?', '', text, flags=re.M)
        text = text.rstrip() + '\n' + key + '=' + value + '\n'
    properties.write_text(text)
    fixes.append({'file': 'android/gradle.properties', 'fix': 'Configure Gradle memory and modern AndroidX dependencies'})
    pubspec = dest / 'pubspec.yaml'
    text = pubspec.read_text()
    if app['id'] == 'home_service':
        text = text.replace('fluttertoast: ^8.2.8', 'fluttertoast: ^8.2.12')
        pubspec.write_text(text)
        fixes.append({'file': 'pubspec.yaml', 'fix': 'Use Flutter v2 embedding compatible fluttertoast'})
    if 'assets/learn_programing.MP4' in text and (dest / 'assets/learn_programing.mp4').exists():
        pubspec.write_text(text.replace('assets/learn_programing.MP4', 'assets/learn_programing.mp4'))
        fixes.append({'file': 'pubspec.yaml', 'fix': 'Video filename case'})
    (dest / 'applied-fixes.json').write_text(json.dumps(fixes, indent=2) + '\n')
    return dest


def build(app):
    dest = ROOT / 'apps' / app['id']
    if not dest.exists():
        dest = prepare(app)
    logs = dest / 'validation'
    logs.mkdir(exist_ok=True)
    apk = dest / (app['id'] + '.apk')
    apk.unlink(missing_ok=True)
    status = {'source_commit': os.environ.get('GITHUB_SHA'), 'app': app['id'], 'apk': None, 'device_tested': False, 'stages': {}}
    def stage(name, command):
        print(name, flush=True)
        with (logs / (name + '.log')).open('w') as log:
            try:
                code = subprocess.run(command, cwd=dest, stdout=log, stderr=subprocess.STDOUT).returncode
            except OSError as error:
                log.write(str(error)); code = 127
        status['stages'][name] = code
        (logs / 'status.json').write_text(json.dumps(status, indent=2) + '\n')
        if code:
            detail = (logs / (name + '.log')).read_text()[-16000:]
            print(detail, flush=True)
            annotation = detail[-6000:].replace('%', '%25').replace('\r', '%0D').replace('\n', '%0A')
            print(f'::error title={name}::{annotation}', flush=True)
        return code
    if stage('pub-get', ['flutter', 'pub', 'get']) == 0:
        config = json.loads((dest / '.dart_tool/package_config.json').read_text())
        for package in config['packages']:
            if package['name'] != 'getwidget':
                continue
            uri = urlparse(package['rootUri'])
            source = Path(unquote(uri.path)) if uri.scheme == 'file' else (dest / '.dart_tool' / unquote(package['rootUri'])).resolve()
            appbar = source / 'lib/components/appbar/gf_appbar.dart'
            old = 'final AppBarTheme appBarTheme = AppBarTheme.of(context);'
            if appbar.is_file() and old in appbar.read_text():
                # Keep the dependency and its license; patch only the incompatible
                # Flutter 3.35 type in an app-local, reproducible vendor copy.
                vendor = dest / 'vendor/getwidget'
                shutil.copytree(source, vendor, dirs_exist_ok=True)
                patched = vendor / 'lib/components/appbar/gf_appbar.dart'
                patched.write_text(patched.read_text().replace(old, 'final AppBarThemeData appBarTheme = AppBarTheme.of(context);'))
                spec = dest / 'pubspec.yaml'
                text = spec.read_text()
                if 'dependency_overrides:' in text:
                    text = text.replace('dependency_overrides:', 'dependency_overrides:\n  getwidget:\n    path: vendor/getwidget', 1)
                else:
                    text += '\ndependency_overrides:\n  getwidget:\n    path: vendor/getwidget\n'
                spec.write_text(text)
                if stage('pub-get-vendored', ['flutter', 'pub', 'get']) != 0:
                    return 1
        stage('analyze', ['flutter', 'analyze', '--no-pub', '--no-fatal-infos', '--no-fatal-warnings'])
        if any((dest / 'test').rglob('*_test.dart')):
            stage('tests', ['flutter', 'test', '--no-pub'])
        if stage('apk', ['flutter', 'build', 'apk', '--release', '--no-tree-shake-icons', '--no-pub']) == 0:
            built = dest / 'build/app/outputs/flutter-apk/app-release.apk'
            if built.is_file():
                shutil.copy2(built, apk)
                status['apk'] = apk.name
    (logs / 'status.json').write_text(json.dumps(status, indent=2) + '\n')
    print(json.dumps(status, indent=2))
    return 0 if status['apk'] else 1


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('command', choices=['list', 'prepare', 'build'])
    parser.add_argument('--app', default='all')
    args = parser.parse_args()
    apps = [a for a in discover() if args.app == 'all' or a['id'] in args.app.split(',')]
    if not apps:
        parser.error('Unknown app')
    if args.command == 'list':
        print(json.dumps([a['id'] for a in apps])); return
    result = 0
    for app in apps:
        if args.command == 'prepare':
            print(prepare(app))
        else:
            result |= build(app)
    raise SystemExit(result)


if __name__ == '__main__':
    main()
