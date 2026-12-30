import 'entity_export.dart';
import 'entity_ownership.dart';
import 'intent_authentication.dart';
import 'snippet_template.dart';

/// Annotation to specify an entity with its metadata.
class EntitySpec {
  /// A unique identifier for the entity.
  final String identifier;

  /// A human-readable title for the entity.
  final String title;

  /// A human-readable plural title for the entity.
  final String pluralTitle;

  /// An optional description of the entity.
  final String? description;

  /// Optional asset image name for entity display representation.
  ///
  /// Generates `DisplayRepresentation` with
  /// `.init(named: displayImageName, isTemplate: true)` image.
  ///
  /// The name is looked up in the asset catalog, so an SF Symbol name does not
  /// work here. Use [displaySystemImageName] for those.
  final String? displayImageName;

  /// Optional system SF Symbol name for entity display representation
  /// (e.g. `'person.2'`).
  ///
  /// Generates `DisplayRepresentation` with
  /// `.init(systemName: displaySystemImageName)` image. An `@EntityImage` field
  /// takes precedence; this is the fallback when that field is `null`. Cannot be
  /// combined with [displayImageName].
  final String? displaySystemImageName;

  /// Whether to generate `IndexedEntity` conformance for Spotlight search.
  ///
  /// Generates `@available(iOS 26.0, *)` extension with `CSSearchableItemAttributeSet`.
  final bool indexed;

  /// Whether to generate `EnumerableEntityQuery` conformance.
  ///
  /// Generates an extension with `allEntities()` that delegates to `suggestedEntities()`.
  final bool enumerable;

  /// Cache key used by the generated Swift `EntityQuery` to look up the entity
  /// list before waiting on the Flutter executor.
  ///
  /// This is the key passed to `AppIntents().setCachedValue(key, value)` from
  /// Dart — not the raw `UserDefaults` key (the plugin internally namespaces
  /// it under `app_intents.<bundleId>.cache.`).
  ///
  /// ## Payload shape
  /// The value written from Dart must be either:
  /// - A `String` containing JSON of `List<Map<String, dynamic>>`, or
  /// - A pre-decoded `List<Map<String, dynamic>>` (passes through the
  ///   MethodChannel as `[[String: Any]]` on the Swift side).
  ///
  /// Each map must contain string-typed keys matching the entity's annotated
  /// field names (`@EntityId`, `@EntityTitle`, `@EntitySubtitle`,
  /// `@EntityImage`). Maps missing the id or title fields are silently
  /// dropped. Use entity field names, **not** the underlying model's field
  /// names — they often differ.
  ///
  /// ## Cold-start motivation
  /// When iOS kills the host app and Siri/Shortcuts fires an EntityQuery,
  /// `FlutterBridge` waits up to its `executorWaitTimeout` (5 seconds by
  /// default, configurable) for the Flutter executor to be registered. On a
  /// real cold start, that timeout can be exhausted before the engine is
  /// ready, surfacing as a generic "internal error". The cache
  /// lookup runs synchronously and short-circuits this path when the data is
  /// already in App Group UserDefaults.
  ///
  /// ## Default key
  /// When unset but [enumerable] or [indexed] is `true`, codegen uses
  /// `app_intents.entities.<identifier>` as the default cache key. The Dart
  /// side must call `setCachedValue` with that exact string. When unset and
  /// neither flag is true, no fallback is generated and the Flutter executor
  /// must be available.
  final String? persistedCacheKey;

  /// **Experimental (WWDC26, iOS 27+).** The App Schema this entity conforms to,
  /// as a dotted `domain.schema` path (e.g. `'messages.message'`).
  ///
  /// When experimental code generation is enabled, the generated Swift adds the
  /// `@AppEntity(schema: .messages.message)` macro so the entity is described in
  /// a vocabulary Siri/Apple Intelligence already understands. Emitted in a
  /// `#if APP_INTENTS_WWDC26` block with a stable `@AppEntity`-only fallback.
  /// Has no effect unless experimental generation is enabled.
  final String? schema;

  /// **Experimental (WWDC26, iOS 27+).** The ownership state of this entity.
  ///
  /// When experimental code generation is enabled (the `ownership` feature),
  /// the generated Swift adds an `OwnershipProvidingEntity` conformance
  /// declaring `var ownership: EntityOwnership`. Emitted in a
  /// `#if APP_INTENTS_WWDC26` block. Has no effect unless experimental
  /// generation is enabled.
  final EntityOwnershipState? ownership;

  /// **Experimental (WWDC26, iOS 27+).** Whether to generate an
  /// `IntentValueQuery`-conforming type for this entity (#51).
  ///
  /// An `IntentValueQuery` receives a serializable search input (e.g. a text
  /// query) from the system — for content that is hard to index ahead of time
  /// (large, server-side, or fast-changing) — and returns matching entities.
  /// Unlike [enumerable]/the default `EntityQuery`, it can take an arbitrary
  /// search input.
  ///
  /// When the `value-query` experimental feature is enabled, the generated
  /// Swift adds a `<Entity>ValueQuery: IntentValueQuery` struct (in a
  /// `#if APP_INTENTS_WWDC26` block) whose `values(for:)` delegates to a Dart
  /// handler via `FlutterBridge.shared.queryValues`. The Dart side registers
  /// the handler with `AppIntents().registerValueQueryHandler` — emitted
  /// whenever this flag is set (it references no iOS-version-specific symbol,
  /// so it is safe to ship unconditionally; an unused registration is
  /// harmless until the Swift side is enabled).
  ///
  /// The visual (`SemanticContentDescriptor`/pixel-buffer) variant is out of
  /// scope (#58, native-only). See `docs/adr/0001-intent-value-query-bridge.md`.
  final bool valueQuery;

  /// **Experimental (WWDC26, iOS 27+).** The system structured type this entity
  /// is exported as for cross-app sharing (#54).
  ///
  /// When the `value-representation` experimental feature is enabled, the
  /// generated Swift adds a `Transferable` conformance with
  /// `ValueRepresentation(exporting:)` (in a `#if APP_INTENTS_WWDC26` block) so
  /// the entity can be handed to other apps in a system-understood form.
  ///
  /// [EntityExportType.person] builds an `IntentPerson` from the entity's
  /// `@EntityId`/`@EntityTitle` fields — no extra Dart-side data needed. Other
  /// catalog entries (e.g. `PlaceDescriptor`) are added as they gain a Dart
  /// representation. See `docs/adr/0002-cross-app-entity-sharing.md`.
  final EntityExportType? exportAs;

  /// **Experimental (WWDC26, iOS 27+).** Whether the entity can also be
  /// **imported** from the system type named by [exportAs] (#129).
  ///
  /// The export direction is system-facing and needs no Dart round-trip; import
  /// does — whether an `IntentPerson` handed over by another app matches an
  /// existing contact, or should create one, depends on your data. When set,
  /// the generated `ValueRepresentation` gains an `importing:` closure that
  /// asks Dart through the value-query bridge; register the handler with
  /// `AppIntents().registerValueImportHandler(<identifier>, …)`.
  ///
  /// Requires [exportAs] — a representation must have a direction to import
  /// *from*. See `docs/adr/0002-cross-app-entity-sharing.md`.
  final bool importable;

  /// **Experimental (WWDC26, iOS 27+).** Whether this entity's identifier is
  /// stable across devices, allowing Siri to refer to it consistently when a
  /// conversation moves between devices (#55, `SyncableEntity`).
  ///
  /// Set this only when the entity's `@EntityId` is **already** stable across
  /// devices (e.g. a server-assigned UUID). When enabled and the `donation`
  /// experimental feature is on, the generated Swift adds a `SyncableEntity`
  /// conformance (in a `#if APP_INTENTS_WWDC26` block). No extra members are
  /// needed for the already-stable case.
  ///
  /// The dual-identifier case (`SyncableEntityIdentifier<Local, Stable>`, where
  /// the local and stable IDs differ) changes the entity's id type and ripples
  /// through queries and caching — it is **not** handled here and is tracked
  /// separately. See `docs/adr/0003-donations-and-discovery.md`.
  final bool syncable;

  /// **Experimental (WWDC26, iOS 27+).** Whether to generate a
  /// `RelevantEntities` donator for this entity (#55).
  ///
  /// When enabled and the `donation` experimental feature is on, the generated
  /// Swift emits a `register<Entity>RelevantEntitiesDonator()` function (in a
  /// `#if APP_INTENTS_WWDC26` block) that you call at startup. It registers a
  /// closure with the bridge so that `AppIntents().donateRelevantEntities(...)`
  /// from Dart builds concrete entities and calls
  /// `RelevantEntities.shared.updateEntities(_:for:)`.
  ///
  /// See `docs/adr/0003-donations-and-discovery.md`.
  final bool relevantEntities;

  /// Caps how many entities the generated `suggestedEntities()` returns,
  /// while `allEntities()` and `entities(for:)` keep returning the full set.
  ///
  /// An App Shortcut phrase with a parameter of this entity type creates **one
  /// App Shortcut per suggested entity**, so a long suggestion list floods the
  /// app's shortcuts in Shortcuts and Spotlight. Apple's guidance is to keep
  /// that set small (the HIG suggests no more than ten). Without this option
  /// the generated `allEntities()` is the suggestion list, so capping one
  /// would cap the Shortcuts editor's parameter picker too.
  ///
  /// The cap is applied in Swift to whatever the query would otherwise return
  /// — the persisted cache or the Dart suggested-entities handler — so the
  /// **order you write the list in is the priority**. Put the entities the
  /// user is most likely to want first.
  ///
  /// Must be positive. `null` (the default) returns every entity.
  final int? suggestedLimit;

  /// **Experimental (27.3 SDK).** The least a person has to do before the system
  /// may read any `@EntityProperty` of this entity. A property can ask for more
  /// with its own [EntityProperty.authenticationPolicy], which also says what
  /// happens in a build that cannot express it.
  ///
  /// The id, title, subtitle and image identify the entity and are always
  /// there, so keep anything private out of them.
  final IntentAuthentication? authenticationPolicy;

  /// **Experimental (27.3 SDK).** The card Siri shows for one entity, in place
  /// of its title, subtitle and image.
  ///
  /// Placeholders name the fields the card shows: `@EntityTitle`,
  /// `@EntitySubtitle` and `@EntityProperty` fields of type `String`, `int`,
  /// `double` or `DateTime`. `{result.key}` does not apply here, because no
  /// intent has run.
  ///
  /// ```dart
  /// snippet: SnippetTemplate(
  ///   title: '{title}',
  ///   systemImageName: 'checklist',
  ///   rows: [SnippetRow(label: 'Due', value: '{dueDate}')],
  /// ),
  /// ```
  ///
  /// The system draws the card ahead of time and can show it while the app is
  /// not running, so it holds only what the entity already has. Generated as
  /// `SnippetRepresentableEntity` behind the `entity-snippet` experimental
  /// feature; without it, Siri shows the usual title, subtitle and image.
  final SnippetTemplate? snippet;

  const EntitySpec({
    required this.identifier,
    required this.title,
    required this.pluralTitle,
    this.description,
    this.displayImageName,
    this.displaySystemImageName,
    this.indexed = false,
    this.enumerable = false,
    this.persistedCacheKey,
    this.schema,
    this.ownership,
    this.valueQuery = false,
    this.exportAs,
    this.importable = false,
    this.syncable = false,
    this.relevantEntities = false,
    this.suggestedLimit,
    this.authenticationPolicy,
    this.snippet,
  });
}
