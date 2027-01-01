# Flutter Intents - AI Codebase Guide

## Project Overview

Flutter Intents is a Flutter plugin that bridges iOS App Intents and Android AppFunctions frameworks, enabling Flutter apps to integrate with Siri, Shortcuts, Spotlight, and AI agents (Gemini etc.).

## Package Structure

```
packages/
├── app_intents_annotations/  # Dart annotations for Intent/Entity definitions
├── app_intents/              # Flutter plugin (Platform Interface + Method Channel)
└── app_intents_codegen/      # build_runner code generator
packages/app_intents/ios/app_intents/  # plugin + AppIntentsBridge targets
└── AppIntentsBridge/         # Swift Package for iOS native bridge
app/                          # Example Flutter application
docs/
├── architecture.md           # System architecture and design rationale
├── packages.md               # Package responsibilities and dependencies
└── usage.md                  # User guide and integration instructions
```

## Key Design Decisions

| Decision | Choice |
|----------|--------|
| iOS Minimum | **iOS 17** |
| AppShortcutsProvider | **Supported** |
| Handler Registration | **Auto-registration** (code-generated) |
| Localization | **String Catalog** (iOS standard) |
| Error Handling | **Both** (iOS standard + custom) |
| Entity Images | **URL + Asset + SF Symbol** |
| Intent Execution (iOS) | **URL Scheme** (due to Flutter engine timing) |
| Intent Execution (Android) | **MethodChannel** (in-process, no URL scheme needed) |
| Flutter 3.50 native interop (Pigeon FFI/JNI, FFIgen, JNIgen, engine id) | **Not adopted; min Flutter stays 3.44** (ADR 0011). The bottleneck is a not-yet-running engine, not channel speed, and Pigeon native interop is preview. iOS `registrar.engineIdentifier` needs 3.50 to compile: adopt it together with the next min bump. Android `AppIntentsPlugin.shared` now falls back to the most recently attached engine that is still attached |
| Deep Linking | **app_links** package |
| Android Minimum | **Host minSdk unchanged** (Flutter default 24). AppFunctions are served on **API 36+** only: generated service is `@RequiresApi(36)`, manifest `android:enabled="@bool/app_intents_app_functions_service_enabled"` (**required**; bool shipped by the plugin, `false` / `true` in `values-v36`) |
| Android AppFunctions | **Jetpack `androidx.appfunctions` 1.0.0**, `@AppFunctionServiceEntryPoint` model (no `appfunctions-service`, no `AppFunctionContext` — see Gotchas) |
| Cross-Process Storage (iOS) | **App Group UserDefaults** (explicit configuration required) |
| WWDC26 New APIs | **Opt-in, default OFF** (`#if APP_INTENTS_WWDC26`, dual-branch generation) |
| App Extension entity access | **Read-only App Group cache** via `AppIntentsEntityCache` (`AppIntentsBridge`); no Flutter engine in extensions |
| WidgetConfigurationIntent | **Separate target + separate CLI** (`generate_widget_swift`); cache-only queries |
| `AppIntentsBridge` distribution | **2nd product of the plugin's own Swift package** (`packages/app_intents/ios/app_intents`), so SPM-only apps reach it at `ios/Flutter/ephemeral/Packages/.packages/app_intents`; + standalone `app_intents_bridge.podspec`; root `Package.swift` mirrors it for `.package(url:)` |

## Implementation status

What is done, what is left and why: `docs/implementation-status.md`. Read it before
starting a feature that might already exist, and add an entry there when one lands.

### Known Limitations
- **Flutter Engine Timing**: Direct MethodChannel calls from App Intents may fail because:
  - App Intents can run in isolated process (`WFIsolatedShortcutRunner`)
  - Flutter engine may not be initialized when intent executes
  - Solution: Use URL scheme to open app, then process action after Flutter is ready

- **Unused Intent Handlers**: With URL scheme approach, the generated Dart `registerIntentHandler` calls are not invoked at runtime:
  - `initializeCreateTaskAppIntents()` and similar register handlers via MethodChannel
  - These handlers are never called because intent execution uses URL scheme instead
  - Entity query handlers (`registerEntityQueryHandler`, `registerSuggestedEntitiesHandler`) are still used
  - Keeping unused handlers is harmless (minimal overhead) and useful for testing

- **Cross-Process Storage Requires App Group**: Cache mode intents running in extension processes (`WFIsolatedShortcutRunner`) require App Group configuration:
  - Without App Group, `UserDefaults.standard` is isolated per process → data appears to "reset"
  - `Bundle.main.bundleIdentifier` differs between main app and extensions → cache key mismatch
  - Solution: Call `AppIntentsPlugin.configure(appGroupIdentifier:)` in both AppDelegate and generated Swift code
  - Dart side: Call `AppIntents().configureStorage(appGroupIdentifier:)` before cache operations

- **EntityQuery Cold-Start Fallback (`persistedCacheKey`)**: When the host app is killed by iOS and Siri/Shortcuts triggers an EntityQuery, the Flutter engine may not finish initializing within `FlutterBridge`'s executor wait (`executorWaitTimeout`, 5 seconds by default, configurable), causing `entityQueryNotConfigured` errors. To handle this:
  - Set `@EntitySpec(persistedCacheKey: 'your.cache.key')` to make the generated `EntityQuery` read the entity list from App Group UserDefaults before waiting on the Flutter executor.
  - When `persistedCacheKey` is not set but `enumerable: true` or `indexed: true`, codegen falls back to the default key `app_intents.entities.<identifier>`. The Dart side must use that exact string with `setCachedValue`.
  - **Key namespacing**: `persistedCacheKey` is the value you pass to `AppIntents().setCachedValue(key, value)` — not the raw `UserDefaults` key. The plugin namespaces it under `app_intents.<bundleId-or-storageId>.cache.` internally.
  - **Payload shape**: Pass either a JSON-encoded string of `List<Map<String, dynamic>>` or a pre-decoded `List<Map>`. Each map's keys must match the entity's `@EntityId`/`@EntityTitle`/`@EntitySubtitle`/`@EntityImage` field names (not the underlying model's field names — they often differ). Maps missing id or title are silently dropped.
  - **App Group prerequisite**: Same as cache-mode intents — call `AppIntentsPlugin.configure(appGroupIdentifier:)` in AppDelegate and `AppIntents().configureStorage(appGroupIdentifier:)` in Dart. Without this, the EntityQuery extension process and main app cannot share storage and the fallback won't help.
  - **Example**: `app/lib/repositories/task_repository.dart` writes both the full task storage and the entity-shaped projection under `com.example.taskapp.cache.tasks` every time tasks change.

## Code Conventions

### TypeChecker API (source_gen 2.0.0)
Use `TypeChecker.fromUrl()` with the full package URL:
```dart
const _intentSpecChecker = TypeChecker.fromUrl(
    'package:app_intents_annotations/src/annotations/intent_spec.dart#IntentSpec');
```

**Do NOT use** `TypeChecker.fromName()` or `TypeChecker.fromRuntime()` — the codebase uses `fromUrl()` throughout.

### Deprecation Warnings
Add `// ignore_for_file: deprecated_member_use` for `ClassElement` deprecation warnings in analyzer files.

### Data-driven fixes for public API changes
Renaming / moving / removing a public Dart API ships (when the format can express it; otherwise a manual `CHANGELOG.md` migration note) with a transform in that package's `lib/fix_data.yaml` and a golden test in `test_fixes/` (`dart fix --compare-to-golden test_fixes`, run by CI when the directory exists). Steps, the YAML template and the `analysis_options` gotcha (`test_fixes/analysis_options.yaml` must exist and enable `deprecated_member_use_from_same_package`, or every fix test fails with "original code was unchanged"): `CONTRIBUTING.md` → "Renaming or removing public API". No package has a `fix_data.yaml` yet: as of v0.19.0 the only past Dart API break (`IntentSpecBase<I, O>` losing its type parameters, 0.6.0) is a type-argument removal, which the format cannot express.

### Part File Pattern (DartGenerator)
Generated Dart code uses the `part`/`part of` directive pattern:
1. User adds `part 'filename.intent.dart';` to their spec file
2. User imports `package:app_intents/app_intents.dart` in spec file
3. Handler function is defined in the same spec file
4. Generated part file inherits imports and can access the handler

### CLI Swift Generator
Generate Swift code for iOS:
```bash
cd app
dart run app_intents_codegen:generate_swift -i lib -o ios/Runner/GeneratedIntents
```
Options:
- `-i, --input`: Input directory (default: `lib`)
- `-o, --output`: Output directory (default: `ios/Runner/GeneratedIntents`)
- `-f, --file`: Output filename (default: `GeneratedAppIntents.swift`)
- `--xcstrings`: Output path for .xcstrings String Catalog (optional)
- `-t, --translations`: Path to translations YAML file (optional)
- `--source-language`: Source language code (default: `en`)
- `--experimental-wwdc26` / `--experimental=<flag>`: opt-in WWDC26 generation (default OFF)
- `--app-intents-package <Name>` / `--include-package <Module.Type>`: emit an
  `AppIntentsPackage` declaration (ADR 0008). Only needed across a **dynamic**
  link boundary — static linking merges the metadata without it, and declaring
  it anyway has been measured to break App Intents ingestion in **distribution
  builds only** (see the hazard note below)

### CLI Widget Generator
Generate Swift for a WidgetKit extension from `@WidgetConfigurationSpec`:
```bash
cd app
dart run app_intents_codegen:generate_widget_swift \
  -o ios/TaskWidget/GeneratedIntents \
  --app-group group.com.example.app \
  --storage-identifier com.example.app
```
Options:
- `-o, --output`: Output directory (required)
- `--app-group`: App Group identifier, baked into the output (required)
- `--storage-identifier`: the **host app's** bundle identifier (required — an
  extension cannot derive it, its own bundle identifier differs)
- `--public`: emit the declarations as `public`. Needed when the file lives in a
  **shared module** another target imports (ADR 0009); unnecessary when it is
  compiled straight into the extension target
- `--app-intents-package` / `--include-package`: as above

### CLI Kotlin Generator
Generate Kotlin code for Android AppFunctions:
```bash
cd app
dart run app_intents_codegen:generate_kotlin \
  -i lib \
  -o android/app/src/main/kotlin/com/example/app/generated \
  -p com.example.app.generated
```
Options:
- `-i, --input`: Input directory (default: `lib`)
- `-o, --output`: Output directory (required)
- `-p, --package`: Kotlin package name (required)
- `-f, --file`: Output filename (default: `GeneratedAppFunctions.kt`)

### Android AppFunctions API Gotchas
- **Cancellation reaches the generated suspend function.** `PlatformAppFunctionService.onExecuteFunction` does `cancellationSignal.setOnCancelListener { job.cancel() }`, so a caller cancel cancels the coroutine running `GeneratedAppFunctions.<fn>` and `AppFunctionsBridge.executeIntent`; `suspendCancellableCoroutine`'s `invokeOnCancellation` is what sees it (and it may run on a binder thread, so MethodChannel calls are posted to the main looper). `TimeoutCancellationException` must be caught before the dispatcher sees it, or a timeout is reported as `AppFunctionCancelledException`.
- **Host minSdk stays below 36** (2026-10-12). Measured on `appfunctions:1.0.0-alpha13`: the AAR declares `minSdkVersion 24` (same as Flutter's default), so the manifest merge needs **no** `tools:overrideLibrary`; `AppFunctionService` is `@RequiresApi(36)` (BAKLAVA), so `KotlinGenerator` emits `@RequiresApi(36)` on `GeneratedAppFunctions` — without it `:app:lintDebug` fails with `NewApi` at minSdk < 36 (verified red/green). The host's `<service>` **must** carry `android:enabled="@bool/app_intents_app_functions_service_enabled"` (plugin `res/values/bools.xml` = false, `res/values-v36/bools.xml` = true) + `tools:targetApi="36"`, so the KSP-generated subclass is never instantiated where its framework superclass is absent. The attribute is required, not belt-and-braces: the service is exported, and below 36 `BIND_APP_FUNCTION_SERVICE` is not a platform-defined permission, so without it any app could bind the service and crash the host with `NoClassDefFoundError`. Codegen cannot enforce it (the manifest is the host's); the generated KDoc, the docs and a CI grep on the example manifest carry it. The AAR ships its own `enablePlatformAppFunctionService` bool of exactly this shape, which confirms the pattern, but it is **not** in the AAR's `public.txt`, hence our own. Nothing else touches AppFunctions: the plugin's Kotlin is a bare `MethodChannel` and `AppFunctionsBridge.initialize()` only stores it. `KotlinGenerator.appFunctionsMinApiLevel` / `serviceEnabledBoolResource` hold the two literals; the bool name is duplicated in the plugin resources on purpose (codegen cannot import the plugin).
- **Entry-point model: `@AppFunctionServiceEntryPoint`**. Every `@AppFunctionDeclaration` must sit in an **abstract** class extending `androidx.appfunctions.AppFunctionService`, annotated `@AppFunctionServiceEntryPoint(serviceName = ..., appFunctionXmlFileName = ...)`. KSP generates the concrete `serviceName` subclass (implements `onExecuteFunction`, exposes `FUNCTION_ID_*`) and `assets/<appFunctionXmlFileName>.xml`. The manifest declares the **generated** class with `BIND_APP_FUNCTION_SERVICE`, action `android.app.appfunctions.AppFunctionService`, and `<property>`s `android.app.appfunctions.schema` = `app_functions_schema.xsd` (shipped in the AAR's assets) and `android.app.appfunctions.v2` = `<appFunctionXmlFileName>.xml`. Function ids are `<package>.GeneratedAppFunctions#<fn>`. Ground truth: the KDoc of `AppFunctionServiceEntryPoint.kt` in `appfunctions-1.0.0-alpha13-sources.jar`.
- `@AppFunctionDeclaration` is **`androidx.appfunctions.AppFunctionDeclaration`** (core artifact) since alpha13 (previously `androidx.appfunctions.AppFunction` in alpha10–alpha12). The alpha13+ compiler matches only that FQN. **Code still annotated with the old `androidx.appfunctions.AppFunction` compiles against alpha13+, and KSP silently registers nothing**: check `build/app/generated/ksp/debug/resources/assets/*.xml` for `<id>`s. A green `flutter build apk` proves nothing.
- **No `AppFunctionContext` parameter.** alpha12 made `AppFunctionContext` / `AppFunctionConfiguration` `@RestrictTo(LIBRARY_GROUP)` (release notes: "removed", I9dd8f; the classes are still in the AAR). The compiler's `validateFirstParameter` only runs on the legacy non-entry-point path; entry-point functions are validated with it skipped, and a context parameter anywhere is ignored when building metadata.
- **Errors**: the KSP-generated dispatcher (`AppFunctionExecutionDispatcher`) hands a thrown `AppFunctionException` subclass to the caller unchanged, turns a `CancellationException` into `AppFunctionCancelledException`, and wraps any other exception in `AppFunctionAppUnknownException(e.message)`. The generated bridge's `toAppFunctionException` maps Dart `AppIntentErrorCode`s onto those subclasses (`KotlinGenerator.appFunctionExceptionByErrorCode`, verified against the alpha13 sources jar). This only works because `MethodChannelAppIntents._handleMethodCall` rethrows an `AppIntentError` as a `PlatformException` with the same code: Flutter encodes every other exception under the fixed code `"error"`, so before that change Kotlin never saw a Dart error code at all.
- `@AppFunctionSerializable` is in `androidx.appfunctions.AppFunctionSerializable`
- Parameter name is `isDescribedByKDoc` (uppercase 'D'); alpha07 and earlier used the lowercase `isDescribedByKdoc`
- KSP compiler cannot handle `Map<String, Any?>` as `@AppFunctionDeclaration` return type — use `String` (JSON)
- KSP version: KSP1 used the `{kotlin-version}-{ksp-version}` concatenation (e.g., `2.2.20-2.0.4`); KSP2 (current) uses a standalone version (e.g., `2.3.12`) — match whatever the example app's `settings.gradle.kts` declares
- Two Jetpack artifacts are used: `appfunctions` and `appfunctions-compiler` (KSP). `appfunctions-service` (last published at alpha09) was folded into `appfunctions` at alpha10 and is **no longer a dependency**, and the `appfunctions:aggregateAppFunctions` KSP arg (legacy aggregated path) is no longer needed. Google Maven's group index confirms the artifact stopped at alpha09 while `appfunctions` / `-compiler` / `-testing` continued through alpha10–alpha13 (`curl -s https://dl.google.com/dl/android/maven2/androidx/appfunctions/group-index.xml`) — check that index, not a POM URL, if the question comes up again. Verified 2026-09-28 on alpha12: `flutter build apk --debug` generates `GeneratedAppFunctionService` and an XML with all 4 example functions, and both land in the APK.
- **Kotlin 2.4 needs appfunctions 1.0.0-beta01 or later.** With alpha09–alpha13, `:app:kspDebugKotlin` fails with `Can't escape identifier `$Android:appDebug_FunctionComponentRegistry``; the bisection is in `docs/implementation-status.md`.
- **Cold calls start no activity.** An AppFunctions call starts the process and binds the generated service only, so the bridge is wired in a custom `Application` (`AppIntentsPlugin.startEngine(this) { AppFunctionsBridge.initialize(it) }`), never in `MainActivity`. The call can arrive before `main()` has registered intent handlers; `MethodChannelAppIntents` waits up to `handlerRegistrationTimeout` (5 s, like iOS `FlutterBridge`) for a missing handler instead of failing with `handlerNotFound`.
- **End-to-end check**: `docs/usage.md` → "Verifying AppFunctions with adb". Use an API 37 emulator image; early Android 16 images have no `cmd app_function`. A green `flutter build apk` does not show that KSP registered anything.

### Entity Identifier Consistency
The `entityIdentifier` used in Swift's FlutterBridge calls **must match** the `identifier` from `@EntitySpec` (used in Dart's `registerEntityQueryHandler` / `registerSuggestedEntitiesHandler`). Use `info.identifier` (e.g., `"com.example.taskapp.TaskEntity"`), **not** `info.className` (e.g., `"TaskEntitySpec"`).

### Entity Cache Key Format (public API surface)

The raw App Group `UserDefaults` key is `app_intents.<storageId>.cache.<cacheKey>`,
where `<storageId>` is `configure(storageIdentifier:)` → `Bundle.main.bundleIdentifier`
→ `_appGroupIdentifier` → `"app_intents"`. This format is **duplicated in two
modules on purpose**:

- `AppIntentsPlugin.cachePrefix` (`packages/app_intents/ios/...`) — writes it
- `AppIntentsEntityCache.storageKey(forCacheKey:storageIdentifier:)`
  (`packages/app_intents/ios/app_intents/Sources/AppIntentsBridge`) — reads it, for App Extensions

The plugin cannot depend on `AppIntentsBridge` (it `import Flutter`s; the bridge
must stay linkable from extensions), so **changing the format means changing both**,
and it is a breaking change for any extension. `EntityCacheTests` asserts the
literal string on the bridge side; the plugin carries a cross-reference comment.
The Dart mirror of the *inner* key is `AppIntentsEntityCacheKey.forEntity`.

### `AppIntentsPackage` on a statically linked target is a distribution hazard

Measured in a sibling project (IntentTodo, 2026-09-15): a build carrying an
`AppIntentsPackage` declaration had its App Intents **not ingested at all** when
installed through TestFlight / App Store — the app did not appear in Shortcuts —
while the same build run from Xcode worked. A TestFlight build bisect pinned it
to the commit adding the declaration, and **removing the declaration restored
ingestion** in a TestFlight build — cause and fix are both confirmed.

The shipped `Metadata.appintents` was healthy; the declaration's only
contribution is `extract.packagedata`, holding the **mangled names** of
`includedPackages`. That is the one place in App Intents metadata where a type is
resolved by mangled name at runtime, so a failure there takes down the whole
bundle — which matches the symptom, and matches `STRIP_SWIFT_SYMBOLS` applying to
distribution builds only. (That mechanism is the explanation consistent with the
evidence; what is proven is declaration-present → broken, declaration-removed →
fixed.)

This **confirms rather than contradicts** ADR 0008's finding: a statically linked
target merges the metadata with zero declarations, so declaring one there is pure
risk. The CLI flags stay (a dynamic link boundary still needs them), but the
docs now say not to reach for them otherwise, and never as a fix for "my intent
does not show up".

> The transferable lesson: **local build output being correct does not mean the
> distributed thing is read.** This repo's verification is `swiftc -typecheck`
> plus string assertions, which has the same blind spot.

### Reserved wire keys and duplicated literals

These string literals are deliberately defined twice, because the two sides
cannot import each other. Changing one means changing the other:

| Literal | Codegen side | Plugin side |
|---|---|---|
| `app_intents.<storageId>.cache.<key>` | — | `AppIntentsPlugin.cachePrefix` / `AppIntentsEntityCache.storageKey` |
| `#import` (value-query suffix, #129) | `SwiftGenerator._importQuerySuffix` | `valueImportQuerySuffix` |
| `_executionId` (params key, #130/#131) | `SwiftGenerator._executionIdKey` / `KotlinGenerator._executionIdKey` | `intentExecutionIdKey` |
| `AppIntentErrorCode.name` (e.g. `notFound`) | `KotlinGenerator.appFunctionExceptionByErrorCode` keys | `AppIntentErrorCode` enum values |

`_executionId` is stripped from the params before the Dart handler sees them, so
a generated `…Params.fromMap` never has to know about it.

### The FlutterBridge intent key is the identifier, not the class name

`FlutterBridge.shared.invoke(intent:)` must be passed `@IntentSpec.identifier` —
that is what the generated Dart `registerIntentHandler` registers under, and the
plugin looks the handler up by the string it is handed. This was wrong for the
whole life of the FlutterBridge path (it sent the Swift struct name) and no test
caught it, because the golden test asserted the same wrong string. Cache mode was
always correct. If you add another call site, use `info.identifier`.

### AppIntentsBridge is a 2nd product of the plugin's Swift package (#102)

The bridge sources are at
**`packages/app_intents/ios/app_intents/Sources/AppIntentsBridge/`** — inside the
*plugin's own* Swift package, alongside `Sources/app_intents/`. Not a top-level
`ios-spm/`, and not a sibling `ios/AppIntentsBridge/` package of its own.

Two constraints force that exact placement:

1. It must ship inside the published pub package. The Swift emitted by
   `generate_widget_swift` opens with `import AppIntentsBridge`, and a Widget
   Extension target has no other way to get the module (it must not link
   Flutter, so it is outside `flutter_install_all_ios_pods`).
2. It must be reachable from an SPM-only app **without a Podfile**. Flutter's
   SPM integration symlinks each plugin at
   `ios/Flutter/ephemeral/Packages/.packages/<plugin_name>` → `<plugin>/ios/<plugin_name>`,
   and that is the only stable path a downstream Xcode project can name. Because
   Xcode **normalizes local-package paths lexically**, `…/.packages/app_intents/../AppIntentsBridge`
   does *not* work — it collapses to `.packages/AppIntentsBridge` and fails to
   resolve (verified). So the bridge has to be a product of the package that
   symlink already points at.

`Package.swift` for the plugin therefore declares two targets and two products:
`app-intents` (imports Flutter) and `AppIntentsBridge` (Flutter-free). An
extension target links **only** `AppIntentsBridge`.

Three manifests point at that **one** copy of the sources — changing the layout
means changing all three:

| File | Consumer |
|------|----------|
| `packages/app_intents/ios/app_intents/Package.swift` | Local SPM (`ios/Flutter/ephemeral/Packages/.packages/app_intents`) — the recommended route |
| `packages/app_intents/ios/app_intents_bridge.podspec` | CocoaPods (`pod 'app_intents_bridge', :path => '.symlinks/plugins/app_intents/ios'`) |
| `Package.swift` (repo root) | `.package(url:)` — SPM only reads the repository root |

The root manifest is also what CI's `xcodebuild -scheme AppIntentsBridge` builds,
so its `path:` arguments are load-bearing beyond documentation.

`app_intents.podspec` deliberately does **not** include these sources
(`source_files` stays scoped to `app_intents/Sources/app_intents`), so a target
can take both pods without duplicate symbols.

`app_intents_bridge.podspec` **must** keep `s.module_name = 'AppIntentsBridge'`.
CocoaPods otherwise derives the module name from `s.name` and emits
`framework module app_intents_bridge`, so `import AppIntentsBridge` — which the
SPM routes and every `generate_widget_swift` output use — stops resolving on the
CocoaPods route only (#105). The failure is easy to misread: the import line
itself may not report `No such module`, only the types come out as
`Cannot find 'AppIntentsEntityCache' in scope`. Verify by reading the generated
`Pods/Target Support Files/app_intents_bridge/app_intents_bridge.modulemap` from
a `pod lib lint --no-clean` sandbox — golden tests cannot catch this.

**Running the Swift tests**: the plugin package is iOS-only (it links Flutter),
so `swift test` cannot build it on a Mac host. Use the root manifest on a
simulator — `xcodebuild test -scheme AppIntentsBridge -destination "platform=iOS Simulator,…"`,
which is what CI does. The 37 tests are **swift-testing** (`@Test`), so
xcodebuild's XCTest summary prints `Executed 0 tests`; the real result is in the
`✔ Test "…" passed` lines. Do not read that 0 as "no tests ran".

### AppEntity requires an `id` property

`AppEntity` refines `Identifiable`. If the generated struct has no property
literally named `id`, Swift infers `Identifiable.ID == ObjectIdentifier` and the
conformance fails with a confusing `'ObjectIdentifier' does not conform to
'EntityIdentifierConvertible'`. The Dart `@EntityId` field name is arbitrary, so
**both Swift generators normalize it to `id`** via their own `_swiftPropertyName`
helper, and both reject a *non-id* role field named `id`, which would collide
with that rename:

- `WidgetSwiftGenerator` — passes the Dart name separately as the cached-payload
  `idKey:`.
- `SwiftGenerator` (app target) — the Dart name survives only as the
  cache/dictionary key (`dict["teamId"]`), which is what the Dart cache
  projection writes.

When touching `SwiftGenerator`:

- Use `_swiftPropertyName(prop)` for any new site that emits an entity stored
  property, initializer label, or `self.x = x` assignment. Never emit
  `prop.fieldName` directly for the id-role property.
- Sites reading the identifier off a Swift value (`$0.id`, `entity.id`, `team.id`
  in intent param serialization) hardcode `id` — that is correct, not a bug.

Golden string tests passed the entire time this was broken, because they only
assert `contains(...)`. **Verify entity changes with `swiftc -typecheck`.**

### MethodChannel Type Serialization
MethodChannel only supports specific types. Non-supported types need conversion:

| Dart Type | Swift Type | Serialization |
|-----------|------------|---------------|
| `DateTime` | `Date` | ISO8601 string via `ISO8601DateFormatter()` |
| `DateTime?` | `Date?` | `.map { ISO8601DateFormatter().string(from: $0) }` |
| `IntentFile` | `IntentFile` | Write data to temp file, serialize path/mimeType/filename to Map |
| `IntentFile?` | `IntentFile?` | Same, wrapped in `if let` null check |
| `Duration` | `Measurement<UnitDuration>` (default/`#else`) or native `Duration` (`#if`, `rich-types`) | Pre-serialize to `<field>Micros: Int` microseconds; Dart side `Duration(microseconds:)`. See WWDC26 #53. |
| `Duration?` | `Measurement<UnitDuration>?` / `Duration?` | `<field>Micros: Int? = <field>.map { ... }` |
| `PersonName` | `String` (default/`#else`) or native `PersonNameComponents` (`#if`, `rich-types`) | Pre-serialize to `<field>Name: [String: String]` component map; Dart side `PersonName.fromMap`. URL mode carries `givenName` only. See WWDC26 #53. |
| `PersonName?` | `String?` / `PersonNameComponents?` | Nullable component map (`[String: String]?`) |
| `List<String>` + `@IntentParam(entityCollectionType:)` | `[Entity]` (default/`#else`) or native `EntityCollection<Entity>` (`#if`, `rich-types`) | Pre-serialize to `<field>Ids: [String]` (`.map { $0.id }` / `.identifiers`); Dart side `(map[..] as List).cast<String>()`. URL mode comma-joins. See WWDC26 #53. |

SwiftGenerator automatically handles this conversion in generated code.

### Execution Mode Selection
The SwiftGenerator auto-selects the execution mode based on `@IntentSpec` configuration:

| `urlScheme` | `supportedModes` | Mode | `perform()` behavior |
|-------------|-----------------|------|---------------------|
| set | any | URL scheme | Opens URL via `UIApplication.shared.open()` |
| null | `foreground` | Cache | Caches params to UserDefaults, app opens, Flutter reads pending |
| null | null/`background` | FlutterBridge | Direct MethodChannel via `FlutterBridge.shared.invoke()` |

`implementation: IntentImplementation.swift` without a `urlScheme` always calls the host's Swift handler through `FlutterBridge.shared.invokeNative()`, in the foreground too: no Dart handler exists for it. `kotlin` intents are left out of the Swift output, as `swift` ones are of the Kotlin output.

### WWDC26 Experimental Code Generation
New WWDC26 App Intents APIs are emitted **opt-in (default OFF)**. They cannot use
`@available` gating because the symbols **do not exist in the stable SDK at all** —
`@available` only guards the runtime OS version, not symbol existence. So "OFF = do
not emit those lines" is mandatory.

**Flag mechanism** (`ExperimentalFeatures`):
- `--experimental-wwdc26` master switch (OFF → nothing experimental is emitted).
- `--experimental=<flag>` per-feature (`long-running`, `app-schema`, `ownership`,
  `rich-types`, `value-representation`, `donation`, `reindexing`, `tool`,
  `property-description`, `generable`, `authentication-policy`, `entity-snippet`). Master ON with
  no per-feature flag = all features; with flags = only those.
- **Before adding a feature to this enum, check whether the symbol is actually
  absent from the released SDK.** `#if` is only justified when it is. A flag that
  turns out to guard a symbol the stable SDK already has must graduate — add its
  token to `graduatedExperimentalFlags` (the CLI then reports it as a no-op
  instead of silently ignoring it) and emit under plain `@available`. #51 was
  wrongly gated this way for three months.
- Thread the flag through the **CLI + SwiftGenerator only** until a feature changes
  Dart output (then also wire `build.yaml`/`builder.dart`). #52 is Swift-only.

**Dual-branch emission**: when an intent uses an experimental execution attribute,
`SwiftGenerator` emits two whole structs:
```
#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
struct Foo: AppIntent, LongRunningIntent, CancellableIntent { ... }   // WWDC26 form
#else
@available(iOS 17.0, *)
struct Foo: AppIntent { ... }                                          // stable fallback
#endif
```
The `#else` is **mandatory**: a user who enables experimental codegen but hasn't set
the `APP_INTENTS_WWDC26` build flag must still get compiling (stable) Swift.

**SDK-verified API facts** (from Xcode 27 beta `.swiftinterface`, not the issue drafts):
- Apple jumped to **year-based versioning**: WWDC26 APIs are **iOS 27**, not iOS 26.
- `LongRunningIntent : ProgressReportingIntent` — **iOS 27.0**; empty protocol;
  `performBackgroundTask(options:operation:)` and `performBackgroundTask(options:operation:onCancel:)`
  (the latter requires `Self: CancellableIntent`) come from an extension. `@discardableResult`.
- `CancellableIntent` — **iOS 26.4**; `withIntentCancellationHandler(operation:onCancel:isolation:)` + `IntentCancellationReason`.
- `IntentExecutionTargets` — **iOS 27.0**; OptionSet with `.main` / `.appIntentsExtension`
  / `.widgetKitExtension` (not `.widget`); used via `static var allowedExecutionTargets`.
- `ProgressReportingIntent.progress` is **extension-provided** (no member to implement).
- **App Schema (#49)** macros `@AppEntity(schema:)` / `@AppIntent(schema:)` / `@AppEnum(schema:)` are **iOS 27** external macros (`AppIntentsMacros`). The macro adds the conformance (`@attached(extension, conformances: AppEntity, …)`) and tolerates a redundant explicit `: AppEntity`. **Type-checking says nothing about a schema's required members**: a build without them fails at the metadata export (`Missing required property 'title' from AppSchemaEntity 'video.movie'`). Measured with Xcode 27.3: every member has to be declared, optional ones included, with the schema's optionality; extra intent parameters have to be optional; a schema entity that a schema intent takes has to be `IndexedEntity` or have an `IntentValueQuery` (`EnumerableEntityQuery` does not count); the macro adds `OpenIntent` / `DeleteIntent` itself. `checkAppSchemas` warns from `app_schema_table.dart`, which `tool/update_app_schemas.dart` regenerates from Apple's schema pages; run it when Apple ships a new SDK. Schema accessor form is `.<domain>.<schema>` (e.g. `.messages.message`, `.messages.setMessageReadStatus`).
- **Semantic indexing (#50)**: `@Property(indexingKey:)` takes a `PartialKeyPath<CSSearchableItemAttributeSet>` (e.g. `\.contentDescription`) and is **iOS 18.4** (stable SDK, not iOS 27) — so it ships as a normal `@available(iOS 18.4, *)` feature, not behind `#if`. Whatever takes such an entity is 18.4 too: ask `_intentForms` for the availability of an intent. `@Property` ≡ `EntityProperty` (typealias); its bare `init()` is `@available(*, unavailable)`, so always emit at least `@Property(title:)`.
- `IndexedEntityQuery` (re-indexing: `reindexEntities`/`reindexAllEntities`) is iOS 27 (deferred). `@ComputedProperty`/`@DeferredProperty` are iOS 26 macros (deferred).
- **Richer parameter types (#53)**: `Swift.Duration` and `Foundation.PersonNameComponents` gain their `AppIntents._IntentValue` conformance (`extension … : @retroactive …, AppIntents._IntentValue`) **only in the iOS 27 SDK** — absent from the stable SDK (verified by diffing the Xcode 27 beta vs Xcode 26 `.swiftinterface`). So native `Duration`/`PersonNameComponents` params **must** be `#if`-gated (no `@available` — the conformance symbol doesn't exist on stable). `Duration`'s compile-everywhere fallback is `Measurement<UnitDuration>` (has an `IntentParameter` init on both SDKs); `PersonNameComponents` has **no** stable param analog, so its fallback is a plain `String`. `Duration.components` is `(seconds: Int64, attoseconds: Int64)`; 1 µs == 1e12 attoseconds. `@Parameter(title:)` alone is valid for `Duration`, `Measurement<UnitDuration>`, and `PersonNameComponents` (the last rides the generic `_IntentValue` init — there is no PNC-specific initializer). `EntityCollection<Entity>` is **iOS 27**, conforms to `Collection` (`Element == Entity.ID`) and exposes `var identifiers: [Entity.ID]` + `resolvedEntities()`; the stable fallback is a plain `[Entity]` array (`.map { $0.id }`) — done. `@UnionValue`/`AppUnionValue` are **iOS 27** (`AppUnionValue` is `@available(iOS 27)`; the `@UnionValue` macro itself is iOS 18 but attaches the iOS-27 protocol) — a `@UnionValue enum { case x(XEntity) }` switches like a normal enum at the call site (spike-confirmed); done, with a **lossy `#else`** (param degrades to the first case's entity type — no stable union-parameter representation). `AppIntentsTesting.framework` ships in Xcode 27 beta under `<platform>.platform/Developer/Library/Frameworks` (test-bundle framework) for #57.

- **IntentValueQuery (#51, graduated — no flag)**: `protocol IntentValueQuery : PersistentlyIdentifiable, _SupportsAppDependencies, Sendable` with `associatedtype Input : _IntentValue` — the **input is generic**, not fixed to pixels. **It is declared at iOS 26.0 and ships in the iOS 26.5 SDK (Xcode 26.6), so it is NOT `#if`-gated**: the generated `<Entity>ValueQuery` is emitted whenever `@EntitySpec(valueQuery: true)` is set, under `@available(iOS 26.0, *)`. The single exception is an App Schema (#49) entity — the entity type only exists at iOS 27 inside the `#if`, so the query dual-branches with it (iOS 27 / iOS 26). Only `IntentValueQuery.allowedExecutionTargets` is iOS 27. For a serializable `Input` (text/structured search) the query is plain inbound and the bridge stays generic (plugin names no iOS-27 symbol). The visual variant has `Input == SemanticContentDescriptor` (**VisualIntelligence** framework, `pixelBuffer: CVPixelBuffer` + `labels`) → native-only, out of scope here (#58). The bridge added a generic `FlutterBridge.valueQueryExecutor` + `AppIntentsPlugin.queryValuesAsync` + Dart `registerValueQueryHandler`; opt-in via `@EntitySpec(valueQuery: true)`. See `docs/adr/0001-intent-value-query-bridge.md`.

- **Cross-app export (#54, `value-representation`)**: `AppEntity.ValueRepresentation` is a typealias for `IntentValueRepresentation<Item, IntentValue> where Item: Transferable, IntentValue: _IntentValue` with `init(exporting: (Item) async throws -> IntentValue)` (+ a key-path form `ValueRepresentation(exporting: \.prop)` for entities that already hold a system value property). System types conforming include `IntentPerson`, `PlaceDescriptor`, `IntentCurrencyAmount`, `IntentFile`, `EntityCollection`, etc. Export is **system-facing (no Dart round-trip)** → pure Swift codegen, plugin untouched. MVP catalog = `IntentPerson` only, built from the entity's `@EntityId` (`.applicationDefined`) + `@EntityTitle` (`.displayName`) — needs no Dart structured-type representation. `PlaceDescriptor` (needs lat/lon the entity lacks) and the **import** path (reuses #51's value-query bridge) are deferred. Emitted as a `#if APP_INTENTS_WWDC26` `extension <Entity>: Transferable` (no `#else`, additive; `import CoreTransferable` lives inside the `#if`). Opt-in via `@EntitySpec(exportAs: EntityExportType.person)`. See `docs/adr/0002-cross-app-entity-sharing.md`.

- **Donations & discovery (#55, `donation`)**: SDK-verified — `IntentDonationManager` is a struct with `.shared`; `AppIntent.donate() -> IntentDonationIdentifier` (stable iOS 16+); `RelevantEntities.shared.updateEntities(_:for:)` takes an `AppEntityContext` (`.audio(.nowPlaying)`) and is a **stateful overwrite** (empty list clears); `SyncableEntity : AppEntity` (id already-stable → free conformance; dual-id `SyncableEntityIdentifier<Local,Stable>` changes the id type → deferred). This item is **outbound** (Dart triggers a runtime iOS-27 call), which hits two walls: the plugin can't name the iOS-27 symbol (precompiled, `#if` can't reach it) and doesn't know the concrete entity type. Solved with a **reverse executor**: generated `#if`-gated `register<Entity>RelevantEntitiesDonator()` registers a closure on `FlutterBridge` that builds concrete entities and calls `RelevantEntities`; the iOS-27 symbols live only inside that gated closure. Plugin stays dependency-free via `AppIntentsPlugin.relevantEntitiesDonationForwarder` (wired in AppDelegate to `FlutterBridge.shared.donateRelevantEntities`, mirroring the forward executors but reversed). Dart: `AppIntents().donateRelevantEntities(id, entities, context:)`. Implemented: `SyncableEntity` (stable-id) + `RelevantEntities` donation. Deferred: `donate()`/`IntentDonationManager` (intent donation, same plumbing on intents) and dual-id `SyncableEntityIdentifier`. Opt-in via `@EntitySpec(syncable: true)` / `@EntitySpec(relevantEntities: true)`. See `docs/adr/0003-donations-and-discovery.md`.

- **Onscreen awareness (#56, stable APIs, no flag)**: `NSUserActivity.appEntityIdentifier` (iOS 18.2) for a screen about one entity, `UIView.appEntityUIElementProvider` (iOS 18.4) for lists. The second is Apple's API for views with custom drawing (its documentation uses a Metal grid), which is what a `FlutterView` is; the SwiftUI view modifiers do not apply to Flutter. Both need `EntityIdentifier(for: Entity.self, identifier:)`, so the generated `registerOnscreenEntities()` hands the plugin a resolver closure (`AppIntentsPlugin.onscreenEntityResolver`). The provider is called synchronously, so `OnscreenEntityRegion` pushes rects from Dart ahead of time. `AppEntityUIElement` is iOS 18.4 but missing from every Xcode 26 SDK (up to 26.6), so the plugin has it under `#if compiler(>=6.4)`; without that the plugin does not build there. On a device (iOS 27.3.1, with `ToolIntent` added to the intent by hand) Siri resolved "this" to the entity of one `OnscreenEntityRegion` around a whole screen. Not tried there: pointing at a row in a list, and `setOnscreenEntity` (the `NSUserActivity` path, which the example does not use). See `docs/adr/0004-onscreen-awareness-feasibility.md`.

**How to verify (the load-bearing check)**: golden/unit tests only assert "the strings
I emitted came out"; they pass while emitting Swift that won't compile. Always
`swiftc -typecheck` the generated form **twice** (with and without `-D APP_INTENTS_WWDC26`)
against the beta SDK. Get exact signatures from the SDK directly:
- Doc search via `xcrun mcpbridge` → `DocumentationSearch` (semantic).
- Ground truth: `…/AppIntents.framework/Modules/AppIntents.swiftmodule/arm64e-apple-ios.swiftinterface`.

`scripts/verify_experimental_swift.sh` does this. With an iOS 27 SDK it checks
both branches; with an older SDK it checks only the stable one, and **that run is
what proves an ungated feature really compiles without iOS 27**. Since Xcode 27.0
is now the stable Xcode, the plain invocation covers both branches; keep an older
Xcode around if you want the ungated-feature check:

```bash
scripts/verify_experimental_swift.sh
DEVELOPER_DIR=/Applications/Xcode-26.6.app/Contents/Developer scripts/verify_experimental_swift.sh
```

The script builds `AppIntentsBridge` from source and a **stub `app_intents`
module** (the real one imports Flutter). The stub carries only what generated
Swift touches (`AppIntentsPlugin.getCached` / `setPendingAction` /
`registerShortcutParameterUpdater`) — if you change
those signatures in the plugin, change the stub too, or broken output will pass.

### Which SDK actually has the symbol (audited 2026-09-15)

**Xcode 27.0 is now the stable Xcode** (iOS 27.0 SDK). The previous stable was
Xcode 26.6 = `17F113` (**iOS 26.5** SDK), and "released SDK" in the `#if`
discussion still means *that* one: `#if APP_INTENTS_WWDC26` exists so a project
building against 26.5 keeps compiling, and dropping the gate is a decision about
the **minimum SDK this package supports**, not about what is installed here.
Re-audit before gating anything new:

| Symbol | iOS 26.5 SDK | iOS 27.0 SDK | Gate |
|---|:--:|:--:|---|
| `IntentValueQuery` (iOS 26.0) | ✅ | ✅ | `@available` only (#51, graduated) |
| `ShowsSnippetView` (iOS 16.0) | ✅ | ✅ | none needed |
| `AppIntentsPackage` (iOS 17.0) | ✅ | ✅ | none needed |
| `IntentDialog(full:supporting:)` (iOS 16.0) | ✅ | ✅ | none needed |
| `RelevantIntentManager` / `RelevantIntent` (iOS 17.0) | ✅ | ✅ | none needed |
| `AppEntityUIElement` / `UIView.appEntityUIElementProvider` (iOS 18.4) | ❌ | ✅ | `#if compiler(>=6.4)` in the plugin: documented as iOS 18.4, absent from 26.5 |
| `IntentValueRepresentation` | ❌ | ✅ (`anyAppleOS 26.4`) | `#if` — the back-dated availability is a trap, the symbol is absent from 26.5 |
| `LongRunningIntent` / `CancellableIntent` / `IntentExecutionTargets` | ❌ | ✅ | `#if` |
| `EntityCollection` / `AppUnionValue` | ❌ | ✅ | `#if` |
| `SyncableEntity` / `SyncableEntityIdentifier` / `OwnershipProvidingEntity` | ❌ | ✅ | `#if` |
| `RelevantEntities` / `AppEntityContext` | ❌ | ✅ | `#if` |
| `SyncableEntityIdentifier` init `(local:stable:)` (#132) | ❌ | ✅ | `#if` |
| `IndexedEntityQuery` (`reindexEntities`/`reindexAllEntities`) | ❌ | ✅ | `#if` |
| `IntentParameter.requestValue(_:)` (iOS 16.0) | ✅ | ✅ | none needed (#131) |
| `GeoToolbox.PlaceDescriptor` (iOS 26.0) | ✅ | ✅ | only the `ValueRepresentation` around it needs `#if` |
| `IntentCurrencyAmount` (iOS 16.0) | ✅ | ✅ | exists, but **not exportable** — see below |

**27.3 SDK additions (Xcode 27.3 beta, audited 2026-11-06).** The 27.0–27.2
SDKs lack these, so they need a second gate. `canImport(AppIntents, _version:
301.2)` is it (27.3 ships AppIntents 301.2.x, 27.2 ships 301.1.x; both use Swift
6.4.2, so `compiler(>=)` can't tell them apart). Generated code combines it with
the usual flag: `#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2)`.
`SwiftGenerator.sdk273Condition` holds the literal.

| Symbol | 27.2 SDK | 27.3 SDK | Status |
|---|:--:|:--:|---|
| `video` schema domain (iOS/tvOS/visionOS 27.3, not macOS/watchOS) | ❌ | ✅ | done (#201); an intent taking a video entity follows it into the 27.3 branch |
| `ToolIntent` (iOS/macOS/visionOS 27.3, not watchOS/tvOS) | ❌ | ✅ | done (`tool` flag, #200); additive extension. **A primary-domain schema + `ToolIntent` drops the target's metadata**, so `tool` + `schema` is a generation error except in the Shortcuts-only domains (`_shortcutsOnlySchemaDomains`), where Apple documents the combination |
| `@Property(title:description:)` (all platforms 27.3) | ❌ | ✅ | done (`property-description` flag, #200, ADR 0012). A stored property cannot be newer than its struct, so the entity, its additive blocks, every intent that takes it and that intent's App Shortcut all move to 27.3. The shortcut sits behind `if #available`, which `AppShortcutsBuilder` accepts only from iOS 17.4, so the generator emits its own builder (`AvailabilityShortcutsBuilder`) there. **Ask `_entityCondition(info)` / `_entityAvailability(info)` for anything that names an entity**, not the schema-only `_wwdcCondition` |
| `@Property(authenticationPolicy:)`, `AppEntity.authenticationPolicy` (all platforms 27.3) | ❌ | ✅ | done (`authentication-policy` flag, #200, ADR 0012 addendum). **A branch that cannot name the policy must not expose the property**: `EntityInfo.requiresAuthentication(prop)` decides, in the stable output too |
| `GenerableEntity` / `@AppEntity(.generable)` (iOS/macOS/visionOS 27.3, not watchOS/tvOS) | ❌ | ✅ | done (`generable` flag, #200) for `@GenerableEntitySpec` intent parameters. Anything that names one takes its gate: add its excluded platforms to `_intentExclusions`, which `_mergeExclusions` unions with the others |
| `SnippetRepresentableEntity` / `CardSnippet` (all platforms 27.3) | ❌ | ✅ | done (`entity-snippet` flag, #202) for `@EntitySpec(snippet:)`; additive extension, `.standard` family only (ADR 0007) |
| `DeleteIntent.Target`, `EntityCollectionSearchCriteria` (declared `anyAppleOS 27.0` but first present in 27.3) | ❌ | ✅ | not needed: codegen emits neither `DeleteIntent` nor a search-criteria parameter (#202) |
| `IntentVisibility` | ❌ | ✅ | not yet (#200) |

`AppEntityContext` still has exactly one factory in the RC (`.audio(_:)` →
`AudioContext.nowPlaying`), so a "typed context catalog" would have one member.
`RelevantEntities`' `removeEntities` / `removeAllEntities` (both overloads) are
exposed as of #133 (`removeRelevantEntities` / `removeAllRelevantEntities`).

**Existence is not usability.** `ValueRepresentation(exporting:)` lives in two
constrained extensions only — `where IntentValue: _SystemIntentValue` and
`where IntentValue == IntentPerson`. A type can be in the SDK for a decade and
still be unusable there: `IntentCurrencyAmount`, `IntentFile` and
`EntityCollection` are `_IntentValue` but not `_SystemIntentValue`, so they
cannot be export targets. When adding to a catalog-shaped feature, **read the
`where` clause of the API you are calling**, not just the type's availability.

### TDD Approach
Follow Red-Green-Refactor:
1. Write failing test
2. Implement minimum code to pass
3. Refactor while keeping tests green

### Git Commits
Use conventional commit prefixes:
- `feat:` new features
- `test:` test additions
- `fix:` bug fixes
- `refactor:` code improvements
- `docs:` documentation
- `chore:` maintenance

**Important**: Always commit changes BEFORE testing on device/simulator. This ensures:
1. Changes are saved even if testing reveals issues
2. Easy rollback if needed
3. Clear separation between implementation and debug iterations

## Key Files for Each Task

### Adding New Annotations
1. `packages/app_intents_annotations/lib/src/annotations/` - Add annotation class
2. `packages/app_intents_annotations/lib/app_intents_annotations.dart` - Export
3. `packages/app_intents_annotations/test/` - Add tests

### Extending Codegen
1. `packages/app_intents_codegen/lib/src/analyzer/` - Add analyzer
2. `packages/app_intents_codegen/lib/src/generator/` - Add generator
3. `packages/app_intents_codegen/lib/src/builder.dart` - Integrate with builder
4. `packages/app_intents_codegen/lib/src/cli/analyze_sources.dart` - Surface it to the CLIs
5. `packages/app_intents_codegen/test/` - Add tests

### Widget Extension Codegen (#98)
1. `packages/app_intents_annotations/lib/src/annotations/widget_configuration_spec.dart`
2. `packages/app_intents_codegen/lib/src/analyzer/widget_configuration_analyzer.dart`
3. `packages/app_intents_codegen/lib/src/generator/widget_swift_generator.dart`
4. `packages/app_intents_codegen/bin/generate_widget_swift.dart` - CLI entrypoint
5. `app/ios/TaskWidget/README.md` - Xcode wiring for the example app

### Extending Plugin
1. `packages/app_intents/lib/app_intents_platform_interface.dart` - Add abstract method
2. `packages/app_intents/lib/app_intents_method_channel.dart` - Implement
3. `packages/app_intents/lib/app_intents.dart` - Expose in public API
4. `packages/app_intents/ios/app_intents/Sources/app_intents/AppIntentsPlugin.swift` - iOS implementation
5. `packages/app_intents/test/` - Add tests

### iOS Native (Swift Package)
1. `packages/app_intents/ios/app_intents/Sources/AppIntentsBridge/` - Swift source files
2. `packages/app_intents/ios/app_intents/Tests/AppIntentsBridgeTests/` - Swift tests
3. `packages/app_intents/ios/app_intents/Package.swift` - Package manifest (`app-intents` + `AppIntentsBridge` products)
4. `packages/app_intents/ios/app_intents_bridge.podspec` - Standalone pod for the same sources
5. `Package.swift` (repo root) - Mirror manifest so `.package(url:)` resolves

## Runtime flow and app wiring

How a call travels from Siri / Shortcuts / an AI agent to a Dart handler, per
execution mode, is in `docs/architecture.md` ("Data Flow") and `docs/usage.md`
("Execution Modes"). The AppDelegate and `MainApplication` wiring an app needs is
in `docs/usage.md` ("Platform Configuration", "App Groups and AppDelegate wiring").

#### Key Integration Points
- **iOS: FlutterBridge ↔ AppIntentsPlugin**: Wired via `setIntentExecutor()`, `setEntityQueryExecutor()`, and `setSuggestedEntitiesExecutor()` in AppDelegate
- **Android: AppFunctionsBridge ↔ AppIntentsPlugin**: Wired via `AppFunctionsBridge.initialize(channel, executionTimeoutMillis = …)` in MainApplication (process start; AppFunctions calls launch no activity) (the timeout is optional; unbounded by default)
- **MethodChannel name**: `"app_intents"`
- **Method names**: `executeIntent`, `queryEntities`, `getSuggestedEntities`; native → Dart: `intentCancelled`

## Development Commands

Use the Makefile for common tasks:

```bash
make help          # Show all available commands
make ios           # Build and run Example App on iOS simulator
make ios-build     # Build iOS app only (no run)
make android       # Build and run Example App on Android emulator/device
make android-build # Build Android APK only (no run)
make codegen       # Run Dart code generation (build_runner)
make swift-gen     # Generate Swift code from annotations
make widget-gen    # Generate Widget Extension Swift (WidgetConfigurationIntent)
make kotlin-gen    # Generate Kotlin code for Android AppFunctions
make test          # Run all tests
make clean         # Clean build artifacts
```

Or use the scripts directly with options:

```bash
./scripts/run_ios.sh                    # Build and run on iOS simulator
./scripts/run_ios.sh --no-run           # Build only
./scripts/run_ios.sh --release          # Release build
./scripts/run_ios.sh -d <DEVICE_ID>     # Specify device

./scripts/run_android.sh                # Build and run on Android
./scripts/run_android.sh --no-run       # Build APK only
./scripts/run_android.sh --release      # Release build
./scripts/run_android.sh -d <DEVICE_ID> # Specify device
```

## Running Tests

```bash
# All tests via Makefile
make test

# Or individually:
dart test packages/app_intents_codegen
dart test packages/app_intents_annotations
cd packages/app_intents && flutter test
cd app && flutter test
xcodebuild test -scheme AppIntentsBridge -destination "platform=iOS Simulator,name=iPhone 17 Pro,OS=latest"
```

## Running Analysis

```bash
dart analyze packages/app_intents_codegen/lib
dart analyze packages/app_intents_annotations/lib
cd packages/app_intents && flutter analyze
```

## Generated code

The expected output for each generator is in the golden tests under
`packages/app_intents_codegen/test/` and, for readers, in `docs/usage.md`
("Generated Files (Expected)"). Golden tests only assert strings: check generated
Swift with `scripts/verify_experimental_swift.sh` and generated Kotlin by running
`generate_kotlin` (as CI does), then a real `flutter build apk` plus the KSP asset
check above; without the regeneration the build compiles the old example output.

## Keeping this guide current

This file holds what an agent must know before touching the code: design
decisions, conventions, gotchas and duplicated literals. Put everything else
where it is read:

| Content | Location |
|---|---|
| A non-obvious API behaviour or convention | this file → Code Conventions |
| Progress, history, bisection results | `docs/implementation-status.md` |
| Design rationale | `docs/architecture.md`, `docs/adr/` |
| User-facing setup and usage | `docs/usage.md` (and `docs/usage.ja.md`) |
| Package dependencies | `docs/packages.md` |
| Release steps | `RELEASING.md` |

When a rule here stops being true (a toolchain fix, an SDK change), delete it or move its history to `docs/implementation-status.md` rather than adding a "resolved" note.

## Repository-wide rules

- **Name branches by role**: `feature/`, `fix/`, `chore/`, `docs/`, `refactor/`, `release/x.y.z` plus a short description (e.g. `fix/android-timeout`). Do not use `claude/...` or other auto-generated names.
- **Release notes get a warm opening line, in English**: GitHub Release bodies start with one friendly sentence for users (what the release makes nicer) before the list of changes, and the whole Release is written in English (OSS). The dev-null.sh post stays Japanese via a hidden `<!-- devnull: ... -->` comment (see `RELEASING.md`). `CHANGELOG.md` stays factual.
- **Clean up after yourself**: delete merged or abandoned work branches (remote too), temp files and build outputs when the work is done. Never delete `main` or a branch with an open PR.
