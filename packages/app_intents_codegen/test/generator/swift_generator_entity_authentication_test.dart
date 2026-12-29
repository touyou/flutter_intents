import 'package:app_intents_codegen/src/experimental/experimental_features.dart';
import 'package:app_intents_codegen/src/generator/swift_generator.dart';
import 'package:app_intents_codegen/src/models/entity_info.dart';
import 'package:app_intents_codegen/src/models/intent_info.dart';
import 'package:source_gen/source_gen.dart';
import 'package:test/test.dart';

SwiftGenerator _with(Set<ExperimentalFeature> features) => SwiftGenerator(
  experimental: ExperimentalFeatures(masterEnabled: true, enabled: features),
);

final _on = _with({ExperimentalFeature.authenticationPolicy});

EntityInfo _account({
  IntentAuthenticationType? entityPolicy,
  IntentAuthenticationType? balancePolicy,
  String? schema,
}) => EntityInfo(
  className: 'AccountEntity',
  identifier: 'com.example.Account',
  title: 'Account',
  pluralTitle: 'Accounts',
  schema: schema,
  authenticationPolicy: entityPolicy,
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
    const EntityPropertyInfo(
      fieldName: 'kind',
      dartType: 'String',
      role: EntityPropertyRole.none,
      exposeAsProperty: true,
      propertyTitle: 'Kind',
    ),
    EntityPropertyInfo(
      fieldName: 'balance',
      dartType: 'double',
      role: EntityPropertyRole.none,
      exposeAsProperty: true,
      propertyTitle: 'Balance',
      authenticationPolicy: balancePolicy,
    ),
  ],
);

/// The generated text of the `#if` branch and of the `#else` branch.
(String, String) _branches(String swift) {
  final [before, stable] = swift.split('\n#else\n');
  return (before, stable.split('\n#endif').first);
}

void main() {
  test('names the policy of a property, and hides it where it cannot', () {
    final (modern, stable) = _branches(
      _on.generateAll(
        entities: [
          _account(
            balancePolicy: IntentAuthenticationType.requiresAuthentication,
          ),
        ],
      ),
    );

    expect(
      modern,
      contains(
        '#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2)\n'
        '@available(iOS 27.3, *)\n'
        'struct AccountEntity',
      ),
    );
    expect(
      modern,
      contains(
        '@Property(title: "Balance", '
        'authenticationPolicy: .requiresAuthentication)\n'
        '    var balance: Double\n',
      ),
    );
    expect(modern, contains('@Property(title: "Kind")\n'));
    expect(stable, contains('    var balance: Double\n'));
    expect(stable, isNot(contains('"Balance"')));
    expect(stable, contains('@Property(title: "Kind")\n'));
  });

  test('an entity policy covers every property', () {
    final (modern, stable) = _branches(
      _on.generateAll(
        entities: [
          _account(
            entityPolicy:
                IntentAuthenticationType.requiresLocalDeviceAuthentication,
          ),
        ],
      ),
    );

    expect(
      modern,
      contains(
        'static let authenticationPolicy: IntentAuthenticationPolicy = '
        '.requiresLocalDeviceAuthentication\n',
      ),
    );
    expect(modern, contains('@Property(title: "Balance")\n'));
    expect(stable, isNot(contains('@Property')));
    expect(stable, isNot(contains('authenticationPolicy')));
  });

  test('hides the property when the feature is off', () {
    final result = const SwiftGenerator().generateAll(
      entities: [
        _account(
          balancePolicy: IntentAuthenticationType.requiresAuthentication,
        ),
      ],
    );

    expect(result, isNot(contains('#if')));
    expect(result, isNot(contains('"Balance"')));
    expect(result, contains('@Property(title: "Kind")\n'));
  });

  test('rejects a schema that would expose the property anyway', () {
    final entity = _account(
      schema: 'mail.account',
      balancePolicy: IntentAuthenticationType.requiresAuthentication,
    );

    expect(
      () => _with({
        ExperimentalFeature.appSchema,
      }).generateAll(entities: [entity]),
      throwsA(isA<InvalidGenerationSourceError>()),
    );
    expect(
      _with({
        ExperimentalFeature.appSchema,
        ExperimentalFeature.authenticationPolicy,
      }).generateAll(entities: [entity]),
      contains('@available(iOS 27.3, *)\n@AppEntity(schema: .mail.account)\n'),
    );
  });

  test('keeps an entity policy that has no property to cover', () {
    const info = EntityInfo(
      className: 'AccountEntity',
      identifier: 'com.example.Account',
      title: 'Account',
      pluralTitle: 'Accounts',
      authenticationPolicy: IntentAuthenticationType.requiresAuthentication,
      properties: [
        EntityPropertyInfo(
          fieldName: 'id',
          dartType: 'String',
          role: EntityPropertyRole.id,
        ),
        EntityPropertyInfo(
          fieldName: 'name',
          dartType: 'String',
          role: EntityPropertyRole.title,
        ),
      ],
    );

    expect(
      _on.generateEntity(info),
      contains('IntentAuthenticationPolicy = .requiresAuthentication'),
    );
  });
}
