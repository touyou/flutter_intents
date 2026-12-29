# Implementation status and history

What has been built, what is left, and how the toolchain constraints were found.
Past entries are a record: the current rules live in `CLAUDE.md` (agent guide),
`docs/usage.md` and the ADRs in `docs/adr/`. Add new entries at the top of
"Completed", newest first.

## Completed
- **Siri AI, part 4: lists and nested generable entities (#200, 2026-12-30)**
  - A `@GenerableEntitySpec` property can be another generable class or a `List` of any supported type (`GenerablePropertyInfo.isList` / `elementType` / `generable`). Every generator takes nested classes from `generablesOf`. A class that contains itself is a generation error.
  - Android: AppFunctions takes a `List` only of objects, so `List<int>` / `List<double>` / `List<bool>` become `IntArray` / `DoubleArray` / `BooleanArray`. Checked with appfunctions 1.0.0 by reading the XML that KSP writes: nested classes, lists and arrays are all registered with their descriptions, from a class-level `@param` tag as well as from KDoc on the property. The generator writes the latter, the form Android's guide asks for.
- **Siri AI, part 3: generable entities (#200, 2026-12-28)**
  - `@GenerableEntitySpec` on a plain class → `@AppEntity(.generable)` on a `TransientAppEntity` behind `generable`, with the plain `TransientAppEntity` (iOS 16+) as the `#else`. It reaches the generators through the intent parameter that takes it (`IntentParamInfo.generableInfo`, like a union), so a class no intent uses is not emitted in Swift or Kotlin.
  - `video` is missing on macOS and watchOS, `.generable` on watchOS and tvOS, so one intent can need both. The 27.3 gate is now a set of excluded platforms merged over everything the declaration names (`_mergeExclusions`).
  - Not supported: `@EntitySpec` properties.
- **Siri AI, part 2: entity property descriptions (#200, ADR 0012, 2026-12-28)**
  - `@EntityProperty(description:)` → `@Property(title:description:)` behind `property-description`. The 27.3 gate used to be decided from the schema string alone; it is now decided per entity (`_entityExclusions`), and intents, unions and App Shortcuts ask the entities they name.
  - Not supported on purpose: `visibility: .internal` (an unannotated field is already invisible to the system). Left for later: `authenticationPolicy:` on properties and entities, because a branch that cannot express it must not expose the field.
- **Siri AI, part 1: search keywords and app skills (#200, 2026-12-28)**
  - `@IntentSpec(searchKeywords:)` → `IntentDescription(_:searchKeywords:)`. iOS 16+, so it is emitted in the stable form.
  - App skills are documented in `docs/usage.md` ("App skills"), with no CLI. Xcode 27.3 has a Skills Bundle template that adds the bundle to Copy Bundle Resources, and it validates the frontmatter at build time, so a validator here would only repeat Xcode's rules and go stale when Apple changes them.
  - Checked against Apple's 27.3 release documentation: the tool, generable-entity and property-metadata APIs carry no beta label and may ship in App Store builds, where the system ignores them. Adding any tool hides the app's App Shortcuts from Siri.
- **Headless test harness (#203, 2026-11-07)**
  - `package:app_intents/testing.dart` → `AppIntentsHarness`: installs a fresh `MethodChannelAppIntents` subclass as the platform, and delivers every call by **encoding it with `StandardMethodCodec` and pushing it onto `ServicesBinding.instance.channelBuffers`** (`app_intents` channel) — the entry the engine uses for a native message. So codec failures (a `DateTime` in a result → code `error`) and `AppIntentError` codes behave as on a device; the harness never calls a handler directly. Outgoing calls (progress, `requestValue`, cache, donations) are overridden in the subclass and answered in memory, so `flutter_test` is **not** a dependency of the plugin.
  - Register handlers **after** constructing the harness (each `MethodChannelAppIntents` takes the channel over in its constructor); `dispose()` restores the previous instance and re-attaches it with `attachMethodCallHandler()`.
  - `dart run app_intents_codegen:describe [-o file]` (`ManifestGenerator`) emits the manifest: per intent a JSON Schema of the **wire** params (what `…Params.fromMap` reads, keyed by field name: DateTime → ISO string, Duration → int µs, entity → id, union → `{_type, id}`, value-state → sibling `<field>State`), `additionalProperties: false`; per entity a schema requiring the id/title keys. The validator in `lib/src/testing/schema_validator.dart` only knows the keywords the generator emits — **extend both together**. `formatVersion` must be bumped on a shape change.
  - Example app: `app/test/app_intents.json` (regenerate with `make describe`; CI diffs it) and `app/test/app_intents_harness_test.dart`; CI now runs `flutter test` in `app/`.
- **Android per-call timeout + cancellation forwarding (2026-10-12)**
  - The generated `AppFunctionsBridge.executeIntent` wraps the MethodChannel call in `withTimeout` **only when the host opted in** (`initialize(channel, executionTimeoutMillis = …)`; `Long?`, `null` by default = unbounded like iOS; must be positive when set, `require`d). Unbounded is the default because Dart cancellation is cooperative: a timed-out handler usually still commits its side effect, and a retrying agent would duplicate it. The bridge sends `_executionId` with **every** call, so `AppIntentExecution.current` is non-null in every Android handler. Intents with `@IntentSpec(longRunning: true)` are exempt: the generated function passes `longRunning = true` and the bridge skips `withTimeout` for them. The Dart side strips `_executionId` before `onIntentExecution` listeners see the params (both platforms). `cont.invokeOnCancellation` posts `intentCancelled` (`reason` = `timeout` / `cancelled`) to Dart through `Handler(Looper.getMainLooper())`, reusing the #130 protocol unchanged: no new Dart plumbing.
  - `TimeoutCancellationException` **is a `CancellationException`**, and the KSP dispatcher (`AppFunctionServiceDelegate`) turns any `CancellationException` into `AppFunctionCancelledException`, i.e. "the caller cancelled". The generated code catches it and rethrows `RuntimeException("Intent … timed out after …ms")` so a timeout is reported as a failure. A late Dart reply after cancellation is ignored by the cancelled continuation (one `resume` is tolerated).
  - `longRunning: true` does two jobs: it lifts the Android bound and drives the iOS `LongRunningIntent` generation under the WWDC26 experimental codegen.
  - Version skew: generated Kotlin from codegen 0.19.0+ opens an execution scope on every call and needs `app_intents` 0.19.0+ on Android (an older plugin does not answer `requestIntentValue`).
  - On Android `reportProgress` is a no-op (`MissingPluginException` swallowed) and `requestValue` resolves to null: `AppIntentsPlugin.kt` answers `requestIntentValue` with `success(null)` because AppFunctions cannot prompt, and the documented `note ?? await …requestValue(...)` pattern would otherwise fail every call that omits the optional param.
- **Typed AppFunctions errors (2026-10-12)**
  - `AppIntentErrorCode` gained `notFound`, `alreadyExists`, `denied`, `permissionRequired`, `notSupported`, `disabled`, `limitExceeded`. A handler throws `AppIntentError.fromCode(...)`; the plugin rethrows it as a `PlatformException` so the code survives the channel (it used to arrive as `"error"` on both platforms). `details` is forwarded only if `methodChannel.codec.encodeErrorEnvelope` accepts it; otherwise it is dropped, because an encode failure after the handler returns reaches native as an empty reply and loses the code too.
  - Generated Kotlin: `AppFunctionsBridge.toAppFunctionException` maps the code to the `androidx.appfunctions` exception subclass; unknown codes (including the plugin's `execution_error`) become `AppFunctionAppUnknownException("<code>: <message>")`. `handlerNotFound` maps to `AppFunctionAppUnknownException` too (the function exists, the app has not wired its handler), not `FunctionNotFound`. iOS only gets the code in `AppIntentsError.flutterError(code:)`; mapping it to an `AppIntentError` case in Swift is a possible follow-up.
- **Production feedback #149–#151 (2026-10-02)**
  - **#149 `updateAppShortcutParameters()` is required**, not a "force refresh": a phrase with an entity parameter never appears until the system has fetched the entities once (WWDC23 10102). `generateAll` now emits `extension AppShortcuts { static func registerParameterUpdater() }` whenever shortcuts exist (so `import app_intents` is emitted with any shortcut). It hands the plugin a closure plus the **cache keys of every cached entity**; `AppIntentsPlugin.registerShortcutParameterUpdater(entityCacheKeys:_:)` runs it once immediately and again after each Dart `setCachedValue` / `clearCachedValue` on one of those keys — after the write, because the generated `suggestedEntities()` reads the cache first. Dart: `AppIntents().updateAppShortcutParameters()` (iOS throws `SHORTCUT_UPDATER_NOT_CONFIGURED` when unwired; Android no-op). The example AppDelegate calls `AppShortcuts.registerParameterUpdater()`.
  - **#150 `onIntentExecution` replay**: requests emitted before the stream has **ever** had a listener are kept (max 16, oldest dropped) and replayed to the first subscriber via the broadcast controller's `onListen`. Deliberately not "buffer whenever nobody listens" — that would replay stale intents to a screen opened minutes later. Handlers registered with `registerIntentHandler` are unaffected (they still run, from `main()`).
  - **#151 `@EntitySpec(suggestedLimit:)`**: with a limit the query gains `completeEntities()` (the old uncapped body); `suggestedEntities()` returns its `prefix(limit)`, and `allEntities()` / `reindexAllEntities` call `completeEntities()`. `entities(for:)` is untouched. **Without a limit the output is byte-for-byte unchanged.** The cap applies to cache and Dart-handler results alike, so cache order is the priority.
  - `scripts/verify_experimental_swift.sh`'s stub gained `registerShortcutParameterUpdater`; the emitter now includes a capped enumerable+indexed entity and an `AppShortcuts` provider.
  - Local `flutter build ios --simulator` fails on this machine with `Flutter.framework/Flutter does not contain architectures "arm64 x86_64"` while `lipo -info` lists exactly those two (an ordering/parsing problem in flutter_tools, unrelated to the code). `xcodebuild -workspace Runner.xcworkspace -scheme Runner -destination "generic/platform=iOS Simulator" ARCHS=arm64 IPHONEOS_DEPLOYMENT_TARGET=17.0 CODE_SIGNING_ALLOWED=NO build` works (the override is needed because the `Flutter` pod target asks for 13.0, which Xcode 27 rejects). Revert the `Podfile.lock` / `project.pbxproj` churn the build leaves behind.
- **Xcode 27 remaining issues #128–#133 (2026-09-15)**
  - **#128 export catalog**: `EntityExportType.place` → `GeoToolbox.PlaceDescriptor`, built from a new `@EntityExportField(EntityExportRole.latitude/.longitude/.address)`. **`IntentCurrencyAmount` was dropped, not deferred** — `ValueRepresentation(exporting:)` is declared only `where IntentValue: _SystemIntentValue` and `where IntentValue == IntentPerson`, and `IntentCurrencyAmount` is merely `_IntentValue` (measured against the iOS 27.0 SDK; the emitted Swift fails to compile). The whole exportable catalog in that SDK is `IntentPerson`, `PlaceDescriptor`, `LinkMetadata`, `AudioSearch`, `PHAsset`, `SemanticContentDescriptor`, `IntentPrompt`, `SystemShortcut`.
  - **#129 import**: `@EntitySpec(importable: true)` → `ValueRepresentation(exporting:importing:)`. Import reuses #51's value-query bridge under `<identifier>#import`; Dart registers with `registerValueImportHandler`. The suffix literal is **duplicated on purpose** in `SwiftGenerator._importQuerySuffix` and the plugin's `valueImportQuerySuffix` — change both.
  - **#130 progress/cancellation + #131 requestValue (ADR 0010)**: one **execution scope** serves both. The generated `perform()` makes a UUID, registers a progress sink and/or a value requester with `FlutterBridge.beginExecution`, and passes the id to Dart as the reserved params key `_executionId`. Dart reaches it through `AppIntentExecution.current` (a `Zone` value installed around the handler), so **generated handler signatures did not change**. `onCancel:` now forwards to Dart instead of being a comment stub.
  - **#132 dual id**: `@EntityStableId` + `syncable: true` → `id: SyncableEntityIdentifier<String, String>`. The id type changes, so the entity + query dual-branch like an App Schema entity. Using such an entity as an `@IntentParam(entityType:)` value is a **generation error** (no single string form the Dart handler could match).
  - **#133**: `RelevantEntities.remove*` (the donator closure gained an `operation` argument — `relevantEntitiesDonationForwarder` is a 4-arg closure now), `IndexedEntityQuery` re-indexing behind the new `reindexing` flag, and `@UnionValueSpec(valueQuery: true)` → a union-returning `IntentValueQuery`.
  - **Bug found on the way**: FlutterBridge-mode `perform()` invoked with `info.className` while the generated Dart registers under `info.identifier`, so **no background intent could ever find its handler**. Cache mode was already correct. Fixed; golden tests had asserted the wrong string.
  - `scripts/verify_experimental_swift.sh` now also builds a small `app_intents` **stub module**, so entities with a cache key (`indexed`/`enumerable`/`persistedCacheKey`) type-check too — that path had never been compiled by anything but an Xcode build.
- **`RelevantIntent` donation (#55 remainder, ADR 0009)**
  - `@WidgetConfigurationSpec(relevantIntents: true)` → `generate_widget_swift` emits `registerRelevantIntentDonator()` + a `RelevantContext` decoder. Dart: `AppIntents().donateRelevantIntents([RelevantIntentDonation(...)])`.
  - **Not experimental**: `RelevantIntentManager` / `RelevantIntent` are **iOS 17**. Only `RelevantContext`'s `kind:` date refinements are iOS 26, behind `if #available`.
  - **The blocker was Swift module visibility, not App Intents metadata.** `RelevantIntent.init` takes a `WidgetConfigurationIntent` *instance*, so the donating target must name the concrete type at compile time. Neither `AppIntentsPackage` nor static linking helps with that (they govern metadata — see ADR 0008). The requirement is simply that the generated configuration intent live in a module the donating target links; compiling the same source into two targets is what duplicates `Metadata.appIntents`.
  - **One donator per generated file, not per configuration**: `updateRelevantIntents` replaces the app's entire set, so per-configuration registrations would erase each other. Same reason the Dart API takes the full list every call (empty clears).
  - `AppIntentsBridge` still imports only Foundation — it holds one closure slot; the generated code names `RelevantIntent` / `RelevantContext` and imports `RelevanceKit`.
  - `RelevantContext.location(_ exact: CLRegion)` is **not** exposed: a `CLRegion` can't be rebuilt from a map, so it would donate something the system drops. `RelevantDateKind.standard` maps to Swift's `.default` (`default` is a Dart keyword).
  - `scripts/verify_experimental_swift.sh` now also type-checks the generated Widget Extension Swift — nothing compiled that output before except an Xcode build.
  - **`generate_widget_swift --public`** is required for the shared-module route. Swift's default `internal` hides everything from an importing target, and a single-file `swiftc -typecheck` cannot see that — the file compiles fine alone. `scripts/verify_widget_module_swift.sh` builds the output as a module and compiles a consumer that imports it; it caught three missed `public`s the moment it was added (`displayRepresentation`, the query's `init()`, the `@Parameter` properties).
  - **Dates are the sharp edge.** `DateTime.toIso8601String()` always emits fractional seconds, which a default `ISO8601DateFormatter` **rejects**, while `.withFractionalSeconds` rejects second precision — the generated parser tries both. A dropped date silently drops the donation, and because the API replaces the whole set, a batch of only date donations clears it. Separately, Flutter's standard codec cannot encode a `DateTime`, so `DateTime` widget parameters travel as ISO-8601 strings.
  - `IntentParameter` is a **`final public class`**, so `let intent = Config(); intent.param = x` is valid — the wrapper's setter is `nonmutating`. Don't "fix" it to `var`.
  - **Not done**: on-device PoC (does the Smart Stack actually surface it), and the example app still keeps the generated configuration intent in the widget target only, so the app-side donation call isn't wired there yet.
- **`AppIntentsPackage` support (ADR 0008)**
  - `generate_swift` / `generate_widget_swift` gain `--app-intents-package <Name>` and repeatable `--include-package <Module.Type>` (the module prefix becomes an `import`). Emits `struct <Name>: AppIntentsPackage { static var includedPackages: … }`. `AppIntentsPackage` is **iOS 17** — no gating.
  - **Read this before using it to debug missing metadata.** Whether a target sees another module's intents is decided by **link form, not this declaration**. Measured on SDK 27 / tools `27A266a`: a statically linked dependency's `extract.actionsdata` merges into the consumer with **zero** declarations (a bundle declaring no package still carried all 24 actions). The declaration only produces `extract.packagedata`'s `includes` (the mangled names of `includedPackages`), which is what a **dynamic** link boundary needs. Apple's own wording is conditional: use it "when referencing code not compiled into a static library" (wwdc2025-244 24:00). Xcode SPM links statically by default.
  - Consequence for this repo: the "same intent type in two targets duplicates `Metadata.appIntents`" hazard (see `app/ios/TaskWidget/README.md`) is about **compiling one source file into two targets**. Putting the type in one shared package that both targets link is the supported way to share it, and does not duplicate.
  - Known hazard from a sibling project: a duplicate `AppIntentsPackage` declaration in the main target once broke Shortcuts intent routing, and an `AppShortcutsProvider` moved into the package yields `autoShortcuts: 0` — keep the provider in the app target.
- **Declarative snippet cards (`ShowsSnippetView`, ADR 0007)**
  - `@IntentSpec(snippet: SnippetTemplate(title:, subtitle:, systemImageName:, rows:))` → a self-contained `struct <Intent>SnippetView: View` plus `.result(view:)`. Dynamic parts are stored `String` properties, so no shared runtime type is needed; row labels stay literal so `LabeledContent` localizes them through the String Catalog.
  - **Not experimental**: `ShowsSnippetView` is iOS 16. But `.result(view:)` lives in the **`_AppIntents_SwiftUI` overlay**, so the generated file must `import SwiftUI` — without it the overload simply doesn't exist.
  - Two placeholder kinds: `{paramName}` (any mode) and `{result.key}` (the Dart handler's returned map). `{result.key}` is **FlutterBridge-only** — URL scheme and foreground modes return before the handler runs — and is a generation error elsewhere rather than an empty card. It works in `resultDialogTemplate` too.
  - Dart side: for those intents only, the generated registration returns `intentResultPayload(result)` instead of `<String, dynamic>{}`. `intentResultPayload` accepts a `Map`, a value with `toJson()`, or `null`, and throws on anything else.
  - The example app gained `TaskSummaryIntentSpec` — the first **FlutterBridge-mode** intent in it; the other three are all URL scheme or foreground, so that path had no example coverage.
  - **Golden tests stayed green while the emitted view body contained a literal `$i5$_indent`.** String assertions cannot see a broken indent helper. Only `swiftc -typecheck` caught it.
- **Dual-text result dialogs (`IntentDialog(full:supporting:)`, ADR 0006)**
  - `@IntentSpec(resultDialogSupportingTemplate:, resultDialogSystemImageName:)` as sibling fields of `resultDialogTemplate` (not a deprecation). Template alone → unchanged `.init("…")`; + supporting → `IntentDialog(full:supporting:)`; + symbol → built behind `if #available(iOS 17.2, *)` with the symbol-less dialog as fallback, so the intent stays at iOS 17.0.
  - **Not experimental**: `full:supporting:` is iOS 16 in the released SDK. Only the `systemImageName` initializers are 17.2.
  - Either field without `resultDialogTemplate` is an `InvalidGenerationSourceError` — silently dropping it reads as "Siri chose not to show the supporting text". The supporting template is collected into the String Catalog alongside the main one.
  - Verified by `swiftc -typecheck` at **deployment target iOS 17.0** (not the SDK version — see below) against both the 26.5 and 27.0 SDKs, plus a `flutter build ios` of the example app.
- **App Extension entity access + WidgetConfigurationIntent codegen (#97 / #98)**
  - `AppIntentsEntityCache` / `AppIntentsCachedEntity` in `packages/app_intents/ios/app_intents/Sources/AppIntentsBridge` — read-only public API over the App Group entity cache, importable from a Widget Extension (the package is Flutter-free). `storageIdentifier` is a **required** init argument: an extension's `Bundle.main.bundleIdentifier` is not the host app's, and guessing would silently read the wrong key.
  - Dart-side mirror `AppIntentsEntityCacheKey.forEntity(identifier)` so `setCachedValue` keys are not literals.
  - `@WidgetConfigurationSpec` / `@WidgetParameter` / `WidgetConfigurationSpecBase` + `WidgetConfigurationAnalyzer` + `WidgetSwiftGenerator` → `<Entity>WidgetEntity` (`AppEntity`), `<Entity>WidgetQuery` (`EnumerableEntityQuery`, cache-only), `<Config>` (`WidgetConfigurationIntent`).
  - CLI `dart run app_intents_codegen:generate_widget_swift` (`--app-group` / `--storage-identifier` required, baked into the output) + `make widget-gen`. Output goes to a **separate file for the Widget Extension target only**.
  - The example app now carries a **real `TaskWidget` app-extension target** (`app/ios/TaskWidget/`) that compiles the generated file and links the `AppIntentsBridge` product; `flutter build ios` produces `Runner.app/PlugIns/TaskWidget.appex`. This replaces the earlier `swiftc -typecheck`-only verification. Placing the widget on a home screen is still a manual step.
  - `isDiscoverable` defaults to `false`; `defaultResult()` is **not** generated unless `generateDefaultResult: true` (it would bake an add-time snapshot and break the "unconfigured widgets follow the global setting" fallback).
  - Generation-time validation (all of these would otherwise be a silent empty picker or an Xcode-only compile error): unknown entity, entity with no persisted cache, missing `@EntityId`/`@EntityTitle`, a role field that is not `String`/`String?`, a non-id role field named `id`, and configurations sharing an entity that disagree on `generateDefaultResult` (only one query is emitted per entity).
  - Author-supplied strings go through `_swiftLiteral` before being embedded in Swift string literals — an unescaped `"` breaks the build and `\(` is silently reinterpreted as interpolation.
  - Verified: `swiftc -typecheck` of the generated Swift against **both** the stable Xcode 26.5 and Xcode 27 beta 5 iPhoneOS SDKs (with `AppIntentsBridge` built as a module), covering non-`id` `@EntityId`, `defaultResult()`, scalar/optional params and `displayImageName`. See `docs/adr/0005-widget-extension-entity-access.md`.
- **WWDC26 experimental codegen (opt-in, #52 Intent execution control)**
  - `ExperimentalFeatures` config (`lib/src/experimental/experimental_features.dart`): master switch + per-feature set; default OFF reproduces stable output byte-for-byte
  - CLI `generate_swift`: `--experimental-wwdc26` (master) + `--experimental=long-running,app-schema` (per-feature)
  - `@IntentSpec(longRunning:, cancellable:, executionTargets:)` + `IntentExecutionTarget` enum
  - `SwiftGenerator` emits **two struct variants per intent**: WWDC26 form in `#if APP_INTENTS_WWDC26`, stable form in `#else` (so released-SDK builds without the flag still compile)
  - Verified: dual-branch `swiftc -typecheck` green against Xcode 27 beta iOS 27 SDK (with and without `-D APP_INTENTS_WWDC26`)
  - See "WWDC26 Experimental Code Generation" under Code Conventions for the SDK-verified API facts
- **WWDC26 App Schema (#49) + semantic indexing (#50)**
  - `@EntitySpec(schema:)` / `@IntentSpec(schema:)` (e.g. `'messages.message'`) → dual-branch `@AppEntity(schema: .messages.message)` / `@AppIntent(schema: .messages.setMessageReadStatus)` gated by the `app-schema` experimental feature (iOS 27). The entity struct, its query and extensions all move to iOS 27 in the `#if` branch.
  - `@EntityProperty(title:, indexingKey:)` → Swift `@Property(...)`; `indexingKey: 'contentDescription'` emits `@Property(indexingKey: \.contentDescription)` for semantic indexing. **Normal feature (no experimental flag)** gated at `@available(iOS 18.4, *)`.
  - Entities that expose `@Property` get an explicit initializer (the `@Property`/`EntityProperty` wrapper has **no `init(wrappedValue:)`**), with defaults so the role-only construction in the generated query keeps compiling.
  - Verified: dual-branch `swiftc -typecheck` green for schema × indexed × enumerable × `@Property` combinations (stable @ iOS 18.4, experimental @ iOS 27).
- **WWDC26 enum schema (#49) + entity ownership (#55)**
  - `@EnumSpec(schema:)` → dual-branch `@AppEnum(schema: .messages.messageType)` (gated by the `app-schema` feature, iOS 27). The `@AppEnum(schema:)` macro is lenient like the entity/intent variants.
  - `@EntitySpec(ownership:)` (`EntityOwnershipState.unknown/.shared/.public`) → an additive `OwnershipProvidingEntity` conformance extension (`var ownership: EntityOwnership { .shared }`) in its own `#if APP_INTENTS_WWDC26` block (no `#else` — without the flag the entity simply isn't ownership-aware). Gated by the new `ownership` experimental feature (iOS 27).
  - Verified: dual-branch `swiftc -typecheck` green (stable @ iOS 17, experimental @ iOS 27).
- **WWDC26 richer parameter types (#53 — `Duration` + `PersonName` + `EntityCollection` + `@UnionValue`)**
  - **`Duration`**: a Dart `Duration` `@IntentParam` generates a real duration parameter. **By default (and in the `#else` fallback)** it maps to `Measurement<UnitDuration>` (stable SDK; Shortcuts shows a duration picker). With the `rich-types` experimental feature it upgrades to the **native iOS 27 `Duration`** inside `#if APP_INTENTS_WWDC26` (dual-branch). Both branches pre-serialize to a normalized `<field>Micros: Int` local (native via `.components`; `Measurement` via `.converted(to: .seconds).value`); Dart deserializes with `Duration(microseconds:)`.
  - **`PersonName`** (new Dart value type in `app_intents_annotations`, fields `givenName`/`familyName`/`middleName`/`namePrefix`/`nameSuffix`/`nickname`): **default/`#else`** maps to a plain `String` (no `PersonNameComponents` `@Parameter` conformance on the stable SDK), **`rich-types`** upgrades to native iOS 27 `PersonNameComponents`. Both pre-serialize to a normalized `<field>Name: [String: String]` component map (native reads each component; `String` fallback carries only `givenName`); Dart deserializes with `PersonName.fromMap`. URL-scheme mode is degraded (carries `givenName` only as a plain query value — `dart:convert` is unavailable in inherited-import part files).
  - **`EntityCollection`** (`@IntentParam(entityCollectionType: 'PhotoEntity')` on a `List<String>` field): **default/`#else`** maps to a `[Entity]` array (valid since early App Intents), **`rich-types`** upgrades to native iOS 27 `EntityCollection<Entity>`. Both pre-serialize to a normalized `<field>Ids: [String]` (native `.identifiers`; array `.map { $0.id }`); the Dart handler receives a `List<String>` of identifiers (no entity resolution). URL mode comma-joins.
  - **`@UnionValue`** (one intent parameter accepting one of several entity types): declared Dart-side as a `sealed` base class with `@UnionValueSpec(identifier:)` plus one `@UnionCase(entityType:)` subclass per case (each subclass takes a single positional `String id`). The intent param's **field type** being the union sealed class is the signal — no extra `@IntentParam` field; `IntentAnalyzer` resolves the union into `IntentParamInfo.unionInfo`. **`rich-types`** emits a native iOS 27 `@UnionValue enum` (in its own `#if` block, **no `#else`** — the type can't exist on stable) and the intent param dual-branches (`#if` switches over the enum; **`#else` is lossy** — the param degrades to the first case's entity type). Both pre-serialize to `<field>Union: ["_type": <case>, "id": <entityId>]`; Dart deserializes via a generated `<union>FromMap` factory (a `switch` part-file emitted by `AppIntentsGenerator`/`UnionAnalyzer`, matching the pattern-matching skill's ADT idiom). URL mode encodes `<_type>|<id>`.
  - All ride the `rich-types` flag and the shared `nativeRichTypes` branch flag; the native types must never leak into the default/`#else` output (no stable conformance → would not compile). Same `<field>…` normalized-local pattern as IntentFile's `<field>FileInfo`. The Dart Params output is **not** flag-gated (always the same wire), so `build.yaml`/`builder.dart` need no `--experimental` wiring (the union factory part-file is emitted unconditionally by the existing `.intent.dart` PartBuilder).
  - Verified: dual-branch `swiftc -typecheck` green for FlutterBridge + URL `Duration`/`PersonName`/`EntityCollection`/`@UnionValue` intents (fallback @ iOS 17, native @ iOS 27); generated `<union>FromMap` factory + Params output is valid Dart.
- **WWDC26 incremental additions (matsudate review #4, 2026-06-18)**
  - **`AppSchemas.system.searchInApp`** — iOS 17 `.system.search` was renamed to `.system.searchInApp` in iOS 27. New typed accessor on the schema catalog (`SystemSchemas`); the raw iOS 17 string is still reachable via `AppSchemas.of(AppSchemaDomain.system, 'search')`. No codegen change.
  - **`@IntentSpec(donatable: true)`** — `AppIntent.donate()` (stable iOS 16+) via the **reverse-executor pattern** mirroring #55 `RelevantEntities`. Plugin: `AppIntents().donateIntent(identifier, params)` + `AppIntentsPlugin.intentDonationForwarder` (wire in AppDelegate to `FlutterBridge.shared.donateIntent`). Codegen: emits a `#if APP_INTENTS_WWDC26` `register<Intent>Donator()` that reconstructs the concrete intent from `params` and calls `intent.donate()`. **MVP restriction**: parameters must be primitive (`String`/`int`/`double`/`bool`/`DateTime`); entity/file/enum/union/collection params are rejected at codegen time. Gated by `--experimental=donation` for consistency with the rest of #55.
  - **`@IntentParam(useValueState: true)`** — opt in to `IntentParameter.ValueState` (`@available(iOS 18.2, *)` **stable**, **no `#if` gating needed** — SDK spike against Xcode 27 beta `AppIntents.swiftinterface` confirmed `extension IntentParameter { public enum ValueState { case unset; case set(Value) } }` at iOS 18.2). For an optional update parameter, the generated Swift `perform()` adds a sibling `"<field>State": "unset" | "cleared" | "set"` entry to the params dict by reading `$field.valueState` inside an `if #available(iOS 18.2, *)` block (`@unknown default` future-proofs against Swift 6 non-frozen enum errors). Analyzer rejects use on non-optional params. On iOS < 18.2 the state field is absent and the Dart handler treats the param as best-effort optional. No experimental flag — this is a normal feature.
  - All three verified by Dart unit tests; `useValueState` additionally verified by `swiftc -typecheck` against Xcode 27 beta iOS 27 SDK (target iOS 17.0).
- **WWDC26 AppIntentsTesting scaffold (#57, compile-checked)**
  - `app/ios/AppIntentsTests/GeneratedAppIntentsTests.swift` — an `AppIntentsTesting` scaffold for the example app's generated intents/entities (`IntentDefinitions(bundleIdentifier: "com.example.app")` → `.intents["CreateTaskIntentSpec"].makeIntent(title:).run()`, `.entities["TaskEntitySpec"].spotlightQuery()`).
  - **Compile-verified only** (`swiftc -typecheck` against the Xcode 27 beta `AppIntentsTesting.framework`, simulator SDK) — not wired into a test target / not run (running needs the whole example app built under Xcode 27 beta on an iOS 27 simulator; out of scope). Guarded by `#if canImport(AppIntentsTesting)` + `@available(iOS 27.0, *)`, so it is inert on the stable Xcode (verified: typechecks to a no-op there). See `app/ios/AppIntentsTests/README.md` for wiring.
  - `IntentDefinitions` collections are keyed by the **generated Swift struct name** (e.g. `CreateTaskIntentSpec`), not the `@IntentSpec` reverse-DNS `identifier`.
- `app_intents_annotations`: All annotations defined
  - `@IntentSpec` (with `urlScheme`/`urlAction`, `resultDialogTemplate`, `parameterSummary`)
  - `@IntentParam` (with `entityType` for entity picker, `enumType` for AppEnum parameters)
  - `@EntitySpec` (with `persistedCacheKey` for App Group cold-start fallback), `@EntityId`, `@EntityTitle`, `@EntitySubtitle`, `@EntityImage`, `@EntityDefaultQuery`
  - `@EnumSpec`, `@EnumCaseDisplay` for AppEnum support
  - `@AppShortcut`, `@AppShortcutsProvider`
- `app_intents`: Platform Interface extended
  - `registerIntentHandler`, `registerEntityQueryHandler`, `registerSuggestedEntitiesHandler`
  - `onIntentExecution` stream
  - Caching API: `getCachedValue`, `setCachedValue`, `clearCachedValue`, `processPendingActions`, `configureStorage`
  - iOS `AppIntentsPlugin.swift`: App Group UserDefaults for cross-process storage, `setPendingAction` for cache mode, `configure(appGroupIdentifier:)` for shared storage
- `app_intents_codegen`: build_runner integration + Analyzers + Generators
  - `IntentAnalyzer`, `EntityAnalyzer`, `EnumAnalyzer`, `ShortcutAnalyzer` for annotation parsing
  - `SwiftGenerator`: Generates iOS 17+ AppIntent/AppEntity/AppEnum/AppShortcutsProvider Swift code
    - URL scheme execution (when `urlScheme` set) or FlutterBridge invocation
    - `IntentResult & ProvidesDialog` for Siri/Shortcuts dialog feedback
    - `ParameterSummary` for Shortcuts UI display
    - Entity parameter types with picker UI support
    - Entity `DisplayRepresentation` with SF Symbol image support
    - AppEnum generation with `typeDisplayRepresentation` and `caseDisplayRepresentations` (with optional image)
    - Entity `displayImageName` for type-level static image (asset bundle `named:`)
    - `displaySystemImageName` / `@EnumCaseDisplay(systemImageName:)` for system SF Symbols (`systemName:`); setting both the asset and the symbol is a generation error
    - `EnumerableEntityQuery` extension generation (when `enumerable: true`)
    - `IndexedEntity` extension with `CSSearchableItemAttributeSet` (when `indexed: true`, iOS 26+)
    - AppShortcut phrase `{paramName}` → `\(\.$paramName)` conversion
    - Proper error handling (`throw` instead of silent `return .result()`)
    - FlutterBridge-backed EntityQuery with `entities(for:)` and `suggestedEntities()`
    - App Group UserDefaults fallback in EntityQuery (when `persistedCacheKey` set, or `enumerable`/`indexed` provides a default key) for cold-start resilience
  - `DartGenerator`: Generates `initializeXxxAppIntents()` as part files
    - Generates type-safe `XxxParams` classes with `fromMap()` and `fromQueryParameters()` factories
    - Always registers both `registerEntityQueryHandler` and `registerSuggestedEntitiesHandler`
  - `AppIntentsBuilder` using `PartBuilder` for proper part file generation
  - CLI command: `dart run app_intents_codegen:generate_swift` for Swift file output
  - Three execution modes: URL scheme, cache (foreground), FlutterBridge (background)
  - `IntentFile` parameter support with file serialization code generation
  - `supportedModes` (iOS 26+) + `openAppWhenRun` dual generation for backward compatibility
- `packages/app_intents/ios/app_intents`: Swift Package (`app-intents` + `AppIntentsBridge` products)
  - `FlutterBridge` actor for thread-safe communication
  - `AppIntentError`, `EntityImageSource` types
- `app/` Example App: Task management demo
  - `CreateTaskIntentSpec` (URL scheme: `taskapp://create`, dialog + parameterSummary)
  - `CompleteTaskIntentSpec` (URL scheme: `taskapp://complete`, dialog + parameterSummary)
  - `CreateTaskWithImageIntentSpec` (cache mode: `supportedModes: foreground`, `IntentFile` parameter)
  - `CompleteTask` uses entity parameter (`TaskEntitySpec`) for picker UI
  - `TaskEntitySpec` entity with query handler + suggested entities handler + SF Symbol image
  - `TaskAppShortcuts` with `@AppShortcutsProvider` for Siri shortcuts
  - `Task` model with JSON serialization
  - `TaskRepository` in-memory storage
  - Handlers defined inline with specs (part file pattern)

- iOS Integration Complete:
  - FlutterBridge wired to AppIntentsPlugin via `setIntentExecutor()` closure
  - AppIntentsBridge Swift files copied to `app/ios/Runner/AppIntentsBridge/`
  - Generated Swift code at `app/ios/Runner/GeneratedIntents/GeneratedAppIntents.swift`
  - Xcode project.pbxproj updated with Swift file references
  - iOS build verified successful

- URL Scheme Deep Linking (Phase 3):
  - Intent execution via URL scheme (`taskapp://action?params`)
  - `app_links` package for receiving deep links in Flutter
  - Entity queries still use MethodChannel (work when app is foregrounded)
  - `openAppWhenRun = true` ensures app is launched before intent executes
  - SnackBar feedback for successful intent actions

- Android AppFunctions Integration:
  - `KotlinGenerator`: Generates Android 16+ AppFunctions Kotlin code
    - `@AppFunctionDeclaration(isDescribedByKDoc = true)` annotated methods
    - `@AppFunctionSerializable` data classes for entities
    - `AppFunctionsBridge` singleton for MethodChannel communication
    - `GeneratedAppFunctions`: abstract `AppFunctionService` with `@AppFunctionServiceEntryPoint`; KSP generates the concrete `GeneratedAppFunctionService` + `assets/generated_app_functions.xml`
  - Android `AppIntentsPlugin.kt`: MethodChannel bridge (`"app_intents"`)
  - CLI command: `dart run app_intents_codegen:generate_kotlin` for Kotlin file output
  - Example app Gradle configured with KSP and AppFunctions dependencies
  - `MainApplication` starts a cached FlutterEngine with `AppIntentsPlugin.startEngine` and wires `AppFunctionsBridge` to the plugin's MethodChannel (`MainActivity` reuses the engine)
  - Android APK build verified successful


## Future Migration
- **`@Property` wrapper**: Expose entity properties to system (Spotlight, etc.)
- **`@ComputedProperty`** (iOS 26+): Reference underlying data model instead of copying values
- **`TargetContentProvidingIntent`** (iOS 26+): Navigation intents without `perform()` method
- **Advanced `IntentMode` submodes**: `.foreground(.immediate)`, `.foreground(.deferred)`, `.foreground(.dynamic)`
- **Multiple modes**: `[.background, .foreground]` with runtime mode determination

## Remaining work (tracked as issues, 2026-09-15)

The WWDC26 tracking issue (#59) and its sub-issues are closed, and #128–#133
(everything the Simulator could settle) landed on 2026-09-15. What is left needs
hardware this repo's verification cannot reach:

**Needs a real device or a macOS destination** (`blocked: needs-device`):

| Issue | Why the Simulator can't settle it |
|---|---|
| #56 | ADR 0004 gates the `NSUserActivity.appEntityIdentifier` auto-wiring on an on-device PoC of Siri's "this" resolution |
| #58 | `VisualIntelligence.framework` is in the **device** SDK only, so `#if canImport(VisualIntelligence)` is false in every Simulator build and the visual query never enters the binary |

**Not verified on device yet** (the code landed, the behaviour has not been seen):
Smart Stack surfacing of a donated `RelevantIntent` (#55/ADR 0009), Siri's
progress UI for a long-running intent and the actual `IntentCancellationReason`
strings (#130), and the system prompt a `requestValue` raises (#131).

**Locked NO-GO**: SwiftUI `.appEntityIdentifier(forSelectionType:)` per-row list annotation (ADR 0004). Flutter renders to a single `FlutterView` canvas; per-row PlatformView embedding is architecturally infeasible. Screen-level association via `setOnscreenEntity` / `clearOnscreenEntity` is the substitute.

**Closed as impossible, not deferred**: `IntentCurrencyAmount` (and `IntentFile`,
`EntityCollection`) as an entity **export** type. `ValueRepresentation(exporting:)`
is only declared for `IntentPerson` and for `_SystemIntentValue` conformers; these
are `_IntentValue` only. See the export catalog note below.

**Documented, not scheduled**: `UNNotificationContent.appEntityIdentifier` / AlarmKit entity tagging. Stable iOS 26+, but it hits the same wall as #55/#56 (a concrete entity type is required → reverse-executor pattern), so it would graduate alongside #56's PoC.

## Pending
- macOS platform support (future)
- Background intent execution without opening app (requires native-only fallback)

## AppFunctions toolchain history

- **alpha13: `@AppFunction` renamed to `@AppFunctionDeclaration`** (2026-10-07). The annotation is now `androidx.appfunctions.AppFunctionDeclaration`. The companion rename `ObserveAppFunctionsEvent` → `AppFunctionsChangeEvent` is not used in this codebase. `@AppFunctionAccessLevel` was also added.
- **beta01 (2026-10-21, first beta)**: `isDescribedByKDoc` lost its default on `@AppFunctionDeclaration` / `@AppFunctionSerializable` / `@AppFunctionSignature` (codegen already emits it explicitly), `AppFunctionName` moved from `androidx.appfunctions.metadata` to `androidx.appfunctions`, and `AppFunctionAppMetadata.description` became `instructions` (MCP naming). None of these touch generated code. It also fixed "the generated file name could contain invalid symbol" (Idced4), the first positive evidence the Kotlin 2.4 blocker below may be gone: re-test a Kotlin bump against beta01.
- **rc01 (2026-11-04, first RC)**: Version bump to RC; `aggregateAppFunctions` KSP arg officially removed from the compiler (was already a no-op since alpha10 — this codebase never set it). No annotation, package, or parameter changes; no codegen follow-up needed.
- **1.0.0 (2026-11-18, stable)**: Version bump to Stable. No annotation, package, or parameter changes from rc01; no codegen follow-up needed.
- **Verified end to end with adb (2026-10-29, Android 17 emulator `system-images;android-37.0;google_apis;arm64-v8a`).** `adb shell cmd app_function list-app-functions --package com.example.app` lists all 4 example functions; `execute-app-function --function 'com.example.app.generated.GeneratedAppFunctions\#<name>' --parameters '<json>'` reaches the Dart handler (createTask shows up in the UI; `AppIntentError` comes back as an `AppFunctionException` with its code). Early Android 16 images (`BE2A.250530`) answer `cmd app_function` with `No shell command implementation.` — use API 37. No EAP sign-up is needed for adb; only system agents (Gemini) are gated. Documented in `docs/usage.md` → "Verifying AppFunctions with adb": (1) a call while the app is not running failed with `AppFunctionsBridge not initialized` while the bridge was wired in `MainActivity` (the process starts but no activity runs) — fixed by wiring in `MainApplication` (#192); (2) `awaitDartReply` returned `result?.toString()`, so a Dart `Map` reached the caller as Kotlin's `{k=v}` form — fixed in #191 (maps and lists are encoded as JSON).
- **Kotlin 2.4 blocker: resolved by appfunctions 1.0.0-beta01 (2026-10-29, PR #186).**
  At that point the example app ran Kotlin **2.4.20** with KSP `2.3.12` + appfunctions beta01:
  CI's `flutter build apk --debug` was green and KSP registered all 4 example functions.
  beta01's fix for generated file names containing invalid symbols (Idced4) is what
  cleared it. Kotlin bumps are ordinary dependency bumps again; the history below
  explains why appfunctions **alpha09–alpha13 require Kotlin < 2.4**.
- **History: Kotlin was gated by the AppFunctions/KSP toolchain.** The example app pinned Kotlin **2.2.20** (KSP `2.3.12`,
  `appfunctions:1.0.0-beta01`, AGP `9.4.1`,
  Gradle `9.7.1`). Bumping to **Kotlin 2.4.0** (released 2026-06-03) failed
  `:app:kspDebugKotlin` when bisected against KSP `2.3.9` + appfunctions **alpha09** with
  `Can't escape identifier `$Android:appDebug_FunctionComponentRegistry` because it
  contains illegal characters: :` — the AppFunctions compiler emits a colon-bearing
  identifier that Kotlin 2.4.0's stricter escaping rejects, inside KSP's `KspAAWorkerAction`
  (Analysis API). At the time of that bisection (PR #48), KSP (2.3.9) and appfunctions
  (alpha09) were the latest releases, so there was no toolchain knob to fix it.
  **Decision rule**: hold/close any Kotlin bump PR until a newer **appfunctions** alpha
  lands; re-test the bump then.

  **Re-tested 2026-08-21 (PR #90, Kotlin 2.4.10) — still broken.** By then both
  preconditions had advanced (appfunctions alpha09 → **alpha10**, KSP 2.3.9 →
  **2.3.11**), so the full "everything latest" combination was testable for the first
  time. Three real `flutter build apk --debug` runs:

  | Kotlin | KSP | appfunctions | Result |
  |---|---|---|---|
  | 2.2.20 | 2.3.9 | alpha10 | ✅ baseline (at time of test) |
  | **2.4.10** | **2.3.11** | alpha10 | ❌ same `Can't escape identifier` failure |
  | 2.2.20 | **2.3.11** | alpha10 | ✅ |

  The third run **isolates the cause to Kotlin 2.4.x, not KSP** — bumping KSP alone is
  safe. So a KSP bump is NOT a reason to re-test a Kotlin bump; only a new **appfunctions**
  alpha (which is what emits the colon-bearing identifier) is.
  (Verified via bisection in PR #48 — the build-script DSL migration below is independent
  and lands fine on 2.2.20.)

  **Re-tested 2026-09-14 (PR #113 follow-up, Kotlin 2.4.20) — still broken.** This is
  the re-test the decision rule calls for: appfunctions **alpha11** landed, which is
  the only precondition that licenses a retry. Ran with everything at its latest
  (Kotlin **2.4.20**, KSP **2.3.12**), three real `flutter build apk --debug` runs:

  | Kotlin | KSP | appfunctions | Result |
  |---|---|---|---|
  | 2.2.20 | 2.3.11 | **alpha11** | ✅ baseline (committed toolchain at the time) |
  | **2.4.20** | **2.3.12** | **alpha11** | ❌ same `Can't escape identifier` failure |
  | 2.2.20 | **2.3.12** | **alpha11** | ✅ |

  Identical error text to the alpha09 and alpha10 runs — byte-for-byte the same
  `$Android:appDebug_FunctionComponentRegistry` identifier. The third run again
  isolates the cause to **Kotlin 2.4.x, not KSP** (KSP 2.3.12 is safe to bump on its
  own — the example app has since moved to it).

  **Three alphas (09 → 10 → 11) have now produced the identical failure**, so the
  colon-bearing identifier is not an incidental bug drifting toward a fix — it is how
  the AppFunctions compiler names its registry. The "retry on each new alpha" rule has
  been exercised twice at the cost of a full build cycle each time and paid out
  nothing. **Revised rule**: keep holding Kotlin bumps, but stop re-testing on every
  alpha. Re-test only when there is positive evidence the identifier changed — an
  AppFunctions release note or commit touching the registry naming, or a Kotlin
  release relaxing identifier escaping. Absent that, close Kotlin bump PRs citing
  this table.
