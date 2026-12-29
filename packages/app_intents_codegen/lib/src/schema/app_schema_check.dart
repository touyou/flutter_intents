import '../generator/swift_generator.dart';
import '../models/entity_info.dart';
import '../models/enum_info.dart';
import '../models/intent_info.dart';
import '../models/union_info.dart';
import 'app_schema_definition.dart';
import 'app_schema_table.dart';

const _documentation =
    'https://developer.apple.com/documentation/appintents/app-schema-domains';

/// Names what each `schema:` declaration lacks, one message per declaration.
///
/// The generated Swift type-checks without the members a schema requires; the
/// build only fails at its last step, when Xcode exports the App Intents
/// metadata. The rules here are what that step reports with Xcode 27.3. These
/// are warnings, not errors, because Apple can change the requirements before
/// [appSchemaTable] catches up.
List<String> checkAppSchemas({
  List<IntentInfo> intents = const [],
  List<EntityInfo> entities = const [],
  List<EnumInfo> enums = const [],
}) {
  final types = _DeclaredTypes(entities, enums);
  return [
    for (final info in entities)
      if (info.schema case final schema?)
        ?_check(info.className, schema, AppSchemaKind.entity, {
          for (final p in info.properties)
            if (p.role != EntityPropertyRole.id)
              p.fieldName: _swift.dartTypeToSwiftType(p.dartType),
        }),
    for (final info in intents)
      if (info.schema case final schema?)
        ?_check(info.className, schema, AppSchemaKind.intent, {
          for (final p in info.parameters) p.fieldName: types.of(p),
        }, unsearchable: types.unsearchable(info)),
    for (final info in enums)
      if (info.schema case final schema?)
        ?_check(info.className, schema, AppSchemaKind.enumeration, const {}),
  ];
}

const _swift = SwiftGenerator();

String? _check(
  String className,
  String schema,
  AppSchemaKind kind,
  Map<String, String> declared, {
  Set<String> unsearchable = const {},
}) {
  final definition = appSchemaTable[schema];
  if (definition == null) {
    return '$className: no schema named "$schema" in Apple\'s documentation '
        'as of $appSchemaTableDate. If it is newer than that, look up the '
        'members it requires: $_documentation';
  }
  if (definition.kind != kind) {
    return '$className: "$schema" belongs on ${definition.kind.annotation}, '
        'not ${kind.annotation}.';
  }

  final members = definition.members;
  final problems = [
    for (final MapEntry(key: name, value: type) in members.entries)
      if (declared[name] case final actual?) ...[
        if (!_matches(type, actual))
          '"$name" is $actual, and the schema asks for $type',
      ] else
        'missing "$name": $type'
            '${_canGenerate(kind, type) ? '' : ' (not supported by this package)'}',
    if (kind == AppSchemaKind.intent)
      for (final MapEntry(key: name, value: type) in declared.entries)
        if (!members.containsKey(name) && !type.endsWith('?'))
          '"$name" is not part of the schema, so it has to be optional',
    for (final entity in unsearchable)
      'Siri has to be able to search $entity: set "indexed: true" or '
          '"valueQuery: true" on its @EntitySpec',
    for (final protocol in definition.protocols)
      'has to conform to $protocol (not supported by this package)',
    if (definition.returnsValue)
      'has to return a value (not supported by this package)',
  ];
  if (problems.isEmpty) return null;
  return [
    '$className does not satisfy the App Schema "$schema", so a build with '
        'APP_INTENTS_WWDC26 is likely to fail:',
    for (final problem in problems) '  - $problem',
  ].join('\n');
}

String _withoutOptional(String type) =>
    type.endsWith('?') ? type.substring(0, type.length - 1) : type;

bool _matches(String expected, String actual) =>
    expected == actual ||
    _withoutOptional(expected) == 'any AppEntity' &&
        actual.startsWith('@AppEntity') &&
        expected.endsWith('?') == actual.endsWith('?');

bool _canGenerate(AppSchemaKind kind, String type) {
  final base = _withoutOptional(type);
  if (const {'String', 'Int', 'Double', 'Bool', 'Date'}.contains(base)) {
    return true;
  }
  return kind == AppSchemaKind.intent &&
      (const {
            'IntentFile',
            'Duration',
            'PersonNameComponents',
            'any AppEntity',
            '@UnionValue',
          }.contains(base) ||
          base.startsWith('@App') ||
          base.startsWith('[@AppEntity'));
}

/// Writes a parameter's type the way Apple's schema pages do, so an entity or
/// enum reads as the schema it adopts.
class _DeclaredTypes {
  _DeclaredTypes(List<EntityInfo> entities, List<EnumInfo> enums)
    : _unsearchable = {
        for (final e in entities)
          if (e.schema != null && !e.indexed && !e.valueQuery) e.className,
      },
      _names = {
        for (final e in entities) e.className: _name('@AppEntity', e.schema),
        for (final e in enums) e.className: _name('@AppEnum', e.schema),
      };

  final Map<String, String> _names;
  final Set<String> _unsearchable;

  /// The schema entities [info] takes that the system cannot look up by text.
  Set<String> unsearchable(IntentInfo info) => {
    for (final p in info.parameters)
      ...[
        p.entityType,
        p.entityCollectionType,
        for (final c in p.unionInfo?.cases ?? const <UnionCaseInfo>[])
          c.entityType,
      ].nonNulls.where(_unsearchable.contains),
  };

  static String _name(String macro, String? schema) =>
      schema == null ? '$macro without a schema' : '$macro(schema: .$schema)';

  String of(IntentParamInfo param) {
    final type = switch (param) {
      IntentParamInfo(fileType: _?) => 'IntentFile',
      IntentParamInfo(unionInfo: _?) => '@UnionValue',
      IntentParamInfo(entityCollectionType: final type?) =>
        '[${_names[type] ?? type}]',
      IntentParamInfo(entityType: final type?) => _names[type] ?? type,
      IntentParamInfo(enumType: final type?) => _names[type] ?? type,
      _ => switch (_withoutOptional(param.dartType)) {
        'PersonName' => 'PersonNameComponents',
        final type => _swift.dartTypeToSwiftType(type),
      },
    };
    return param.isOptional ? '$type?' : type;
  }
}
