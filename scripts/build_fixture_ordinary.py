#!/usr/bin/env python3
"""Build the ordinary unencrypted iOS 16 fixture app without test-only Encore linkage."""
from hashlib import sha256
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'diagnostics/compat-fixture'
WORK = ROOT / 'build/fixture-ordinary'
NAME = 'EncoreCompatFixture'
BUNDLE_ID = 'dev.px86.encorecompatpatched'


def run(args, **kwargs):
    subprocess.run([str(a) for a in args], check=True, **kwargs)


def output(*args):
    return subprocess.check_output([str(a) for a in args], text=True)


def sign(path, entitlements):
    ldid = shutil.which('ldid')
    if ldid:
        for extra in (['-Cadhoc'], []):
            if subprocess.run([ldid, *extra, f'-S{entitlements}', str(path)], capture_output=True).returncode == 0:
                return
        raise SystemExit(f'ldid failed to sign {path}')
    run(['codesign', '-f', '-s', '-', '--entitlements', entitlements, path])
    run(['codesign', '--verify', '--strict', path])


def main():
    if WORK.exists():
        shutil.rmtree(WORK)
    app = WORK / (NAME + '.app')
    app.mkdir(parents=True)
    sdk = output('xcrun', '--sdk', 'iphoneos', '--show-sdk-path').strip()

    main_obj = WORK / 'main.o'
    swift_obj = WORK / 'Fixture.o'
    run(['xcrun', '--sdk', 'iphoneos', 'clang', '-target', 'arm64-apple-ios16.0', '-isysroot', sdk,
         '-mcpu=apple-a9', '-fobjc-arc', '-O2', '-Wall', '-Werror', '-c',
         SOURCE / 'main.m', '-o', main_obj])
    swift_flags = ['xcrun', '--sdk', 'iphoneos', 'swiftc', '-sdk', sdk,
                   '-target', 'arm64-apple-ios16.0', '-target-cpu', 'apple-a9',
                   '-swift-version', '5', '-O', '-parse-as-library', '-no-stdlib-rpath',
                   '-Xfrontend', '-disable-availability-checking']
    run([*swift_flags, '-emit-object', SOURCE / 'Fixture.swift', '-o', swift_obj])
    executable = app / NAME
    run([*swift_flags, swift_obj, main_obj, '-framework', 'UIKit', '-framework', 'Foundation',
         '-o', executable])

    info = plistlib.loads((SOURCE / 'Info.plist').read_bytes())
    info['CFBundleIdentifier'] = BUNDLE_ID
    info['CFBundleDisplayName'] = 'Encore Patched Fixture'
    info['MinimumOSVersion'] = '16.0'
    info['CFBundleShortVersionString'] = '1.1'
    info['CFBundleVersion'] = '2'
    (app / 'Info.plist').write_bytes(plistlib.dumps(info))
    entitlements = plistlib.loads((SOURCE / 'entitlements.plist').read_bytes())
    entitlements['application-identifier'] = BUNDLE_ID
    ent_path = WORK / 'entitlements.plist'
    ent_path.write_bytes(plistlib.dumps(entitlements))
    sign(executable, ent_path)

    print(f'app {app}')
    print(f'exe_sha256 {sha256(executable.read_bytes()).hexdigest()}')
    print(output('xcrun', 'vtool', '-show-build', executable).strip().splitlines()[-5:])


if __name__ == '__main__':
    main()
