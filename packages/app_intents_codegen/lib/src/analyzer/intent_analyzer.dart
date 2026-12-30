// ignore_for_file: deprecated_member_use, unnecessary_non_null_assertion
import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';

import '../models/generable_info.dart';
import '../models/intent_info.dart';
import '../models/snippet_info.dart';
import '../generator/placeholders.dart';
import '../models/union_info.dart';
import 'generable_analyzer.dart';
import 'union_analyzer.dart';

/// Type checker for IntentSpec annotation.
const _intentSpecChecker = TypeChecker.fromUrl(
  'package:app_intents_annotations/src/annotations/intent_spec.dart#IntentSpec',
);

/// Type checker for IntentParam annotation.
const _intentParamChecker = TypeChecker.fromUrl(
  'package:app_intents_annotations/src/annotations/intent_param.dart#IntentParam',
);

/// Analyzer for extracting intent information from annotated classes.
class IntentAnalyzer {
  /// Creates a new [IntentAnalyzer].
  const IntentAnalyzer();

  /// The App Schema domains that support Shortcuts but not Siri, which Apple's
  /// documentation lists under "Shortcuts-specific domains".
  static const _shortcutsOnlySchemaDomains = {
    'books',
    'browser',
    'files',
    'journal',
    'presentation',
    'reader',
    'spreadsheet',
    'whiteboard',
    'wordProcessor',
  };

  /// Checks if the given [element] has an @IntentSpec annotation.
  bool hasIntentSpecAnnotation(ClassElement element) {
    return _intentSpecChecker.hasAnnotationOfExact(element);
  }

  /// Analyzes the given [element] and extracts intent information.
  ///
  /// Returns `null` if the element does not have an @IntentSpec annotation.
  IntentInfo? analyze(ClassElement element) {
    final annotation = _intentSpecChecker.firstAnnotationOfExact(element);
    if (annotation == null) {
      return null;
    }

    final identifier = annotation.getField('identifier')?.toStringValue();
    final title = annotation.getField('title')?.toStringValue();
    final description = annotation.getField('description')?.toStringValue();
    final searchKeywords = [
      for (final keyword
          in annotation.getField('searchKeywords')?.toListValue() ??
              const <DartObject>[])
        ?keyword.toStringValue(),
    ];
    final implementationField = annotation.getField('implementation');
    final implementation = _parseImplementation(implementationField);
    final urlScheme = annotation.getField('urlScheme')?.toStringValue();
    final urlAction = annotation.getField('urlAction')?.toStringValue();
    final resultDialogTemplate = annotation
        .getField('resultDialogTemplate')
        ?.toStringValue();
    final resultDialogSupportingTemplate = annotation
        .getField('resultDialogSupportingTemplate')
        ?.toStringValue();
    final resultDialogSystemImageName = annotation
        .getField('resultDialogSystemImageName')
        ?.toStringValue();
    final snippet = _parseSnippet(annotation.getField('snippet'), element);
    if (resultDialogTemplate == null) {
      // Both refine a dialog that wouldn't exist; silently dropping them would
      // look like Siri simply chose not to show the supporting text.
      if (resultDialogSupportingTemplate != null) {
        throw InvalidGenerationSourceError(
          '@IntentSpec(resultDialogSupportingTemplate:) requires '
          '"resultDialogTemplate" — it is the on-screen half of that dialog.',
          element: element,
        );
      }
      if (resultDialogSystemImageName != null) {
        throw InvalidGenerationSourceError(
          '@IntentSpec(resultDialogSystemImageName:) requires '
          '"resultDialogTemplate" — the symbol is shown with that dialog.',
          element: element,
        );
      }
    }
    final parameterSummary = annotation
        .getField('parameterSummary')
        ?.toStringValue();
    final supportedModes = _parseSupportedModes(
      annotation.getField('supportedModes'),
    );
    final authenticationPolicy = _parseAuthenticationPolicy(
      annotation.getField('authenticationPolicy'),
    );
    final longRunning =
        annotation.getField('longRunning')?.toBoolValue() ?? false;
    final cancellable =
        annotation.getField('cancellable')?.toBoolValue() ?? false;
    final executionTargets = _parseExecutionTargets(
      annotation.getField('executionTargets'),
    );
    final schema = annotation.getField('schema')?.toStringValue();
    final donatable = annotation.getField('donatable')?.toBoolValue() ?? false;
    final tool = annotation.getField('tool')?.toBoolValue() ?? false;

    if (identifier == null) {
      throw InvalidGenerationSourceError(
        '@IntentSpec requires an "identifier" field.',
        element: element,
      );
    }
    if (title == null) {
      throw InvalidGenerationSourceError(
        '@IntentSpec requires a "title" field.',
        element: element,
      );
    }

    if (searchKeywords.isNotEmpty && description == null) {
      throw InvalidGenerationSourceError(
        '@IntentSpec(searchKeywords:) requires "description": the keywords are '
        'part of the generated IntentDescription.',
        element: element,
      );
    }

    // Long-running / cancellable intents are inherently background work; they
    // cannot also open the app via URL scheme or foreground mode.
    if ((longRunning || cancellable) &&
        (urlScheme != null || supportedModes == IntentModeType.foreground)) {
      throw InvalidGenerationSourceError(
        '@IntentSpec "longRunning"/"cancellable" require background execution '
        'and cannot be combined with "urlScheme" or '
        'supportedModes: IntentMode.foreground.',
        element: element,
      );
    }

    // Siri calls a tool whenever it can reach the app; the URL scheme and
    // foreground modes only work once the Flutter engine is up in the app.
    if (tool &&
        (urlScheme != null || supportedModes == IntentModeType.foreground)) {
      throw InvalidGenerationSourceError(
        '@IntentSpec(tool: true) needs the FlutterBridge (background) mode, '
        'but this intent uses '
        '${urlScheme != null ? '"urlScheme"' : 'supportedModes: IntentMode.foreground'}. '
        'Siri can call a tool while the app is not in the foreground.',
        element: element,
      );
    }
    if (tool &&
        schema != null &&
        !_shortcutsOnlySchemaDomains.contains(schema.split('.').first)) {
      throw InvalidGenerationSourceError(
        '@IntentSpec(tool: true) cannot be combined with schema: "$schema". '
        'Siri already calls intents with this schema, and ToolIntent on one is '
        "a build error that drops the target's whole App Intents metadata. "
        'Only schemas that Siri does not call can be tools: '
        '${_shortcutsOnlySchemaDomains.join(', ')}.',
        element: element,
      );
    }

    final parameters = _extractParameters(element);

    // #131: URL scheme and foreground (cache) modes return from perform()
    // before the Dart handler runs, so no execution scope is open when the
    // handler executes and a request could only ever resolve to null.
    final requestable = parameters.where((p) => p.requestValue).toList();
    if (requestable.isNotEmpty &&
        (urlScheme != null || supportedModes == IntentModeType.foreground)) {
      throw InvalidGenerationSourceError(
        '@IntentParam(requestValue: true) on '
        '"${requestable.map((p) => p.fieldName).join('", "')}" needs the '
        'FlutterBridge execution mode, but this intent uses '
        '${urlScheme != null ? '"urlScheme"' : 'supportedModes: IntentMode.foreground'}, '
        'which returns from perform() before the Dart handler runs — there is '
        'no running intent left to prompt.',
        element: element,
      );
    }

    final generable = parameters
        .where((p) => p.generableInfo != null)
        .firstOrNull;
    if (generable != null &&
        (urlScheme != null || supportedModes == IntentModeType.foreground)) {
      throw InvalidGenerationSourceError(
        'Parameter "${generable.fieldName}" is a @GenerableEntitySpec class, '
        'which needs the FlutterBridge (background) mode, but this intent uses '
        '${urlScheme != null ? '"urlScheme"' : 'supportedModes: IntentMode.foreground'}.',
        element: element,
      );
    }

    if (donatable) {
      _validateDonatableParameters(element, parameters);
    }

    _validateResultPlaceholders(
      element: element,
      templates: [
        ...?snippet?.templates,
        ?resultDialogTemplate,
        ?resultDialogSupportingTemplate,
      ],
      urlScheme: urlScheme,
      supportedModes: supportedModes,
    );
    if (snippet != null) {
      _validateSnippetPlaceholderNames(
        element: element,
        snippet: snippet,
        parameters: parameters,
      );
    }

    return IntentInfo(
      className: element.name!,
      identifier: identifier,
      title: title,
      description: description,
      searchKeywords: searchKeywords,
      implementation: implementation,
      parameters: parameters,
      urlScheme: urlScheme,
      urlAction: urlAction,
      resultDialogTemplate: resultDialogTemplate,
      resultDialogSupportingTemplate: resultDialogSupportingTemplate,
      resultDialogSystemImageName: resultDialogSystemImageName,
      snippet: snippet,
      parameterSummary: parameterSummary,
      supportedModes: supportedModes,
      authenticationPolicy: authenticationPolicy,
      longRunning: longRunning,
      cancellable: cancellable,
      executionTargets: executionTargets,
      schema: schema,
      donatable: donatable,
      tool: tool,
    );
  }

  /// MVP: `@IntentSpec(donatable: true)` requires all parameters to be
  /// primitive types. Reconstructing an intent from a `[String: Any]` dict in
  /// the generated reverse executor is only tractable for primitives today;
  /// richer types (entities, files, enums, unions, collections) need follow-up
  /// codegen.
  void _validateDonatableParameters(
    ClassElement element,
    List<IntentParamInfo> parameters,
  ) {
    for (final param in parameters) {
      final blocker = <String>[];
      if (param.entityType != null) blocker.add('entityType');
      if (param.enumType != null) blocker.add('enumType');
      if (param.fileType != null) blocker.add('fileType (IntentFile)');
      if (param.entityCollectionType != null) {
        blocker.add('entityCollectionType');
      }
      if (param.unionInfo != null) blocker.add('@UnionValue sealed type');
      if (blocker.isEmpty && !_isDonatablePrimitive(param.dartType)) {
        blocker.add('non-primitive type "${param.dartType}"');
      }
      if (blocker.isNotEmpty) {
        throw InvalidGenerationSourceError(
          '@IntentSpec(donatable: true) currently only supports primitive '
          'parameters (String/int/double/bool/DateTime, optionals allowed). '
          'Parameter "${param.fieldName}" is incompatible: '
          '${blocker.join(', ')}. Remove the param or drop donatable: true '
          'until richer reconstruction lands.',
          element: element,
        );
      }
    }
  }

  static const _donatablePrimitiveBases = {
    'String',
    'int',
    'double',
    'bool',
    'DateTime',
  };

  bool _isDonatablePrimitive(String dartType) {
    final base = dartType.endsWith('?')
        ? dartType.substring(0, dartType.length - 1)
        : dartType;
    return _donatablePrimitiveBases.contains(base);
  }

  /// Parses the `authenticationPolicy` `IntentAuthentication` enum value.
  IntentAuthenticationType? _parseAuthenticationPolicy(DartObject? field) {
    if (field == null || field.isNull) {
      return null;
    }
    switch (field.getField('index')?.toIntValue()) {
      case 0:
        return IntentAuthenticationType.alwaysAllowed;
      case 1:
        return IntentAuthenticationType.requiresAuthentication;
      case 2:
        return IntentAuthenticationType.requiresLocalDeviceAuthentication;
      default:
        return null;
    }
  }

  /// Parses the `executionTargets` list of `IntentExecutionTarget` enum values.
  ///
  /// Returns `null` when the field is absent/null, preserving the "not
  /// specified" distinction from an explicitly empty list.
  List<IntentExecutionTargetType>? _parseExecutionTargets(DartObject? field) {
    if (field == null || field.isNull) {
      return null;
    }
    final values = field.toListValue();
    if (values == null) {
      return null;
    }
    final result = <IntentExecutionTargetType>[];
    for (final element in values) {
      final index = element.getField('index')?.toIntValue();
      switch (index) {
        case 0:
          result.add(IntentExecutionTargetType.main);
        case 1:
          result.add(IntentExecutionTargetType.appIntentsExtension);
        case 2:
          result.add(IntentExecutionTargetType.widgetKitExtension);
      }
    }
    return result;
  }

  /// Parses `@IntentSpec(snippet:)` into a [SnippetInfo].
  SnippetInfo? _parseSnippet(DartObject? field, Element element) {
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
      rows.add(SnippetRowInfo(label: label, value: value));
    }

    return SnippetInfo(
      title: title,
      subtitle: field.getField('subtitle')?.toStringValue(),
      systemImageName: field.getField('systemImageName')?.toStringValue(),
      rows: rows,
    );
  }

  /// Rejects `{result.…}` placeholders on intents that can never have a result.
  ///
  /// The placeholder needs the Dart handler's return value, which only comes
  /// back in FlutterBridge mode — the URL scheme and cache modes hand off to
  /// the app and `perform()` returns before the handler has run. Left
  /// unchecked they would silently render empty at runtime, on a Siri surface
  /// the developer cannot easily inspect. Applies to dialog templates and
  /// snippet templates alike, since both read the same result.
  void _validateResultPlaceholders({
    required Element element,
    required List<String> templates,
    required String? urlScheme,
    required IntentModeType? supportedModes,
  }) {
    if (!readsHandlerResult(templates)) return;

    if (urlScheme != null) {
      throw InvalidGenerationSourceError(
        'A "{result.…}" placeholder needs the Dart handler\'s return value, '
        'but this intent runs through a URL scheme: perform() opens the app '
        'and returns before the handler produces a result. Use "{paramName}" '
        'placeholders, or drop "urlScheme" so the intent runs through '
        'FlutterBridge.',
        element: element,
      );
    }
    if (supportedModes == IntentModeType.foreground) {
      throw InvalidGenerationSourceError(
        'A "{result.…}" placeholder needs the Dart handler\'s return value, '
        'but this intent uses supportedModes: IntentMode.foreground, which '
        'caches the parameters and lets the app run the handler later — there '
        'is no result to show. Use "{paramName}" placeholders instead.',
        element: element,
      );
    }
  }

  /// Rejects snippet placeholders that name neither a parameter nor a result
  /// key, which would otherwise reach Siri as literal `{braces}`.
  void _validateSnippetPlaceholderNames({
    required Element element,
    required SnippetInfo snippet,
    required List<IntentParamInfo> parameters,
  }) {
    // Row labels are emitted as literal `LabeledContent` keys, so a placeholder
    // there is never substituted — Siri would show the braces.
    for (final row in snippet.rows) {
      final placeholder = placeholderNames(row.label).firstOrNull;
      if (placeholder != null) {
        throw InvalidGenerationSourceError(
          'SnippetRow(label: "${row.label}") contains the placeholder '
          '"{$placeholder}", but a row label is static text and is rendered '
          'literally. Put the placeholder in the row\'s "value" instead.',
          element: element,
        );
      }
    }

    final names = parameters.map((p) => p.fieldName).toSet();
    for (final template in snippet.templates) {
      for (final placeholder in placeholderNames(template)) {
        if (placeholder.startsWith(resultPlaceholderPrefix)) continue;
        if (names.contains(placeholder)) continue;
        throw InvalidGenerationSourceError(
          'SnippetTemplate references "{$placeholder}", which is not a '
          'parameter of this intent. Known parameters: '
          '${names.isEmpty ? '(none)' : names.join(', ')}. '
          'For handler output use '
          '"{$resultPlaceholderPrefix$placeholder}".',
          element: element,
        );
      }
    }
  }

  IntentModeType? _parseSupportedModes(DartObject? field) {
    if (field == null || field.isNull) {
      return null;
    }

    final enumValue = field.getField('index')?.toIntValue();
    if (enumValue == null) {
      return null;
    }

    switch (enumValue) {
      case 0:
        return IntentModeType.background;
      case 1:
        return IntentModeType.foreground;
      default:
        return null;
    }
  }

  IntentImplementationType _parseImplementation(DartObject? field) {
    if (field == null || field.isNull) {
      return IntentImplementationType.dart;
    }

    final enumValue = field.getField('index')?.toIntValue();
    if (enumValue == null) {
      return IntentImplementationType.dart;
    }

    switch (enumValue) {
      case 1:
        return IntentImplementationType.swift;
      case 2:
        return IntentImplementationType.kotlin;
      default:
        return IntentImplementationType.dart;
    }
  }

  List<IntentParamInfo> _extractParameters(ClassElement element) {
    final parameters = <IntentParamInfo>[];

    for (final field in element.fields) {
      final annotation = _intentParamChecker.firstAnnotationOfExact(field);
      if (annotation == null) continue;

      final title = annotation.getField('title')?.toStringValue();
      if (title == null) continue;

      final description = annotation.getField('description')?.toStringValue();
      final isOptional =
          annotation.getField('isOptional')?.toBoolValue() ?? false;
      final entityType = annotation.getField('entityType')?.toStringValue();
      final enumType = annotation.getField('enumType')?.toStringValue();
      final fileType = annotation.getField('fileType')?.toStringValue();
      final entityCollectionType = annotation
          .getField('entityCollectionType')
          ?.toStringValue();
      final unionInfo = _resolveUnion(field);
      final generableInfo = _resolveGenerable(field);
      final useValueState =
          annotation.getField('useValueState')?.toBoolValue() ?? false;
      final requestValue =
          annotation.getField('requestValue')?.toBoolValue() ?? false;
      final dartType = field.type.getDisplayString();

      if (useValueState && !dartType.endsWith('?')) {
        throw InvalidGenerationSourceError(
          '@IntentParam(useValueState: true) requires an optional parameter '
          '(nullable Dart type). Field "${field.name}" of type "$dartType" '
          'is non-nullable, so "unset" vs "set" cannot be distinguished. '
          'Make the field optional (e.g. "$dartType?") or drop useValueState.',
          element: field,
        );
      }

      if (requestValue) {
        _validateRequestValueParam(
          field,
          dartType: dartType,
          entityType: entityType,
          enumType: enumType,
          fileType: fileType,
          entityCollectionType: entityCollectionType,
          unionInfo: unionInfo,
        );
      }

      parameters.add(
        IntentParamInfo(
          fieldName: field.name!,
          dartType: dartType,
          title: title,
          description: description,
          isOptional: isOptional,
          entityType: entityType,
          enumType: enumType,
          fileType: fileType,
          entityCollectionType: entityCollectionType,
          unionInfo: unionInfo,
          generableInfo: generableInfo,
          useValueState: useValueState,
          requestValue: requestValue,
        ),
      );
    }

    return parameters;
  }

  /// Rejects `@IntentParam(requestValue: true)` where a prompt could not work
  /// or would be redundant (#131).
  ///
  /// Non-optional: the system already prompts for a missing required parameter
  /// before `perform()` runs, so a request would never fire — the sibling
  /// native project ruled the whole API out on exactly this basis, and the
  /// optional case is what is left of it.
  ///
  /// Non-primitive: the answer has to cross the MethodChannel back to the Dart
  /// handler, and an entity/file/enum/union value has no wire form here.
  void _validateRequestValueParam(
    FieldElement field, {
    required String dartType,
    String? entityType,
    String? enumType,
    String? fileType,
    String? entityCollectionType,
    UnionInfo? unionInfo,
  }) {
    if (!dartType.endsWith('?')) {
      throw InvalidGenerationSourceError(
        '@IntentParam(requestValue: true) requires an optional parameter '
        '(nullable Dart type). Field "${field.name}" of type "$dartType" is '
        'non-nullable, and the system already prompts for a missing required '
        'parameter before perform() runs. Make the field optional, or drop '
        'requestValue.',
        element: field,
      );
    }
    final blocker = <String>[];
    if (entityType != null) blocker.add('entityType');
    if (enumType != null) blocker.add('enumType');
    if (fileType != null) blocker.add('fileType (IntentFile)');
    if (entityCollectionType != null) blocker.add('entityCollectionType');
    if (unionInfo != null) blocker.add('@UnionValue sealed type');
    if (blocker.isEmpty && !_isDonatablePrimitive(dartType)) {
      blocker.add('non-primitive type "$dartType"');
    }
    if (blocker.isNotEmpty) {
      throw InvalidGenerationSourceError(
        '@IntentParam(requestValue: true) only supports primitive parameters '
        '(String/int/double/bool/DateTime), because the requested value is '
        'returned to the Dart handler over the MethodChannel. Parameter '
        '"${field.name}" is incompatible: ${blocker.join(', ')}.',
        element: field,
      );
    }
  }

  GenerableInfo? _resolveGenerable(FieldElement field) {
    const analyzer = GenerableAnalyzer();
    if (field.type case InterfaceType(
      isDartCoreList: true,
      typeArguments: [InterfaceType(element: final ClassElement item)],
    ) when analyzer.hasGenerableSpecAnnotation(item)) {
      throw InvalidGenerationSourceError(
        '@IntentParam "${field.name}" is a list of `${item.name}`. A list of '
        'generable entities can only be a property of another one: wrap it in '
        'a @GenerableEntitySpec class.',
        element: field,
      );
    }
    final typeElement = field.type.element;
    return typeElement is ClassElement ? analyzer.analyze(typeElement) : null;
  }

  /// Resolves the union (#53) when [field]'s type is a `@UnionValueSpec`
  /// sealed class; returns `null` otherwise.
  UnionInfo? _resolveUnion(FieldElement field) {
    final typeElement = field.type.element;
    if (typeElement is! ClassElement) return null;
    const unionAnalyzer = UnionAnalyzer();
    if (!unionAnalyzer.hasUnionValueSpecAnnotation(typeElement)) return null;
    return unionAnalyzer.analyze(typeElement);
  }
}
