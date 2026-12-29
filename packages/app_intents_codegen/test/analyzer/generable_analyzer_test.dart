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
      for (final type in ['List<String>', 'Duration', 'Plain']) {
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
    Future<Object?> analyzeIntent(String extra) async {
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
          late final FlightSearch search;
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
