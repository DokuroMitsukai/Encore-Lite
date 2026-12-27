#!/bin/bash
# Read the iPhone X restore image on macOS. Only generated declarations survive.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
mount="$work/system"
cleanup() {
    if [[ -d "$mount" ]]; then
        hdiutil detach "$mount" || return 1
    fi
    rm -rf "$work"
}
trap cleanup EXIT
url='https://updates.cdn-apple.com/2022SummerFCS/fullrestores/012-41672/846D04AF-17E5-4EE5-97D5-143CF58C74DB/iPhone10,3,iPhone10,6_15.6_19G71_Restore.ipsw'
curl --fail --location --retry 3 --silent --show-error "$url" -o "$work/os.ipsw"
echo "f0fa6786f161cce1ae18388c2e54d8c8491d5c752a834dd32552bface50700f3  $work/os.ipsw" | shasum -a 256 -c -
python3 - "$work" <<'PY'
import pathlib, plistlib, shutil, sys, zipfile
work = pathlib.Path(sys.argv[1])
with zipfile.ZipFile(work / 'os.ipsw') as archive:
    manifest = plistlib.loads(archive.read('BuildManifest.plist'))
    paths = {i['Manifest']['OS']['Info']['Path'] for i in manifest['BuildIdentities']}
    if manifest['ProductBuildVersion'] != '19G71' or len(paths) != 1:
        raise ValueError('Unexpected iPhone X restore manifest')
    with archive.open(paths.pop()) as src, (work / 'root.dmg').open('wb') as dst:
        shutil.copyfileobj(src, dst, 1024 * 1024)
PY
rm "$work/os.ipsw"
hdiutil attach -readonly -nobrowse -mountpoint "$mount" "$work/root.dmg"
cache="$mount/System/Library/Caches/com.apple.dyld/dyld_shared_cache_arm64"
out=build/ios15/19G71/tbds
python3 scripts/build_ios16_tbds.py --cache "$cache" --out "$work/tbds"
for lib in UIKit Foundation SwiftUI libswiftCore.dylib; do
    test -s "$work/tbds/$lib.tbd"
    wc -c "$work/tbds/$lib.tbd"
done
mkdir -p "$out"
cp "$work/tbds/"*.tbd "$out/"
