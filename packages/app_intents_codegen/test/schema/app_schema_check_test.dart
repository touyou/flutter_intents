import 'package:app_intents_codegen/src/experimental/experimental_features.dart';
import 'package:app_intents_codegen/src/generator/swift_generator.dart';
import 'package:app_intents_codegen/src/models/entity_info.dart';
import 'package:app_intents_codegen/src/models/enum_info.dart';
import 'package:app_intents_codegen/src/models/intent_info.dart';
import 'package:app_intents_codegen/src/models/union_info.dart';
import 'package:app_intents_codegen/src/schema/app_schema_check.dart';
import 'package:app_intents_codegen/src/schema/app_schema_definition.dart';
import 'package:app_intents_codegen/src/schema/app_schema_table.dart';
import 'package:test/test.dart';

EntityInfo _entity(
  String? schema, {
  String className = 'ItemEntity',
  Map<String, String> properties = const {},
  bool indexed = true,
}) => EntityInfo(
  className: className,
  identifier: 'com.example.$className',
  title: 'Item',
  pluralTitle: 'Items',
  schema: schema,
  indexed: indexed,
  properties: [
    const EntityPropertyInfo(
      fieldName: 'id',
      dartType: 'String',
      role: EntityPropertyRole.id,
    ),
    for (final MapEntry(key: name, value: type) in properties.entries)
      EntityPropertyInfo(
        fieldName: name,
        dartType: type,
        role: EntityPropertyRole.title,
      ),
  ],
);

IntentInfo _intent(String schema, List<IntentParamInfo> parameters) =>
    IntentInfo(
      className: 'ActIntent',
      identifier: 'com.example.act',
      title: 'Act',
      implementation: IntentImplementationType.dart,
      schema: schema,
      parameters: parameters,
    );

IntentParamInfo _param(
  String name,
  String type, {
  String? entityType,
  String? entityCollectionType,
  String? enumType,
  UnionInfo? unionInfo,
}) => IntentParamInfo(
  fieldName: name,
  dartType: type,
  title: name,
  isOptional: false,
  entityType: entityType,
  entityCollectionType: entityCollectionType,
  enumType: enumType,
  unionInfo: unionInfo,
);

List<String> _check({
  List<IntentInfo> intents = const [],
  List<EntityInfo> entities = const [],
  List<EnumInfo> enums = const [],
  Set<ExperimentalFeature> features = const {},
}) => checkAppSchemas(
  SwiftGenerator(
    experimental: ExperimentalFeatures(masterEnabled: true, enabled: features),
  ),
  intents: intents,
  entities: entities,
  enums: enums,
);

void main() {
  test('the table covers every schema shape the check tells apart', () {
    expect(appSchemaTable['mail.account']!.members, {
      'name': 'String',
      'emailAddress': 'String',
    });
    expect(appSchemaTable['journal.createEntry']!.returnsValue, isTrue);
    expect(appSchemaTable['mail.category']!.kind, AppSchemaKind.enumeration);
  });

  test('accepts a declaration with every member and more', () {
    expect(
      _check(
        entities: [
          _entity(
            'mail.account',
            properties: {
              'name': 'String',
              'emailAddress': 'String',
              'nickname': 'String',
            },
          ),
          _entity(null, className: 'PlainEntity'),
        ],
      ),
      isEmpty,
    );
  });

  test('names each missing member and its type', () {
    final [message] = _check(
      entities: [
        _entity('mail.account', properties: {'name': 'String'}),
      ],
    );

    expect(
      message,
      'ItemEntity does not satisfy the App Schema "mail.account", so a build '
      'with APP_INTENTS_WWDC26 is likely to fail:\n'
      '  - missing "emailAddress": String',
    );
  });

  test('says when the package cannot generate the member', () {
    final [message] = _check(entities: [_entity('mail.message')]);

    expect(message, contains('missing "isRead": Bool\n'));
    expect(
      message,
      contains('missing "to": [IntentPerson] (not supported by this package)'),
    );
    expect(message, contains('missing "subject": String?\n'));
  });

  test('names a member of another type or optionality', () {
    final [message] = _check(
      entities: [
        _entity(
          'mail.account',
          properties: {'name': 'int', 'emailAddress': 'String?'},
        ),
      ],
    );

    expect(message, contains('"name" is Int, and the schema asks for String'));
    expect(
      message,
      contains('"emailAddress" is String?, and the schema asks for String'),
    );
  });

  test('rejects an unknown schema and the wrong annotation', () {
    final messages = _check(
      entities: [_entity('mail.unknown'), _entity('mail.archiveMail')],
      enums: const [
        EnumInfo(
          className: 'Kind',
          identifier: 'com.example.kind',
          title: 'Kind',
          schema: 'mail.category',
          cases: [],
        ),
      ],
    );

    expect(messages, [
      contains('no schema named "mail.unknown"'),
      contains('belongs on @IntentSpec, not @EntitySpec'),
    ]);
  });

  group('an intent', () {
    final message = _entity('mail.message', className: 'MailEntity');

    List<String> check(
      IntentParamInfo parameter, {
      List<IntentParamInfo> extra = const [],
      EntityInfo? entity,
    }) => _check(
      intents: [
        _intent('mail.archiveMail', [parameter, ...extra]),
      ],
      entities: [if (entity != null) entity],
    ).where((m) => m.startsWith('ActIntent')).toList();

    test('takes the entity that adopts the schema it asks for', () {
      final parameter = _param(
        'entities',
        'List<String>',
        entityCollectionType: 'MailEntity',
      );

      expect(check(parameter, entity: message), isEmpty);
      expect(
        check(parameter, entity: _entity(null, className: 'MailEntity')).single,
        contains(
          '"entities" is [@AppEntity without a schema], and the schema asks '
          'for [@AppEntity(schema: .mail.message)]',
        ),
      );
    });

    test('may add optional parameters only', () {
      final parameter = _param(
        'entities',
        'List<String>',
        entityCollectionType: 'MailEntity',
      );

      expect(
        check(parameter, extra: [_param('note', 'String?')], entity: message),
        isEmpty,
      );
      expect(
        check(
          parameter,
          extra: [_param('note', 'String')],
          entity: message,
        ).single,
        contains('"note" is not part of the schema'),
      );
    });

    group('is compared by the types the generator writes', () {
      const ink = EnumInfo(
        className: 'Ink',
        identifier: 'com.example.ink',
        title: 'Ink',
        schema: 'whiteboard.color',
        cases: [],
      );
      List<String> updateItem(IntentParamInfo color) => _check(
        intents: [
          _intent('whiteboard.updateItem', [
            _param('target', 'String', entityType: 'ItemEntity'),
            color,
            _param('label', 'String?'),
          ]),
        ],
        entities: [_entity('whiteboard.item')],
        enums: [ink],
      ).where((m) => m.startsWith('ActIntent')).toList();

      test('for an optional enum', () {
        expect(updateItem(_param('color', 'Ink?', enumType: 'Ink')), isEmpty);
        expect(
          updateItem(_param('color', 'Ink', enumType: 'Ink')).single,
          contains(
            '"color" is @AppEnum(schema: .whiteboard.color), and the schema '
            'asks for @AppEnum(schema: .whiteboard.color)?',
          ),
        );
      });

      test('for a type that needs another feature', () {
        List<String> timer(Set<ExperimentalFeature> features) => _check(
          intents: [
            _intent('clock.createTimer', [
              _param('duration', 'Duration'),
              _param('label', 'String?'),
            ]),
          ],
          features: features,
        );

        expect(timer({}).join(), isNot(contains('"duration"')));
        expect(
          timer({ExperimentalFeature.appSchema}).join(),
          contains('"duration" is Measurement<UnitDuration>'),
        );
      });

      test('for a union', () {
        const item = UnionInfo(
          className: 'AudioChoice',
          identifier: 'com.example.audio',
          title: 'Audio',
          cases: [
            UnionCaseInfo(dartClassName: 'Song', entityType: 'SongEntity'),
          ],
        );
        expect(
          _check(
            intents: [
              _intent('audio.playAudio', [
                _param('audioEntity', 'AudioChoice', unionInfo: item),
              ]),
            ],
          ).join(),
          isNot(contains('"audioEntity"')),
        );
      });
    });

    test('is left alone when only Kotlin implements it', () {
      expect(
        _check(
          intents: [
            const IntentInfo(
              className: 'ActIntent',
              identifier: 'com.example.act',
              title: 'Act',
              implementation: IntentImplementationType.kotlin,
              schema: 'whiteboard.updateBoard',
              parameters: [],
            ),
          ],
        ),
        isEmpty,
      );
    });

    test('has to return a value when the schema does', () {
      expect(
        _check(intents: [_intent('journal.createEntry', const [])]).single,
        contains('has to return a value'),
      );
    });

    test('needs its schema entities to be searchable', () {
      List<String> check({required bool indexed}) => _check(
        intents: [
          _intent('whiteboard.openBoard', [
            _param('target', 'String', entityType: 'BoardEntity'),
          ]),
        ],
        entities: [
          _entity(
            'whiteboard.board',
            className: 'BoardEntity',
            indexed: indexed,
            properties: {
              'title': 'String',
              'creationDate': 'DateTime',
              'lastModificationDate': 'DateTime',
            },
          ),
        ],
      );

      expect(check(indexed: true), isEmpty);
      expect(
        check(indexed: false).single,
        contains('Siri has to be able to search BoardEntity'),
      );
    });
  });
}
