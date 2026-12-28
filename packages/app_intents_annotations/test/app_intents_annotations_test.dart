import 'package:app_intents_annotations/app_intents_annotations.dart';
import 'package:test/test.dart';

void main() {
  group('IntentSpecBase', () {
    test('can be extended', () {
      final intentSpec = MyIntentSpec();
      expect(intentSpec, isA<IntentSpecBase>());
    });
  });

  group('IntentImplementation', () {
    test('has dart, swift, and kotlin values', () {
      expect(IntentImplementation.values, hasLength(3));
      expect(
        IntentImplementation.values,
        containsAll([
          IntentImplementation.dart,
          IntentImplementation.swift,
          IntentImplementation.kotlin,
        ]),
      );
    });
  });

  group('IntentAuthentication', () {
    test('mirrors the three IntentAuthenticationPolicy cases', () {
      expect(IntentAuthentication.values, hasLength(3));
      expect(
        IntentAuthentication.values,
        containsAll([
          IntentAuthentication.alwaysAllowed,
          IntentAuthentication.requiresAuthentication,
          IntentAuthentication.requiresLocalDeviceAuthentication,
        ]),
      );
    });

    test('keeps the index order the codegen analyzer maps by', () {
      // IntentAnalyzer reads `index` off the annotation, so reordering these
      // cases would silently emit the wrong Swift policy.
      expect(IntentAuthentication.alwaysAllowed.index, 0);
      expect(IntentAuthentication.requiresAuthentication.index, 1);
      expect(IntentAuthentication.requiresLocalDeviceAuthentication.index, 2);
    });

    test('IntentSpec leaves authenticationPolicy unset by default', () {
      const spec = IntentSpec(identifier: 'com.example.open', title: 'Open');
      expect(spec.authenticationPolicy, isNull);
    });

    test('IntentSpec has no searchKeywords by default and carries them', () {
      const plain = IntentSpec(identifier: 'com.example.open', title: 'Open');
      const spec = IntentSpec(
        identifier: 'com.example.add',
        title: 'Add',
        description: 'Adds a task',
        searchKeywords: ['todo'],
      );
      expect(plain.searchKeywords, isEmpty);
      expect(spec.searchKeywords, ['todo']);
    });

    test('IntentSpec carries authenticationPolicy', () {
      const spec = IntentSpec(
        identifier: 'com.example.locked',
        title: 'Locked',
        authenticationPolicy: IntentAuthentication.requiresAuthentication,
      );
      expect(
        spec.authenticationPolicy,
        equals(IntentAuthentication.requiresAuthentication),
      );
    });
  });

  group('AppShortcut', () {
    test('can be created with required parameters', () {
      const shortcut = AppShortcut(
        intentIdentifier: 'CreateTaskIntent',
        phrases: ['Create a task', 'Add task'],
        shortTitle: 'Create Task',
      );

      expect(shortcut.intentIdentifier, equals('CreateTaskIntent'));
      expect(shortcut.phrases, equals(['Create a task', 'Add task']));
      expect(shortcut.shortTitle, equals('Create Task'));
      expect(shortcut.systemImageName, isNull);
    });

    test('can be created with optional systemImageName', () {
      const shortcut = AppShortcut(
        intentIdentifier: 'CreateTaskIntent',
        phrases: ['Create a task'],
        shortTitle: 'Create Task',
        systemImageName: 'plus.circle',
      );

      expect(shortcut.systemImageName, equals('plus.circle'));
    });

    test('is const constructible for use as annotation', () {
      // This test verifies that AppShortcut can be used as a const annotation
      const annotation = AppShortcut(
        intentIdentifier: 'TestIntent',
        phrases: ['Test phrase'],
        shortTitle: 'Test',
      );
      expect(annotation, isA<AppShortcut>());
    });
  });

  group('AppShortcutsProvider', () {
    test('can be created with const constructor', () {
      const provider = AppShortcutsProvider();
      expect(provider, isA<AppShortcutsProvider>());
    });

    test('is const constructible for use as annotation', () {
      // This test verifies that AppShortcutsProvider can be used as a const annotation
      const annotation = AppShortcutsProvider();
      expect(annotation, isA<AppShortcutsProvider>());
    });
  });

  group('PersonName', () {
    test('round-trips through a component map', () {
      const name = PersonName(givenName: 'Ada', familyName: 'Lovelace');
      final map = name.toMap();
      expect(map, equals({'givenName': 'Ada', 'familyName': 'Lovelace'}));
      expect(PersonName.fromMap(map), equals(name));
    });

    test('toMap omits null components', () {
      const name = PersonName(givenName: 'Grace');
      expect(name.toMap(), equals({'givenName': 'Grace'}));
    });

    test('fromMap tolerates missing components', () {
      final name = PersonName.fromMap({'nickname': 'Amazing Grace'});
      expect(name.givenName, isNull);
      expect(name.nickname, equals('Amazing Grace'));
    });

    test('is const constructible', () {
      const name = PersonName(givenName: 'Alan', familyName: 'Turing');
      expect(name, isA<PersonName>());
    });
  });

  test('GenerableEntitySpec is const constructible', () {
    const spec = GenerableEntitySpec(
      title: 'Flight Search',
      displayTemplate: '{origin}',
    );
    expect(spec.title, equals('Flight Search'));
    expect(spec.displayTemplate, equals('{origin}'));
  });

  group('UnionValueSpec / UnionCase', () {
    test('UnionValueSpec is const constructible for use as annotation', () {
      const spec = UnionValueSpec(
        identifier: 'com.example.GalleryContent',
        title: 'Gallery',
      );
      expect(spec.identifier, equals('com.example.GalleryContent'));
      expect(spec.title, equals('Gallery'));
    });

    test('UnionCase carries the entity type', () {
      const c = UnionCase(entityType: 'PhotoEntity');
      expect(c.entityType, equals('PhotoEntity'));
    });
  });
}

class MyIntentSpec extends IntentSpecBase {
  const MyIntentSpec();
}
