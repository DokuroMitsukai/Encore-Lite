# iOS 15.6 development

The first target is iPhone X (arm64) on 15.6, build 19G71. RootHide's package
label is `iphoneos-arm64e`. The A11 device still runs arm64 code.

## Independent checks

Run these from the repository root with Python 3, NumPy and Clang.

```sh
mkdir -p build/ios15
clang -Wall -Werror tests/uikit/Eligibility.c -o build/ios15/eligibility
build/ios15/eligibility
python3 tests/ios15_cache.py
python3 tests/ios15_selectors.py
python3 scripts/build_mobile.py --check-inputs
```

The last command reports missing local inputs for the upstream mobile library
and exits nonzero on a fresh clone. It checks the object list, stub assembly and
overlay declarations. It doesn't check the SDK or validate binary compatibility.

## macOS checks

With Xcode selected, run `python3 scripts/build_uikit.py --probes` and
`bash tweak/app/build_app.sh` (requires ldid). The plug-in retains the upstream
filename for now. On iOS 15.6 through 15.x it registers missing methods for
third-party apps targeting iOS 16 or later. The orientation fallback requests
a global rotation check because iOS 15 lacks per-controller invalidation.
Use the scoped probes filter for device tests. The iOS 15 probe tests exclusion
by deployment target and the iOS 26 probe tests exclusion by bundle filter.

`bash scripts/ios15_baseline.sh` downloads the 5.78 GB iPhone X restore archive,
checks its SHA-256, and mounts its system volume read-only. Allow space for both
the archive and extracted disk image. Generated declarations go under
`build/ios15/19G71/tbds`, separate from upstream iOS 16 inputs.
The GitHub Actions workflow runs these checks on macOS. Its generated files
are temporary and it publishes no firmware, binaries or declarations.

## Remaining work

The full package still targets iOS 16. Its runtime, package checks, installer,
launch integration and patcher have not been ported. The generators include
iOS 16.0, but their checked-in tables still need regeneration and review.
The legacy mobile library also needs replacements for missing local inputs
and validation against the iOS 15.6 declarations. Do not install an upstream
package to test this fork.
