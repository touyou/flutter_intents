import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:source_gen/source_gen.dart';

import '../generator/placeholders.dart';
import '../models/snippet_info.dart';

/// Parses a `SnippetTemplate` into a [SnippetInfo].
SnippetInfo? parseSnippet(DartObject? field, Element element) {
  if (field == null || field.isNull) return null;

  final title = field.getField('title')?.toStringValue();
  if (title == null || title.isEmpty) {
    throw InvalidGenerationSourceError(
      'SnippetTemplate requires a non-empty "title" — a card with no '
      'headline has nothing to show.',
      element: element,
    );
  }

  final rows = <SnippetRowInfo>[];
  for (final row in field.getField('rows')?.toListValue() ?? const []) {
    final label = row.getField('label')?.toStringValue();
    final value = row.getField('value')?.toStringValue();
    if (label == null || value == null) continue;
    // A label is emitted as a literal `LabeledContent` key, so a placeholder
    // there is never substituted — Siri would show the braces.
    final placeholder = placeholderNames(label).firstOrNull;
    if (placeholder != null) {
      throw InvalidGenerationSourceError(
        'SnippetRow(label: "$label") contains the placeholder '
        '"{$placeholder}", but a row label is static text and is rendered '
        'literally. Put the placeholder in the row\'s "value" instead.',
        element: element,
      );
    }
    rows.add(SnippetRowInfo(label: label, value: value));
  }

  return SnippetInfo(
    title: title,
    subtitle: field.getField('subtitle')?.toStringValue(),
    systemImageName: field.getField('systemImageName')?.toStringValue(),
    rows: rows,
  );
}
