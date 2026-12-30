import 'generable_info.dart';
import 'union_info.dart';
import 'snippet_info.dart';

/// Represents analyzed information about an intent specification.
class IntentInfo {
  /// The class name of the intent specification.
  final String className;

  /// The unique identifier for the intent.
  final String identifier;

  /// The human-readable title for the intent.
  final String title;

  /// An optional description of the intent.
  final String? description;

  /// Search keywords attached to the [description] (`searchKeywords:`).
  final List<String> searchKeywords;

  /// The implementation language for the intent.
  final IntentImplementationType implementation;

  /// The parameters of the intent.
  final List<IntentParamInfo> parameters;

  /// The URL scheme for intent execution (e.g., 'taskapp').
  /// When non-null, Swift code uses URL scheme instead of FlutterBridge.
  final String? urlScheme;

  /// The action segment in the URL (e.g., 'create' for 'taskapp://create?...').
  final String? urlAction;

  /// Template for the dialog shown after intent execution.
  /// Supports {paramName} interpolation. Becomes the spoken (`full`) half when
  /// [resultDialogSupportingTemplate] is also set.
  final String? resultDialogTemplate;

  /// The on-screen (`supporting`) half of the result dialog, for
  /// `IntentDialog(full:supporting:)`. Requires [resultDialogTemplate].
  final String? resultDialogSupportingTemplate;

  /// SF Symbol name shown alongside the result dialog. Requires
  /// [resultDialogTemplate]. The symbol initializers are iOS 17.2+, so the
  /// generated code falls back to the symbol-less dialog below that version.
  final String? resultDialogSystemImageName;

  /// The declarative snippet card shown with the result, if any.
  final SnippetInfo? snippet;

  /// Template for the parameter summary shown in Shortcuts UI.
  /// Supports {paramName} references.
  final String? parameterSummary;

  /// The execution mode for the intent.
  /// When foreground, both `supportedModes` (iOS 26+) and `openAppWhenRun` are generated.
  final IntentModeType? supportedModes;

  /// The authentication iOS demands before the intent runs. When non-null,
  /// generates `static let authenticationPolicy: IntentAuthenticationPolicy`.
  final IntentAuthenticationType? authenticationPolicy;

  /// Experimental (WWDC26): whether the intent conforms to `LongRunningIntent`.
  /// Only emitted when the long-running experimental feature is enabled.
  final bool longRunning;

  /// Experimental (WWDC26): whether the intent conforms to `CancellableIntent`.
  /// Only emitted when the long-running experimental feature is enabled.
  final bool cancellable;

  /// Experimental (WWDC26): the targets this intent may execute against.
  /// When non-empty, generates `allowedExecutionTargets: IntentExecutionTargets`.
  final List<IntentExecutionTargetType>? executionTargets;

  /// Experimental (WWDC26): the App Schema this intent conforms to, as a dotted
  /// `domain.schema` path (e.g. `messages.setMessageReadStatus`). When set and
  /// the `app-schema` feature is enabled, adds the `@AppIntent(schema:)` macro.
  final String? schema;

  /// Experimental (WWDC26): whether the intent emits a generated
  /// `register<Intent>Donator()` reverse executor (#55). Only effective when the
  /// `donation` feature is enabled.
  final bool donatable;

  /// `@IntentSpec(tool: true)`: a Siri AI tool (iOS 27.3).
  final bool tool;

  const IntentInfo({
    required this.className,
    required this.identifier,
    required this.title,
    this.description,
    this.searchKeywords = const [],
    required this.implementation,
    required this.parameters,
    this.urlScheme,
    this.urlAction,
    this.resultDialogTemplate,
    this.resultDialogSupportingTemplate,
    this.resultDialogSystemImageName,
    this.snippet,
    this.parameterSummary,
    this.supportedModes,
    this.authenticationPolicy,
    this.longRunning = false,
    this.cancellable = false,
    this.executionTargets,
    this.schema,
    this.donatable = false,
    this.tool = false,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! IntentInfo) return false;
    return className == other.className &&
        identifier == other.identifier &&
        title == other.title &&
        description == other.description &&
        _listEquals(searchKeywords, other.searchKeywords) &&
        implementation == other.implementation &&
        _listEquals(parameters, other.parameters) &&
        urlScheme == other.urlScheme &&
        urlAction == other.urlAction &&
        resultDialogTemplate == other.resultDialogTemplate &&
        resultDialogSupportingTemplate ==
            other.resultDialogSupportingTemplate &&
        resultDialogSystemImageName == other.resultDialogSystemImageName &&
        snippet == other.snippet &&
        parameterSummary == other.parameterSummary &&
        supportedModes == other.supportedModes &&
        authenticationPolicy == other.authenticationPolicy &&
        longRunning == other.longRunning &&
        cancellable == other.cancellable &&
        schema == other.schema &&
        donatable == other.donatable &&
        tool == other.tool &&
        _nullableListEquals(executionTargets, other.executionTargets);
  }

  @override
  int get hashCode => Object.hash(
    className,
    identifier,
    title,
    description,
    Object.hash(implementation, Object.hashAll(searchKeywords)),
    Object.hashAll(parameters),
    urlScheme,
    urlAction,
    resultDialogTemplate,
    resultDialogSupportingTemplate,
    resultDialogSystemImageName,
    snippet,
    parameterSummary,
    supportedModes,
    authenticationPolicy,
    longRunning,
    cancellable,
    schema,
    Object.hash(donatable, tool),
    executionTargets == null ? null : Object.hashAll(executionTargets!),
  );

  @override
  String toString() =>
      'IntentInfo(className: $className, identifier: $identifier, title: $title, '
      'description: $description, searchKeywords: $searchKeywords, '
      'implementation: $implementation, '
      'parameters: $parameters, '
      'urlScheme: $urlScheme, urlAction: $urlAction, '
      'resultDialogTemplate: $resultDialogTemplate, '
      'resultDialogSupportingTemplate: $resultDialogSupportingTemplate, '
      'resultDialogSystemImageName: $resultDialogSystemImageName, '
      'snippet: $snippet, '
      'parameterSummary: $parameterSummary, '
      'supportedModes: $supportedModes, '
      'authenticationPolicy: $authenticationPolicy, longRunning: $longRunning, '
      'cancellable: $cancellable, executionTargets: $executionTargets, '
      'schema: $schema, donatable: $donatable, tool: $tool)';
}

/// The implementation language for the intent.
enum IntentImplementationType { dart, swift, kotlin }

/// The execution mode for the intent.
enum IntentModeType { background, foreground }

/// The authentication iOS demands before an intent runs.
///
/// Maps one to one onto the cases of the Swift `IntentAuthenticationPolicy`
/// enum (iOS 16+).
enum IntentAuthenticationType {
  alwaysAllowed,
  requiresAuthentication,
  requiresLocalDeviceAuthentication,
}

/// Experimental (WWDC26): a process target an intent may execute against.
///
/// Maps to members of the Swift `IntentExecutionTargets` option set.
enum IntentExecutionTargetType { main, appIntentsExtension, widgetKitExtension }

/// Represents analyzed information about an intent parameter.
class IntentParamInfo {
  /// The field name of the parameter.
  final String fieldName;

  /// The Dart type of the parameter.
  final String dartType;

  /// The human-readable title for the parameter.
  final String title;

  /// An optional description of the parameter.
  final String? description;

  /// Whether the parameter is optional.
  final bool isOptional;

  /// The entity type for this parameter (e.g., 'TaskEntitySpec').
  /// When set, the Swift parameter uses an AppEntity type with picker UI.
  final String? entityType;

  /// The enum type for this parameter (e.g., 'Priority').
  /// When set, the Swift parameter uses an AppEnum type.
  final String? enumType;

  /// The UTType identifier for file parameters (e.g., 'public.image').
  /// When set, the Swift parameter uses IntentFile with supportedTypeIdentifiers.
  final String? fileType;

  /// The element entity type for an entity-collection parameter (#53).
  /// When set, the Swift parameter uses `EntityCollection<Entity>` (native) or
  /// `[Entity]` (fallback), and the Dart handler receives a `List<String>` of
  /// identifiers.
  final String? entityCollectionType;

  /// The resolved union (#53) when this parameter's type is a `@UnionValueSpec`
  /// sealed class. When set, the Swift parameter uses the native `@UnionValue
  /// enum` (or the first case's entity type as the stable fallback).
  final UnionInfo? unionInfo;

  /// The resolved `@GenerableEntitySpec` class when this parameter is typed
  /// with one: Siri fills it in, and Dart receives its properties as a map.
  final GenerableInfo? generableInfo;

  /// Opt-in to `IntentParameter.ValueState` reporting (iOS 18.2+ stable; no
  /// `#if` gating). When true and the param is optional, the generated Swift
  /// adds a sibling `<field>State: "unset" | "cleared" | "set"` to the params
  /// dict by reading `$field.valueState`. See `IntentParam.useValueState`.
  final bool useValueState;

  /// Whether the Dart handler can ask the system to prompt for this parameter
  /// mid-`perform()` (#131). See `IntentParam.requestValue`.
  final bool requestValue;

  const IntentParamInfo({
    required this.fieldName,
    required this.dartType,
    required this.title,
    this.description,
    required this.isOptional,
    this.entityType,
    this.enumType,
    this.fileType,
    this.entityCollectionType,
    this.unionInfo,
    this.generableInfo,
    this.useValueState = false,
    this.requestValue = false,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! IntentParamInfo) return false;
    return fieldName == other.fieldName &&
        dartType == other.dartType &&
        title == other.title &&
        description == other.description &&
        isOptional == other.isOptional &&
        entityType == other.entityType &&
        enumType == other.enumType &&
        fileType == other.fileType &&
        entityCollectionType == other.entityCollectionType &&
        unionInfo == other.unionInfo &&
        generableInfo == other.generableInfo &&
        useValueState == other.useValueState &&
        requestValue == other.requestValue;
  }

  @override
  int get hashCode => Object.hash(
    fieldName,
    dartType,
    title,
    description,
    isOptional,
    entityType,
    enumType,
    fileType,
    entityCollectionType,
    unionInfo,
    generableInfo,
    useValueState,
    requestValue,
  );

  @override
  String toString() =>
      'IntentParamInfo(fieldName: $fieldName, dartType: $dartType, title: $title, '
      'description: $description, isOptional: $isOptional, entityType: $entityType, '
      'enumType: $enumType, fileType: $fileType, '
      'entityCollectionType: $entityCollectionType, unionInfo: $unionInfo, '
      'generableInfo: $generableInfo, '
      'useValueState: $useValueState, requestValue: $requestValue)';
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _nullableListEquals<T>(List<T>? a, List<T>? b) {
  if (a == null || b == null) return a == b;
  return _listEquals(a, b);
}

/// The distinct generable entities [intents] take, and the ones nested in
/// them, in first-use order.
List<GenerableInfo> generablesOf(Iterable<IntentInfo> intents) => {
  for (final intent in intents)
    for (final param in intent.parameters)
      if (param.generableInfo case final info?)
        for (final generable in info.withNested) generable.className: generable,
}.values.toList();

/// Every template on [info] that may read the Dart handler's returned map:
/// the snippet's texts plus both halves of the result dialog.
///
/// The analyzer, the Dart generator and the Swift generator must agree on this
/// list — if one of them forgets the dialog, the handler's result is discarded
/// on one side while the other still tries to read it.
List<String> resultTemplatesOf(IntentInfo info) => <String>[
  ...?info.snippet?.templates,
  ?info.resultDialogTemplate,
  ?info.resultDialogSupportingTemplate,
];
