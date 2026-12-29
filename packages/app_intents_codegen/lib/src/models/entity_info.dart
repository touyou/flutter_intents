import 'intent_info.dart';
import 'snippet_info.dart';

/// Represents analyzed information about an entity specification.
class EntityInfo {
  /// The class name of the entity specification.
  final String className;

  /// The unique identifier for the entity.
  final String identifier;

  /// The human-readable title for the entity.
  final String title;

  /// The human-readable plural title for the entity.
  final String pluralTitle;

  /// An optional description of the entity.
  final String? description;

  /// The model type parameter of the entity.
  final String? modelType;

  /// The properties of the entity.
  final List<EntityPropertyInfo> properties;

  /// Optional asset image name for entity display representation.
  final String? displayImageName;

  /// Optional system SF Symbol name for entity display representation.
  final String? displaySystemImageName;

  /// Whether to generate IndexedEntity conformance for Spotlight.
  final bool indexed;

  /// Whether to generate EnumerableEntityQuery conformance.
  final bool enumerable;

  /// Optional App Group UserDefaults key for the persisted entity list.
  ///
  /// When non-null, the generated EntityQuery reads cached entities from this
  /// key before waiting on the Flutter executor (cold-start fallback). When
  /// null but [enumerable] or [indexed] is true, a default key
  /// `app_intents.entities.<identifier>` is used.
  final String? persistedCacheKey;

  /// Experimental (WWDC26): the App Schema this entity conforms to, as a dotted
  /// `domain.schema` path (e.g. `messages.message`). When set and the
  /// `app-schema` experimental feature is enabled, the generated Swift adds the
  /// `@AppEntity(schema:)` macro (dual-branch).
  final String? schema;

  /// Experimental (WWDC26 #55): the entity's ownership state. When set and the
  /// `ownership` feature is enabled, adds an `OwnershipProvidingEntity`
  /// conformance.
  final EntityOwnershipType? ownership;

  /// Experimental (WWDC26 #51): whether to generate an `IntentValueQuery`
  /// conforming type for this entity. When true and the `value-query` feature
  /// is enabled, the Swift output adds a `<Entity>ValueQuery` struct
  /// (`#if`-gated) delegating to a Dart value-query handler.
  final bool valueQuery;

  /// Experimental (WWDC26 #54): the system structured type this entity is
  /// exported as. When set and the `value-representation` feature is enabled,
  /// the Swift output adds a `Transferable` conformance with
  /// `ValueRepresentation(exporting:)` (`#if`-gated).
  final EntityExportKind? exportAs;

  /// Experimental (WWDC26 #54 / #129): whether the generated
  /// `ValueRepresentation` also carries an `importing:` closure, resolving a
  /// system value handed over by another app back into this entity through the
  /// value-query bridge. Requires [exportAs].
  final bool importable;

  /// Experimental (WWDC26 #55): whether the entity's id is stable across
  /// devices. When true and the `donation` feature is enabled, the Swift output
  /// adds a `SyncableEntity` conformance (`#if`-gated, additive). Only the
  /// already-stable-id case; the dual-id `SyncableEntityIdentifier` case is not
  /// handled here.
  final bool syncable;

  /// Experimental (WWDC26 #55): whether to generate a `RelevantEntities`
  /// donator registration for this entity. When true and the `donation`
  /// feature is enabled, the Swift output adds a
  /// `register<Entity>RelevantEntitiesDonator()` function (`#if`-gated).
  final bool relevantEntities;

  /// The properties an `@EntitySpec(snippet:)` placeholder can name: stored in
  /// the Swift struct, readable as text and free to read without
  /// authentication.
  Iterable<EntityPropertyInfo> get snippetProperties => properties.where(
    (p) =>
        p.role != EntityPropertyRole.id &&
        (p.role == EntityPropertyRole.title ||
            p.role == EntityPropertyRole.subtitle ||
            p.exposeAsProperty &&
                p.authenticationPolicy == null &&
                authenticationPolicy == null) &&
        const {
          'String',
          'int',
          'double',
          'DateTime',
        }.contains(p.dartType.replaceAll('?', '')),
  );

  /// The maximum number of entities `suggestedEntities()` returns (#151), or
  /// null for no cap. When set, `allEntities()` and `reindexAllEntities` read
  /// the full list through a separate `completeEntities()` helper instead of
  /// going through `suggestedEntities()`.
  final int? suggestedLimit;

  /// The minimum authentication for reading any exposed property (27.3 SDK).
  /// Null when nothing is required.
  final IntentAuthenticationType? authenticationPolicy;

  /// The card shown for one entity (27.3 SDK). When set and the
  /// `entity-snippet` feature is enabled, the Swift output adds a
  /// `SnippetRepresentableEntity` conformance.
  final SnippetInfo? snippet;

  const EntityInfo({
    required this.className,
    required this.identifier,
    required this.title,
    required this.pluralTitle,
    this.description,
    this.modelType,
    required this.properties,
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

  /// Whether any property is exposed as a Swift `@Property`. Such entities need
  /// an explicit initializer (the `@Property` wrapper has no `init(wrappedValue:)`).
  bool get hasExposedProperties => properties.any((p) => p.exposeAsProperty);

  /// Whether the generated Swift entity needs an explicit initializer.
  ///
  /// Required as soon as any property is not one of the four display roles:
  /// a `@Property` wrapper has no `init(wrappedValue:)`, and an export-role
  /// field must be defaultable so the role-only construction in the generated
  /// queries keeps compiling.
  bool get needsExplicitInit =>
      hasExposedProperties ||
      properties.any((p) => p.role == EntityPropertyRole.none);

  /// The field holding the stable cross-device identifier (#132), if declared.
  EntityPropertyInfo? get stableIdProperty =>
      properties.where((p) => p.isStableId).firstOrNull;

  /// Whether this entity's Swift `id` is a dual
  /// `SyncableEntityIdentifier<String, String>` (#132) rather than a scalar.
  ///
  /// Only true when the entity is [syncable] *and* names a separate stable id:
  /// an entity whose own id is already stable needs no pair.
  bool get usesDualIdentifier => syncable && stableIdProperty != null;

  /// The property carrying the given structured-export [role], if declared.
  EntityPropertyInfo? exportField(EntityExportRoleKind role) =>
      properties.where((p) => p.exportRole == role).firstOrNull;

  /// Whether any exposed property carries a description (27.3 SDK).
  bool get hasPropertyDescriptions => properties.any(
    (p) => p.exposeAsProperty && p.propertyDescription != null,
  );

  /// Whether reading the entity needs authentication anywhere (27.3 SDK).
  bool get hasAuthenticationPolicies =>
      authenticationPolicy != null || properties.any(requiresAuthentication);

  /// Whether the system may read [property] only after authentication.
  bool requiresAuthentication(EntityPropertyInfo property) =>
      property.exposeAsProperty &&
      (authenticationPolicy ?? property.authenticationPolicy) != null;

  /// Whether any exposed property uses semantic `indexingKey` (iOS 18.4+).
  bool get hasIndexingKeys =>
      properties.any((p) => p.exposeAsProperty && p.indexingKey != null);

  /// Returns the effective cache key to use for App Group fallback, or null
  /// when no fallback should be generated.
  ///
  /// - Returns [persistedCacheKey] verbatim when explicitly set.
  /// - Returns `app_intents.entities.<identifier>` when [enumerable] or
  ///   [indexed] is true (auto-fallback for long-lived entities).
  /// - Returns null otherwise.
  String? get effectiveCacheKey {
    if (persistedCacheKey != null) return persistedCacheKey;
    if (enumerable || indexed) return 'app_intents.entities.$identifier';
    return null;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! EntityInfo) return false;
    return className == other.className &&
        identifier == other.identifier &&
        title == other.title &&
        pluralTitle == other.pluralTitle &&
        description == other.description &&
        modelType == other.modelType &&
        displayImageName == other.displayImageName &&
        displaySystemImageName == other.displaySystemImageName &&
        indexed == other.indexed &&
        enumerable == other.enumerable &&
        persistedCacheKey == other.persistedCacheKey &&
        schema == other.schema &&
        ownership == other.ownership &&
        valueQuery == other.valueQuery &&
        exportAs == other.exportAs &&
        importable == other.importable &&
        syncable == other.syncable &&
        relevantEntities == other.relevantEntities &&
        suggestedLimit == other.suggestedLimit &&
        authenticationPolicy == other.authenticationPolicy &&
        snippet == other.snippet &&
        _listEquals(properties, other.properties);
  }

  @override
  int get hashCode => Object.hash(
    className,
    identifier,
    title,
    pluralTitle,
    description,
    modelType,
    displayImageName,
    displaySystemImageName,
    indexed,
    enumerable,
    persistedCacheKey,
    schema,
    ownership,
    valueQuery,
    exportAs,
    importable,
    syncable,
    relevantEntities,
    suggestedLimit,
    Object.hashAll([...properties, authenticationPolicy, snippet]),
  );

  @override
  String toString() =>
      'EntityInfo(className: $className, identifier: $identifier, title: $title, '
      'pluralTitle: $pluralTitle, description: $description, modelType: $modelType, '
      'displayImageName: $displayImageName, '
      'displaySystemImageName: $displaySystemImageName, indexed: $indexed, enumerable: $enumerable, '
      'persistedCacheKey: $persistedCacheKey, schema: $schema, ownership: $ownership, '
      'valueQuery: $valueQuery, exportAs: $exportAs, importable: $importable, '
      'syncable: $syncable, '
      'relevantEntities: $relevantEntities, suggestedLimit: $suggestedLimit, '
      'authenticationPolicy: $authenticationPolicy, '
      'snippet: $snippet, '
      'properties: $properties)';
}

/// Represents analyzed information about an entity property.
class EntityPropertyInfo {
  /// The field name of the property.
  final String fieldName;

  /// The Dart type of the property.
  final String dartType;

  /// The role of this property in the entity.
  final EntityPropertyRole role;

  /// Experimental (WWDC26 / #50): whether to emit this field as a Swift
  /// `@Property(...)` exposed to the system (Spotlight / Apple Intelligence).
  final bool exposeAsProperty;

  /// The `@Property(title:)` value, when [exposeAsProperty] is true.
  final String? propertyTitle;

  /// Experimental (27.3 SDK): the `@Property(description:)` value, when
  /// [exposeAsProperty] is true.
  final String? propertyDescription;

  /// The `CSSearchableItemAttributeSet` key path name (without leading `\.`) for
  /// `@Property(indexingKey:)` semantic indexing (iOS 18.4+).
  final String? indexingKey;

  /// The authentication for reading this property (27.3 SDK). Null when it adds
  /// nothing to the entity's.
  final IntentAuthenticationType? authenticationPolicy;

  /// Experimental (WWDC26 #54 / #128): the part this field plays when the
  /// entity is exported as a system structured type (`@EntityExportField`).
  final EntityExportRoleKind? exportRole;

  /// Experimental (WWDC26 #55 / #132): whether this field is the entity's
  /// stable cross-device identifier (`@EntityStableId`), pairing with the
  /// local `@EntityId` in a `SyncableEntityIdentifier`.
  final bool isStableId;

  const EntityPropertyInfo({
    required this.fieldName,
    required this.dartType,
    required this.role,
    this.exposeAsProperty = false,
    this.propertyTitle,
    this.propertyDescription,
    this.indexingKey,
    this.authenticationPolicy,
    this.exportRole,
    this.isStableId = false,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! EntityPropertyInfo) return false;
    return fieldName == other.fieldName &&
        dartType == other.dartType &&
        role == other.role &&
        exposeAsProperty == other.exposeAsProperty &&
        propertyTitle == other.propertyTitle &&
        propertyDescription == other.propertyDescription &&
        indexingKey == other.indexingKey &&
        authenticationPolicy == other.authenticationPolicy &&
        exportRole == other.exportRole &&
        isStableId == other.isStableId;
  }

  @override
  int get hashCode => Object.hash(
    fieldName,
    dartType,
    role,
    exposeAsProperty,
    propertyTitle,
    propertyDescription,
    indexingKey,
    authenticationPolicy,
    exportRole,
    isStableId,
  );

  @override
  String toString() =>
      'EntityPropertyInfo(fieldName: $fieldName, dartType: $dartType, role: $role, '
      'exposeAsProperty: $exposeAsProperty, propertyTitle: $propertyTitle, '
      'propertyDescription: $propertyDescription, '
      'indexingKey: $indexingKey, '
      'authenticationPolicy: $authenticationPolicy, exportRole: $exportRole, '
      'isStableId: $isStableId)';
}

/// Experimental (WWDC26 #55): the ownership state of an entity, mapped to a
/// member of the Swift `EntityOwnership` option set.
enum EntityOwnershipType { unknown, shared, public }

/// Experimental (WWDC26 #54): the system structured type an entity is exported
/// as via `ValueRepresentation`. Mirrors `EntityExportType` in annotations.
enum EntityExportKind {
  /// `AppIntents.IntentPerson`, built from the id/title roles.
  person,

  /// `GeoToolbox.PlaceDescriptor`, built from the coordinate/address export
  /// roles plus the title role as `commonName`.
  place,
}

/// Experimental (WWDC26 #54 / #128): the part an entity field plays in a
/// structured export. Mirrors `EntityExportRole` in annotations.
enum EntityExportRoleKind { latitude, longitude, address }

/// The role of an entity property.
enum EntityPropertyRole {
  /// The unique identifier property.
  id,

  /// The display title property.
  title,

  /// The display subtitle property.
  subtitle,

  /// The image property.
  image,

  /// The default query property.
  defaultQuery,

  /// A regular property with no special role.
  none,
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
