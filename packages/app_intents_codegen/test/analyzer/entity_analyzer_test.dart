// ignore_for_file: unnecessary_non_null_assertion
import 'package:app_intents_codegen/src/analyzer/entity_analyzer.dart';
import 'package:app_intents_codegen/src/models/entity_info.dart';
import 'package:source_gen/source_gen.dart';
import 'package:test/test.dart';

import '../test_utils.dart';

void main() {
  group('EntityAnalyzer', () {
    late EntityAnalyzer analyzer;

    setUp(() {
      analyzer = EntityAnalyzer();
    });

    group('analyze', () {
      test(
        'extracts basic entity information from @EntitySpec annotation',
        () async {
          final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.task',
            title: 'Task',
            pluralTitle: 'Tasks',
          )
          class TaskEntity extends EntitySpecBase<Task> {}

          class Task {
            final String id;
            final String name;
            Task({required this.id, required this.name});
          }
        ''');

          final classElement = findClass(library, 'TaskEntity');

          final result = analyzer.analyze(classElement);

          expect(result, isNotNull);
          expect(result!.className, equals('TaskEntity'));
          expect(result.identifier, equals('com.example.task'));
          expect(result.title, equals('Task'));
          expect(result.pluralTitle, equals('Tasks'));
          expect(result.description, isNull);
        },
      );

      test('extracts description when provided', () async {
        final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.task',
            title: 'Task',
            pluralTitle: 'Tasks',
            description: 'A task entity for managing todos',
          )
          class TaskEntity extends EntitySpecBase<Task> {}

          class Task {
            final String id;
            Task({required this.id});
          }
        ''');

        final classElement = findClass(library, 'TaskEntity');

        final result = analyzer.analyze(classElement);

        expect(result, isNotNull);
        expect(result!.description, equals('A task entity for managing todos'));
      });

      test('extracts model type from EntitySpecBase', () async {
        final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.task',
            title: 'Task',
            pluralTitle: 'Tasks',
          )
          class TaskEntity extends EntitySpecBase<TaskModel> {}

          class TaskModel {
            final String id;
            TaskModel({required this.id});
          }
        ''');

        final classElement = findClass(library, 'TaskEntity');

        final result = analyzer.analyze(classElement);

        expect(result, isNotNull);
        expect(result!.modelType, equals('TaskModel'));
      });

      test('extracts properties with entity annotations', () async {
        final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.task',
            title: 'Task',
            pluralTitle: 'Tasks',
          )
          class TaskEntity extends EntitySpecBase<Task> {
            @EntityId()
            final String id;

            @EntityTitle()
            final String name;

            @EntitySubtitle()
            final String? subtitle;

            @EntityImage()
            final String? imageUrl;

            @EntityDefaultQuery()
            static Future<List<Task>> defaultQuery() async => [];

            TaskEntity({required this.id, required this.name, this.subtitle, this.imageUrl});
          }

          class Task {
            final String id;
            Task({required this.id});
          }
        ''');

        final classElement = findClass(library, 'TaskEntity');

        final result = analyzer.analyze(classElement);

        expect(result, isNotNull);
        expect(result!.properties, hasLength(4));

        final idProp = result.properties.firstWhere((p) => p.fieldName == 'id');
        expect(idProp.role, equals(EntityPropertyRole.id));
        expect(idProp.dartType, equals('String'));

        final nameProp = result.properties.firstWhere(
          (p) => p.fieldName == 'name',
        );
        expect(nameProp.role, equals(EntityPropertyRole.title));
        expect(nameProp.dartType, equals('String'));

        final subtitleProp = result.properties.firstWhere(
          (p) => p.fieldName == 'subtitle',
        );
        expect(subtitleProp.role, equals(EntityPropertyRole.subtitle));
        expect(subtitleProp.dartType, equals('String?'));

        final imageProp = result.properties.firstWhere(
          (p) => p.fieldName == 'imageUrl',
        );
        expect(imageProp.role, equals(EntityPropertyRole.image));
        expect(imageProp.dartType, equals('String?'));
      });

      test('returns null for class without @EntitySpec annotation', () async {
        final library = await resolveSource('''
          class PlainClass {}
        ''');

        final classElement = findClass(library, 'PlainClass');

        final result = analyzer.analyze(classElement);

        expect(result, isNull);
      });

      test('extracts displayImageName when provided', () async {
        final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.team',
            title: 'Team',
            pluralTitle: 'Teams',
            displayImageName: 'team',
          )
          class TeamEntity extends EntitySpecBase<Team> {}

          class Team {}
        ''');

        final classElement = findClass(library, 'TeamEntity');
        final result = analyzer.analyze(classElement);

        expect(result, isNotNull);
        expect(result!.displayImageName, equals('team'));
      });

      test('extracts displaySystemImageName when provided', () async {
        final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.team',
            title: 'Team',
            pluralTitle: 'Teams',
            displaySystemImageName: 'person.2',
          )
          class TeamEntity extends EntitySpecBase<Team> {}

          class Team {}
        ''');

        final result = analyzer.analyze(findClass(library, 'TeamEntity'));

        expect(result!.displaySystemImageName, equals('person.2'));
        expect(result.displayImageName, isNull);
      });

      test('rejects displayImageName with displaySystemImageName', () async {
        final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.team',
            title: 'Team',
            pluralTitle: 'Teams',
            displayImageName: 'team',
            displaySystemImageName: 'person.2',
          )
          class TeamEntity extends EntitySpecBase<Team> {}

          class Team {}
        ''');

        expect(
          () => analyzer.analyze(findClass(library, 'TeamEntity')),
          throwsA(isA<InvalidGenerationSourceError>()),
        );
      });

      test('extracts indexed when set to true', () async {
        final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.team',
            title: 'Team',
            pluralTitle: 'Teams',
            indexed: true,
          )
          class TeamEntity extends EntitySpecBase<Team> {}

          class Team {}
        ''');

        final classElement = findClass(library, 'TeamEntity');
        final result = analyzer.analyze(classElement);

        expect(result, isNotNull);
        expect(result!.indexed, isTrue);
      });

      test('extracts enumerable when set to true', () async {
        final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.team',
            title: 'Team',
            pluralTitle: 'Teams',
            enumerable: true,
          )
          class TeamEntity extends EntitySpecBase<Team> {}

          class Team {}
        ''');

        final classElement = findClass(library, 'TeamEntity');
        final result = analyzer.analyze(classElement);

        expect(result, isNotNull);
        expect(result!.enumerable, isTrue);
      });

      test('defaults indexed and enumerable to false', () async {
        final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.team',
            title: 'Team',
            pluralTitle: 'Teams',
          )
          class TeamEntity extends EntitySpecBase<Team> {}

          class Team {}
        ''');

        final classElement = findClass(library, 'TeamEntity');
        final result = analyzer.analyze(classElement);

        expect(result, isNotNull);
        expect(result!.indexed, isFalse);
        expect(result!.enumerable, isFalse);
        expect(result!.displayImageName, isNull);
        expect(result!.persistedCacheKey, isNull);
      });

      test('extracts suggestedLimit when provided (#151)', () async {
        final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.team',
            title: 'Team',
            pluralTitle: 'Teams',
            enumerable: true,
            suggestedLimit: 10,
          )
          class TeamEntity extends EntitySpecBase<Team> {}

          class Team {}
        ''');

        final result = analyzer.analyze(findClass(library, 'TeamEntity'));

        expect(result!.suggestedLimit, 10);
      });

      test('defaults suggestedLimit to null (#151)', () async {
        final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.team',
            title: 'Team',
            pluralTitle: 'Teams',
          )
          class TeamEntity extends EntitySpecBase<Team> {}

          class Team {}
        ''');

        final result = analyzer.analyze(findClass(library, 'TeamEntity'));

        expect(result!.suggestedLimit, isNull);
      });

      test('rejects a non-positive suggestedLimit (#151)', () async {
        final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.team',
            title: 'Team',
            pluralTitle: 'Teams',
            suggestedLimit: 0,
          )
          class TeamEntity extends EntitySpecBase<Team> {}

          class Team {}
        ''');

        expect(
          () => analyzer.analyze(findClass(library, 'TeamEntity')),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'message',
              contains('must be positive'),
            ),
          ),
        );
      });

      test('extracts persistedCacheKey when provided', () async {
        final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.team',
            title: 'Team',
            pluralTitle: 'Teams',
            persistedCacheKey: 'com.example.cache.teams',
          )
          class TeamEntity extends EntitySpecBase<Team> {}

          class Team {}
        ''');

        final classElement = findClass(library, 'TeamEntity');
        final result = analyzer.analyze(classElement);

        expect(result, isNotNull);
        expect(result!.persistedCacheKey, equals('com.example.cache.teams'));
        expect(result.effectiveCacheKey, equals('com.example.cache.teams'));
      });

      test(
        'effectiveCacheKey falls back to default identifier-based key when indexed',
        () async {
          final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.team',
            title: 'Team',
            pluralTitle: 'Teams',
            indexed: true,
          )
          class TeamEntity extends EntitySpecBase<Team> {}

          class Team {}
        ''');

          final classElement = findClass(library, 'TeamEntity');
          final result = analyzer.analyze(classElement);

          expect(result, isNotNull);
          expect(result!.persistedCacheKey, isNull);
          expect(
            result.effectiveCacheKey,
            equals('app_intents.entities.com.example.team'),
          );
        },
      );

      test(
        'effectiveCacheKey falls back to default identifier-based key when enumerable',
        () async {
          final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.team',
            title: 'Team',
            pluralTitle: 'Teams',
            enumerable: true,
          )
          class TeamEntity extends EntitySpecBase<Team> {}

          class Team {}
        ''');

          final classElement = findClass(library, 'TeamEntity');
          final result = analyzer.analyze(classElement);

          expect(result, isNotNull);
          expect(result!.persistedCacheKey, isNull);
          expect(
            result.effectiveCacheKey,
            equals('app_intents.entities.com.example.team'),
          );
        },
      );

      test(
        'effectiveCacheKey is null when no cache hint is provided',
        () async {
          final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.team',
            title: 'Team',
            pluralTitle: 'Teams',
          )
          class TeamEntity extends EntitySpecBase<Team> {}

          class Team {}
        ''');

          final classElement = findClass(library, 'TeamEntity');
          final result = analyzer.analyze(classElement);

          expect(result, isNotNull);
          expect(result!.effectiveCacheKey, isNull);
        },
      );
    });

    group('hasEntitySpecAnnotation', () {
      test('returns true for class with @EntitySpec annotation', () async {
        final library = await resolveSource('''
          import 'package:app_intents_annotations/app_intents_annotations.dart';

          @EntitySpec(
            identifier: 'com.example.test',
            title: 'Test',
            pluralTitle: 'Tests',
          )
          class TestEntity extends EntitySpecBase<Test> {}

          class Test {}
        ''');

        final classElement = findClass(library, 'TestEntity');

        expect(analyzer.hasEntitySpecAnnotation(classElement), isTrue);
      });

      test('returns false for class without @EntitySpec annotation', () async {
        final library = await resolveSource('''
          class PlainClass {}
        ''');

        final classElement = findClass(library, 'PlainClass');

        expect(analyzer.hasEntitySpecAnnotation(classElement), isFalse);
      });
    });
  });
}
