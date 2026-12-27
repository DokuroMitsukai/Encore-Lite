"""Report known iOS 15.6 import gaps in the iOS 16 reference library."""
from collections import Counter
from pathlib import Path
import re
import subprocess

from build_local_compat import ROOT, absent_imports

out = ROOT / 'build/mobile'
folder = ROOT / 'build/ios15/19G71/tbds'
if not (folder / 'SwiftUI.tbd').is_file():
    raise SystemExit('Missing iOS 15.6 declarations')
listing = subprocess.check_output(['nm', '-m', out / 'EncoreApps16.dylib'], text=True)
missing = sorted(absent_imports(listing, folder))
providers = set(re.findall(r'\(undefined\) external \S+ \(from ([^)]*)\)', listing))
unknown = sorted(lib for lib in providers if not any(
    (folder / (lib + suffix)).exists() for suffix in ('.tbd', '.dylib.tbd')))
counts = Counter(line.rsplit(' ', 1)[1] for line in missing)
summary = [f'{len(missing)} mandatory imports missing from known iOS 15.6 providers',
           *[f'{provider} {count}' for provider, count in counts.most_common()],
           'Providers without declarations (unchecked): ' + ', '.join(unknown)]
print('\n'.join(summary))
(out / 'ios15-imports.txt').write_text('\n'.join(summary + [''] + missing) + '\n')
