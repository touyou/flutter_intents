import 'package:app_intents_codegen/src/experimental/experimental_features.dart';
import 'package:app_intents_codegen/src/generator/swift_generator.dart';
import 'package:app_intents_codegen/src/models/entity_info.dart';
import 'package:app_intents_codegen/src/models/snippet_info.dart';
import 'package:test/test.dart';

const _on = SwiftGenerator(
  experimental: ExperimentalFeatures(
    masterEnabled: true,
    enabled: {ExperimentalFeature.entitySnippet},
  ),
);

EntityInfo _task({SnippetInfo? snippet, String? schema}) => EntityInfo(
  className: 'TaskEntity',
  identifier: 'com.example.TaskEntity',
  title: 'Task',
  pluralTitle: 'Tasks',
  schema: schema,
  snippet: snippet,
  properties: const [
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
    EntityPropertyInfo(
      fieldName: 'note',
      dartType: 'String?',
      role: EntityPropertyRole.subtitle,
    ),
    EntityPropertyInfo(
      fieldName: 'steps',
      dartType: 'int?',
      role: EntityPropertyRole.none,
      exposeAsProperty: true,
    ),
    EntityPropertyInfo(
      fieldName: 'hours',
      dartType: 'double',
      role: EntityPropertyRole.none,
      exposeAsProperty: true,
    ),
    EntityPropertyInfo(
      fieldName: 'due',
      dartType: 'DateTime?',
      role: EntityPropertyRole.none,
      exposeAsProperty: true,
    ),
  ],
);

const _card = SnippetInfo(
  title: '{name}',
  subtitle: 'Note: {note}',
  systemImageName: 'checklist',
  rows: [
    SnippetRowInfo(label: 'Steps', value: '{steps}'),
    SnippetRowInfo(label: 'Hours', value: '{hours} h'),
    SnippetRowInfo(label: 'Due', value: '{due}'),
  ],
);

void main() {
  test('conforms to SnippetRepresentableEntity behind the 27.3 gate', () {
    final result = _on.generateAll(entities: [_task(snippet: _card)]);

    expect(result, contains('import SwiftUI\n'));
    expect(
      result,
      contains(
        '#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2)\n'
        '@available(iOS 17.0, *)\n'
        'struct TaskEntitySnippetView: View {\n',
      ),
    );
    expect(result, contains('LabeledContent("Due") {'));
    expect(
      result,
      contains(
        '@available(iOS 27.3, *)\n'
        'extension TaskEntity: SnippetRepresentableEntity {\n'
        '    static var snippet: some EntitySnippetContent<TaskEntity> {\n'
        '        CardSnippet(supportedFamilies: [.standard]) { entity, _ in\n'
        '            TaskEntitySnippetView(\n'
        '                snippetTitle: "\\(entity.name)",\n'
        '                snippetSubtitle: "Note: \\(entity.note ?? "")",\n'
        '                rowValue0: "\\(entity.steps.map(String.init) ?? "")",\n'
        '                rowValue1: "\\(entity.hours.formatted()) h",\n'
        '                rowValue2: "\\(entity.due?.formatted() ?? "")"\n'
        '            )\n'
        '        }\n'
        '    }\n'
        '}\n'
        '#endif',
      ),
    );
  });

  test('leaves the entity itself in the stable form', () {
    final result = _on.generateAll(entities: [_task(snippet: _card)]);

    expect(result, contains('@available(iOS 17.0, *)\nstruct TaskEntity: '));
  });

  test('follows the platforms of a video-domain entity', () {
    const all = SwiftGenerator(
      experimental: ExperimentalFeatures(masterEnabled: true),
    );
    final result = all.generateAll(
      entities: [_task(snippet: _card, schema: 'video.movie')],
    );

    expect(
      result,
      contains(
        '&& !os(macOS) && !os(watchOS)\n'
        '@available(iOS 17.0, *)\n'
        'struct TaskEntitySnippetView',
      ),
    );
  });

  test('emits nothing without the feature or the template', () {
    for (final result in [
      const SwiftGenerator().generateAll(entities: [_task(snippet: _card)]),
      _on.generateAll(entities: [_task()]),
    ]) {
      expect(result, isNot(contains('Snippet')));
      expect(result, isNot(contains('import SwiftUI')));
    }
  });
}
