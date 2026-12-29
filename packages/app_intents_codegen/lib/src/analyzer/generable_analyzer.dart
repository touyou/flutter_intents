// ignore_for_file: deprecated_member_use, unnecessary_non_null_assertion
import 'package:analyzer/dart/element/element.dart';
import 'package:source_gen/source_gen.dart';

import '../generator/placeholders.dart';
import '../models/generable_info.dart';
import 'enum_analyzer.dart';

/// Type checker for the GenerableEntitySpec annotation.
const _generableSpecChecker = TypeChecker.fromUrl(
  'package:app_intents_annotations/src/annotations/generable_entity_spec.dart#GenerableEntitySpec',
);

/// Type checker for the EntityProperty annotation.
const _entityPropertyChecker = TypeChecker.fromUrl(
  'package:app_intents_annotations/src/annotations/entity_params.dart#EntityProperty',
);

/// Extracts a [GenerableInfo] from a `@GenerableEntitySpec` class.
class GenerableAnalyzer {
  /// Creates a new [GenerableAnalyzer].
  const GenerableAnalyzer();

  static const _valueTypes = {'String', 'int', 'double', 'bool', 'DateTime'};

  /// Whether [element] has a `@GenerableEntitySpec` annotation.
  bool hasGenerableSpecAnnotation(ClassElement element) =>
      _generableSpecChecker.hasAnnotationOfExact(element);

  /// Returns `null` when [element] is not annotated.
  ///
  /// Throws for a property Siri could not fill. In Swift that is a build error
  /// that also drops the target's whole App Intents metadata.
  GenerableInfo? analyze(ClassElement element) {
    final annotation = _generableSpecChecker.firstAnnotationOfExact(element);
    if (annotation == null) return null;

    final title = annotation.getField('title')?.toStringValue();
    if (title == null) {
      throw InvalidGenerationSourceError(
        '@GenerableEntitySpec requires a "title" field.',
        element: element,
      );
    }
    final displayTemplate = annotation
        .getField('displayTemplate')
        ?.toStringValue();

    final properties = [
      for (final field in element.fields) ?_analyzeProperty(field),
    ];
    if (properties.isEmpty) {
      throw InvalidGenerationSourceError(
        '@GenerableEntitySpec on `${element.name}` has no @EntityProperty '
        'fields, so there is nothing for Siri to fill in.',
        element: element,
      );
    }
    _validateDisplayTemplate(element, displayTemplate, properties);

    return GenerableInfo(
      className: element.name!,
      title: title,
      displayTemplate: displayTemplate,
      properties: properties,
    );
  }

  GenerablePropertyInfo? _analyzeProperty(FieldElement field) {
    final annotation = _entityPropertyChecker.firstAnnotationOfExact(field);
    if (annotation == null) return null;

    final description = annotation.getField('description')?.toStringValue();
    if (description == null || description.isEmpty) {
      throw InvalidGenerationSourceError(
        '@EntityProperty on `${field.name}` needs a "description": Siri fills '
        'the property from it. Name the format, range or unit of the value.',
        element: field,
      );
    }
    if (annotation.getField('indexingKey')?.toStringValue() != null) {
      throw InvalidGenerationSourceError(
        '@EntityProperty(indexingKey:) on `${field.name}` has no effect: a '
        'generable entity is never indexed.',
        element: field,
      );
    }
    final policy = annotation.getField('authenticationPolicy');
    if (policy != null && !policy.isNull) {
      throw InvalidGenerationSourceError(
        '@EntityProperty(authenticationPolicy:) on `${field.name}` has no '
        'effect: Siri fills in a generable entity, so there is nothing of the '
        "app's to read. Set the policy on the intent instead.",
        element: field,
      );
    }

    final dartType = field.type.getDisplayString();
    final baseType = dartType.endsWith('?')
        ? dartType.substring(0, dartType.length - 1)
        : dartType;
    final enumCases = _enumCases(field);
    if (enumCases == null && !_valueTypes.contains(baseType)) {
      throw InvalidGenerationSourceError(
        '`${field.name}` has the type `$dartType`, which Siri cannot fill in. '
        'Use ${_valueTypes.join('/')} or an @EnumSpec enum.',
        element: field,
      );
    }

    return GenerablePropertyInfo(
      fieldName: field.name!,
      dartType: dartType,
      title: annotation.getField('title')?.toStringValue() ?? field.name!,
      description: description,
      enumCases: enumCases,
    );
  }

  List<String>? _enumCases(FieldElement field) {
    final type = field.type.element;
    if (type is! EnumElement) return null;
    final info = const EnumAnalyzer().analyze(type);
    return info?.cases.map((c) => c.name).toList();
  }

  /// Only text and numbers interpolate into a `LocalizedStringResource`
  /// without a format.
  void _validateDisplayTemplate(
    ClassElement element,
    String? template,
    List<GenerablePropertyInfo> properties,
  ) {
    if (template == null) return;
    final usable = {
      for (final p in properties)
        if (const {'String', 'int', 'double'}.contains(p.baseType)) p.fieldName,
    };
    for (final name in placeholderNames(template)) {
      if (usable.contains(name)) continue;
      throw InvalidGenerationSourceError(
        '@GenerableEntitySpec(displayTemplate:) on `${element.name}` uses '
        '"{$name}", which is not a String/int/double property of the class. '
        'Usable: ${usable.isEmpty ? '(none)' : usable.join(', ')}.',
        element: element,
      );
    }
  }
}
