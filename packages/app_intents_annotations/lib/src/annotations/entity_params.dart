import 'entity_export.dart';
import 'intent_authentication.dart';

/// Annotations for marking entity parameters in intent specifications.
class EntityId {
  const EntityId();
}

/// Annotations for marking entity parameters in intent specifications.
class EntityTitle {
  const EntityTitle();
}

/// Annotations for marking entity parameters in intent specifications.
class EntitySubtitle {
  const EntitySubtitle();
}

/// Annotations for marking entity parameters in intent specifications.
class EntityImage {
  const EntityImage();
}

/// Marks the entity field holding the **stable**, cross-device identifier of a
/// `@EntitySpec(syncable: true)` entity (#132).
///
/// Use this only when the entity's `@EntityId` is *local* — assigned by this
/// device or this install — and a second, server-assigned identifier is what
/// stays the same everywhere. Declaring it turns the generated entity's Swift
/// `id` into `SyncableEntityIdentifier<String, String>`, so Siri can carry a
/// reference to the entity from one device to another.
///
/// When the `@EntityId` is *already* stable (a server UUID), do **not** declare
/// this: `@EntitySpec(syncable: true)` alone is enough and costs nothing.
///
/// Requires `syncable: true` and the `donation` experimental feature; the
/// generated entity dual-branches, because `SyncableEntityIdentifier` is iOS
/// 27 only. A dual-id entity cannot currently be used as an
/// `@IntentParam(entityType:)` value — codegen rejects that combination rather
/// than putting a non-serializable identifier on the wire.
class EntityStableId {
  const EntityStableId();
}

/// Annotations for marking entity parameters in intent specifications.
class EntityDefaultQuery {
  const EntityDefaultQuery();
}

/// Marks an entity field to be exposed to the system as a Swift `@Property`.
///
/// Use this for semantic properties beyond the id/title/subtitle/image roles —
/// for example a message body or note that Spotlight and Apple Intelligence
/// should be able to search.
///
/// - [title]: optional human-readable title (`@Property(title: "Body")`).
/// - [indexingKey]: a `CSSearchableItemAttributeSet` key path name (without the
///   leading `\.`), e.g. `'contentDescription'`. When set, generates
///   `@Property(indexingKey: \.contentDescription)` for semantic indexing
///   (iOS 18.4+). The generated entity gets an explicit initializer because the
///   `@Property` wrapper has no `init(wrappedValue:)`.
/// - The field is a `String`, `int`, `double`, `bool` or `DateTime`. In the map
///   your query handler or cache returns, write a `DateTime` with
///   `toUtc().toIso8601String()`: without `toUtc()` a local time names no zone,
///   and a cached one changes when the device moves to another.
/// - [description]: what the property holds, for Siri AI (27.3 SDK).
class EntityProperty {
  /// An optional human-readable title for the property.
  final String? title;

  /// **Experimental (Siri AI, 27.3 SDK).** What the property holds, so Siri can
  /// match it to a request: name the format, range or unit of the value.
  ///
  /// With the `property-description` experimental feature this is generated as
  /// `@Property(title:description:)`. That initializer is iOS 27.3+, so the
  /// entity, and every intent and App Shortcut that takes it, is then available
  /// from iOS 27.3 only. Without the feature the description is left out and
  /// nothing changes. See `docs/adr/0012-entity-property-description.md`.
  final String? description;

  /// A `CSSearchableItemAttributeSet` key path name for semantic indexing.
  ///
  /// It is iOS 18.4+, so the entity, and every intent and App Shortcut that
  /// takes it, is available from iOS 18.4 only.
  final String? indexingKey;

  /// **Experimental (27.3 SDK).** What a person has to do before the system may
  /// read this property, such as unlocking the device.
  ///
  /// A build that cannot say so, without the `authentication-policy`
  /// experimental feature or the 27.3 SDK, does not expose the property to the
  /// system at all, so the value is never shown without the check. With it, the
  /// entity and every intent that takes it need iOS 27.3, as with [description].
  ///
  /// It covers what Siri and Shortcuts read from the entity, not what your
  /// intent returns: protect that with the intent's own `authenticationPolicy`.
  /// Together with [indexingKey], `@EntityExportField` or `@EntityStableId`, which
  /// share the value without a check, it is a generation error.
  final IntentAuthentication? authenticationPolicy;

  const EntityProperty({
    this.title,
    this.description,
    this.indexingKey,
    this.authenticationPolicy,
  });
}

/// Marks an entity field as supplying part of a structured **export** value
/// (#54, #128).
///
/// Unlike [EntityProperty] — which exposes a field to Spotlight / Apple
/// Intelligence as a Swift `@Property` — this only tells the code generator
/// which field to read when building the system type named by
/// `@EntitySpec(exportAs:)`. The field becomes a plain stored property on the
/// generated Swift entity and is populated from the same entity dictionary the
/// queries already return, so the Dart cache projection must include it.
///
/// ```dart
/// @EntitySpec(identifier: '…', title: 'Store', pluralTitle: 'Stores',
///             exportAs: EntityExportType.place)
/// class StoreEntitySpec extends EntitySpecBase<Store> {
///   @EntityId final String id;
///   @EntityTitle final String name;
///   @EntityExportField(EntityExportRole.latitude) final double? lat;
///   @EntityExportField(EntityExportRole.longitude) final double? lng;
/// }
/// ```
class EntityExportField {
  /// The part this field plays in the structured export.
  final EntityExportRole role;

  const EntityExportField(this.role);
}
