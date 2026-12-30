import 'package:app_intents_codegen/src/analyzer/generable_analyzer.dart';
import 'package:app_intents_codegen/src/analyzer/intent_analyzer.dart';
import 'package:app_intents_codegen/src/models/generable_info.dart';
import 'package:source_gen/source_gen.dart';
import 'package:test/test.dart';

import '../test_utils.dart';

Future<GenerableInfo?> _analyze(
  String fields, {
  String annotation = "title: 'Flight Search'",
}) async {
  final library = await resolveSource('''
    import 'package:app_intents_annotations/app_intents_annotations.dart';

    @EnumSpec(identifier: 'com.example.cabin', title: 'Cabin')
    enum Cabin { economy, business }

    enum Plain { a }

    class PlainClass {}

    @GenerableEntitySpec(title: 'Passenger')
    class Passenger {
      @EntityProperty(description: 'As written on the ticket')
      late final String name;
    }

    @GenerableEntitySpec(title: 'Loop')
    class Loop {
      @EntityProperty(description: 'x')
      late final List<Loop>? next;
    }

    @GenerableEntitySpec(title: 'Ping')
    class Ping {
      @EntityProperty(description: 'x')
      late final Pong? pong;
    }

    @GenerableEntitySpec(title: 'Pong')
    class Pong {
      @EntityProperty(description: 'x')
      late final Ping? ping;
    }

    @GenerableEntitySpec($annotation)
    class FlightSearch {
      $fields
    }
  ''');
  return const GenerableAnalyzer().analyze(findClass(library, 'FlightSearch'));
}

Matcher _throwsMessage(String text) => throwsA(
  isA<InvalidGenerationSourceError>().having(
    (e) => e.message,
    'message',
    contains(text),
  ),
);

void main() {
  group('GenerableAnalyzer', () {
    test('reads the title, the template and the described fields', () async {
      final info = await _analyze(
        '''
        @EntityProperty(title: 'Origin', description: 'IATA code')
        late final String origin;
        @EntityProperty(description: 'The day to depart')
        late final DateTime? date;
        @EntityProperty(description: 'The cabin class')
        late final Cabin? cabin;
        late final int ignored;
        ''',
        annotation: "title: 'Flight Search', displayTemplate: 'From {origin}'",
      );

      expect(
        info,
        const GenerableInfo(
          className: 'FlightSearch',
          title: 'Flight Search',
          displayTemplate: 'From {origin}',
          properties: [
            GenerablePropertyInfo(
              fieldName: 'origin',
              dartType: 'String',
              title: 'Origin',
              description: 'IATA code',
            ),
            GenerablePropertyInfo(
              fieldName: 'date',
              dartType: 'DateTime?',
              title: 'date',
              description: 'The day to depart',
            ),
            GenerablePropertyInfo(
              fieldName: 'cabin',
              dartType: 'Cabin?',
              title: 'cabin',
              description: 'The cabin class',
              enumCases: ['economy', 'business'],
            ),
          ],
        ),
      );
    });

    test('rejects a property without a description', () {
      expect(
        _analyze('@EntityProperty() late final String origin;'),
        _throwsMessage('needs a "description"'),
      );
    });

    test('rejects indexingKey', () {
      expect(
        _analyze(
          "@EntityProperty(description: 'x', indexingKey: 'title') "
          'late final String origin;',
        ),
        _throwsMessage('indexingKey'),
      );
    });

    test('reads lists and nested classes', () async {
      final info = await _analyze('''
        @EntityProperty(description: 'IATA codes')
        late final List<String> stops;
        @EntityProperty(description: 'The acceptable classes')
        late final List<Cabin>? cabins;
        @EntityProperty(description: 'Who booked')
        late final Passenger booker;
        @EntityProperty(description: 'Everyone who flies')
        late final List<Passenger> passengers;
      ''');
      final [stops, cabins, booker, passengers] = info!.properties;

      expect(stops.isList, isTrue);
      expect(stops.elementType, 'String');
      expect(cabins.isNullable, isTrue);
      expect(cabins.enumCases, ['economy', 'business']);
      expect(booker.isList, isFalse);
      expect(booker.generable?.className, 'Passenger');
      expect(passengers.elementType, 'Passenger');
      expect(passengers.generable, booker.generable);
      expect(info.withNested.map((g) => g.className), [
        'FlightSearch',
        'Passenger',
        'Passenger',
      ]);
    });

    test('rejects a class nested in itself', () {
      expect(
        _analyze("@EntityProperty(description: 'x') late final Loop v;"),
        _throwsMessage('puts `Loop` inside itself'),
      );
      expect(
        _analyze("@EntityProperty(description: 'x') late final Ping v;"),
        _throwsMessage('inside itself'),
      );
    });

    test('rejects authenticationPolicy', () {
      expect(
        _analyze(
          "@EntityProperty(description: 'x', authenticationPolicy: "
          'IntentAuthentication.requiresAuthentication) '
          'late final String origin;',
        ),
        _throwsMessage('authenticationPolicy'),
      );
    });

    test('rejects a type Siri cannot fill in', () {
      for (final type in [
        'Duration',
        'Plain',
        'PlainClass',
        'List<Duration>',
        'List<String?>',
        'List<List<String>>',
        'Map<String, String>',
      ]) {
        expect(
          _analyze("@EntityProperty(description: 'x') late final $type v;"),
          _throwsMessage('Siri cannot fill in'),
          reason: type,
        );
      }
    });

    test('rejects a class with no described field', () {
      expect(
        _analyze('late final String origin;'),
        _throwsMessage('nothing for Siri to fill in'),
      );
    });

    test('rejects a template value that has no text form', () {
      for (final name in ['date', 'missing']) {
        expect(
          _analyze(
            "@EntityProperty(description: 'x') late final DateTime date;",
            annotation: "title: 'T', displayTemplate: '{$name}'",
          ),
          _throwsMessage('{$name}'),
          reason: name,
        );
      }
    });
  });

  group('IntentAnalyzer with a generable parameter', () {
    Future<Object?> analyzeIntent(
      String extra, {
      String type = 'FlightSearch',
    }) async {
      final library = await resolveSource('''
        import 'package:app_intents_annotations/app_intents_annotations.dart';

        @GenerableEntitySpec(title: 'Flight Search')
        class FlightSearch {
          @EntityProperty(description: 'IATA code')
          late final String origin;
        }

        @IntentSpec(
          identifier: 'com.example.searchFlights',
          title: 'Search Flights',
          $extra
        )
        class SearchFlightsIntent extends IntentSpecBase {
          @IntentParam(title: 'Search')
          late final $type search;
        }
      ''');
      return IntentAnalyzer()
          .analyze(findClass(library, 'SearchFlightsIntent'))!
          .parameters
          .single
          .generableInfo
          ?.className;
    }

    test('resolves the class from the parameter type', () async {
      expect(await analyzeIntent(''), 'FlightSearch');
    });

    test('rejects a list of generable entities', () {
      expect(
        analyzeIntent('', type: 'List<FlightSearch>'),
        _throwsMessage('wrap it in a @GenerableEntitySpec class'),
      );
    });

    test('rejects the modes that cannot carry it', () {
      expect(
        analyzeIntent("urlScheme: 'myapp',"),
        _throwsMessage('"urlScheme"'),
      );
      expect(
        analyzeIntent('supportedModes: IntentMode.foreground,'),
        _throwsMessage('IntentMode.foreground'),
      );
    });
  });
}
