## 0.24.0

> **Action required if you set `AppIntentsPlugin.onscreenEntityBinder`.** It is gone. Remove your assignment,
> regenerate your Swift and call the generated `registerOnscreenEntities()` in `AppDelegate` instead. It needs only
> `if #available(iOS 17.0, *)`, so put it outside `#if APP_INTENTS_WWDC26` (#56).

- iOS: the system can tell which entities are on screen (#56). `setOnscreenEntity` puts an `NSUserActivity` that names the entity on the Flutter view controller's `userActivity` (iOS 18.2+), and the new `OnscreenEntityRegion` widget (or `AppIntents().setOnscreenEntities`) reports the entities of a list and where they are (iOS 18.4+; built with Xcode 27 or later, and nothing is reported otherwise). Both need the generated `registerOnscreenEntities()`. Checked on an iPhone with iOS 27.3.1: Siri resolved "this" to the entity of a screen wrapped in one `OnscreenEntityRegion`, with `ToolIntent` added to the intent, which works only in development and internal TestFlight builds so far. Pointing at a row in a list and `setOnscreenEntity` have not been tried on a device yet.
- iOS: `AppIntentsBridge` gained `FlutterBridge.invokeNative(intent:params:)`, which generated Swift calls for Swift-implemented intents. It runs a handler registered with `registerHandler` and never falls back to Flutter (#227).
- iOS: `AppIntentsBridge` gained `DartDate.parse(_:)`, which generated Swift calls to read a `DateTime` written with `toIso8601String()`.

## 0.23.0

- Version bump to align with `app_intents_codegen`.
- No API changes

## 0.22.0

- Version bump to align with `app_intents_codegen`.
- No API changes

## 0.21.1

- Android: `AppIntentsPlugin.shared` no longer becomes `null` when some other Flutter engine detaches. It now points at the most recently attached engine that is still attached, so host code reading it keeps working in apps that run more than one engine.
- Verified on Flutter 3.50 / Dart 3.14 (CI now runs on 3.50.0). The minimum stays Flutter 3.44 / Dart 3.12.

## 0.21.0

- Android: `pendingActionsStream.listen` no longer reports `MissingPluginException (No implementation found for method listen on channel app_intents/pending_actions)`. The plugin now registers the `app_intents/pending_actions` event channel on Android too; it never emits, because pending actions are iOS-only. The error went through `FlutterError.reportError`, so crash reporters recorded it as a fatal error on every launch of an app that listens on all platforms (the example app included).
- New `package:app_intents/testing.dart`: `AppIntentsHarness` lists and runs the registered Dart handlers under plain `flutter test`, through the same channel entry iOS and Android use. With the manifest from `app_intents_codegen:describe` it reports declared intents without a handler and validates params against their JSON Schema. See `docs/usage.md` → "Testing intents without a device" (#203).
- `MethodChannelAppIntents` exposes the registered identifiers (`registeredIntentIdentifiers` and friends) and `attachMethodCallHandler()`; `handlerRegistrationTimeout` is no longer `@visibleForTesting`.

## 0.20.0

> **Action required on Android: wire `AppFunctionsBridge` in your `Application`, not in `MainActivity`.**
> An AppFunction call starts the app's process without launching an Activity, so a bridge wired in
> `MainActivity` is not ready and the call fails with `AppFunctionsBridge not initialized` whenever the
> app is not already running. Call `AppIntentsPlugin.startEngine(this) { AppFunctionsBridge.initialize(it) }`
> from `Application.onCreate` and return `AppIntentsPlugin.DEFAULT_ENGINE_ID` from
> `MainActivity.getCachedEngineId()`. See `docs/usage.md`.

- **Requires Flutter 3.44+ / Dart 3.12+.** The Android plugin no longer applies the Kotlin Gradle Plugin (`kotlin-android`) and builds with AGP's built-in Kotlin, as Flutter will drop support for plugins that apply KGP. Hosts on Flutter 3.47+ can set `android.builtInKotlin=true`; on 3.44–3.46 keep `android.builtInKotlin=false` and apply `kotlin-android` in the app.
- An incoming intent now waits up to 5 seconds (`handlerRegistrationTimeout`) for its handler to be registered, instead of failing at once with `handlerNotFound`. A cold start (an Android AppFunction or an iOS background intent waking the app) can deliver the call while `main()` is still awaiting setup.
- Android: `AppIntentsPlugin.startEngine(context) { AppFunctionsBridge.initialize(it) }` starts and caches a Flutter engine and hands its `app_intents` channel to the callback. Call it from `Application.onCreate` and return `AppIntentsPlugin.DEFAULT_ENGINE_ID` from `MainActivity.getCachedEngineId()`: an AppFunction call starts the process without an Activity, so a bridge wired in `MainActivity` is not ready in time. The docs and the example app use it.

## 0.19.1

- Version bump to align with `app_intents_codegen` (docs now target `androidx.appfunctions` 1.0.0-beta01).
- No API changes

## 0.19.0

> **Action required on Android: the plugin moved to the `dev.touyou.app_intents` package (#155).**
> If native code such as `MainActivity` references `AppIntentsPlugin`, change the import to
> `import dev.touyou.app_intents.AppIntentsPlugin` and run `flutter pub get`.

> **Action required on Android: the AppFunctions `<service>` must carry
> `android:enabled="@bool/app_intents_app_functions_service_enabled"` and `tools:targetApi="36"` (#156).**
> The plugin ships the bool (`false`, `true` from API 36), so the host app no longer has to raise `minSdk` to 36.
> See `docs/usage.md` for the full manifest entry.

> **`AppIntentErrorCode` gained values (#157).** An exhaustive `switch` over it needs the new cases.

- `AppIntentErrorCode.notFound` / `alreadyExists` / `denied` / `permissionRequired` / `notSupported` / `disabled` / `limitExceeded`. An `AppIntentError` thrown from a Dart handler now reaches native code with its own code on both platforms, instead of Flutter's fixed `"error"`. `details` is forwarded only when the method channel can encode it (#157).
- Android: with Kotlin generated by codegen 0.19.0, `AppIntentExecution.current` is non-null in every handler. `isCancelled` / `cancelled` report a caller's cancellation or the opt-in timeout (`IntentCancellation.reason` is `cancelled` or `timeout`). `AppIntentExecution.requestValue` resolves to `null` (AppFunctions cannot prompt), and `reportProgress` does nothing (#158).
- `onIntentExecution` listeners no longer see the reserved `_executionId` key in the params, on either platform (#158).
- iOS: `FlutterBridge.setExecutorWaitTimeout(_:)` changes how long intents and entity, suggested-entity and value queries wait for the Flutter executor (`FlutterBridge.defaultExecutorWaitTimeout`, 5 seconds). The current value is readable as `executorWaitTimeout` (#160).

## 0.18.0

> **Action required if you declare `@AppShortcutsProvider` with an entity parameter in a phrase.**
> Call the newly generated `AppShortcuts.registerParameterUpdater()` from AppDelegate, after
> `AppIntentsPlugin.configure(appGroupIdentifier:)` and the FlutterBridge executors. Without
> it the phrase never appears: the system shows it only after it has fetched the entities once (#149).

- iOS: `AppIntentsPlugin.registerShortcutParameterUpdater(entityCacheKeys:_:)`. It refreshes App Shortcut parameters once on registration, and again after every Dart `setCachedValue` / `clearCachedValue` on one of the entity cache keys, once the write has landed (#149).
- `AppIntents().updateAppShortcutParameters()` refreshes them from Dart. On iOS it throws `SHORTCUT_UPDATER_NOT_CONFIGURED` when the updater was never registered; on Android it does nothing (#149).
- `onIntentExecution` keeps requests emitted before the stream has ever had a listener (up to 16) and replays them, in order, to the first subscriber. On a cold start, a widget that navigates in response to an intent no longer misses the intent `processPendingActions()` dispatched from `main()`. Once anyone has listened, unheard requests are dropped as before, so stale intents are never replayed (#150).

## 0.17.0

> **Action required if you wired relevant-entity donation (#55).**
> `AppIntentsPlugin.relevantEntitiesDonationForwarder` and the closure passed to
> `FlutterBridge.registerRelevantEntitiesDonator` gain an `operation` argument.
> Update the AppDelegate wiring — see `docs/usage.md`.

- `AppIntentExecution.current` — inside a long-running intent's handler: `reportProgress` / `reportProgressUnits`, `isCancelled` / `cancelled`, and `requestValue<T>(parameter)` (#130, #131, ADR 0010). `AppIntents().onIntentCancellation` observes cancellations from outside the handler.
- `AppIntents().registerValueImportHandler` (#129).
- `AppIntents().removeRelevantEntities` / `removeAllRelevantEntities` and `RelevantEntitiesOperation` (#133).
- iOS: `FlutterBridge.beginExecution` / `endExecution` / `updateProgress` / `requestValue` / `setCancellationNotifier`, plus `AppIntentsPlugin.intentProgressForwarder` / `intentValueRequestForwarder` to wire in AppDelegate.

## 0.16.0

- `RelevantIntentDonation.toMap()` encodes `DateTime` parameter values as ISO-8601 strings; Flutter's standard method-channel codec cannot carry a `DateTime`, so a donation with one would have thrown before reaching iOS.
- `AppIntents().donateRelevantIntents(...)` with `RelevantIntentDonation` / `RelevantContextSpec` (#55, ADR 0009). Each call replaces the app's entire set of relevant widget intents; an empty list clears it. iOS-only. `RelevantContext.location(_ exact: CLRegion)` is deliberately not exposed — a `CLRegion` cannot be rebuilt from a map.
- iOS: `FlutterBridge.setRelevantIntentDonator` / `donateRelevantIntents` and `AppIntentsPlugin.relevantIntentDonationForwarder`. `AppIntentsBridge` still imports only Foundation — the closure, not the actor, names `RelevantIntent`.
- `intentResultPayload(Object?)` — normalizes an intent handler's return value (a `Map`, anything with `toJson()`, or `null`) into the map a generated snippet template reads. Throws `ArgumentError` on anything else rather than yielding a silently empty card.

## 0.15.0

- **Fix: on the CocoaPods route the module was named `app_intents_bridge`, so `import AppIntentsBridge` did not resolve (#105).** `app_intents_bridge.podspec` now declares `s.module_name = 'AppIntentsBridge'`, so all three routes take the same import line — the one every `generate_widget_swift` output emits. The old failure was easy to misread: the import itself often reported nothing and only the types surfaced, as `Cannot find 'AppIntentsEntityCache' in scope`. Verified by reading the generated modulemap, which now says `framework module AppIntentsBridge`.
- **`AppIntentsBridge` is now a second product of the plugin's own Swift package** rather than a separate package beside it (#102 follow-up). This is what lets an app that has moved off CocoaPods reach it: Flutter's Swift Package Manager integration symlinks each plugin at `ios/Flutter/ephemeral/Packages/.packages/<plugin_name>`, which is the only stable path a downstream Xcode project can name, and Xcode normalizes local-package paths lexically so a `../` hop out of that symlink does not resolve. The recommended route is now:

  *File → Add Package Dependencies… → Add Local…* → `ios/Flutter/ephemeral/Packages/.packages/app_intents` → add the **`AppIntentsBridge`** library (not `app-intents`, which links Flutter).

  The path needs no Podfile, and it survives `app_intents` upgrades. The CocoaPods pod and the root-manifest `.package(url:)` route are unchanged and still work.

  **Migration**: if you added the package by path in 0.14.0 (`ios/.symlinks/plugins/app_intents/ios/AppIntentsBridge`), re-point it at `ios/Flutter/ephemeral/Packages/.packages/app_intents` and select the `AppIntentsBridge` library. CocoaPods and `.package(url:)` users need no change beyond the version bump.

## 0.14.0

- **Fix: `AppIntentsBridge` could not be reached from a downstream app (#102).** The Swift package now ships **inside this pub package** at `ios/AppIntentsBridge/`, so `import AppIntentsBridge` — which the `generate_widget_swift` output requires — resolves without a separately versioned dependency. Three consumption routes, all building the same sources:
  - **Local Swift package** — add `ios/.symlinks/plugins/app_intents/ios/AppIntentsBridge` via *File → Add Package Dependencies… → Add Local…*.
  - **CocoaPods** — new standalone `app_intents_bridge` podspec (no Flutter dependency, so an App Extension target can take it): `pod 'app_intents_bridge', :path => '.symlinks/plugins/app_intents/ios'`.
  - **Remote Swift package** — the repository root manifest still exposes the same `AppIntentsBridge` product for `.package(url:)`.

  `app_intents.podspec` deliberately does not include these sources, so a target may take both pods without duplicate symbols. Previously the package lived only in the repository's `ios-spm/` subdirectory, which neither pub nor CocoaPods shipped and which SPM cannot resolve over a Git URL.
- Docs: `AppIntentsEntityCacheKey.forEntity` now states that its result is the **cache key**, not the raw `UserDefaults` key — the plugin namespaces it as `app_intents.<storageIdentifier>.cache.<cacheKey>`. Reading with the un-namespaced key returns `nil` silently, which only surfaces as an empty widget configuration picker (#102). Same note added to `docs/usage.md`.

## 0.13.0

- `AppIntentsEntityCacheKey.forEntity` — Dart-side mirror of the App Group cache key used by the persisted-entity fallback, so the key is no longer an undocumented internal string that callers must hand-write (#97). Symmetric with `AppIntentsEntityCache` / `AppIntentsCachedEntity` in the `AppIntentsBridge` Swift package, which lets an App Extension (e.g. a Widget Extension, which cannot start a Flutter engine) read the cached entity list.
- Fixes the iOS podspec version, which was left at `0.11.0` during the 0.12.0 release.

## 0.12.0

- New API `AppIntents().donateIntent(identifier, params)` (#55): wraps `AppIntent.donate()` (stable iOS 16+) so the Dart side can record an executed intent for Siri / Apple Intelligence to learn from. The call is forwarded through `AppIntentsPlugin.intentDonationForwarder` (set in AppDelegate, mirroring `relevantEntitiesDonationForwarder`) to `FlutterBridge.shared.donateIntent`, which invokes the per-intent reverse-executor emitted by `@IntentSpec(donatable: true)` codegen. iOS-only; a no-op on other platforms.
- iOS native:
  - `AppIntentsPlugin.intentDonationForwarder` static hook for AppDelegate wiring. The `donateIntent` MethodChannel case returns `DONATION_NOT_CONFIGURED` when the forwarder is not set.
  - `FlutterBridge.shared.registerIntentDonator(intentIdentifier:_:)` / `donateIntent(intentIdentifier:params:)` / `hasIntentDonator(for:)`; the donators dictionary is cleared by `clearExecutors()` alongside the other executor slots.
- Docs (`docs/usage.md`): adds the `intentDonationForwarder` wiring example next to the existing `relevantEntitiesDonationForwarder` block, plus the matching `register<Intent>Donator()` call site.

## 0.11.0

- WWDC26 experimental bridges (opt-in; exercised only when experimental Swift generation is enabled):
  - IntentValueQuery (#51): `registerValueQueryHandler` + platform `queryValuesAsync` (generic inbound value query; visual variant out of scope).
  - Donations & discovery (#55): `donateRelevantEntities(id, entities, context:)` via a reverse executor, wired through `AppIntentsPlugin.relevantEntitiesDonationForwarder`.
  - Onscreen awareness scaffold (#56): `setOnscreenEntity(typeId, instanceId, title:)` / `clearOnscreenEntity()` backed by `NSUserActivity`, plus `AppIntentsPlugin.onscreenEntityBinder`.
  - Extended the platform interface, method channel, and iOS `AppIntentsPlugin.swift` accordingly.
- Docs: fix the Android setup README (`compileSdk`/`targetSdk` 37, `minSdk` 36 — the previous "36" would fail the `appfunctions:1.0.0-alpha09` AAR-metadata check) and replace the placeholder example app READMEs with real content.

## 0.10.1

- Fix Android build on Kotlin 2.3+ / AGP 9.1.0+: migrate the plugin's `android/build.gradle.kts` from the deprecated `kotlinOptions` DSL to the modern `compilerOptions` DSL (#20, thanks @cpbritton)
  - The `kotlinOptions` block now causes "Script compilation errors" with recent Kotlin Gradle Plugin / AGP toolchains; `compilerOptions { jvmTarget.set(JvmTarget.JVM_17) }` is the supported replacement
- Maintenance: dependency bumps and OSS infrastructure hardening (CI, issue/PR templates, Dependabot)

## 0.10.0

- Add Swift Package Manager (SPM) support for the iOS plugin (#29)
  - New manifest at `ios/app_intents/Package.swift`; native sources moved to `ios/app_intents/Sources/app_intents/` (SPM-standard layout)
  - `app_intents.podspec` now points `source_files`/`resource_bundles` at the shared `Sources/` location, so CocoaPods and SPM build the same files (both remain supported during the transition)
  - Fixes Flutter reporting `app_intents` as "does not support Swift Package Manager" when host apps enable SPM
  - Host apps that enable SPM need Flutter 3.24+ (the minimum for app-side SPM); CocoaPods users are unaffected and the package's `flutter: '>=3.3.0'` constraint is unchanged
  - The privacy manifest is now actually bundled (it was previously present but commented out in the podspec)
- Declare the `NSPrivacyAccessedAPICategoryUserDefaults` required-reason API in `PrivacyInfo.xcprivacy`
  - Reason `CA92.1` (UserDefaults accessible only to the app itself — the `UserDefaults.standard` fallback) and `1C8F.1` (UserDefaults shared within the App Group — `UserDefaults(suiteName:)` used for cross-process cache/EntityQuery data)
  - Required for App Store review of downstream apps that bundle the plugin via SPM or CocoaPods

## 0.9.0

- No plugin API changes; version bump aligns with codegen `0.9.0` which adds EntityQuery cold-start fallback via App Group `UserDefaults` (#26) and the `@AppShortcutsBuilder` annotation in generated Swift (#25)

## 0.8.0

- No plugin API changes; version bump aligns with the AppFunctions alpha09 upgrade in `app_intents_codegen` (#23)
- Note for downstream Android users: bumping the generated Kotlin to alpha09 requires the host app to use AGP 9.1.0+, Gradle 9.3.1+, `compileSdk = 37`, and the `android.newDsl=false` / `android.builtInKotlin=false` shims in `gradle.properties`. See `docs/usage.md` for the full migration.

## 0.7.8

- Fix: Android `AppIntentsPlugin` now handles iOS-only cache methods as no-ops instead of throwing `MissingPluginException` (#22)
  - `getCachedValue`, `setCachedValue`, `clearCachedValue`, `configureStorage`, and `processPendingActions` return `null` on Android
  - Prevents silent failures in release builds where `PlatformDispatcher.onError` may swallow the exception
  - Cross-platform callers no longer need to wrap each invocation in try-catch or guard with `Platform.isIOS`

## 0.7.7

- Fix: Return empty list instead of throwing when entity query handler is not yet registered
  - iOS may issue entity queries (Spotlight indexing, Siri Suggestions) before Dart-side handlers are registered
  - `handleEntityQuery()` and `handleSuggestedEntitiesQuery()` now return `[]` for unregistered entities
  - The next query after handler registration returns real data

## 0.7.6

- Fix: Use App Group UserDefaults to prevent cross-process data resets on iOS
  - App Intents running in extension processes (`WFIsolatedShortcutRunner`) now share storage with the main app
  - Cache key prefix uses stable identifier instead of `Bundle.main.bundleIdentifier` (which differs across processes)
  - Added `synchronize()` after all UserDefaults read/writes for cross-process reliability
  - Added validation and error logging for invalid App Group identifiers
  - Added error logging for JSON serialization/deserialization failures in pending actions
- Add: `configureStorage(appGroupIdentifier:)` API for Dart-side App Group configuration (iOS only, no-op on other platforms)
- Add: `AppIntentsPlugin.configure(appGroupIdentifier:)` static method for Swift-side configuration
- **Note**: Existing cache keys from pre-0.7.6 are preserved when `storageIdentifier` is not set.
  If you use extension processes where `Bundle.main.bundleIdentifier` differs, set
  `storageIdentifier` explicitly in `configure()` to ensure consistent cache key prefixes.

## 0.7.5

- No API changes; version bump to align with codegen bug fix release

## 0.7.4

- No API changes; version bump to align with codegen bug fix release

## 0.7.3

- No API changes; version bump to align with codegen bug fix release

## 0.7.2

- No API changes; version bump to align with codegen bug fix release

## 0.7.1

- No API changes; version bump to align with codegen bug fix release

## 0.7.0

- No API changes; version bump to align with codegen package (xcstrings generation feature)

## 0.6.2

- Fix: Safe casts for all MethodChannel input — prevents crash on malformed native data
- Fix: Pending actions now use a queue (array) instead of single slot — no more silent drops on concurrent intents
- Fix: `processPendingActions()` now processes all queued actions in a loop
- Fix: Sanitize error messages across trust boundary — internal exception details no longer leak to native side
- Fix: Add bundle-ID-qualified prefix for UserDefaults cache keys to avoid namespace collisions
- Add: `FlutterBridge.clearExecutors()` for invalidating stale executors after Flutter engine restart

## 0.6.1

- Documentation fixes: correct outdated code examples and API references

## 0.6.0

- Version bump to align with annotations/codegen packages
- No API changes

## 0.5.2

- No API changes; version bump to align with other packages

## 0.5.1

- No API changes; version bump to align with codegen package

## 0.5.0

- Version bump to align with annotations/codegen packages
- No API changes

## 0.4.0

- Add caching API: `getCachedValue()`, `setCachedValue()`, `clearCachedValue()`
- Add `processPendingActions()` for delivering cached intent actions after Flutter startup
- Add `pendingActionsStream` via FlutterEventChannel for buffered pending action notifications
- iOS Plugin: `setPendingAction()` for caching intent params in UserDefaults
- iOS Plugin: `PendingActionStreamHandler` with thread-safe buffered push
- Fix: Return action data directly from `processPendingActions` instead of nested MethodChannel call

## 0.3.0

- Add Android AppFunctions support via `AppIntentsPlugin.kt`
- Register Android platform in `pubspec.yaml` (`com.example.app_intents`)
- MethodChannel bridge for Android AppFunctions ↔ Flutter communication
- Update documentation for cross-platform support

## 0.2.1

- Fix podspec: update iOS platform from 13.0 to 17.0
- Fix podspec: update Swift version from 5.0 to 5.9
- Documentation updates

## 0.2.0

- **BREAKING**: Raise iOS minimum to 17.0
- No API changes; version bump to align with annotations/codegen packages

## 0.1.0

- Initial release
- Intent handler registration via `registerIntentHandler`
- Entity query handlers via `registerEntityQueryHandler` and `registerSuggestedEntitiesHandler`
- Intent execution stream via `onIntentExecution`
- iOS 17+ App Intents framework integration
