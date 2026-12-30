import 'package:app_intents_codegen/src/experimental/experimental_features.dart';
import 'package:app_intents_codegen/src/generator/swift_generator.dart';
import 'package:app_intents_codegen/src/models/entity_info.dart';
import 'package:app_intents_codegen/src/models/enum_info.dart';
import 'package:app_intents_codegen/src/models/intent_info.dart';
import 'package:app_intents_codegen/src/models/union_info.dart';
import 'package:test/test.dart';

const _stable = SwiftGenerator();
const _wwdc = SwiftGenerator(
  experimental: ExperimentalFeatures(masterEnabled: true),
);

/// Needs iOS 18.4, unless [schema] or the lack of an [indexingKey] says
/// otherwise.
EntityInfo _note({
  String? schema,
  String? indexingKey = 'contentDescription',
}) => EntityInfo(
  className: 'NoteEntity',
  identifier: 'com.example.note',
  title: 'Note',
  pluralTitle: 'Notes',
  schema: schema,
  indexed: true,
  properties: [
    const EntityPropertyInfo(
      fieldName: 'id',
      dartType: 'String',
      role: EntityPropertyRole.id,
    ),
    const EntityPropertyInfo(
      fieldName: 'title',
      dartType: 'String',
      role: EntityPropertyRole.title,
    ),
    EntityPropertyInfo(
      fieldName: 'body',
      dartType: 'String',
      role: EntityPropertyRole.none,
      exposeAsProperty: true,
      indexingKey: indexingKey,
    ),
  ],
);

const _byType = IntentParamInfo(
  fieldName: 'note',
  dartType: 'String',
  title: 'Note',
  isOptional: false,
  entityType: 'NoteEntity',
);

IntentInfo _intent(IntentParamInfo parameter, {bool cancellable = false}) =>
    IntentInfo(
      className: 'OpenNoteIntent',
      identifier: 'com.example.openNote',
      title: 'Open Note',
      implementation: IntentImplementationType.dart,
      cancellable: cancellable,
      parameters: [parameter],
    );

const _shortcuts = [
  AppShortcutInfo(
    intentClassName: 'OpenNoteIntent',
    phrases: ['Open a note'],
    shortTitle: 'Open',
    systemImageName: 'note',
  ),
];

String _declaration(String availability) =>
    '@available($availability, *)\nstruct OpenNoteIntent: ';

String _guarded(String availability) =>
    '        if #available($availability, *) {\n'
    '            AppShortcut(\n'
    '                intent: OpenNoteIntent(),\n';

void main() {
  group('An intent is no older than the types it takes', () {
    for (final (name, parameter) in [
      ('an entity', _byType),
      (
        'an entity list',
        const IntentParamInfo(
          fieldName: 'notes',
          dartType: 'List<String>',
          title: 'Notes',
          isOptional: false,
          entityCollectionType: 'NoteEntity',
        ),
      ),
      (
        "a union's first case",
        const IntentParamInfo(
          fieldName: 'item',
          dartType: 'Item',
          title: 'Item',
          isOptional: false,
          unionInfo: UnionInfo(
            className: 'Item',
            identifier: 'com.example.item',
            cases: [
              UnionCaseInfo(
                dartClassName: 'NoteItem',
                entityType: 'NoteEntity',
              ),
              UnionCaseInfo(
                dartClassName: 'OtherItem',
                entityType: 'OtherEntity',
              ),
            ],
          ),
        ),
      ),
    ]) {
      test('18.4 with an indexingKey, taken as $name', () {
        final swift = _stable.generateAll(
          intents: [_intent(parameter)],
          entities: [_note()],
          shortcuts: _shortcuts,
        );

        expect(swift, contains(_declaration('iOS 18.4')));
        expect(swift, contains(_guarded('iOS 18.4')));
        expect(swift, contains('    @AvailabilityShortcutsBuilder\n'));
        expect(swift, isNot(contains('#if ')));
      });
    }

    test('17.0 without an indexingKey', () {
      final swift = _stable.generateAll(
        intents: [_intent(_byType)],
        entities: [_note(indexingKey: null)],
        shortcuts: _shortcuts,
      );

      expect(swift, contains(_declaration('iOS 17.0')));
      expect(swift, contains('    @AppShortcutsBuilder\n'));
      expect(swift, isNot(contains('if #available(iOS')));
    });

    test('27.0 where the entity adopts a schema, 18.4 elsewhere', () {
      final swift = _wwdc.generateAll(
        intents: [_intent(_byType)],
        entities: [_note(schema: 'whiteboard.board')],
        shortcuts: _shortcuts,
      );

      expect(
        swift,
        contains('#if APP_INTENTS_WWDC26\n${_declaration('iOS 27.0')}'),
      );
      expect(swift, contains('#else\n${_declaration('iOS 18.4')}'));
      expect(
        swift,
        contains('        #if APP_INTENTS_WWDC26\n${_guarded('iOS 27.0')}'),
      );
      expect(swift, contains('        #else\n${_guarded('iOS 18.4')}'));
    });

    test('27.0 where an enum adopts a schema', () {
      final swift = _wwdc.generateAll(
        intents: [
          _intent(
            const IntentParamInfo(
              fieldName: 'color',
              dartType: 'Color',
              title: 'Color',
              isOptional: false,
              enumType: 'ColorEnum',
            ),
          ),
        ],
        enums: const [
          EnumInfo(
            className: 'ColorEnum',
            identifier: 'com.example.color',
            title: 'Color',
            schema: 'whiteboard.color',
            cases: [EnumCaseInfo(name: 'red', displayTitle: 'Red')],
          ),
        ],
      );

      expect(
        swift,
        contains('#if APP_INTENTS_WWDC26\n${_declaration('iOS 27.0')}'),
      );
      expect(swift, contains('#else\n${_declaration('iOS 17.0')}'));
    });

    test('a cancellable intent moves from 26.4 to 27.0 with its entity', () {
      String generate(EntityInfo entity) => _wwdc.generateAll(
        intents: [_intent(_byType, cancellable: true)],
        entities: [entity],
        shortcuts: _shortcuts,
      );

      final plain = generate(_note());
      expect(plain, contains(_declaration('iOS 26.4')));
      expect(plain, contains(_guarded('iOS 26.4')));
      final schema = generate(_note(schema: 'whiteboard.board'));
      expect(schema, contains(_declaration('iOS 27.0')));
    });
  });
}
