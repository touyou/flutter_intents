/// **Experimental (Siri AI, 27.3 SDK).** Marks a class whose values Siri can
/// fill in from what a person says, without asking the app for a list first.
///
/// Use it as the type of an `@IntentParam` field on a tool
/// (`@IntentSpec(tool: true)`) that needs several values from one request, such
/// as a route and a date. For something the app already stores, use an
/// `@EntitySpec` instead, so Siri looks it up.
///
/// ```dart
/// @GenerableEntitySpec(
///   title: 'Flight Search',
///   displayTemplate: '{origin} to {destination}',
/// )
/// class FlightSearch {
///   @EntityProperty(
///     title: 'Origin',
///     description: 'IATA code of the departure airport',
///   )
///   final String origin;
///
///   @EntityProperty(
///     title: 'Destination',
///     description: 'IATA code of the arrival airport',
///   )
///   final String destination;
///
///   @EntityProperty(title: 'Date', description: 'The day to depart')
///   final DateTime? date;
///
///   const FlightSearch({
///     required this.origin,
///     required this.destination,
///     this.date,
///   });
/// }
/// ```
///
/// Every `@EntityProperty` needs a `description`, because it is all Siri has to
/// go on. A property is a `String`, `int`, `double`, `bool`, `DateTime`, an
/// `@EnumSpec` enum, another `@GenerableEntitySpec` class, or a `List` of one of
/// them, nullable or not. The unnamed constructor takes each one as a named
/// parameter; the generated code calls it to build the value.
///
/// Generated as `@AppEntity(.generable)` behind the `generable` experimental
/// feature, and as a plain `TransientAppEntity` otherwise. The intent has to use
/// the FlutterBridge (background) mode.
class GenerableEntitySpec {
  /// A human-readable name for the type.
  final String title;

  /// How one value is shown to people, with `{fieldName}` placeholders for
  /// `String`, `int` and `double` properties. Defaults to [title].
  final String? displayTemplate;

  const GenerableEntitySpec({required this.title, this.displayTemplate});
}
