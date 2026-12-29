// ignore_for_file: deprecated_member_use, unnecessary_non_null_assertion
import 'package:analyzer/dart/element/element.dart';
import 'package:build/build.dart';
import 'package:build_test/build_test.dart';

/// Finds a [ClassElement] by name in a library.
ClassElement findClass(LibraryElement library, String name) {
  for (final cls in library.classes) {
    if (cls.name == name) return cls;
  }
  throw StateError('Class "$name" not found in library');
}

/// Finds an [EnumElement] by name in a library.
EnumElement findEnum(LibraryElement library, String name) {
  for (final e in library.enums) {
    if (e.name == name) return e;
  }
  throw StateError('Enum "$name" not found in library');
}

/// Resolves a Dart source string and returns the library element.
Future<LibraryElement> resolveSource(String source) async {
  final library = await resolveSources(
    {
      'app_intents_annotations|lib/app_intents_annotations.dart': '''
        export 'src/annotations/intent_spec.dart';
        export 'src/annotations/snippet_template.dart';
        export 'src/annotations/intent_param.dart';
        export 'src/annotations/entity_spec.dart';
        export 'src/annotations/generable_entity_spec.dart';
        export 'src/annotations/entity_params.dart';
        export 'src/annotations/entity_export.dart';
        export 'src/annotations/app_shortcut.dart';
        export 'src/annotations/enum_spec.dart';
        export 'src/bases/intent_spec_base.dart';
        export 'src/bases/entity_spec_base.dart';
        export 'src/models/person_name.dart';
        export 'src/annotations/union_value.dart';
        export 'src/annotations/widget_configuration_spec.dart';
        export 'src/bases/widget_configuration_spec_base.dart';
      ''',
      'app_intents_annotations|lib/src/annotations/snippet_template.dart': '''
        class SnippetTemplate {
          final String title;
          final String? subtitle;
          final String? systemImageName;
          final List<SnippetRow> rows;

          const SnippetTemplate({
            required this.title,
            this.subtitle,
            this.systemImageName,
            this.rows = const [],
          });
        }

        class SnippetRow {
          final String label;
          final String value;

          const SnippetRow({required this.label, required this.value});
        }
      ''',
      'app_intents_annotations|lib/src/annotations/intent_spec.dart': '''
        import 'snippet_template.dart';

        class IntentSpec {
          final String identifier;
          final String title;
          final String? description;
          final List<String> searchKeywords;
          final IntentImplementation implementation;
          final String? urlScheme;
          final String? urlAction;
          final String? resultDialogTemplate;
          final String? resultDialogSupportingTemplate;
          final String? resultDialogSystemImageName;
          final SnippetTemplate? snippet;
          final String? parameterSummary;
          final IntentMode? supportedModes;
          final IntentAuthentication? authenticationPolicy;
          final bool longRunning;
          final bool cancellable;
          final List<IntentExecutionTarget>? executionTargets;
          final String? schema;
          final bool donatable;
          final bool tool;

          const IntentSpec({
            required this.identifier,
            required this.title,
            this.description,
            this.searchKeywords = const [],
            this.implementation = IntentImplementation.dart,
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
        }

        enum IntentImplementation {
          dart,
          swift,
        }

        enum IntentMode {
          background,
          foreground,
        }

        enum IntentExecutionTarget {
          main,
          appIntentsExtension,
          widgetKitExtension,
        }

        enum IntentAuthentication {
          alwaysAllowed,
          requiresAuthentication,
          requiresLocalDeviceAuthentication,
        }
      ''',
      'app_intents_annotations|lib/src/annotations/intent_param.dart': '''
        class IntentParam {
          final String title;
          final String? description;
          final bool isOptional;
          final String? entityType;
          final String? enumType;
          final String? fileType;
          final String? entityCollectionType;
          final bool useValueState;
          final bool requestValue;

          const IntentParam({
            required this.title,
            this.description,
            this.isOptional = false,
            this.entityType,
            this.enumType,
            this.fileType,
            this.entityCollectionType,
            this.useValueState = false,
            this.requestValue = false,
          });
        }
      ''',
      'app_intents_annotations|lib/src/annotations/entity_export.dart': '''
        enum EntityExportType { person, place }

        enum EntityExportRole { latitude, longitude, address }
      ''',
      'app_intents_annotations|lib/src/annotations/entity_spec.dart': '''
        import 'entity_export.dart';
        import 'intent_spec.dart';
        import 'snippet_template.dart';

        class EntitySpec {
          final String identifier;
          final String title;
          final String pluralTitle;
          final String? description;
          final String? displayImageName;
          final String? displaySystemImageName;
          final bool indexed;
          final bool enumerable;
          final String? persistedCacheKey;
          final String? schema;
          final EntityOwnershipState? ownership;
          final bool valueQuery;
          final EntityExportType? exportAs;
          final bool importable;
          final bool syncable;
          final bool relevantEntities;
          final int? suggestedLimit;
          final IntentAuthentication? authenticationPolicy;
          final SnippetTemplate? snippet;

          const EntitySpec({
            required this.identifier,
            required this.title,
            required this.pluralTitle,
            this.description,
            this.displayImageName,
            this.displaySystemImageName,
            this.indexed = false,
            this.enumerable = false,
            this.persistedCacheKey,
            this.schema,
            this.ownership,
            this.valueQuery = false,
            this.exportAs,
            this.importable = false,
            this.syncable = false,
            this.relevantEntities = false,
            this.suggestedLimit,
            this.authenticationPolicy,
            this.snippet,
          });
        }

        enum EntityOwnershipState { unknown, shared, public }
      ''',
      'app_intents_annotations|lib/src/annotations/entity_params.dart': '''
        import 'entity_export.dart';
        import 'intent_spec.dart';

        class EntityId {
          const EntityId();
        }

        class EntityTitle {
          const EntityTitle();
        }

        class EntitySubtitle {
          const EntitySubtitle();
        }

        class EntityImage {
          const EntityImage();
        }

        class EntityDefaultQuery {
          const EntityDefaultQuery();
        }

        class EntityProperty {
          final String? title;
          final String? description;
          final String? indexingKey;
          final IntentAuthentication? authenticationPolicy;
          const EntityProperty({
            this.title,
            this.description,
            this.indexingKey,
            this.authenticationPolicy,
          });
        }

        class EntityStableId {
          const EntityStableId();
        }

        class EntityExportField {
          final EntityExportRole role;
          const EntityExportField(this.role);
        }
      ''',
      'app_intents_annotations|lib/src/annotations/generable_entity_spec.dart':
          '''
        class GenerableEntitySpec {
          final String title;
          final String? displayTemplate;
          const GenerableEntitySpec({required this.title, this.displayTemplate});
        }
      ''',
      'app_intents_annotations|lib/src/bases/intent_spec_base.dart': '''
        abstract class IntentSpecBase {
          const IntentSpecBase();
        }
      ''',
      'app_intents_annotations|lib/src/bases/entity_spec_base.dart': '''
        abstract class EntitySpecBase<M> {
          const EntitySpecBase();
        }
      ''',
      'app_intents_annotations|lib/src/annotations/enum_spec.dart': '''
        class EnumSpec {
          final String identifier;
          final String title;
          final String? schema;

          const EnumSpec({
            required this.identifier,
            required this.title,
            this.schema,
          });
        }

        class EnumCaseDisplay {
          final String title;
          final String? imageName;
          final String? systemImageName;

          const EnumCaseDisplay({
            required this.title,
            this.imageName,
            this.systemImageName,
          });
        }
      ''',
      'app_intents_annotations|lib/src/annotations/union_value.dart': '''
        class UnionValueSpec {
          final String identifier;
          final String? title;
          final bool valueQuery;
          const UnionValueSpec({
            required this.identifier,
            this.title,
            this.valueQuery = false,
          });
        }

        class UnionCase {
          final String entityType;
          const UnionCase({required this.entityType});
        }
      ''',
      'app_intents_annotations|lib/src/models/person_name.dart': '''
        class PersonName {
          final String? givenName;
          final String? familyName;
          final String? middleName;
          final String? namePrefix;
          final String? nameSuffix;
          final String? nickname;
          const PersonName({
            this.givenName,
            this.familyName,
            this.middleName,
            this.namePrefix,
            this.nameSuffix,
            this.nickname,
          });
        }
      ''',
      'app_intents_annotations|lib/src/annotations/app_shortcut.dart': '''
        class AppShortcut {
          final String intentIdentifier;
          final List<String> phrases;
          final String shortTitle;
          final String? systemImageName;

          const AppShortcut({
            required this.intentIdentifier,
            required this.phrases,
            required this.shortTitle,
            this.systemImageName,
          });
        }

        class AppShortcutsProvider {
          const AppShortcutsProvider();
        }
      ''',
      'app_intents_annotations|lib/src/annotations/widget_configuration_spec.dart':
          '''
        class WidgetConfigurationSpec {
          final String identifier;
          final String title;
          final String? description;
          final bool isDiscoverable;
          final bool generateDefaultResult;

          const WidgetConfigurationSpec({
            required this.identifier,
            required this.title,
            this.description,
            this.isDiscoverable = false,
            this.generateDefaultResult = false,
          });
        }

        class WidgetParameter {
          final String title;
          final String? description;
          final String? entityType;

          const WidgetParameter({
            required this.title,
            this.description,
            this.entityType,
          });
        }
      ''',
      'app_intents_annotations|lib/src/bases/widget_configuration_spec_base.dart':
          '''
        abstract class WidgetConfigurationSpecBase {
          const WidgetConfigurationSpecBase();
        }
      ''',
      'test_lib|lib/test.dart': source,
    },
    (resolver) async {
      return await resolver.libraryFor(AssetId('test_lib', 'lib/test.dart'));
    },
  );
  return library;
}
