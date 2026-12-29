/// The macro an App Schema belongs to, with the annotation that emits it.
enum AppSchemaKind {
  /// `@AppEntity(schema:)`
  entity('@EntitySpec'),

  /// `@AppIntent(schema:)`
  intent('@IntentSpec'),

  /// `@AppEnum(schema:)`
  enumeration('@EnumSpec');

  const AppSchemaKind(this.annotation);

  /// The Dart annotation whose `schema:` takes this kind.
  final String annotation;
}

/// What an App Schema asks a conforming type to declare.
class AppSchemaDefinition {
  /// Creates a definition.
  const AppSchemaDefinition(
    this.kind, {
    this.members = const {},
    this.protocols = const [],
    this.returnsValue = false,
    this.deprecated = false,
  });

  /// The macro the schema belongs to.
  final AppSchemaKind kind;

  /// Property (entity) or parameter (intent) names with their Swift types.
  final Map<String, String> members;

  /// The protocols an entity has to conform to besides `AppEntity`. Empty for
  /// an intent, whose macro adds them (`OpenIntent`, `DeleteIntent`, …).
  final List<String> protocols;

  /// Whether the intent's `perform()` returns a value.
  final bool returnsValue;

  /// Whether Apple has deprecated the schema.
  final bool deprecated;
}
