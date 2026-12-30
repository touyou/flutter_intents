import 'package:app_intents_codegen/src/experimental/experimental_features.dart';
import 'package:app_intents_codegen/src/generator/swift_generator.dart';
import 'package:app_intents_codegen/src/models/entity_info.dart';
import 'package:app_intents_codegen/src/models/intent_info.dart';
import 'package:app_intents_codegen/src/models/union_info.dart';
import 'package:test/test.dart';

const _descriptions = SwiftGenerator(
  experimental: ExperimentalFeatures(
    masterEnabled: true,
    enabled: {ExperimentalFeature.propertyDescription},
  ),
);
const _all = SwiftGenerator(
  experimental: ExperimentalFeatures(masterEnabled: true),
);
const _gate =
    '#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2)';

EntityInfo _entity({
  String? title = 'Body',
  String? description = 'The text of the note',
  String? indexingKey,
  String? schema,
  bool valueQuery = false,
}) => EntityInfo(
  className: 'NoteEntity',
  identifier: 'com.example.Note',
  title: 'Note',
  pluralTitle: 'Notes',
  schema: schema,
  valueQuery: valueQuery,
  ownership: EntityOwnershipType.shared,
  properties: [
    const EntityPropertyInfo(
      fieldName: 'id',
      dartType: 'String',
      role: EntityPropertyRole.id,
    ),
    const EntityPropertyInfo(
      fieldName: 'name',
      dartType: 'String',
      role: EntityPropertyRole.title,
    ),
    EntityPropertyInfo(
      fieldName: 'body',
      dartType: 'String',
      role: EntityPropertyRole.none,
      exposeAsProperty: true,
      propertyTitle: title,
      propertyDescription: description,
      indexingKey: indexingKey,
    ),
  ],
);

IntentInfo _intent({
  String? entityType,
  String? entityCollectionType,
  UnionInfo? union,
}) => IntentInfo(
  className: 'OpenNoteIntent',
  identifier: 'com.example.openNote',
  title: 'Open Note',
  implementation: IntentImplementationType.dart,
  parameters: [
    IntentParamInfo(
      fieldName: 'note',
      dartType: 'String',
      title: 'Note',
      isOptional: false,
      entityType: entityType,
      entityCollectionType: entityCollectionType,
      unionInfo: union,
    ),
  ],
);

void main() {
  group('@EntityProperty(description:)', () {
    test('moves the entity to a 27.3 branch and keeps the stable form', () {
      final swift = _descriptions.generateEntity(_entity());
      final [gated, stable] = swift.split('#else\n');

      expect(
        gated,
        contains('$_gate\n@available(iOS 27.3, *)\nstruct NoteEntity'),
      );
      expect(
        gated,
        contains(
          '@Property(title: "Body", description: "The text of the note")\n'
          '    var body: String',
        ),
      );
      expect(
        gated,
        contains('@available(iOS 27.3, *)\nstruct NoteEntityQuery'),
      );
      expect(stable, contains('@available(iOS 17.0, *)\nstruct NoteEntity'));
      expect(stable, contains('@Property(title: "Body")\n'));
      expect(stable, isNot(contains('description:')));
    });

    test('goes before indexingKey, which keeps 18.4 in the stable form', () {
      final swift = _descriptions.generateEntity(
        _entity(indexingKey: 'contentDescription'),
      );
      expect(
        swift,
        contains(
          '@Property(title: "Body", description: "The text of the note", '
          r'indexingKey: \.contentDescription)',
        ),
      );
      expect(
        swift,
        contains('#else\n@available(iOS 18.4, *)\nstruct NoteEntity'),
      );
    });

    test('falls back to the field name as title and escapes the text', () {
      final swift = _descriptions.generateEntity(
        _entity(title: null, description: r'Say "\(x)"'),
      );
      expect(
        swift,
        contains(r'@Property(title: "body", description: "Say \"\\(x)\"")'),
      );
    });

    test('changes nothing without the feature', () {
      expect(
        const SwiftGenerator().generateEntity(_entity()),
        const SwiftGenerator().generateEntity(_entity(description: null)),
      );
    });

    test('additive blocks and the value query follow the entity', () {
      final swift = _all.generateEntity(_entity(valueQuery: true));
      expect(swift, isNot(contains('#if APP_INTENTS_WWDC26\n')));
      expect(
        swift,
        contains(
          '$_gate\n@available(iOS 27.3, *)\n'
          'extension NoteEntity: OwnershipProvidingEntity',
        ),
      );
      expect(
        swift,
        contains(
          '$_gate\n@available(iOS 27.3, *)\nstruct NoteEntityValueQuery',
        ),
      );
    });

    test('a 27.0 schema on the same entity needs 27.3 too', () {
      final swift = _all.generateEntity(_entity(schema: 'messages.message'));
      expect(
        swift,
        contains(
          '$_gate\n@available(iOS 27.3, *)\n'
          '@AppEntity(schema: .messages.message)',
        ),
      );
    });

    const union = UnionInfo(
      className: 'NoteContent',
      identifier: 'com.example.NoteContent',
      cases: [
        UnionCaseInfo(dartClassName: 'NoteCase', entityType: 'NoteEntity'),
      ],
    );
    for (final (name, intent) in [
      ('an entity', _intent(entityType: 'NoteEntity')),
      ('a collection', _intent(entityCollectionType: 'NoteEntity')),
      ('a union', _intent(union: union)),
    ]) {
      test('an intent taking it as $name follows it', () {
        final swift = _all.generateAll(
          intents: [intent],
          entities: [_entity()],
        );
        expect(
          swift,
          contains('$_gate\n@available(iOS 27.3, *)\nstruct OpenNoteIntent'),
        );
        expect(
          swift,
          contains('#else\n@available(iOS 17.0, *)\nstruct OpenNoteIntent'),
        );
      });
    }

    test('next to a video entity, the narrower video condition wins', () {
      final swift = _all.generateAll(
        intents: [
          const IntentInfo(
            className: 'OpenNoteIntent',
            identifier: 'com.example.openNote',
            title: 'Open Note',
            implementation: IntentImplementationType.dart,
            schema: 'video.playContent',
            parameters: [
              IntentParamInfo(
                fieldName: 'note',
                dartType: 'String',
                title: 'Note',
                isOptional: false,
                entityType: 'NoteEntity',
              ),
            ],
          ),
        ],
        entities: [_entity()],
      );
      expect(
        swift,
        contains(
          '$_gate && !os(macOS) && !os(watchOS)\n'
          '@available(iOS 27.3, *)\n'
          '@AppIntent(schema: .video.playContent)',
        ),
      );
    });

    test('an App Shortcut for such an intent is guarded, others are not', () {
      const shortcuts = [
        AppShortcutInfo(
          intentClassName: 'OpenNoteIntent',
          phrases: ['Open a note'],
          shortTitle: 'Open',
          systemImageName: 'note',
        ),
        AppShortcutInfo(
          intentClassName: 'OtherIntent',
          phrases: ['Other'],
          shortTitle: 'Other',
          systemImageName: 'star',
        ),
      ];
      final swift = _descriptions.generateAll(
        intents: [_intent(entityType: 'NoteEntity')],
        entities: [_entity()],
        shortcuts: shortcuts,
      );
      expect(
        swift,
        contains(
          '        $_gate\n'
          '        if #available(iOS 27.3, *) {\n'
          '            AppShortcut(\n'
          '                intent: OpenNoteIntent(),\n',
        ),
      );
      expect(
        swift,
        contains(
          '        #else\n'
          '        AppShortcut(\n'
          '            intent: OpenNoteIntent(),\n',
        ),
      );
      expect(
        swift,
        contains(
          '        #endif\n'
          '        AppShortcut(\n'
          '            intent: OtherIntent(),\n',
        ),
      );
      // AppShortcutsBuilder accepts `if #available` only from iOS 17.4, and the
      // provider is iOS 17.0.
      expect(
        swift,
        contains(
          '#if APP_INTENTS_WWDC26\n'
          '/// `AppShortcutsBuilder` accepts `if #available` only from iOS 17.4.\n'
          '@available(iOS 17.0, *)\n'
          '@resultBuilder\n'
          'enum AvailabilityShortcutsBuilder {\n',
        ),
      );
      expect(
        swift,
        contains(
          '    #if APP_INTENTS_WWDC26\n'
          '    @AvailabilityShortcutsBuilder\n'
          '    #else\n'
          '    @AppShortcutsBuilder\n'
          '    #endif\n'
          '    static var appShortcuts: [AppShortcut] {\n',
        ),
      );
    });

    test('unguarded App Shortcuts keep the system builder alone', () {
      final swift = _descriptions.generateAll(
        shortcuts: const [
          AppShortcutInfo(
            intentClassName: 'OtherIntent',
            phrases: ['Other'],
            shortTitle: 'Other',
            systemImageName: 'star',
          ),
        ],
      );
      expect(swift, contains('    @AppShortcutsBuilder\n    static var'));
      expect(swift, isNot(contains('AvailabilityShortcutsBuilder')));
    });
  });
}
