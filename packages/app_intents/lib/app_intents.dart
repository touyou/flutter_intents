/// Flutter plugin for iOS App Intents integration.
///
/// This plugin enables Flutter apps to integrate with iOS App Intents,
/// allowing them to be controlled via Siri and Shortcuts.
library;

export 'src/models/models.dart';
export 'src/widgets/onscreen_entity_region.dart';
export 'app_intents_platform_interface.dart' show AppIntentsPlatform;
export 'app_intents_method_channel.dart'
    show
        IntentHandler,
        EntityQueryHandler,
        SuggestedEntitiesHandler,
        ValueQueryHandler,
        valueImportQuerySuffix;

import 'app_intents_method_channel.dart' show valueImportQuerySuffix;
import 'app_intents_platform_interface.dart';
import 'src/models/models.dart';

/// Main class for interacting with iOS App Intents from Flutter.
///
/// This class provides methods to:
/// - Register handlers for intent execution
/// - Register handlers for entity queries
/// - Listen to intent execution events
///
/// Example usage:
/// ```dart
/// final appIntents = AppIntents();
///
/// // Register an intent handler
/// appIntents.registerIntentHandler(
///   'com.example.AddTaskIntent',
///   (params) async {
///     final title = params['title'] as String;
///     // Add the task...
///     return {'taskId': 'new-task-id'};
///   },
/// );
///
/// // Register an entity query handler
/// appIntents.registerEntityQueryHandler(
///   'TaskEntity',
///   (identifiers) async {
///     return identifiers.map((id) => {
///       'id': id,
///       'title': 'Task $id',
///     }).toList();
///   },
/// );
///
/// // Listen to intent executions
/// appIntents.onIntentExecution.listen((request) {
///   print('Intent ${request.identifier} executed');
/// });
/// ```
class AppIntents {
  /// Returns the current platform version.
  Future<String?> getPlatformVersion() {
    return AppIntentsPlatform.instance.getPlatformVersion();
  }

  /// Registers a handler for the specified intent.
  ///
  /// When an intent with the given [identifier] is executed from iOS
  /// (via Siri or Shortcuts), the [handler] will be called with the
  /// intent's parameters.
  ///
  /// The [handler] should return a map containing the result of the
  /// intent execution, which will be passed back to iOS.
  ///
  /// Example:
  /// ```dart
  /// appIntents.registerIntentHandler(
  ///   'com.example.AddTaskIntent',
  ///   (params) async {
  ///     final title = params['title'] as String;
  ///     // Add the task...
  ///     return {'taskId': 'new-task-id'};
  ///   },
  /// );
  /// ```
  void registerIntentHandler(
    String identifier,
    Future<Map<String, dynamic>> Function(Map<String, dynamic> params) handler,
  ) {
    AppIntentsPlatform.instance.registerIntentHandler(identifier, handler);
  }

  /// Registers a handler for querying entities by their identifiers.
  ///
  /// When iOS needs to resolve entity references (e.g., when a user
  /// selects a specific item in Shortcuts), this handler will be called
  /// with the list of entity identifiers to look up.
  ///
  /// The [handler] should return a list of entity maps, each containing
  /// at minimum an 'id' field and any display properties needed by iOS.
  ///
  /// Example:
  /// ```dart
  /// appIntents.registerEntityQueryHandler(
  ///   'TaskEntity',
  ///   (identifiers) async {
  ///     final tasks = await database.getTasksByIds(identifiers);
  ///     return tasks.map((t) => {
  ///       'id': t.id,
  ///       'title': t.title,
  ///       'displayRepresentation': t.title,
  ///     }).toList();
  ///   },
  /// );
  /// ```
  void registerEntityQueryHandler(
    String entityIdentifier,
    Future<List<Map<String, dynamic>>> Function(List<String> identifiers)
    handler,
  ) {
    AppIntentsPlatform.instance.registerEntityQueryHandler(
      entityIdentifier,
      handler,
    );
  }

  /// Registers a handler for providing suggested/default entities.
  ///
  /// When iOS displays a picker for the entity type, this handler will
  /// be called to provide a list of suggested entities that the user
  /// can choose from.
  ///
  /// The [handler] should return a list of entity maps representing
  /// commonly used or recently accessed items.
  ///
  /// Example:
  /// ```dart
  /// appIntents.registerSuggestedEntitiesHandler(
  ///   'TaskEntity',
  ///   () async {
  ///     final recentTasks = await database.getRecentTasks(limit: 10);
  ///     return recentTasks.map((t) => {
  ///       'id': t.id,
  ///       'title': t.title,
  ///       'displayRepresentation': t.title,
  ///     }).toList();
  ///   },
  /// );
  /// ```
  void registerSuggestedEntitiesHandler(
    String entityIdentifier,
    Future<List<Map<String, dynamic>>> Function() handler,
  ) {
    AppIntentsPlatform.instance.registerSuggestedEntitiesHandler(
      entityIdentifier,
      handler,
    );
  }

  /// Registers a handler for an `IntentValueQuery` (#51).
  ///
  /// The [handler] receives the system's serializable search input (e.g.
  /// `{'query': 'text'}`) and returns matching entities as maps. Used for
  /// content that is hard to index ahead of time (large, server-side, or
  /// fast-changing). See `docs/adr/0001-intent-value-query-bridge.md`.
  ///
  /// Example:
  /// ```dart
  /// appIntents.registerValueQueryHandler(
  ///   'com.example.app.ProductEntity',
  ///   (input) async {
  ///     final products = await catalog.search(input['query'] as String? ?? '');
  ///     return products.map((p) => p.toJson()).toList();
  ///   },
  /// );
  /// ```
  void registerValueQueryHandler(
    String entityIdentifier,
    Future<List<Map<String, dynamic>>> Function(Map<String, dynamic> input)
    handler,
  ) {
    AppIntentsPlatform.instance.registerValueQueryHandler(
      entityIdentifier,
      handler,
    );
  }

  /// Registers a handler resolving a system value another app handed over back
  /// into one of your entities (#129).
  ///
  /// Called by the `importing:` half of the generated `ValueRepresentation`
  /// when the entity is declared `@EntitySpec(exportAs: …, importable: true)`.
  /// The handler receives the system value flattened into a map — its `kind`
  /// says which representation arrived:
  ///
  /// - `'person'`: `identifierKind` + `identifier`, `displayName` or
  ///   `nameComponents` (a `PersonName`-shaped map), and optionally
  ///   `handleKind` + `handle`.
  /// - `'place'`: `commonName`, `address`, `latitude`/`longitude` — whichever
  ///   the sender provided.
  ///
  /// Return the matching entity as a map in the same shape your entity query
  /// returns, or `null` when nothing matches — the generated `importing:`
  /// closure then throws, declining the import rather than inventing an
  /// entity. Creating new
  /// content on the fly is a legitimate answer too: return the map of what you
  /// just created.
  ///
  /// Registers under the entity identifier with an `#import` suffix, which is
  /// what the generated Swift asks for. The suffix is **mirrored in
  /// `SwiftGenerator`** — changing it means changing both.
  void registerValueImportHandler(
    String entityIdentifier,
    Future<Map<String, dynamic>?> Function(Map<String, dynamic> value) handler,
  ) {
    registerValueQueryHandler('$entityIdentifier$valueImportQuerySuffix', (
      input,
    ) async {
      final match = await handler(input);
      return match == null ? <Map<String, dynamic>>[] : [match];
    });
  }

  /// Donates contextually relevant entities to the system (#55).
  ///
  /// Tells the system which [entities] are relevant right now for [context]
  /// (e.g. media to suggest during a workout). Each call is a **stateful
  /// overwrite** — pass an empty list to clear the context. [entityIdentifier]
  /// must match an entity declared `@EntitySpec(relevantEntities: true)`.
  ///
  /// iOS-only; a no-op on other platforms. See
  /// `docs/adr/0003-donations-and-discovery.md`.
  Future<void> donateRelevantEntities(
    String entityIdentifier,
    List<Map<String, dynamic>> entities, {
    String? context,
  }) {
    return AppIntentsPlatform.instance.donateRelevantEntities(
      entityIdentifier,
      entities,
      context: context,
    );
  }

  /// Removes previously donated relevant entities (#133).
  ///
  /// Scoped to [context] when one is given, otherwise removed from every
  /// context. Distinct from donating an empty list, which only clears the one
  /// context it names.
  Future<void> removeRelevantEntities(
    String entityIdentifier,
    List<Map<String, dynamic>> entities, {
    String? context,
  }) {
    return AppIntentsPlatform.instance.donateRelevantEntities(
      entityIdentifier,
      entities,
      context: context,
      operation: RelevantEntitiesOperation.remove,
    );
  }

  /// Removes every relevant entity donated for [entityIdentifier] (#133).
  ///
  /// Scoped to [context] when one is given, otherwise every context.
  Future<void> removeAllRelevantEntities(
    String entityIdentifier, {
    String? context,
  }) {
    return AppIntentsPlatform.instance.donateRelevantEntities(
      entityIdentifier,
      const [],
      context: context,
      operation: RelevantEntitiesOperation.removeAll,
    );
  }

  /// Donates the app's relevant widget intents (#55).
  ///
  /// Tells the system which configured widget intents are worth surfacing in
  /// the Smart Stack right now, and in what context. Every call **replaces the
  /// app's entire set** — pass the full list each time, and an empty list to
  /// clear it. That is the shape of the underlying
  /// `RelevantIntentManager.updateRelevantIntents`, not a choice made here.
  ///
  /// Each donation's `configurationIdentifier` must match a
  /// `@WidgetConfigurationSpec(relevantIntents: true)` declaration, and its
  /// `widgetKind` the `kind` of the widget that uses that configuration.
  ///
  /// iOS-only; a no-op on other platforms. Requires the generated
  /// `registerRelevantIntentDonator()` to have run and
  /// `AppIntentsPlugin.relevantIntentDonationForwarder` to be wired — see
  /// `docs/adr/0009-relevant-intents.md`.
  Future<void> donateRelevantIntents(List<RelevantIntentDonation> donations) {
    return AppIntentsPlatform.instance.donateRelevantIntents(donations);
  }

  /// Donates an executed intent so Siri / Apple Intelligence learns that the
  /// user performed this action in your app (#55).
  ///
  /// [identifier] must match an intent declared `@IntentSpec(donatable: true)`;
  /// [params] is the parameter map matching the intent's fields (the same shape
  /// the generated handler receives). Calls `AppIntent.donate()` (stable iOS
  /// 16+) on a reconstructed concrete intent; the iOS-27 donation symbols stay
  /// inside the gated generated closure.
  ///
  /// iOS-only; a no-op on other platforms. See
  /// `docs/adr/0003-donations-and-discovery.md`.
  Future<void> donateIntent(String identifier, Map<String, dynamic> params) {
    return AppIntentsPlatform.instance.donateIntent(identifier, params);
  }

  /// Tells Siri which entity the current screen shows, so it can resolve
  /// "this" (#56). For a screen about one entity: call it when the screen
  /// opens, with the `@EntitySpec` identifier and the entity's id, and
  /// [clearOnscreenEntity] when it closes. For a list, wrap the rows in
  /// [OnscreenEntityRegion] instead.
  ///
  /// iOS 18.2+; a no-op elsewhere. Needs the generated
  /// `registerOnscreenEntities()` in AppDelegate.
  /// See `docs/adr/0004-onscreen-awareness-feasibility.md`.
  Future<void> setOnscreenEntity(
    String entityIdentifier,
    String entityId, {
    String? title,
  }) {
    return AppIntentsPlatform.instance.setOnscreenEntity(
      entityIdentifier,
      entityId,
      title: title,
    );
  }

  /// Clears the onscreen entity association set by [setOnscreenEntity] (#56).
  Future<void> clearOnscreenEntity() {
    return AppIntentsPlatform.instance.clearOnscreenEntity();
  }

  /// Replaces the entities Siri can find by their place on screen (#56).
  ///
  /// [OnscreenEntityRegion] calls this for you. Use one or the other: each call
  /// replaces the whole list. iOS 18.4+, in an app built with Xcode 27 or later;
  /// a no-op elsewhere.
  Future<void> setOnscreenEntities(List<OnscreenEntity> entities) {
    return AppIntentsPlatform.instance.setOnscreenEntities(entities);
  }

  /// Refreshes the parameters of the app's App Shortcuts (#149).
  ///
  /// An App Shortcut phrase that references an entity parameter does not
  /// appear until the system has fetched the entities, and does not change
  /// until it fetches them again. The generated
  /// `AppShortcuts.registerParameterUpdater()` (call it from AppDelegate)
  /// already refreshes once at launch and after every [setCachedValue] /
  /// [clearCachedValue] on an entity cache key. Call this when entities change
  /// some other way — for example when the Dart suggested-entities handler,
  /// not the cache, is the source.
  ///
  /// Throws a `PlatformException` (`SHORTCUT_UPDATER_NOT_CONFIGURED`) on iOS
  /// when the updater was never registered. A no-op on other platforms.
  Future<void> updateAppShortcutParameters() {
    return AppIntentsPlatform.instance.updateAppShortcutParameters();
  }

  /// A stream of intent execution requests from the native platform.
  ///
  /// This stream emits [IntentExecutionRequest] objects whenever iOS
  /// triggers an intent execution. Use this for reactive programming
  /// patterns or when you need to handle intents outside of the
  /// registered handler pattern.
  ///
  /// Requests emitted before the stream has **ever** had a listener are kept
  /// (up to 16) and replayed to the first subscriber (#150). That covers the
  /// cold start, where `processPendingActions()` runs in `main()` but the
  /// listener that navigates is attached from a widget later. Only the first
  /// subscriber gets the replay; after that, events nobody listens to are
  /// dropped as on any broadcast stream.
  ///
  /// Example:
  /// ```dart
  /// appIntents.onIntentExecution.listen((request) {
  ///   print('Intent ${request.identifier} executed with ${request.params}');
  /// });
  /// ```
  Stream<IntentExecutionRequest> get onIntentExecution {
    return AppIntentsPlatform.instance.onIntentExecution;
  }

  /// A stream of cancellations for running long-running intents (#130).
  ///
  /// A handler usually does not need this — inside the handler,
  /// `AppIntentExecution.current` already knows whether its own execution was
  /// cancelled. Use the stream to observe cancellations from elsewhere, e.g. to
  /// tear down work a handler kicked off and left running.
  Stream<IntentCancellation> get onIntentCancellation {
    return AppIntentsPlatform.instance.onIntentCancellation;
  }

  /// A stream of pending action notifications from native App Intents.
  ///
  /// Listen to this stream and call [processPendingActions] on each event
  /// to deliver cached intent actions to registered handlers.
  Stream<String> get pendingActionsStream {
    return AppIntentsPlatform.instance.pendingActionsStream;
  }

  /// Retrieves a cached value from native storage.
  Future<dynamic> getCachedValue(String key) {
    return AppIntentsPlatform.instance.getCachedValue(key);
  }

  /// Sets a cached value in native storage.
  Future<void> setCachedValue(String key, dynamic value) {
    return AppIntentsPlatform.instance.setCachedValue(key, value);
  }

  /// Clears a cached value from native storage.
  Future<void> clearCachedValue(String key) {
    return AppIntentsPlatform.instance.clearCachedValue(key);
  }

  /// Checks for pending intent actions cached by native App Intents.
  ///
  /// Call this after all intent handlers are registered.
  /// Pending actions are delivered via the existing executeIntent mechanism.
  /// Returns `true` if a pending action was found and delivered.
  Future<bool> processPendingActions() {
    return AppIntentsPlatform.instance.processPendingActions();
  }

  /// Configures shared storage for cross-process App Intents communication.
  ///
  /// **iOS only.** On other platforms this is a no-op.
  ///
  /// On iOS, App Intents may run in a separate extension process that does
  /// not share `UserDefaults.standard` with the main app. Without this
  /// configuration, cached data and pending actions may appear to "reset"
  /// because each process has its own isolated UserDefaults.
  ///
  /// Call this **before** any cache or pending action operations.
  ///
  /// Example:
  /// ```dart
  /// final appIntents = AppIntents();
  /// await appIntents.configureStorage(
  ///   appGroupIdentifier: 'group.com.example.app',
  /// );
  /// ```
  ///
  /// On iOS, you must also call `AppIntentsPlugin.configure()` in your
  /// AppDelegate (or wherever generated Swift code runs) with the same
  /// App Group identifier, so that the extension process uses the shared
  /// storage as well.
  Future<void> configureStorage({
    required String appGroupIdentifier,
    String? storageIdentifier,
  }) {
    return AppIntentsPlatform.instance.configureStorage(
      appGroupIdentifier: appGroupIdentifier,
      storageIdentifier: storageIdentifier,
    );
  }
}
