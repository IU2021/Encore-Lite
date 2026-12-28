# iOS 15.6 development

The first target is iPhone X (arm64) on iOS 15.6, verified on build 19G71.
The runtime gate is the minor version 15.6 (Darwin 21.6.* for
`iphoneos-arm64e`), not a build-number allowlist. RootHide's package label is
`iphoneos-arm64e`; the A11 device still runs arm64 code.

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
python3 scripts/build_lite.py --ios15 --prepared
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

## Unified upstream integration

The iOS 15.6 work now lives beside upstream's iOS 16 and iOS 17 halves on one
branch, based on upstream 0.5.5 (`45d16b3`). `tweak/System.h` registers
`kSystem15` for 15.6 with explicit capability bits; only the verified
unencrypted fixture bundle `dev.px86.encorecompatpatched` is allowed initially.
The shared hooks, patcher and control app keep their existing iOS 16/17
behavior.

- `scripts/build_mobile.py --ios15` builds
  `build/ios15/19G71/compat/EncoreApps16.dylib` with min OS 15.6 and
  `--prefer-host` overlay routing. `check_lite_ios15.py` reports zero missing
  mandatory imports and zero absent strong loads; the default iOS 16 build
  still builds unchanged.
- `tweak/ios15/parts.py` packages the 15.6 library and tables under
  `/usr/lib/encore-lite/15.6` and `/usr/share/encore-lite/15.6` for
  `iphoneos-arm64e`. Package firmware metadata accepts 15.6 only on RootHide;
  encrypted input, App Store installer/store hooks, export, control app and
  widget capacity remain disabled until ported. On Darwin 21 the widget helper
  exits immediately (with a non-restarting launchd job), `postinst` loads only
  the patch daemon, and `postinst`/`postrm` skip installer-service resets and
  `uicache`.
- On iOS 15.6, discovery, launch gating and failure reporting are scoped to the
  fixture and exact trial builds: unrelated apps, encrypted newer apps, wrong
  builds and stale waiting records are neither listed nor held, and export is
  refused before any mutation. SpringBoard hooks require the exact verified
  encodings (`v@:@@@@@` and `v@:@@@?`).
- `tweak/Capabilities.h` holds the compiled default-deny iOS 15 trial list,
  currently the exact AIDA64 build (`com.finalwire.aida64`, CFBundleVersion
  `1117`, short version 2.01, min iOS 16.0) alongside the separately handled
  `dev.px86.encorecompatpatched` fixture. AIDA64 preflight found a 5.9 MB
  bundle with no extensions, 3 unencrypted arm64 binaries, and bundled
  `GoogleMobileAds` (older classic-fixup format, left as is) and
  `UserMessagingPlatform` frameworks. Its main binary needed iOS 16 SwiftUI
  shims (`NavigationStack`/`NavigationPath`, `NavigationSplitView`,
  `LabeledContent`, `ToolbarPlacement`, toolbar/navigation modifiers,
  `EnvironmentValues.tint`, `UIViewRepresentable` `sizeThatFits`,
  `ToolbarContent.sharedBackgroundVisibility`, and
  `ToolbarContentBuilder.buildEither`), plus `Locale.measurementSystem` and
  StoreKit `RequestReviewAction`. The `_ConditionalContent: ToolbarContent`
  conformance is compiled from a layout-compatible stand-in
  (`Ios16Conditional.swift`) whose conformance descriptor is renamed to
  SwiftUI's symbol and points at SwiftUI's real `_ConditionalContent` type
  descriptor. iOS 15.6's SwiftUI also exports a private four-generic-parameter
  `NavigationStack` type descriptor and metadata accessor with the same
  symbols as the SDK's two-parameter type; `shims/mobile/forced.txt` routes
  both symbols to the compat library so rewritten apps use the iOS 16 ABI.
  The offline host rewrite now reports 294 redirected imports, 3 weak imports
  and 0 stand-ins for AIDA64 (`CGFloat` metadata is supplied by the iOS 15.6
  CoreGraphics overlay re-export; the remaining weak symbols are protocol
  requirement descriptors and `_objc_retain_x11`).
- The Amazon 27.21.2 (`com.amazon.Amazon`, build `910926.0`) trial was
  restored after it proved unstable: patching its 130 binaries and 7
  unsupported extensions exposed missing Swift/Foundation ABI pieces
  (`Array._bridgeToObjectiveC` recursion, `URL.DirectoryHint`,
  Locale/LocalizedStringResource) and still crashed later in
  `ASKServiceLocatorImpl`/WebKit delegate forwarding. A second static look at
  that same decrypted IPA confirmed the 130 binaries, 7 extensions, weak
  imports from newer frameworks, and no SwiftUI `NavigationStack` usage.
  Those fixes remain in the shared iOS 15 library and rewriter, but Amazon
  must not be allowlisted again without a clean lifecycle and crash-free
  trial. Future trials should be lightweight, extension-free apps with exact
  bundle/build entries.
- `scripts/build_ios15_test_package.py` builds a deterministic minimal RootHide
  test package (`dev.px86.encore-lite` version `0.5.5-ios15test9`) from the
  current patcher, launch hook and iOS 15 library, without needing the missing
  iOS 16/17 build inputs. It is only a device test aid, not the release package.
  Device binaries with `minimum` set (the RootHide package and this builder) are
  compiled directly against the iPhoneOS SDK and deployment target, not the
  Catalyst side; the earlier `0.5.5-ios15test1` build used Catalyst and failed
  to start on 15.6 because it imported `_objc_release_x19`.

Device results with the package built from the rebased tree
(`0.5.5-ios15test2`, `scripts/build_ios15_test_package.py`) on iPhone X iOS 15.6
(19G71):

- The patcher daemon auto-patched the 1.7 (8) fixture: 52 redirected, 0 weak,
  0 stand-ins, embedded `Frameworks/encore-lite/EncoreApps16.dylib`
  (`def29cee...`), PASS 18/18 bindings, installation UUID
  `975ECA99-08E9-4352-94AF-F2FE907B4132`.
- `encore-patch restore` restored the kept original executable byte-for-byte
  (`291dc109...`), removed the embedded library and `_TrollStoreLite`, removed
  the record, set the persistent skip and published the fixture in `left`; the
  unrelated `EncoreProbe15` hash `3e4070c6...` stayed unchanged.
- With the skip and launch state cleared and the fixture pending, opening it
  showed "Is Not Ready Yet" and did not start the app (launch count stayed at
  10, no crash report).
- Reloading the daemon re-patched the fixture (52 redirected, 0 weak,
  0 stand-ins), cleared the pending launch state and recreated `_TrollStoreLite`;
  the next launch started the app (launch count 11) and the control hash stayed
  unchanged.

The earlier temporary package `0.5.4-ios15test2` was built before the 0.5.5
rebase and showed the same fixture behavior; the failures above it came from
the superseded Catalyst-built `0.5.5-ios15test1` package.

The full upstream package build still needs the iOS 17 reference caches and
other optional components (App Store installer/decryption/control app) on its
build host. The fixture-scoped RootHide package is built separately for device
testing.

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

The iOS 15.6 library, shared host selection/capability gates, fixture-scoped
patcher, RootHide package layout, SpringBoard launch gating and isolation
guards are integrated and accepted on the fixture with the package built from
the rebased tree. `0.5.5-ios15test8` patched AIDA64 (`293 redirected, 3 weak,
0 stand-ins`), but AIDA64 crashed at startup while resolving
`DashboardView.Body`: system SwiftUI 15.6's private four-parameter
`NavigationStack` descriptor won the symbol bind and rejected the app's
two generic arguments. `0.5.5-ios15test9` forces the two `NavigationStack`
symbols to the compat library; install it, restore/recreate AIDA64's patch
record if the daemon keeps the old rewrite, verify the new redirect, and test
launch/navigation/lifecycle/restore.

With test9 installed, AIDA64 launches and its Home, Diagnostics, Network and
More tab roots render, but navigation crashes in `AGGraphGetInputValue` via
`LayoutProxy.layoutComputer.getter` / `StackLayout` while UIKit sizes the
SwiftUI toolbar hosting view inside `_UITAMICAdaptorView`. The crash root
matches the old `_ConditionalContent: ToolbarContent` shim's replacement
`HStack`/`ForEach`/`AnyView` hierarchy. `0.5.5-ios15test10` replaces that
reconstruction with typed forwarding through the boxed content's native
`_makeContent`, using the existing `_GraphValue` projection helper:
`EncoreToolbarItemsContent` holds a boxed `ToolbarContent`, and both the
conditional conformance and `LimitedAvailabilityToolbarContent` forward the
original graph inputs and resolved item list. The bridge file is compiled
into both SwiftUI shim modules for iOS 15 only. Test10 also adds the missing
`_objc_retain_x11` ARC thunk found on AIDA64's interstitial presentation path
(the offline rewrite now redirects 295 imports and binds 119 to Encore).
Navigation, Diagnostics display-test/GPS flows, lifecycle and restore still
need device validation. If AIDA64 remains unstable, restore it and remove the
exact trial entry before ending. Amazon 27.21.2 remains disabled. Later enable
and verify the remaining shared package features for 15.6 (control app,
export, widgets, App Store installer hooks and decryption), and run the full
unified package build where the iOS 17 reference inputs are available.
