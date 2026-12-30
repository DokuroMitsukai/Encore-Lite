# iOS 13.1.2 on iPhone 6s

This is an offline baseline for iPhone8,1 build 17A860. The package still supports its existing hosts. No device launch has been verified.

## Reproduce the baseline

On macOS with Xcode selected, run the following from the repository root. The first two commands download Apple restore images, check their SHA-256 digests, and mount the system volumes read-only. Use fresh output directories to avoid stale declarations.

```sh
bash scripts/ios15_baseline.sh 17A860
bash scripts/ios15_baseline.sh 19G71
python3 scripts/ios13_diff.py --out build/ios13/17A860/gaps.tsv
python3 tests/ios13_linker.py -v
```

The 17A860 arm64 shared cache has three legacy mappings at 0x138, followed by 1,779 image entries at 0x198. The reader handles export extraction only for legacy mappings. The generator now selects 1,241 declarations, including libz for the control app. The original comparison of 1,240 declarations with the existing 1,802 generated 19G71 declarations produced 639 absent install names and 857,763 missing library/symbol pairs. Those pairs include private APIs, re-exports and symbols available from other providers. They overstate the work needed for any one app.

## Build the experimental library and control app

Use a full Xcode installation and `ldid` for the app. Only the 17A860 declarations are required for this build. Regenerate them if they predate the addition of `libz.1.dylib.tbd`.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
python3 scripts/build_lite.py --ios13
bash tweak/app/build_app.sh --ios13
python3 scripts/check_lite_ios13.py --app build/ios13/17A860/app/EncoreLite.app/EncoreLite
python3 -m unittest discover -s tests -p 'test_ios13*.py'
python3 tweak/tests/system15.py
```

The library build stages Xcode’s arm64 concurrency back-deployment library alongside `build/ios13/17A860/compat/EncoreApps16.dylib`. Override the input with `ENCORE_IOS13_CONCURRENCY` when the toolchain uses another location. Keep both files together. The library uses classic fixups, Swift library evolution, the iOS 15 uniqueness wrappers, Objective-C retain/release thunks, lock metadata, and Foundation backports for URL operations, configuration-aware coding asynchronous notifications, date formatting, attributed text, currency, sorting and localization.

The control app uses legacy table cells, a document-type picker and named WebKit message handler removal. The experimental host is available only when compiled with `ENCORE_EXPERIMENTAL_IOS13=1` and only for iOS 13.1.x. Its capabilities are zero. The control app is a separate diagnostic build. It cannot patch or install apps. The default host selection still excludes iOS 13.

The audit checks minimum OS, classic fixups, strong dependencies and required imports. It also checks weak concurrency imports because the async code uses them. Four weak Swift 6 protocol requirement descriptors are optional on this older runtime. Strong references to those descriptors still fail if absent. To measure the remaining work against a full iOS 15 build, add `--reference build/ios15/19G71/compat/EncoreApps16.dylib` to the audit. The resulting `compat/reference-remaining.tsv` lists required provider/symbol pairs that lack a matching host or backport export. Matching names alone do not verify redirection or ABI behavior.

## SwiftUI and Foundation checks

The build compiles the overlays under separate Swift ABI module names. The Date and SwiftUI manifests list client names that can differ by an extension marker. The build fails if it cannot find the corresponding definition. The rounding rule conformance compiles separately without importing the SDK's newer Foundation conformance.

After building, run the native Foundation and concurrency checks and compile an independent Swift client on macOS. The client uses Apple's iOS 15 declarations. The test compares its SwiftUI and Foundation imports against 17A860 exports and the new library. It does not execute that iOS client. To regenerate the provider report, supply the iOS 15 reference binary described below.

```sh
python3 tests/ios13_overlays.py
p=build/ios13/17A860
ref=build/ios15/19G71/compat/EncoreApps16.dylib
xcrun nm -arch arm64 -m "$ref" > "$p/encore.imports"
python3 scripts/ios13_foundation.py --out "$p/compat/foundation.tsv"
python3 scripts/check_lite_ios13.py --reference "$ref" --app "$p/app/EncoreLite.app/EncoreLite"
```

For this reference, 355 of 1,011 provider and symbol pairs still lack matching exports. These include 192 SwiftUI pairs. Of 811 Foundation and libswiftFoundation imports, the original providers cover 490 and the shim matches 319. The remaining two are grammatical inflection and the Objective-C lazy class naming hook. Keep the newer generic-class hook out of the 13.1 build until its runtime dependencies are available.

Important limitations on 13.1 include the following.

- Lazy stacks render eagerly and cannot pin headers. Full-screen covers use sheets. Menus, search placement, redaction and scene selection approximate newer behavior. Test them on the phone before enabling app patching.
- The focus bridge supports projected bindings and scoped values. It requires a unique visible UITextField or UITextView with matching bounds. The full FocusState property wrapper remains unavailable. On the phone, test switching between fields, dismissal and cell reuse.
- The accessibility backports target generic views and chained accessibility modifiers. A concrete Text overload returning Text has a different ABI and remains unsupported.
- Attributed date formatting currently returns the rendered text without field annotations. Narrow and condensed time units use the closest legacy formatter styles.
- Newer SwiftUI protocol requirements introduce weak references. Static checks cannot verify witness table behavior on the iOS 13 runtime. Scene, widget, toolbar, table and shape-style code still depend on unavailable framework facilities.

## Loader decision

The Apple linker shipped with iPhoneOS SDK 27.1 generated classic binds for arm64 iOS 13.1, chained pointer format 2 for 13.4 and format 6 for 15.0. The 15.0 control with `-Wl,-no_fixup_chains` used classic binds.

The 17A860 arm64 dyld binary (732.3) recognizes chained fixups. In the callback for `MachOLoaded::fixupAllChainedFixups` at 0x22ad0, it reads the segment pointer format and accepts 2. Other formats reach the unsupported-format diagnostic. [Encore's converter](../tweak/patcher/fixups.cpp) emits 6. Format 2 encodes a preferred VM address while 6 encodes an image-relative offset. Changing the format field alone would corrupt rebases in a nonzero-base executable.

## Build the paired UIKit fixtures

Use macOS with Xcode and `ldid` on PATH. From the repository root run

```sh
mkdir -p build/ios13
xcrun clang++ -std=c++17 -O2 diagnostics/ios13-converter/main.cpp \
  tweak/patcher/fixups.cpp -o build/ios13/converter
python3 scripts/build_ios13_fixture.py --converter "$PWD/build/ios13/converter"
```

The host tool accepts `format2 INPUT OUTPUT` for chained arm64 images and `chain2 INPUT OUTPUT` for classic images. The latter uses Encore's existing classic-to-6 pass first. Use distinct paths. The converter leaves deployment targets and dependency paths alone. Re-sign changed images before use.

The two apps in `build/ios13/fixture` have separate bundle IDs and the same iOS 13.1 minimum. Both include an executable with a nonzero preferred address and an embedded dylib. They run without Encore's production library or system hooks.

1. Install the Classic control using the device's development or jailbreak signing setup. Launch it first and record the result. If it fails, check signing, embedded library loading and the device logs before drawing conclusions about chained fixups.
2. Launch Format2 under the same conditions. If it exits before showing a result, save the device crash log and dyld message. A successful link or static inspection alone cannot prove that the phone loads the image.
3. If both pass, test weak imports and addends separately before integrating the conversion after rewriting, including the fallback path in [main.mm](../tweak/patcher/main.mm).

## Import audit

The Mac's existing 19G71 EncoreApps16.dylib (SHA-256 `7715d6beb4c4e693bf0df6abe9eb759dfb5262c91f1eb09903490dd8df2979d1`, minimum iOS 15.6) was the reference. Counts apply to that artifact. Compare arm64 `nm -m` undefined external symbols with the named provider's generated exports, excluding weak imports. Check strong load commands separately.

- 1,011 of 5,890 required named imports were absent from their providers. SwiftUI accounted for 376, libswiftFoundation 320, libswift_Concurrency 151 and StoreKit 103.
- Five strong loads were absent from both the declarations and the system volume. They were _MapKit_SwiftUI, WidgetKit, Accessibility, libswiftUniformTypeIdentifiers and libswift_Concurrency.
- Xcode's swift-5.5/iphoneos concurrency back-deployment library provided all 151 required concurrency names. Its 228 required named imports matched the host. Three optional Encore imports were absent. Test an async call with the library embedded in a development fixture before considering a custom runtime.
- [The UIKit probe](../diagnostics/loader-probe/main.m) compiled for arm64 iOS 13.1 with `-mcpu=apple-a9` and all 65 required named imports matched. Its existing packaging and smoke checks still expect the iOS 15 library.

An export match cannot establish ABI compatibility, Objective-C selector availability, or runtime behavior. Start with a small UIKit-only payload and keep automatic hooks disabled until a device launch succeeds.
