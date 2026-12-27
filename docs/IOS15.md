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
python3 tests/ios15_foundation.py
python3 scripts/build_mobile.py --check-inputs
```

The last command checks that all 30 baseline object inputs have source files
and that the Dispatch module map and header exist. The Lite build uses the
[published sources](https://github.com/px86-dev/Encore-Lite/commit/683f7d25244071bde33cc106e910f774ebb966b1).
Only the legacy local and Modern builds still need private objects.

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

## Lite reference build

Use an Apple silicon Mac with Xcode 27, NumPy, and Homebrew Opus.
From a clean checkout, prepare both sets of declarations and build the library.

```sh
bash scripts/ios15_baseline.sh 19G71
bash scripts/ios15_baseline.sh 20H19
python3 scripts/build_lite.py --prepared
python3 scripts/check_lite_ios15.py
```

The second command extracts iOS 16.7 declarations from the iPhone X system
cryptex. The library links against those declarations. The report compares
mandatory imports with iOS 15.6 and lists providers it could not check.
This is a lower bound on compatibility gaps. It does not test runtime behavior,
Objective-C selectors, or Swift type layouts.

The private workflow caches generated declarations for each OS separately.
It retains `EncoreApps16.dylib`, `ios15-imports.txt` and
`ios15-foundation-report.txt` as a reference artifact for seven days after a
successful build. The restore images are discarded.

## Foundation compatibility

`scripts/ios15_foundation.py` builds link-time stubs so Foundation imports are
bound to the library that actually provides them on iOS 15.6: Foundation for
the framework symbols, and `/usr/lib/swift/libswiftFoundation.dylib` for the
666 Swift overlay symbols that the modern SDK links into Foundation.framework.
This removed 666 of the original 785 missing Foundation imports without
changing code.

The genuine iOS 16 Foundation additions are compiled into the seam from
`shims/older15/foundation/`: Locale component types (`Locale.Language`,
`Locale.Region`, `Locale.Weekday` and the other code wrappers),
`LocalizedStringResource`, `AttributedString.AttributeRunBoundaries`,
the three `AttributedStringKey` default properties, and the
`Duration.TimeFormatStyle` / `Duration.UnitsFormatStyle` base types. Locale
identifier expansion/minimization uses ICU through a `libicucore.A.dylib` link
stub in `scripts/ios15_foundation.py`. The filter methods in
`AttributedStringViews.swift` avoid the new key requirements on this host;
`AttributedStringKeyDescriptors.s` exports those requirement descriptors as
NULL so the Swift runtime skips them instead of aborting on descriptors outside
iOS 15.6's protocol requirement array.

`shims/older15/runtime/Duration16.swift` backports `Swift.Duration` with the
upstream layout and Codable format. The extended-existential runtime calls are
avoided (SwiftData opens the backing existential generically; Foundation
descriptions omit the expression on iOS 15; the type-name decoder resolves the
runtime functions with `dlsym`).

`shims/older15/runtime/ObjCRetainThunks.s` supplies the `objc_retain_x*` /
`objc_release_x*` register thunks and `objc_claimAutoreleasedReturnValue` that
Catalyst-built ARC code references but iOS 15.6's libobjc does not export.
CoreData and the CoreGraphics `CGFloat` symbols are routed to
`libswiftCoreData.dylib` and `libswiftCoreGraphics.dylib` by
`scripts/ios15_foundation.py`. `scripts/build_ios16_tbds.py` now also extracts
libSystem, libc++, libobjc and libicucore declarations, and provider lookup
resolves versioned library names and unions duplicate declarations.

The library now has **zero mandatory imports missing from the iOS 15.6
providers**: the last 103 SwiftUI imports were removed by replacing the widget
margin `Layout` with `GeometryReader`, gating iOS 16-only shim sections, and
using iOS 15-safe fallbacks for `ImageRenderer`, `PresentationDetent`,
`NavigationSplitView`, `ControlGroup`, `SpatialTapGesture`, Search tokens,
shared geometry observation, `TextField` axis, `ScrollDismissesKeyboardMode`
and related helpers. Foundation, libswiftCore, CoreData, CoreGraphics, MapKit,
StoreKit, WidgetKit, CoreFoundation and libswift_Concurrency are also at zero.
The iOS 15 build profile gates out AppIntents, Charts, CoreTransferable and
StringProcessing shims and replaces StringProcessing overloads (`contains`,
`replacing`) with iOS 15-safe calls.

New protocol-requirement descriptors and default implementations added after
iOS 15.6 (`EnvironmentKey._valuesEqual`, `ToolbarContent._makeToolbarContent`,
`UIViewRepresentable.sizeThatFits`, `Shape.sizeThatFits` and UIKit's
`UIContentView.supports(_:)`) are weak-linked to NULL in `scripts/macho.py`;
iOS 15's Swift runtime skips NULL resilient witness requirements, while newer
systems bind the real symbols. `EncoreEmptyStateView` implements
`UIContentView.supports(_:)` explicitly, and `Path` boolean operations have
iOS 15 fallbacks instead of calling iOS 16 CoreGraphics overlay symbols. The
built dylib carries `minos 15.6`. `check_lite_ios15.py` now also resolves
ordinal-zero (`this-image`) imports against the dylib's re-exported libraries
and fails on any missing mandatory import, any strong absent load, or a
minimum OS above 15.6.

Known iOS 15 fallbacks: shader effects display their content unchanged, Search
token overloads ignore tokens, `TimeDataSource` timers format once, the
`MeshGradient` `colorSpace` property is omitted while its initializer keeps the
SDK ABI alias, and iOS 16-only SwiftUI initializers/helpers listed above are
absent or simplified. These are load-safe degradations, not verified parity.

## Loader probe app

The `lite` workflow builds `EncoreLoaderProbe.ipa` (and `.app.zip`) with
`scripts/build_loader_probe.py` after linking the library. The app is built for
iOS 15.6, embeds the current `EncoreApps16.dylib`, calls `dlopen(RTLD_NOW)` at
launch, checks representative SwiftUI shim exports and two UIKit shim methods,
shows PASS/FAIL on screen, and presents the system share sheet automatically.
It also writes `Documents/EncoreLoaderProbe.plist` and `.json`.

Install it with TrollStore or AppSync Unified, or unzip the IPA and put
`Payload/EncoreLoaderProbe.app` in `/Applications`, then run `uicache`. On
RootHide, place `_TrollStoreLite` beside the app if the installer did not.
`build/loader-probe/probe-info.txt` records the embedded dylib SHA-256.

## Typed compatibility fixture

`scripts/build_compat_fixture.py` builds
`build/compat-fixture/EncoreCompatFixture.ipa`. The SwiftUI fixture is compiled
with an iOS 16 deployment target and test-only link stubs that bind its shim
imports to the embedded `EncoreApps16.dylib`; other imports link against the
19G71 provider declarations. It exercises `Locale.Region`
equality/hash/Set/Codable, URL `percentEncoded` components, UIKit list
configuration/control/scroll shims, and a SwiftUI `@State` counter, and opens
the system share sheet automatically.

On iPhone X iOS 15.6 (19G71), `EncoreCompatFixture` reported PASS with 18/18
test imports bound to `EncoreApps16.dylib`, all checks passing, and the SwiftUI
counter updating from 0 to 2 while tapping Increment. Three clean cold launches
passed (the second report showed PID 31296, launch 2; a third launch also
worked), completing the typed-app milestone.

The fixture also exposed and fixed two missing shims: the iOS 16 optional
`Font.system(size:weight:design:)` SwiftUI overload and
`UIControl.performPrimaryAction`; `Locale.Region`'s Hashable/Codable
conformances are now exported by the library.

## Offline patcher and patched fixture

`scripts/build_fixture_ordinary.py` builds the fixture as an ordinary,
unencrypted iOS 16 app with no test-only Encore linkage.
`scripts/patch_app_ios15.py` runs `scripts/rewrite_app.py` against the 19G71
provider declarations, preferring iOS 15.6 Swift overlays when they still
export a moved symbol, routing `shims/mobile/forced.txt` wrappers through
`EncoreApps16.dylib`, lowering the Mach-O and Info.plist minimum OS to 15.6,
preserving entitlements with a `codesign` fallback when `ldid` is absent, and
auditing mandatory imports and loads. `scripts/build_patched_fixture.py`
embeds the dylib and packages the patched IPA.

For the ordinary fixture the patcher reroutes 48 imports: 31 bind to
`EncoreApps16.dylib` (including the 18 runtime binding checks, the SwiftUI font
overload, Swift 6 runtime lookup wrappers and ObjC retain/release thunks), 17
bind to `/usr/lib/swift/libswiftFoundation.dylib`, and the build reports 0
mandatory missing imports and 0 absent strong loads. The optional weak
`libswiftSpatial`/`libswiftXPC` loads remain unresolved on 15.6 by design.

The first patched build exposed a watchdog hang (`0x8badf00d`): the NSArray
bridge was routed to Encore on 15.6 and recursed because the original bridge
lives in `libswiftFoundation`, not Foundation.framework. Preferring the iOS
15.6 overlay for moved symbols fixed it; Swift runtime mangled-name wrappers
stay forced to Encore. The rebuilt patched fixture (`Encore Patched Fixture`,
bundle `dev.px86.encorecompatpatched`, version 1.1/2) reported PASS on an
iPhone X with iOS 15.6 (19G71): PID 31462, launch 5, 18/18 bindings to
`EncoreApps16.dylib`, all checks passing, and SwiftUI state reaching 10.
This completes the offline patcher milestone without test-only linkage.

## Fixture lifecycle and jailbreak hook fix

The selector, newer-selector and constant tables were regenerated with the
Xcode 26.5 SDK (the constant generator now builds its reader for the host Mac
architecture), merging the previous Xcode 27 coverage so no newer-SDK entries
were lost.

`scripts/build_fixture_lifecycle.py` builds A (v1.2/3, revision A), B
(v1.3/4, revision B) and R (v1.4/5, revision A) as signed IPAs, retains
immutable originals and manifests, and tests five guards before publishing:
other bundle ID, malformed metadata, encrypted input, already-patched input
and exact original-bundle restoration. The live report now includes revision,
version, build, persistent installation UUID, launch count and PID.

On iPhone X iOS 15.6, normal TrollStore installed A over the previous patched
fixture, then B over A, then R over B without deleting: A reported PASS launch
1, B PASS launch 2 and R PASS launch 3, all with installation UUID
`975ECA99-08E9-4352-94AF-F2FE907B4132`, revision transitions A -> B -> A and
18/18 Encore bindings. The unrelated EncoreProbe15 control kept its hash
`3e4070c6...`, UUID `62E720E2-...`, version 1.0 (2), 52 methods, zero Encore
methods and zero Encore images before and after the swaps.

Jailbroken mode initially crashed fixture A during dyld initializers
(`EXC_BAD_ACCESS`/`SIGBUS` in `MSHookFunction`): the jailbreak's exported
`MSHookFunction` resolved into a non-executable data segment.
`shims/common/ElleKit.h` now validates that the pointer lies in an executable
Mach-O segment before enabling hooks, and the fixed library passed the A/B/R
lifecycle above.

The C++ host patcher (`tweak/build.py --host`) now builds without cache inputs
and was ported with `--prefer-host` and `/usr/lib/` provider coverage; on the
ordinary fixture it matches Python: 234 imports, 52 redirects, 0 weak, the
NSArray bridge on `libswiftFoundation.dylib` and Swift runtime wrappers on
Encore.

## Remaining work

The full package still targets iOS 16. Its runtime, package checks, on-device
installer and SpringBoard launch integration have not been ported. The
reference library is built with `minos 15.6` and has no missing mandatory
imports or strong loads. `EncoreLoaderProbe`, `EncoreCompatFixture`, the
offline-patched fixture and the A/B/R lifecycle have PASSED on an iPhone X
with iOS 15.6 (19G71). Remaining for step 3 is a fixture-scoped on-device
package (explicit allowlist shared by patcher and launch gating) tested for
installation, held-then-released launch, update and rollback while an
unrelated iOS 15 app remains untouched. After that, Todoist or Buffer are the
lightest upstream-tested candidates for a real app trial.
