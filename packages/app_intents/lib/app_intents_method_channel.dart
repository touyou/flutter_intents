import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_intents_platform_interface.dart';
import 'src/models/models.dart';

/// Type definition for intent handler functions.
typedef IntentHandler =
    Future<Map<String, dynamic>> Function(Map<String, dynamic> params);

/// Type definition for entity query handler functions.
typedef EntityQueryHandler =
    Future<List<Map<String, dynamic>>> Function(List<String> identifiers);

/// Type definition for suggested entities handler functions.
typedef SuggestedEntitiesHandler =
    Future<List<Map<String, dynamic>>> Function();

/// Type definition for value query handler functions (#51).
///
/// Receives a serializable search [input] (e.g. `{'query': 'text'}`) forwarded
/// from the system's `IntentValueQuery` and returns the matching entities as
/// serialized maps. See `docs/adr/0001-intent-value-query-bridge.md`.
typedef ValueQueryHandler =
    Future<List<Map<String, dynamic>>> Function(Map<String, dynamic> input);

/// Suffix distinguishing an entity-import value query (#129) from the entity's
/// own `IntentValueQuery` (#51), which share the bridge.
///
/// Mirrored by `SwiftGenerator._importQuerySuffix` in the codegen package —
/// the generated `importing:` closure asks for this exact identifier, so the
/// two literals have to move together.
const String valueImportQuerySuffix = '#import';

/// Reserved params key carrying the native execution id (#130, #131).
///
/// The generated `perform()` adds it for intents that open an execution scope
/// (long-running, cancellable, or with a requestable parameter), and the
/// generated Android `AppFunctionsBridge` adds it to every call so its timeout
/// and the caller's cancellation can reach the handler. It is stripped before
/// the handler sees the params, so a generated `…Params.fromMap` never has to
/// know about it.
const String intentExecutionIdKey = '_executionId';

/// An implementation of [AppIntentsPlatform] that uses method channels.
class MethodChannelAppIntents extends AppIntentsPlatform {
  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final MethodChannel methodChannel = const MethodChannel('app_intents');

  /// The event channel for receiving pending action notifications.
  @visibleForTesting
  final EventChannel pendingActionsChannel = const EventChannel(
    'app_intents/pending_actions',
  );

  /// Registered intent handlers, keyed by intent identifier.
  final Map<String, IntentHandler> _intentHandlers = {};

  /// How long an intent waits for its handler to be registered.
  ///
  /// A cold start (an Android AppFunction or an iOS background intent waking
  /// the app) can deliver the call while `main()` is still awaiting setup,
  /// before the handlers are registered.
  Duration handlerRegistrationTimeout = const Duration(seconds: 5);

  final Map<String, Completer<void>> _handlerRegistrations = {};

  /// Registered entity query handlers, keyed by entity identifier.
  final Map<String, EntityQueryHandler> _entityQueryHandlers = {};

  /// Registered suggested entities handlers, keyed by entity identifier.
  final Map<String, SuggestedEntitiesHandler> _suggestedEntitiesHandlers = {};

  /// Registered value query handlers, keyed by entity identifier (#51).
  final Map<String, ValueQueryHandler> _valueQueryHandlers = {};

  /// Executions currently inside a handler, keyed by execution id (#130).
  final Map<String, AppIntentExecution> _activeExecutions = {};

  /// Stream controller for intent cancellations (#130).
  final StreamController<IntentCancellation> _cancellationController =
      StreamController<IntentCancellation>.broadcast();

  /// Stream controller for intent execution events.
  late final StreamController<IntentExecutionRequest>
  _intentExecutionController =
      StreamController<IntentExecutionRequest>.broadcast(
        onListen: _flushUnheardIntentExecutions,
      );

  /// Requests emitted before [onIntentExecution] ever had a listener (#150).
  ///
  /// On a cold start `processPendingActions()` dispatches from `main()`, but
  /// the code that reacts — usually navigation — subscribes from a widget once
  /// a router exists. A broadcast stream drops events nobody hears, and the
  /// native side has already consumed the action, so the first subscriber gets
  /// these replayed instead. `null` once anyone has listened: buffering after
  /// that would replay stale intents to a screen opened minutes later.
  List<IntentExecutionRequest>? _unheardIntentExecutions = [];

  /// How many unheard requests are kept. An app that never listens to
  /// [onIntentExecution] would otherwise grow the buffer forever; the oldest
  /// are dropped first.
  static const int unheardIntentExecutionLimit = 16;

  void _flushUnheardIntentExecutions() {
    final unheard = _unheardIntentExecutions;
    _unheardIntentExecutions = null;
    if (unheard == null) return;
    unheard.forEach(_intentExecutionController.add);
  }

  /// Whether the method call handler has been set up.
  bool _isHandlerSetUp = false;

  /// Constructor that sets up the method call handler.
  MethodChannelAppIntents() {
    _setupMethodCallHandler();
  }

  /// Sets up the method call handler for incoming calls from iOS.
  void _setupMethodCallHandler() {
    if (_isHandlerSetUp) return;
    _isHandlerSetUp = true;

    methodChannel.setMethodCallHandler(_handleMethodCall);
  }

  /// Makes this instance the `app_intents` channel's receiver again.
  ///
  /// Each instance takes the channel over when constructed, so after a newer
  /// one (such as the one `AppIntentsHarness` installs) is done, the older one
  /// receives nothing until this is called.
  void attachMethodCallHandler() =>
      methodChannel.setMethodCallHandler(_handleMethodCall);

  /// Handles incoming method calls from the native platform.
  ///
  /// An [AppIntentError] escaping a handler is re-thrown as a
  /// [PlatformException] with the same code, message and details. Flutter
  /// encodes any other exception under the fixed code `error`, which would hide
  /// the code from the native side: on Android the generated bridge maps it to
  /// an `androidx.appfunctions` exception, and iOS reports it in the error
  /// description.
  Future<dynamic> _handleMethodCall(MethodCall call) async {
    try {
      return await _dispatchMethodCall(call);
    } on AppIntentError catch (e) {
      throw PlatformException(
        code: e.code,
        message: e.message,
        details: _encodableDetails(e),
      );
    }
  }

  /// [e]'s details when the channel codec can carry them, otherwise null.
  ///
  /// The envelope is encoded after this handler has returned; a value the
  /// codec rejects (a `DateTime`, an arbitrary object) would fail there and
  /// reach the native side as an empty reply, losing the code along with the
  /// details. Dropping the details keeps the code.
  Object? _encodableDetails(AppIntentError e) {
    final details = e.details;
    if (details == null) return null;
    try {
      methodChannel.codec.encodeErrorEnvelope(
        code: e.code,
        message: e.message,
        details: details,
      );
      return details;
    } catch (_) {
      return null;
    }
  }

  Future<dynamic> _dispatchMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'executeIntent':
        return _onExecuteIntent(call.arguments as Map<Object?, Object?>);
      case 'queryEntities':
        return _onQueryEntities(call.arguments as Map<Object?, Object?>);
      case 'getSuggestedEntities':
        return _onGetSuggestedEntities(call.arguments as Map<Object?, Object?>);
      case 'queryValues':
        return _onQueryValues(call.arguments as Map<Object?, Object?>);
      case 'intentCancelled':
        return _onIntentCancelled(call.arguments as Map<Object?, Object?>);
      default:
        throw PlatformException(
          code: 'UNIMPLEMENTED',
          message: 'Method ${call.method} is not implemented',
        );
    }
  }

  /// Handles intent execution requests from iOS.
  Future<Map<String, dynamic>> _onExecuteIntent(
    Map<Object?, Object?> arguments,
  ) async {
    final identifier = arguments['identifier'] as String?;
    if (identifier == null) {
      throw PlatformException(
        code: 'INVALID_ARGS',
        message: 'identifier is required',
      );
    }
    final params = _convertToStringDynamicMap(arguments['params']);
    return _emitAndExecute(identifier, params);
  }

  /// Emits an intent execution event and dispatches to the registered handler.
  Future<Map<String, dynamic>> _emitAndExecute(
    String identifier,
    Map<String, dynamic> params,
  ) {
    // Listeners see the intent's own parameters, not the reserved execution
    // id (#130); the handler path strips it again on its own.
    final request = IntentExecutionRequest(
      identifier: identifier,
      params: _withoutExecutionId(params),
    );
    final unheard = _unheardIntentExecutions;
    if (unheard != null && !_intentExecutionController.hasListener) {
      unheard.add(request);
      if (unheard.length > unheardIntentExecutionLimit) unheard.removeAt(0);
    } else {
      _intentExecutionController.add(request);
    }
    return handleIntentExecution(identifier, params);
  }

  /// Handles entity query requests from iOS.
  Future<List<Map<String, dynamic>>> _onQueryEntities(
    Map<Object?, Object?> arguments,
  ) async {
    final entityIdentifier = arguments['entityIdentifier'] as String?;
    if (entityIdentifier == null) {
      throw PlatformException(
        code: 'INVALID_ARGS',
        message: 'entityIdentifier is required',
      );
    }
    final identifiers =
        (arguments['identifiers'] as List?)?.whereType<String>().toList() ??
        <String>[];

    return handleEntityQuery(entityIdentifier, identifiers);
  }

  /// Handles suggested entities requests from iOS.
  Future<List<Map<String, dynamic>>> _onGetSuggestedEntities(
    Map<Object?, Object?> arguments,
  ) async {
    final entityIdentifier = arguments['entityIdentifier'] as String?;
    if (entityIdentifier == null) {
      throw PlatformException(
        code: 'INVALID_ARGS',
        message: 'entityIdentifier is required',
      );
    }

    return handleSuggestedEntitiesQuery(entityIdentifier);
  }

  /// Handles value query requests from iOS (#51).
  Future<List<Map<String, dynamic>>> _onQueryValues(
    Map<Object?, Object?> arguments,
  ) async {
    final entityIdentifier = arguments['entityIdentifier'] as String?;
    if (entityIdentifier == null) {
      throw PlatformException(
        code: 'INVALID_ARGS',
        message: 'entityIdentifier is required',
      );
    }
    final input = _convertToStringDynamicMap(arguments['input']);

    return handleValueQuery(entityIdentifier, input);
  }

  /// Handles a cancellation notice from iOS (#130).
  ///
  /// Routes it to the execution the handler is running inside — so a handler
  /// can poll `AppIntentExecution.current.isCancelled` — and re-emits it on
  /// [onIntentCancellation] for code that tracks executions from the outside.
  Future<void> _onIntentCancelled(Map<Object?, Object?> arguments) async {
    final executionId = arguments['executionId'] as String?;
    if (executionId == null) return;
    final notice = IntentCancellation(
      executionId: executionId,
      reason: arguments['reason'] as String? ?? 'unknown',
    );
    _activeExecutions[executionId]?.markCancelled(notice);
    _cancellationController.add(notice);
  }

  /// Converts a dynamic map to `Map<String, dynamic>`.
  Map<String, dynamic> _convertToStringDynamicMap(Object? value) {
    if (value == null) return {};
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((key, value) => MapEntry(key.toString(), value));
    }
    return {};
  }

  @override
  Future<String?> getPlatformVersion() async {
    final version = await methodChannel.invokeMethod<String>(
      'getPlatformVersion',
    );
    return version;
  }

  @override
  void registerIntentHandler(String identifier, IntentHandler handler) {
    _intentHandlers[identifier] = handler;
    _handlerRegistrations.remove(identifier)?.complete();
  }

  @override
  void registerEntityQueryHandler(
    String entityIdentifier,
    EntityQueryHandler handler,
  ) {
    _entityQueryHandlers[entityIdentifier] = handler;
  }

  @override
  void registerSuggestedEntitiesHandler(
    String entityIdentifier,
    SuggestedEntitiesHandler handler,
  ) {
    _suggestedEntitiesHandlers[entityIdentifier] = handler;
  }

  @override
  void registerValueQueryHandler(
    String entityIdentifier,
    ValueQueryHandler handler,
  ) {
    _valueQueryHandlers[entityIdentifier] = handler;
  }

  /// Identifiers of the intents with a registered handler.
  ///
  /// Read by `package:app_intents/testing.dart` to list what a native caller
  /// could reach.
  Set<String> get registeredIntentIdentifiers =>
      Set.unmodifiable(_intentHandlers.keys);

  /// Entity identifiers with a registered entity query handler.
  Set<String> get registeredEntityQueryIdentifiers =>
      Set.unmodifiable(_entityQueryHandlers.keys);

  /// Entity identifiers with a registered suggested entities handler.
  Set<String> get registeredSuggestedEntitiesIdentifiers =>
      Set.unmodifiable(_suggestedEntitiesHandlers.keys);

  /// Entity identifiers with a registered value query handler (#51).
  Set<String> get registeredValueQueryIdentifiers =>
      Set.unmodifiable(_valueQueryHandlers.keys);

  @override
  Stream<IntentExecutionRequest> get onIntentExecution =>
      _intentExecutionController.stream;

  @override
  Stream<IntentCancellation> get onIntentCancellation =>
      _cancellationController.stream;

  @override
  Future<void> reportIntentProgress(
    String executionId,
    int completed,
    int total,
  ) async {
    try {
      await methodChannel.invokeMethod('reportIntentProgress', {
        'executionId': executionId,
        'completed': completed,
        'total': total,
      });
    } on MissingPluginException {
      // No-op on platforms that don't implement this (e.g., Android).
      // LongRunningIntent progress is iOS-specific.
    }
  }

  @override
  Future<Object?> requestIntentValue(String executionId, String parameter) {
    // Deliberately NOT swallowing MissingPluginException the way the
    // fire-and-forget calls do: a value request has a return value the handler
    // is about to use, so failing quietly would hand it a null the user never
    // chose. Android answers null itself: AppFunctions has no prompt to show,
    // and the generated bridge opens an execution scope for every call.
    return methodChannel.invokeMethod<Object?>('requestIntentValue', {
      'executionId': executionId,
      'parameter': parameter,
    });
  }

  @override
  Future<void> donateRelevantEntities(
    String entityIdentifier,
    List<Map<String, dynamic>> entities, {
    String? context,
    RelevantEntitiesOperation operation = RelevantEntitiesOperation.update,
  }) async {
    try {
      await methodChannel.invokeMethod('donateRelevantEntities', {
        'entityIdentifier': entityIdentifier,
        'entities': entities,
        'context': ?context,
        'operation': operation.wireName,
      });
    } on MissingPluginException {
      // No-op on platforms that don't implement this (e.g., Android).
      // RelevantEntities donation is iOS-specific.
    }
  }

  @override
  Future<void> donateRelevantIntents(
    List<RelevantIntentDonation> donations,
  ) async {
    try {
      await methodChannel.invokeMethod('donateRelevantIntents', {
        'donations': [for (final d in donations) d.toMap()],
      });
    } on MissingPluginException {
      // No-op on platforms that don't implement this (e.g., Android).
      // RelevantIntent donation is iOS-specific.
    }
  }

  @override
  Future<void> donateIntent(
    String identifier,
    Map<String, dynamic> params,
  ) async {
    try {
      await methodChannel.invokeMethod('donateIntent', {
        'identifier': identifier,
        'params': params,
      });
    } on MissingPluginException {
      // No-op on platforms that don't implement this (e.g., Android).
      // Intent donation is iOS-specific.
    }
  }

  @override
  Future<void> setOnscreenEntity(
    String entityIdentifier,
    String entityId, {
    String? title,
  }) async {
    try {
      await methodChannel.invokeMethod('setOnscreenEntity', {
        'entityIdentifier': entityIdentifier,
        'entityId': entityId,
        'title': ?title,
      });
    } on MissingPluginException {
      // No-op on platforms that don't implement this (e.g., Android).
      // Onscreen awareness is iOS-specific.
    }
  }

  @override
  Future<void> clearOnscreenEntity() async {
    try {
      await methodChannel.invokeMethod('clearOnscreenEntity');
    } on MissingPluginException {
      // No-op on platforms that don't implement this (e.g., Android).
    }
  }

  @override
  Future<void> setOnscreenEntities(List<OnscreenEntity> entities) async {
    try {
      await methodChannel.invokeMethod('setOnscreenEntities', {
        'entities': [for (final entity in entities) entity.toMap()],
      });
    } on MissingPluginException {
      // Onscreen awareness is iOS-specific.
    }
  }

  @override
  Future<void> updateAppShortcutParameters() async {
    try {
      await methodChannel.invokeMethod('updateAppShortcutParameters');
    } on MissingPluginException {
      // No-op on platforms that don't implement this. App Shortcuts are
      // iOS-specific.
    }
  }

  @override
  Future<dynamic> getCachedValue(String key) {
    return methodChannel.invokeMethod('getCachedValue', {'key': key});
  }

  @override
  Future<void> setCachedValue(String key, dynamic value) {
    return methodChannel.invokeMethod('setCachedValue', {
      'key': key,
      'value': value,
    });
  }

  @override
  Future<void> clearCachedValue(String key) {
    return methodChannel.invokeMethod('clearCachedValue', {'key': key});
  }

  @override
  Future<void> configureStorage({
    required String appGroupIdentifier,
    String? storageIdentifier,
  }) async {
    try {
      await methodChannel.invokeMethod('configureStorage', {
        'appGroupIdentifier': appGroupIdentifier,
        'storageIdentifier': ?storageIdentifier,
      });
    } on MissingPluginException {
      // No-op on platforms that don't implement this (e.g., Android).
      // Cross-process storage configuration is iOS-specific.
    }
  }

  Stream<String>? _pendingActionsStreamCache;

  @override
  Stream<String> get pendingActionsStream =>
      _pendingActionsStreamCache ??= pendingActionsChannel
          .receiveBroadcastStream()
          .map((item) => item.toString());

  @override
  Future<bool> processPendingActions() async {
    var processed = false;
    while (true) {
      final result = await methodChannel.invokeMethod<Map>(
        'processPendingActions',
      );
      if (result == null) break;

      final identifier = result['identifier'] as String?;
      if (identifier == null) break;

      final params = _convertToStringDynamicMap(result['params']);
      await _emitAndExecute(identifier, params);
      processed = true;
    }
    return processed;
  }

  Future<IntentHandler?> _awaitIntentHandler(String identifier) async {
    final registration = _handlerRegistrations.putIfAbsent(
      identifier,
      Completer<void>.new,
    );
    try {
      await registration.future.timeout(handlerRegistrationTimeout);
    } on TimeoutException {
      _handlerRegistrations.remove(identifier);
    }
    return _intentHandlers[identifier];
  }

  /// Executes the registered handler for the given intent.
  ///
  /// This method is called internally when an intent execution request
  /// is received from iOS, and can also be called directly for testing.
  ///
  /// Throws [AppIntentError] if no handler is registered for the identifier.
  Future<Map<String, dynamic>> handleIntentExecution(
    String identifier,
    Map<String, dynamic> params,
  ) async {
    final handler =
        _intentHandlers[identifier] ?? await _awaitIntentHandler(identifier);
    if (handler == null) {
      throw AppIntentError.fromCode(
        AppIntentErrorCode.handlerNotFound,
        message: 'No handler registered for intent: $identifier',
        details: {'identifier': identifier},
      );
    }

    // An intent that opened a native execution scope (#130/#131) carries its
    // id in the params. The handler reaches it through
    // `AppIntentExecution.current` rather than an argument, so the context is
    // installed in a Zone around the call — the generated handler signature is
    // the intent's own parameters and must stay that way.
    final executionId = params[intentExecutionIdKey] as String?;
    final handlerParams = _withoutExecutionId(params);

    try {
      if (executionId == null) return await handler(handlerParams);
      final execution = AppIntentExecution(
        executionId: executionId,
        reportUnits: (completed, total) =>
            reportIntentProgress(executionId, completed, total),
        requestParameterValue: (parameter) =>
            requestIntentValue(executionId, parameter),
      );
      _activeExecutions[executionId] = execution;
      try {
        return await runZoned(
          () => handler(handlerParams),
          zoneValues: {AppIntentExecution.zoneKey: execution},
        );
      } finally {
        _activeExecutions.remove(executionId);
      }
    } catch (e) {
      if (e is AppIntentError) rethrow;
      debugPrint('Intent execution error for $identifier: $e');
      throw AppIntentError(
        code: 'execution_error',
        message: 'An error occurred while executing the intent.',
        details: {'identifier': identifier},
      );
    }
  }

  /// [params] without the reserved [intentExecutionIdKey], or [params] itself
  /// when it carries none.
  static Map<String, dynamic> _withoutExecutionId(Map<String, dynamic> params) {
    if (!params.containsKey(intentExecutionIdKey)) return params;
    return Map<String, dynamic>.of(params)..remove(intentExecutionIdKey);
  }

  /// Queries entities using the registered handler.
  ///
  /// This method is called internally when an entity query request
  /// is received from iOS, and can also be called directly for testing.
  ///
  /// Throws [AppIntentError] if no handler is registered for the entity type.
  Future<List<Map<String, dynamic>>> handleEntityQuery(
    String entityIdentifier,
    List<String> identifiers,
  ) async {
    final handler = _entityQueryHandlers[entityIdentifier];
    if (handler == null) {
      return <Map<String, dynamic>>[];
    }

    try {
      return await handler(identifiers);
    } catch (e) {
      if (e is AppIntentError) rethrow;
      debugPrint('Entity query error for $entityIdentifier: $e');
      throw AppIntentError(
        code: 'query_error',
        message: 'An error occurred while querying entities.',
        details: {'entityIdentifier': entityIdentifier},
      );
    }
  }

  /// Gets suggested entities using the registered handler.
  ///
  /// This method is called internally when a suggested entities request
  /// is received from iOS, and can also be called directly for testing.
  ///
  /// Throws [AppIntentError] if no handler is registered for the entity type.
  Future<List<Map<String, dynamic>>> handleSuggestedEntitiesQuery(
    String entityIdentifier,
  ) async {
    final handler = _suggestedEntitiesHandlers[entityIdentifier];
    if (handler == null) {
      return <Map<String, dynamic>>[];
    }

    try {
      return await handler();
    } catch (e) {
      if (e is AppIntentError) rethrow;
      debugPrint('Suggested entities error for $entityIdentifier: $e');
      throw AppIntentError(
        code: 'query_error',
        message: 'An error occurred while getting suggested entities.',
        details: {'entityIdentifier': entityIdentifier},
      );
    }
  }

  /// Runs the registered value query handler for the given entity type (#51).
  ///
  /// Called internally when an `IntentValueQuery` request arrives from iOS, and
  /// can also be called directly for testing. Returns an empty list when no
  /// handler is registered (the entity simply has no value query).
  Future<List<Map<String, dynamic>>> handleValueQuery(
    String entityIdentifier,
    Map<String, dynamic> input,
  ) async {
    final handler = _valueQueryHandlers[entityIdentifier];
    if (handler == null) {
      return <Map<String, dynamic>>[];
    }

    try {
      return await handler(input);
    } catch (e) {
      if (e is AppIntentError) rethrow;
      debugPrint('Value query error for $entityIdentifier: $e');
      throw AppIntentError(
        code: 'query_error',
        message: 'An error occurred while running the value query.',
        details: {'entityIdentifier': entityIdentifier},
      );
    }
  }

  /// Disposes the stream controller.
  ///
  /// Call this method when the plugin is no longer needed to free resources.
  void dispose() {
    _intentExecutionController.close();
    _cancellationController.close();
  }
}
