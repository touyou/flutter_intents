import 'package:app_intents_codegen/src/experimental/experimental_features.dart';
import 'package:app_intents_codegen/src/generator/kotlin_generator.dart';
import 'package:app_intents_codegen/src/generator/manifest_generator.dart';
import 'package:app_intents_codegen/src/generator/swift_generator.dart';
import 'package:app_intents_codegen/src/models/enum_info.dart';
import 'package:app_intents_codegen/src/models/generable_info.dart';
import 'package:app_intents_codegen/src/models/intent_info.dart';
import 'package:test/test.dart';

const _on = SwiftGenerator(
  experimental: ExperimentalFeatures(
    masterEnabled: true,
    enabled: {ExperimentalFeature.generable},
  ),
);
const _all = SwiftGenerator(
  experimental: ExperimentalFeatures(masterEnabled: true),
);
const _gate =
    '#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2)';

const _search = GenerableInfo(
  className: 'FlightSearch',
  title: 'Flight Search',
  displayTemplate: '{origin} to {destination}',
  properties: [
    GenerablePropertyInfo(
      fieldName: 'origin',
      dartType: 'String',
      title: 'Origin',
      description: 'IATA code, such as "HND"',
    ),
    GenerablePropertyInfo(
      fieldName: 'destination',
      dartType: 'String?',
      title: 'Destination',
      description: 'IATA code of the arrival airport',
    ),
    GenerablePropertyInfo(
      fieldName: 'date',
      dartType: 'DateTime?',
      title: 'Date',
      description: 'The day to depart',
    ),
    GenerablePropertyInfo(
      fieldName: 'cabin',
      dartType: 'Cabin',
      title: 'Cabin',
      description: 'The cabin class',
      enumCases: ['economy', 'business'],
    ),
  ],
);

IntentInfo _intent({
  GenerableInfo generable = _search,
  bool nullable = false,
  String? schema,
}) => IntentInfo(
  className: 'SearchFlightsIntent',
  identifier: 'com.example.searchFlights',
  title: 'Search Flights',
  implementation: IntentImplementationType.dart,
  schema: schema,
  tool: schema == null,
  parameters: [
    IntentParamInfo(
      fieldName: 'search',
      dartType: '${generable.className}${nullable ? '?' : ''}',
      title: 'Search',
      isOptional: nullable,
      generableInfo: generable,
    ),
  ],
);

String _swift(
  SwiftGenerator generator, {
  IntentInfo? intent,
  List<EnumInfo> enums = const [],
}) => generator.generateAll(intents: [intent ?? _intent()], enums: enums);

void main() {
  group('SwiftGenerator with a generable entity', () {
    test('emits the macro behind the 27.3 gate, with a stable form', () {
      final result = _swift(_on);

      expect(
        result,
        contains(
          '$_gate && !os(watchOS) && !os(tvOS)\n'
          '@available(iOS 27.3, *)\n'
          '@AppEntity(.generable)\n'
          'struct FlightSearch: TransientAppEntity {\n',
        ),
      );
      expect(
        result,
        contains(
          '@Property(title: "Origin", '
          r'description: "IATA code, such as \"HND\"")',
        ),
      );
      expect(
        result,
        contains(
          '#else\n'
          '@available(iOS 17.0, *)\n'
          'struct FlightSearch: TransientAppEntity {\n',
        ),
      );
      expect(result, contains('@Property(title: "Origin")\n'));
    });

    test('emits only the stable form with the feature off', () {
      final result = _swift(const SwiftGenerator());

      expect(result, isNot(contains('#if')));
      expect(result, isNot(contains('.generable')));
      expect(result, contains('struct FlightSearch: TransientAppEntity {'));
    });

    test('moves the intent that takes it to the same gate', () {
      final result = _swift(_on);

      expect(
        result,
        contains(
          '$_gate && !os(watchOS) && !os(tvOS)\n'
          '@available(iOS 27.3, *)\n'
          'struct SearchFlightsIntent',
        ),
      );
    });

    test('is missing wherever either type of an intent is', () {
      final result = _swift(_all, intent: _intent(schema: 'video.play'));

      expect(
        result,
        contains('$_gate && !os(macOS) && !os(watchOS) && !os(tvOS)\n'),
      );
    });

    test('follows an enum that needs the 27.3 SDK', () {
      const cabin = EnumInfo(
        className: 'Cabin',
        identifier: 'com.example.cabin',
        title: 'Cabin',
        schema: 'video.quality',
        cases: [EnumCaseInfo(name: 'economy', displayTitle: 'Economy')],
      );

      expect(
        _swift(_all, enums: const [cabin]),
        contains(
          '$_gate && !os(macOS) && !os(watchOS) && !os(tvOS)\n'
          '@available(iOS 27.3, *)\n'
          '@AppEntity(.generable)',
        ),
      );
    });

    test('passes Dart a map without the missing values', () {
      final result = _swift(_on);

      expect(result, contains('"search": search._dartValues'));
      expect(
        result,
        contains(
          '        var values: [String: any Sendable] = [\n'
          '            "origin": origin,\n'
          '            "cabin": cabin.rawValue,\n'
          '        ]\n'
          '        if let destination {\n'
          '            values["destination"] = destination\n'
          '        }\n'
          '        if let date {\n'
          '            values["date"] = '
          'ISO8601DateFormatter().string(from: date)\n'
          '        }\n'
          '        return values\n',
        ),
      );
    });

    test('returns a literal when nothing can be missing', () {
      const generable = GenerableInfo(
        className: 'Range',
        title: 'Range',
        properties: [
          GenerablePropertyInfo(
            fieldName: 'from',
            dartType: 'int',
            title: 'From',
            description: 'First page',
          ),
        ],
      );
      final result = _swift(_on, intent: _intent(generable: generable));

      expect(
        result,
        contains('return [\n            "from": from,\n        ]\n'),
      );
      expect(result, contains('DisplayRepresentation(title: "Range")'));
    });

    test('starts from an empty map when everything can be missing', () {
      const generable = GenerableInfo(
        className: 'Range',
        title: 'Range',
        properties: [
          GenerablePropertyInfo(
            fieldName: 'from',
            dartType: 'int?',
            title: 'From',
            description: 'First page',
          ),
        ],
      );

      expect(
        _swift(_on, intent: _intent(generable: generable)),
        contains('var values: [String: any Sendable] = [:]\n'),
      );
    });

    test('unwraps an optional parameter and a nullable display value', () {
      final result = _swift(_on, intent: _intent(nullable: true));

      expect(result, contains('var search: FlightSearch?'));
      expect(result, contains('"search": search?._dartValues'));
      expect(
        result,
        contains(r'title: "\(origin) to \(destination.map { "\($0)" } ?? "")"'),
      );
    });

    test('emits a type two intents share once', () {
      final result = const SwiftGenerator().generateAll(
        intents: [_intent(), _intent()],
      );

      expect('struct FlightSearch'.allMatches(result), hasLength(1));
    });
  });

  test('KotlinGenerator emits a described serializable class', () {
    final result = KotlinGenerator().generateAll(
      packageName: 'com.example',
      intents: [_intent()],
    );

    expect(
      result,
      contains('import androidx.appfunctions.AppFunctionSerializable\n'),
    );
    expect(
      result,
      contains(
        ' * @param cabin The cabin class (one of: economy, business)\n'
        ' */\n'
        '@AppFunctionSerializable(isDescribedByKDoc = true)\n'
        'data class FlightSearch(\n'
        '    val origin: String,\n'
        '    val destination: String? = null,\n'
        '    val date: String? = null,\n'
        '    val cabin: String\n'
        ')',
      ),
    );
    expect(result, contains('search: FlightSearch\n'));
    expect(
      result,
      contains(
        'params["search"] = mapOf("origin" to search.origin, '
        '"destination" to search.destination, "date" to search.date, '
        '"cabin" to search.cabin)',
      ),
    );
  });

  test('ManifestGenerator describes it as an object', () {
    final manifest = ManifestGenerator().generate(intents: [_intent()]);

    expect(manifest, contains('"description": "The cabin class"'));
    expect(manifest, contains('"business"'));
    expect(manifest, contains('"format": "date-time"'));
    expect(
      manifest.replaceAll(RegExp(r'\s+'), ''),
      contains('"required":["origin","cabin"],"additionalProperties":false'),
    );
  });
}
