/// Analyzed information about a `@GenerableEntitySpec` class (27.3 SDK).
class GenerableInfo {
  /// The Dart class name, also the Swift and Kotlin type name.
  final String className;

  /// The human-readable name of the type.
  final String title;

  /// How one value is shown, with `{fieldName}` placeholders. Null falls back
  /// to [title].
  final String? displayTemplate;

  /// The `@EntityProperty` fields, in declaration order.
  final List<GenerablePropertyInfo> properties;

  const GenerableInfo({
    required this.className,
    required this.title,
    this.displayTemplate,
    required this.properties,
  });

  /// This class, followed by the ones its properties hold.
  Iterable<GenerableInfo> get withNested => [
    this,
    for (final p in properties) ...?p.generable?.withNested,
  ];

  @override
  bool operator ==(Object other) =>
      other is GenerableInfo &&
      other.className == className &&
      other.title == title &&
      other.displayTemplate == displayTemplate &&
      _listEquals(other.properties, properties);

  @override
  int get hashCode => Object.hash(
    className,
    title,
    displayTemplate,
    Object.hashAll(properties),
  );

  @override
  String toString() =>
      'GenerableInfo(className: $className, title: $title, '
      'displayTemplate: $displayTemplate, properties: $properties)';
}

/// One property of a [GenerableInfo].
class GenerablePropertyInfo {
  /// The field name.
  final String fieldName;

  /// The Dart type, with a trailing `?` when nullable.
  final String dartType;

  /// The human-readable name of the property.
  final String title;

  /// What the property holds, in words Siri can match to a request.
  final String description;

  /// The case names when [elementType] is an `@EnumSpec` enum, otherwise null.
  final List<String>? enumCases;

  /// The class when [elementType] is a `@GenerableEntitySpec`, otherwise null.
  final GenerableInfo? generable;

  const GenerablePropertyInfo({
    required this.fieldName,
    required this.dartType,
    required this.title,
    required this.description,
    this.enumCases,
    this.generable,
  });

  /// Whether the value may be missing.
  bool get isNullable => dartType.endsWith('?');

  /// [dartType] without the trailing `?`.
  String get baseType =>
      isNullable ? dartType.substring(0, dartType.length - 1) : dartType;

  /// Whether the property holds several values.
  bool get isList => baseType.startsWith('List<');

  /// The type of one value: `T` for a `List<T>`, otherwise [baseType].
  String get elementType => isList
      ? baseType.substring('List<'.length, baseType.length - 1)
      : baseType;

  @override
  bool operator ==(Object other) =>
      other is GenerablePropertyInfo &&
      other.fieldName == fieldName &&
      other.dartType == dartType &&
      other.title == title &&
      other.description == description &&
      _nullableListEquals(other.enumCases, enumCases) &&
      other.generable == generable;

  @override
  int get hashCode => Object.hash(
    fieldName,
    dartType,
    title,
    description,
    enumCases == null ? null : Object.hashAll(enumCases!),
    generable,
  );

  @override
  String toString() =>
      'GenerablePropertyInfo(fieldName: $fieldName, dartType: $dartType, '
      'title: $title, description: $description, enumCases: $enumCases, '
      'generable: $generable)';
}

bool _nullableListEquals<T>(List<T>? a, List<T>? b) {
  if (a == null || b == null) return a == b;
  return _listEquals(a, b);
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
