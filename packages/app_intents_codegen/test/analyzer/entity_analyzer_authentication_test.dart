import 'package:app_intents_codegen/src/analyzer/entity_analyzer.dart';
import 'package:app_intents_codegen/src/models/entity_info.dart';
import 'package:app_intents_codegen/src/models/intent_info.dart';
import 'package:source_gen/source_gen.dart';
import 'package:test/test.dart';

import '../test_utils.dart';

Future<EntityInfo> _analyze({String entity = '', String fields = ''}) async {
  final library = await resolveSource('''
    import 'package:app_intents_annotations/app_intents_annotations.dart';

    class Account {}

    @EntitySpec(
      identifier: 'com.example.Account',
      title: 'Account',
      pluralTitle: 'Accounts',
      $entity
    )
    class AccountEntity extends EntitySpecBase<Account> {
      @EntityId()
      late final String id;
      $fields
    }
  ''');
  return const EntityAnalyzer().analyze(findClass(library, 'AccountEntity'))!;
}

const _policy =
    '@EntityProperty('
    'authenticationPolicy: IntentAuthentication.requiresAuthentication)';

void main() {
  test('reads the policy of the entity and of a property', () async {
    final info = await _analyze(
      entity:
          'authenticationPolicy: '
          'IntentAuthentication.requiresLocalDeviceAuthentication,',
      fields:
          '''
        @EntityTitle() late final String name;
        $_policy late final double balance;
      ''',
    );

    expect(
      info.authenticationPolicy,
      IntentAuthenticationType.requiresLocalDeviceAuthentication,
    );
    expect(
      info.properties.last.authenticationPolicy,
      IntentAuthenticationType.requiresAuthentication,
    );
  });

  test('counts alwaysAllowed as no policy', () async {
    final info = await _analyze(
      entity: 'authenticationPolicy: IntentAuthentication.alwaysAllowed,',
      fields: '''
        @EntityTitle() late final String name;
        @EntityProperty() late final double balance;
      ''',
    );

    expect(info.authenticationPolicy, isNull);
    expect(info.hasAuthenticationPolicies, isFalse);
  });

  test('keeps protected properties off the card', () async {
    const fields =
        '''
      @EntityTitle() late final String name;
      $_policy late final double balance;
      @EntityProperty() late final double limit;
    ''';

    final own = await _analyze(fields: fields);
    expect(own.snippetProperties.map((p) => p.fieldName), ['name', 'limit']);

    final all = await _analyze(
      entity:
          'authenticationPolicy: IntentAuthentication.requiresAuthentication,',
      fields: fields,
    );
    expect(all.snippetProperties.map((p) => p.fieldName), ['name']);
  });

  test('rejects a policy on a value that is shown or exported', () {
    for (final (entity, fields) in [
      ('', '@EntityTitle() $_policy late final String name;'),
      (
        'exportAs: EntityExportType.place,',
        '''
          @EntityTitle() late final String name;
          @EntityExportField(EntityExportRole.latitude) $_policy
          late final double latitude;
          @EntityExportField(EntityExportRole.longitude)
          late final double longitude;
        ''',
      ),
    ]) {
      expect(
        _analyze(entity: entity, fields: fields),
        throwsA(
          isA<InvalidGenerationSourceError>().having(
            (e) => e.message,
            'message',
            contains('cannot protect the value'),
          ),
        ),
      );
    }
  });
}
