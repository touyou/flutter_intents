import 'package:app_intents_codegen/src/experimental/experimental_features.dart';
import 'package:app_intents_codegen/src/generator/swift_generator.dart';
import 'package:app_intents_codegen/src/models/entity_info.dart';
import 'package:test/test.dart';

const _id = EntityPropertyInfo(
  fieldName: 'id',
  dartType: 'String',
  role: EntityPropertyRole.id,
);
const _name = EntityPropertyInfo(
  fieldName: 'name',
  dartType: 'String',
  role: EntityPropertyRole.title,
);

EntityInfo _entity(
  String name, {
  String? schema,
  bool syncable = false,
  List<EntityPropertyInfo> extra = const [],
}) => EntityInfo(
  className: name,
  identifier: 'com.example.$name',
  title: name,
  pluralTitle: name,
  schema: schema,
  syncable: syncable,
  properties: [_id, _name, ...extra],
);

String _registration(String swift) =>
    swift.substring(swift.indexOf('func registerOnscreenEntities()'));

void main() {
  group('registerOnscreenEntities() (#56)', () {
    test('maps every entity to its Swift type', () {
      final swift = const SwiftGenerator().generateAll(
        entities: [_entity('SongEntity'), _entity('AlbumEntity')],
      );

      expect(swift, contains('import app_intents'));
      expect(
        _registration(swift),
        startsWith('''
func registerOnscreenEntities() {
    AppIntentsPlugin.onscreenEntityResolver = { entityIdentifier, id in
        switch entityIdentifier {
        case "com.example.SongEntity":
            return EntityIdentifier(for: SongEntity.self, identifier: id)
        case "com.example.AlbumEntity":
            return EntityIdentifier(for: AlbumEntity.self, identifier: id)
        default:
            return nil
        }
    }
}
'''),
      );
    });

    test('is left out without entities', () {
      expect(
        const SwiftGenerator().generateAll(),
        isNot(contains('registerOnscreenEntities')),
      );
    });

    test('guards an entity that needs a newer iOS', () {
      final swift = _registration(
        const SwiftGenerator().generateAll(
          entities: [
            _entity(
              'NoteEntity',
              extra: const [
                EntityPropertyInfo(
                  fieldName: 'body',
                  dartType: 'String',
                  role: EntityPropertyRole.none,
                  exposeAsProperty: true,
                  indexingKey: 'contentDescription',
                ),
              ],
            ),
          ],
        ),
      );

      expect(
        swift,
        contains('guard #available(iOS 18.4, *) else { return nil }'),
      );
    });

    test('follows a schema entity into both branches', () {
      const experimental = ExperimentalFeatures(masterEnabled: true);
      final swift = _registration(
        const SwiftGenerator(experimental: experimental).generateAll(
          entities: [_entity('BoardEntity', schema: 'whiteboard.board')],
        ),
      );

      expect(
        swift,
        contains('''
            #if APP_INTENTS_WWDC26
            guard #available(iOS 27.0, *) else { return nil }
            return EntityIdentifier(for: BoardEntity.self, identifier: id)
            #else
            return EntityIdentifier(for: BoardEntity.self, identifier: id)
            #endif
'''),
      );
    });

    test('has no identifier for a dual-id entity in the WWDC26 branch', () {
      const experimental = ExperimentalFeatures(masterEnabled: true);
      final swift = _registration(
        const SwiftGenerator(experimental: experimental).generateAll(
          entities: [
            _entity(
              'DeviceEntity',
              syncable: true,
              extra: const [
                EntityPropertyInfo(
                  fieldName: 'serverId',
                  dartType: 'String',
                  role: EntityPropertyRole.none,
                  isStableId: true,
                ),
              ],
            ),
          ],
        ),
      );

      expect(
        swift,
        contains('''
            #if APP_INTENTS_WWDC26
            return nil
            #else
'''),
      );
    });
  });
}
