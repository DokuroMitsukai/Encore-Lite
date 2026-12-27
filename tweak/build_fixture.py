#!/usr/bin/env python3
"""Build the scoped iOS 15.6 fixture patcher package (RootHide iphoneos-arm64e)."""
from hashlib import sha256
import io
import lzma
import plistlib
import shutil
import subprocess
import sys
import tarfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
OUT = ROOT / 'build/fixture-package'
sys.path.insert(0, str(ROOT / 'scripts'))
from apple_platform import target_platform  # noqa: E402

NAME = 'dev.px86.encore-lite-fixture'
VERSION = '0.2.0'
TIME = 1797984000
SOURCES = [HERE / 'fixture/main.mm', HERE / 'patcher/rewrite.cpp', HERE / 'patcher/fixups.cpp', HERE / 'patcher/exports.cpp']


def run(*args, **kw):
    subprocess.run([str(a) for a in args], check=True, **kw)


def archive(files):
    raw = io.BytesIO()
    with tarfile.open(fileobj=raw, mode='w', format=tarfile.GNU_FORMAT) as tar:
        def add(name, data=None, mode=0o755):
            entry = tarfile.TarInfo('./' + name if name else './')
            entry.mtime, entry.uname, entry.gname, entry.mode = TIME, 'root', 'wheel', mode
            entry.type = tarfile.DIRTYPE if data is None else tarfile.REGTYPE
            entry.size = len(data or b'')
            tar.addfile(entry, io.BytesIO(data) if data is not None else None)
        for folder in sorted({'/'.join(n.split('/')[:i]) for n in files for i in range(n.count('/') + 1)}):
            add(folder)
        for name, (data, mode) in sorted(files.items()):
            add(name, data, mode)
    return lzma.compress(raw.getvalue(), preset=9)


def build():
    if OUT.exists():
        shutil.rmtree(OUT)
    OUT.mkdir(parents=True)
    sdk = subprocess.check_output(['xcrun', '--sdk', 'iphoneos', '--show-sdk-path'], text=True).strip()
    binary = OUT / 'encore-fixture-patch'
    run('xcrun', '--sdk', 'iphoneos', 'clang++', '-target', 'arm64-apple-ios15.6', '-isysroot', sdk,
        '-mcpu=apple-a9', '-std=c++17', '-fobjc-arc', '-O2', '-Wall', '-framework', 'Foundation',
        *SOURCES, '-o', binary)
    run('codesign', '-f', '-s', '-', '--entitlements', HERE / 'patcher/entitlements.plist', binary)
    run('codesign', '--verify', '--strict', binary)
    launch = OUT / 'EncoreFixtureLaunch.dylib'
    run('xcrun', '--sdk', 'iphoneos', 'clang', '-target', 'arm64-apple-ios15.6', '-isysroot', sdk,
        '-mcpu=apple-a9', '-fobjc-arc', '-O2', '-Wall', '-Werror', '-dynamiclib',
        '-install_name', '/Library/MobileSubstrate/DynamicLibraries/EncoreFixtureLaunch.dylib',
        '-framework', 'Foundation', HERE / 'fixture/launch.m', '-o', launch)
    run('codesign', '-f', '-s', '-', launch)
    run('codesign', '--verify', '--strict', launch)
    shutil.copy2(ROOT / 'build/mobile/EncoreApps16.dylib', OUT / 'EncoreApps16.dylib')
    forced = (ROOT / 'shims/mobile/forced.txt').read_bytes()
    split = b''.join((ROOT / p).read_bytes() for p in ('shims/swift-darwin/errno.txt', 'shims/swift-darwin/stdio.txt',
                                                      'shims/swift-signal/reexports.txt'))
    job = plistlib.dumps({
        'Label': 'dev.encore.fixture-patch',
        'ProgramArguments': ['/usr/bin/encore-fixture-patch', 'auto'],
        'RunAtLoad': True,
        'UserName': 'root',
        'WatchPaths': ['/rootfs/var/containers/Bundle/Application'],
        'ThrottleInterval': 5,
        'ProcessType': 'Interactive',
        'StandardOutPath': '/var/log/encore-fixture-patch.log',
        'StandardErrorPath': '/var/log/encore-fixture-patch.log',
        'EnvironmentVariables': {'PATH': '/usr/bin:/bin:/usr/sbin:/sbin'},
    })
    files = {
        'usr/bin/encore-fixture-patch': (binary.read_bytes(), 0o755),
        'usr/lib/encore-lite/EncoreApps16.dylib': ((OUT / 'EncoreApps16.dylib').read_bytes(), 0o755),
        'usr/share/encore-lite/forced.txt': (forced, 0o644),
        'usr/share/encore-lite/split-overlays.txt': (split, 0o644),
        'usr/share/encore-lite/catalog.tsv': (b'', 0o644),
        'Library/LaunchDaemons/dev.encore.fixture-patch.plist': (job, 0o644),
        'Library/MobileSubstrate/DynamicLibraries/EncoreFixtureLaunch.dylib': (launch.read_bytes(), 0o755),
        'Library/MobileSubstrate/DynamicLibraries/EncoreFixtureLaunch.plist': (plistlib.dumps(
            {'Filter': {'Bundles': ['com.apple.springboard']}}), 0o644),
        'usr/share/doc/encore-lite-fixture/LICENSE': ((ROOT / 'LICENSE').read_bytes(), 0o644),
    }
    control = (f'Package: {NAME}\nName: Encore Lite iOS 15 Fixture\nVersion: {VERSION}\nArchitecture: iphoneos-arm64e\n'
               'Section: Tweaks\nMaintainer: DokuroMitsukai\nAuthor: DokuroMitsukai\n'
               'Depends: firmware (>= 15.6), firmware (<< 16.0), ldid, launchctl\n'
               'Description: Scoped iOS 15.6 fixture patcher. Only touches dev.px86.encorecompatpatched.\n')
    postinst = (b'#!/bin/sh\n[ "$1" = configure ] || exit 0\nmkdir -p /var/log\n'
                b'launchctl unload /Library/LaunchDaemons/dev.encore.fixture-patch.plist 2>/dev/null\n'
                b'launchctl load /Library/LaunchDaemons/dev.encore.fixture-patch.plist 2>/dev/null\n'
                b'if [ -n "$CYDIA" ]; then set -- $CYDIA; [ "$2" = 1 ] && echo finish:restart >&"$1"; fi\n'
                b'exit 0\n')
    prerm = b'#!/bin/sh\nlaunchctl unload /Library/LaunchDaemons/dev.encore.fixture-patch.plist 2>/dev/null\nexit 0\n'
    meta = {'control': ((control + f'Installed-Size: {sum(len(d) for d, _ in files.values()) // 1024}\n').encode(), 0o644),
            'md5sums': (''.join('%s  %s\n' % (sha256(d).hexdigest(), n) for n, (d, _) in sorted(files.items())).encode(), 0o644),
            'postinst': (postinst, 0o755), 'prerm': (prerm, 0o755)}
    deb = b'!<arch>\n'
    for name, data in (('debian-binary', b'2.0\n'), ('control.tar.xz', archive(meta)), ('data.tar.xz', archive(files))):
        deb += ('%-16s%-12d%-6d%-6d%-8s%-10d`\n' % (name, TIME, 0, 0, '100644', len(data))).encode() + data + b'\n' * (len(data) % 2)
    out = OUT / f'{NAME}_{VERSION}_iphoneos-arm64e.deb'
    out.write_bytes(deb)
    print(out)
    print('binary_sha256', sha256(binary.read_bytes()).hexdigest())
    print('deb_sha256', sha256(out.read_bytes()).hexdigest())


if __name__ == '__main__':
    build()
