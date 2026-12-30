#!/usr/bin/env python3
"""Exercise Foundation on macOS and compare a separately compiled iOS client with the shim."""
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'scripts'))
import check_lite_ios13 as audit
import ios13_diff


def run(*args):
    subprocess.run(args, cwd=ROOT, check=True, timeout=90)


def main():
    tests = ROOT / 'tests/ios13'
    shims = ROOT / 'shims/older13'
    with tempfile.TemporaryDirectory() as tmp:
        exe = Path(tmp) / 'check'
        for test in sorted(tests.glob('*Check*.swift')):
            sources = ([shims / 'runtime/Smoke.swift'] if test.stem == 'SmokeCheck'
                       else sorted((shims / 'foundation').glob('*.swift')))
            run('xcrun', 'swiftc', '-swift-version', '5', '-parse-as-library',
                '-enable-library-evolution', '-module-name', 'Encore13', *sources, test, '-o', exe)
            run(exe)

        sdk = subprocess.check_output(['xcrun', '--sdk', 'iphoneos', '--show-sdk-path'], text=True).strip()
        obj = Path(tmp) / 'client.o'
        run('xcrun', 'swiftc', '-sdk', sdk, '-target', 'arm64-apple-ios15.0', '-swift-version', '5',
            '-parse-as-library', '-emit-object', tests / 'OverlayClient.swift', '-o', obj)
        names = set(subprocess.check_output(['xcrun', 'nm', '-ju', obj], text=True).split())
        host = audit.normalize_exports(ios13_diff.load_folder(audit.TBDS))
        needed = {name for name in names if name.startswith('_$s') and ('SwiftUI' in name or 'Foundation' in name)}
        needed -= host['SwiftUI'] | host['Foundation'] | host['libswiftFoundation']
        if not any('SwiftUI' in n for n in needed) or not any('Foundation' in n for n in needed):
            raise SystemExit('Expected client references to both overlays')
        missing = needed - audit.read_exports(audit.OUT / audit.MAIN_NAME)
        if missing:
            raise SystemExit('Unmatched client imports: ' + ', '.join(sorted(missing)))
        print(f'{len(needed)} overlay client imports matched')


if __name__ == '__main__':
    main()
