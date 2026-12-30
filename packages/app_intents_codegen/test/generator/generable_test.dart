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

const _passenger = GenerableInfo(
  className: 'Passenger',
  title: 'Passenger',
  properties: [
    GenerablePropertyInfo(
      fieldName: 'name',
      dartType: 'String',
      title: 'Name',
      description: 'As written on the ticket',
    ),
  ],
);
const _trip = GenerableInfo(
  className: 'Trip',
  title: 'Trip',
  properties: [
    GenerablePropertyInfo(
      fieldName: 'outbound',
      dartType: 'FlightSearch',
      title: 'Outbound',
      description: 'The first flight',
      generable: _search,
    ),
    GenerablePropertyInfo(
      fieldName: 'inbound',
      dartType: 'FlightSearch?',
      title: 'Inbound',
      description: 'The flight back',
      generable: _search,
    ),
    GenerablePropertyInfo(
      fieldName: 'passengers',
      dartType: 'List<Passenger>',
      title: 'Passengers',
      description: 'Everyone who flies',
      generable: _passenger,
    ),
    GenerablePropertyInfo(
      fieldName: 'cabins',
      dartType: 'List<Cabin>?',
      title: 'Cabins',
      description: 'The acceptable classes',
      enumCases: ['economy', 'business'],
    ),
    GenerablePropertyInfo(
      fieldName: 'dates',
      dartType: 'List<DateTime>',
      title: 'Dates',
      description: 'The acceptable days',
    ),
    GenerablePropertyInfo(
      fieldName: 'stops',
      dartType: 'List<String>',
      title: 'Stops',
      description: 'IATA codes on the way',
    ),
    GenerablePropertyInfo(
      fieldName: 'ages',
      dartType: 'List<int>?',
      title: 'Ages',
      description: 'The ages of the children',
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
          '        var dartValues: [String: any Sendable] = [\n'
          '            "origin": origin,\n'
          '            "cabin": cabin.rawValue,\n'
          '        ]\n'
          '        if let destination {\n'
          '            dartValues["destination"] = destination\n'
          '        }\n'
          '        if let date {\n'
          '            dartValues["date"] = '
          'ISO8601DateFormatter().string(from: date)\n'
          '        }\n'
          '        return dartValues\n',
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
        contains('var dartValues: [String: any Sendable] = [:]\n'),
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

  group('SwiftGenerator with lists and nested generable entities', () {
    final result = _swift(_on, intent: _intent(generable: _trip));

    test('emits each type once, all behind the same gate', () {
      for (final name in ['Trip', 'FlightSearch', 'Passenger']) {
        expect(
          '@AppEntity(.generable)\nstruct $name: TransientAppEntity {'
              .allMatches(result),
          hasLength(1),
          reason: name,
        );
      }
    });

    test('stores Swift arrays and the nested types', () {
      for (final line in [
        'var outbound: FlightSearch\n',
        'var inbound: FlightSearch?\n',
        'var passengers: [Passenger]\n',
        'var cabins: [Cabin]?\n',
        'var dates: [Date]\n',
        'var stops: [String]\n',
        'var ages: [Int]?\n',
      ]) {
        expect(result, contains(line));
      }
    });

    test('passes Dart plain lists and maps', () {
      for (final line in [
        '"outbound": outbound._dartValues,',
        '"passengers": passengers.map { \$0._dartValues },',
        '"dates": dates.map { ISO8601DateFormatter().string(from: \$0) },',
        '"stops": stops,',
        'dartValues["inbound"] = inbound._dartValues',
        'dartValues["cabins"] = cabins.map { \$0.rawValue }',
        'dartValues["ages"] = ages\n',
      ]) {
        expect(result, contains(line));
      }
    });

    test('follows an enum that a nested class stores', () {
      const cabin = EnumInfo(
        className: 'Cabin',
        identifier: 'com.example.cabin',
        title: 'Cabin',
        schema: 'video.quality',
        cases: [EnumCaseInfo(name: 'economy', displayTitle: 'Economy')],
      );
      const nested = GenerableInfo(
        className: 'Wrapper',
        title: 'Wrapper',
        properties: [
          GenerablePropertyInfo(
            fieldName: 'search',
            dartType: 'FlightSearch',
            title: 'Search',
            description: 'The flight',
            generable: _search,
          ),
        ],
      );

      expect(
        _swift(
          _all,
          intent: _intent(generable: nested),
          enums: const [cabin],
        ),
        contains(
          '$_gate && !os(macOS) && !os(watchOS) && !os(tvOS)\n'
          '@available(iOS 27.3, *)\n'
          '@AppEntity(.generable)\n'
          'struct Wrapper',
        ),
      );
    });
  });

  test('KotlinGenerator emits lists and nested classes', () {
    final result = KotlinGenerator().generateAll(
      packageName: 'com.example',
      intents: [_intent(generable: _trip)],
    );

    for (final line in [
      'data class Passenger(',
      'val outbound: FlightSearch,',
      'val inbound: FlightSearch? = null,',
      'val passengers: List<Passenger>,',
      'val cabins: List<String>? = null,',
      'val dates: List<String>,',
      'val ages: IntArray? = null,',
      '"outbound" to outbound.toDartValues(),',
      '"inbound" to inbound?.toDartValues(),',
      '"passengers" to passengers.map { it.toDartValues() },',
      '"cabins" to cabins,',
      '"ages" to ages?.toList(),',
    ]) {
      expect(result, contains(line));
    }
  });

  test('KotlinGenerator keeps comment markers inside the KDoc', () {
    final result = KotlinGenerator().generateAll(
      packageName: 'com.example',
      intents: [
        _intent(
          generable: const GenerableInfo(
            className: 'Attachment',
            title: 'Attachment',
            properties: [
              GenerablePropertyInfo(
                fieldName: 'type',
                dartType: 'String',
                title: 'Type',
                description: 'MIME type such as image/* or */*',
              ),
            ],
          ),
        ),
      ],
    );

    expect(result, contains('/** MIME type such as image/ * or * / * */'));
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
        '@AppFunctionSerializable(isDescribedByKDoc = true)\n'
        'data class FlightSearch(\n'
        '    /** IATA code, such as "HND" */\n'
        '    val origin: String,\n'
        '    /** IATA code of the arrival airport */\n'
        '    val destination: String? = null,\n'
        '    /** The day to depart */\n'
        '    val date: String? = null,\n'
        '    /** The cabin class (one of: economy, business) */\n'
        '    val cabin: String,\n'
        ')',
      ),
    );
    expect(result, contains('search: FlightSearch\n'));
    expect(result, contains('params["search"] = search.toDartValues()'));
    expect(
      result,
      contains(
        'private fun FlightSearch.toDartValues(): Map<String, Any?> = mapOf(\n'
        '    "origin" to origin,\n'
        '    "destination" to destination,\n'
        '    "date" to date,\n'
        '    "cabin" to cabin,\n'
        ')',
      ),
    );
  });

  test('ManifestGenerator describes lists and nested classes', () {
    final manifest = ManifestGenerator()
        .generate(intents: [_intent(generable: _trip)])
        .replaceAll(RegExp(r'\s+'), '');

    expect(
      manifest,
      contains(
        '"passengers":{"title":"Passengers",'
        '"description":"Everyonewhoflies","type":"array",'
        '"items":{"type":"object","properties":{"name":',
      ),
    );
    expect(
      manifest,
      contains(
        '"ages":{"title":"Ages","description":"Theagesofthechildren",'
        '"anyOf":[{"type":"array","items":{"type":"integer"}},',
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
