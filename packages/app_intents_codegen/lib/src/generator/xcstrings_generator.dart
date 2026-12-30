import 'dart:convert';
import 'dart:io';

import 'package:yaml/yaml.dart';

import '../cli/analyze_sources.dart';
import '../models/intent_info.dart';

/// Generates iOS String Catalog (.xcstrings) files from analyzed annotations.
///
/// Collects all localizable strings from IntentInfo, EntityInfo, EnumInfo,
/// and AppShortcutInfo, then produces a .xcstrings JSON file with optional
/// translations from a YAML file.
class XcstringsGenerator {
  /// The source language code for the String Catalog (e.g., "en").
  final String sourceLanguage;

  const XcstringsGenerator({this.sourceLanguage = 'en'});

  /// Collects all localizable strings from an [AnalyzeResult].
  ///
  /// Returns a set of unique strings that should appear in the String Catalog.
  Set<String> collectLocalizableStrings(AnalyzeResult result) {
    final strings = <String>{};

    for (final intent in result.intents) {
      strings.add(intent.title);
      if (intent.description != null) {
        strings.add(intent.description!);
      }
      strings.addAll(intent.searchKeywords);
      if (intent.resultDialogTemplate != null) {
        strings.add(intent.resultDialogTemplate!);
      }
      if (intent.resultDialogSupportingTemplate != null) {
        strings.add(intent.resultDialogSupportingTemplate!);
      }
      // Snippet row labels are literal `LabeledContent` keys, so they localize
      // through the catalog. The values are interpolated per run and cannot.
      for (final row in intent.snippet?.rows ?? const []) {
        strings.add(row.label);
      }
      if (intent.parameterSummary != null) {
        strings.add(_toSwiftKeyPathPlaceholders(intent.parameterSummary!));
      }
      for (final param in intent.parameters) {
        strings.add(param.title);
        if (param.description != null) {
          strings.add(param.description!);
        }
      }
    }

    for (final entity in result.entities) {
      strings.add(entity.title);
      for (final row in entity.snippet?.rows ?? const []) {
        strings.add(row.label);
      }
      for (final property in entity.properties) {
        if (property.propertyTitle != null) {
          strings.add(property.propertyTitle!);
        }
        if (property.propertyDescription != null) {
          strings.add(property.propertyDescription!);
        }
      }
    }

    // `displayTemplate` is left out: Xcode extracts it from the generated Swift
    // under its format-string key (`%@ to %@`).
    for (final generable in generablesOf(result.intents)) {
      strings.add(generable.title);
      for (final property in generable.properties) {
        strings.add(property.title);
        strings.add(property.description);
      }
    }

    for (final enumInfo in result.enums) {
      strings.add(enumInfo.title);
      for (final enumCase in enumInfo.cases) {
        strings.add(enumCase.displayTitle);
      }
    }

    for (final shortcut in result.shortcuts) {
      strings.add(shortcut.shortTitle);
      for (final phrase in shortcut.phrases) {
        strings.add(_toSwiftKeyPathPlaceholders(phrase));
      }
    }

    return strings;
  }

  /// Loads translations from a YAML file.
  ///
  /// The YAML format is:
  /// ```yaml
  /// ja:
  ///   "Create Task": "タスクを作成"
  ///   "Title": "タイトル"
  /// zh-Hans:
  ///   "Create Task": "创建任务"
  /// ```
  ///
  /// Returns a map of language code → (key → translation).
  Map<String, Map<String, String>> loadTranslations(String yamlPath) {
    final file = File(yamlPath);
    if (!file.existsSync()) {
      return {};
    }

    final content = file.readAsStringSync();
    final yaml = loadYaml(content);

    if (yaml is! YamlMap) {
      return {};
    }

    final result = <String, Map<String, String>>{};
    for (final entry in yaml.entries) {
      final langCode = entry.key.toString();
      final translations = entry.value;
      if (translations is YamlMap) {
        final langMap = <String, String>{};
        for (final t in translations.entries) {
          langMap[t.key.toString()] = t.value.toString();
        }
        result[langCode] = langMap;
      }
    }

    return result;
  }

  /// Generates a .xcstrings JSON string.
  ///
  /// [analyzeResult] provides the localizable strings from annotations.
  /// [translations] provides translations keyed by language code.
  /// [existingXcstringsPath] loads and merges with an existing .xcstrings file.
  String generate({
    required AnalyzeResult analyzeResult,
    Map<String, Map<String, String>> translations = const {},
    String? existingXcstringsPath,
  }) {
    final localizableStrings = collectLocalizableStrings(analyzeResult);

    // Load existing .xcstrings for merging
    Map<String, dynamic>? existing;
    if (existingXcstringsPath != null) {
      final file = File(existingXcstringsPath);
      if (file.existsSync()) {
        existing = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      }
    }

    final existingStrings =
        (existing?['strings'] as Map<String, dynamic>?) ?? {};

    // Build strings map
    final stringsMap = <String, dynamic>{};
    final sortedKeys = localizableStrings.toList()..sort();

    for (final key in sortedKeys) {
      final localizations = <String, dynamic>{};

      // Source language entry
      localizations[sourceLanguage] = {
        'stringUnit': {
          'state': 'translated',
          'value': convertPlaceholders(key),
        },
      };

      // Add translations from YAML
      for (final entry in translations.entries) {
        final langCode = entry.key;
        final langTranslations = entry.value;
        final translation = _findTranslation(langTranslations, key);
        if (translation != null) {
          localizations[langCode] = {
            'stringUnit': {
              'state': 'translated',
              'value': convertPlaceholders(translation),
            },
          };
        }
      }

      // Merge with existing translations (preserve languages not in YAML)
      final existingEntry = existingStrings[key] as Map<String, dynamic>?;
      if (existingEntry != null) {
        final existingLocalizations =
            existingEntry['localizations'] as Map<String, dynamic>?;
        if (existingLocalizations != null) {
          for (final entry in existingLocalizations.entries) {
            if (!localizations.containsKey(entry.key)) {
              localizations[entry.key] = entry.value;
            }
          }
        }
      }

      stringsMap[key] = {
        'extractionState': 'manual',
        'localizations': localizations,
      };
    }

    final output = {
      'sourceLanguage': sourceLanguage,
      'strings': stringsMap,
      'version': '1.0',
    };

    final encoder = JsonEncoder.withIndent('  ');
    return '${encoder.convert(output)}\n';
  }

  /// Finds a translation for [key] in [langTranslations].
  ///
  /// First tries an exact match. If not found, converts `${param}` back to
  /// `{param}` and tries again, so YAML files can use either format.
  String? _findTranslation(Map<String, String> langTranslations, String key) {
    if (langTranslations.containsKey(key)) {
      return langTranslations[key];
    }
    // Fallback: try {param} format (user may write YAML without $ prefix)
    final fallbackKey = key.replaceAllMapped(
      RegExp(r'\$\{(\w+)\}'),
      (match) => '{${match.group(1)}}',
    );
    if (fallbackKey != key && langTranslations.containsKey(fallbackKey)) {
      return langTranslations[fallbackKey];
    }
    return null;
  }

  /// Converts `{paramName}` to `${paramName}` for xcstrings keys.
  ///
  /// Swift ParameterSummary and AppShortcut phrases use key-path syntax
  /// `\(\.$param)` which maps to `${param}` in xcstrings keys.
  /// System variables like `${applicationName}` are already in the correct format.
  String _toSwiftKeyPathPlaceholders(String text) {
    // Match {word} but NOT ${word} (already correct)
    return text.replaceAllMapped(
      RegExp(r'(?<!\$)\{(\w+)\}'),
      (match) => '\${${match.group(1)}}',
    );
  }

  /// Converts `{paramName}` placeholders to `%@` format for .xcstrings values.
  ///
  /// Single placeholder: `{title}` → `%@`
  /// Multiple placeholders: `{title}` and `{description}` → `%1$@` and `%2$@`
  ///
  /// Dotted names are matched too (`{result.openCount}`, which a dialog or
  /// snippet template uses to read the Dart handler's result) — the generated
  /// Swift interpolates those just like a parameter, so a value left holding
  /// literal braces would be wrong in exactly the same way.
  ///
  /// System variables like `${applicationName}` (prefixed with `$`) are preserved
  /// as-is since they are resolved by the system at runtime.
  String convertPlaceholders(String text) {
    // Match {word} and {dotted.word} but NOT ${word} (system variables)
    final pattern = RegExp(r'(?<!\$)\{\s*([\w.]+)\s*\}');
    final matches = pattern.allMatches(text).toList();

    if (matches.isEmpty) return text;

    if (matches.length == 1) {
      return text.replaceFirst(pattern, '%@');
    }

    // Multiple placeholders: use positional format
    var result = text;
    for (var i = matches.length - 1; i >= 0; i--) {
      final match = matches[i];
      result = result.replaceRange(match.start, match.end, '%${i + 1}\$@');
    }
    return result;
  }
}
