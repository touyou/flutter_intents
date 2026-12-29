import 'package:app_intents_codegen/src/analyzer/entity_analyzer.dart';
import 'package:app_intents_codegen/src/models/snippet_info.dart';
import 'package:source_gen/source_gen.dart';
import 'package:test/test.dart';

import '../test_utils.dart';

Future<SnippetInfo?> _analyze(String snippet) async {
  final library = await resolveSource('''
    import 'package:app_intents_annotations/app_intents_annotations.dart';

    class Task {}

    @EntitySpec(
      identifier: 'com.example.TaskEntity',
      title: 'Task',
      pluralTitle: 'Tasks',
      snippet: $snippet,
    )
    class TaskEntity extends EntitySpecBase<Task> {
      @EntityId()
      @EntityProperty()
      late final String id;
      @EntityTitle()
      late final String name;
      @EntityImage()
      late final String? icon;
      @EntityProperty()
      late final DateTime? due;
      @EntityProperty()
      late final bool done;
    }
  ''');
  return const EntityAnalyzer()
      .analyze(findClass(library, 'TaskEntity'))!
      .snippet;
}

void main() {
  test('reads the template', () async {
    expect(
      await _analyze(
        "SnippetTemplate(title: '{name}', systemImageName: 'checklist', "
        "rows: [SnippetRow(label: 'Due', value: '{due}')])",
      ),
      const SnippetInfo(
        title: '{name}',
        systemImageName: 'checklist',
        rows: [SnippetRowInfo(label: 'Due', value: '{due}')],
      ),
    );
  });

  test('rejects a placeholder the entity has no text for', () {
    for (final name in ['id', 'icon', 'done', 'missing', 'result.name']) {
      expect(
        _analyze("SnippetTemplate(title: '{$name}')"),
        throwsA(
          isA<InvalidGenerationSourceError>().having(
            (e) => e.message,
            'message',
            allOf(contains('"{$name}"'), contains('Usable: name, due.')),
          ),
        ),
        reason: name,
      );
    }
  });
}
