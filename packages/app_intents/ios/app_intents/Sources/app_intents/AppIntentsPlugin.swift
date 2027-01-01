import AppIntents
import Flutter
import UIKit

/// Flutter plugin for iOS App Intents integration.
///
/// This plugin enables Flutter apps to integrate with iOS App Intents,
/// allowing them to be controlled via Siri and Shortcuts.
public class AppIntentsPlugin: NSObject, FlutterPlugin {
    /// The method channel for communicating with Dart.
    private var channel: FlutterMethodChannel?

    /// Reaches the view controller showing Flutter.
    private var registrar: FlutterPluginRegistrar?

    /// Shared instance for accessing from App Intents.
    public static var shared: AppIntentsPlugin?

    /// Event stream for notifying Dart about pending intent actions.
    /// Uses a buffer to hold events until Dart starts listening.
    public static let notifier = PendingActionStreamHandler()

    /// Forwards a Dart `donateRelevantEntities` call to the reverse executor (#55).
    ///
    /// The plugin does not depend on `AppIntentsBridge`, so AppDelegate wires
    /// this closure to `FlutterBridge.shared.donateRelevantEntities`. Mirrors
    /// how the forward executors are wired, but in the opposite direction.
    /// Parameters: `(entityIdentifier, operation, entityDicts, context)`, where
    /// operation is `"update"`, `"remove"` or `"removeAll"` (#133).
    public static var relevantEntitiesDonationForwarder:
        (@Sendable (String, String, [[String: Any]], String?) async throws -> Void)?

    /// Forwards a Dart `donateIntent` call to the reverse executor (#55).
    ///
    /// AppDelegate wires this to `FlutterBridge.shared.donateIntent`. The
    /// generated `register<Intent>Donator()` closure reconstructs the concrete
    /// intent from `params` and calls `intent.donate()` (stable iOS 16+, but
    /// emitted inside the `donation` feature's `#if APP_INTENTS_WWDC26` block
    /// for consistency). Parameters: `(identifier, params)`.
    public static var intentDonationForwarder:
        (@Sendable (String, [String: Any]) async throws -> Void)?

    /// Forwards a Dart `donateRelevantIntents` call to the reverse executor (#55).
    ///
    /// AppDelegate wires this to `FlutterBridge.shared.donateRelevantIntents`.
    /// The whole set is passed in one call because
    /// `RelevantIntentManager.updateRelevantIntents` replaces the app's entire
    /// set — sending them one at a time would leave only the last one.
    public static var relevantIntentDonationForwarder:
        (@Sendable ([[String: Any]]) async throws -> Void)?

    /// Forwards a Dart `reportIntentProgress` call to the bridge (#130).
    ///
    /// AppDelegate wires this to `FlutterBridge.shared.updateProgress`. The
    /// plugin does not depend on AppIntentsBridge, so the hop goes through a
    /// closure exactly like the donation forwarders.
    /// Parameters: `(executionId, completed, total)`.
    public static var intentProgressForwarder:
        (@Sendable (String, Int64, Int64) async throws -> Void)?

    /// Forwards a Dart `requestIntentValue` call to the bridge (#131).
    ///
    /// AppDelegate wires this to `FlutterBridge.shared.requestValue`. The value
    /// comes back from the *running* intent, which suspends in `perform()`
    /// while the system asks the user — so this call can stay outstanding for
    /// as long as that dialog is on screen.
    /// Parameters: `(executionId, parameterName)`.
    public static var intentValueRequestForwarder:
        (@Sendable (String, String) async throws -> Any?)?

    /// Resolves an entity Dart names by strings to the system's identifier (#56).
    ///
    /// `EntityIdentifier(for:identifier:)` needs the concrete entity type, which
    /// only the app target knows. The generated `registerOnscreenEntities()`
    /// sets this. Parameters: `(entityIdentifier, entityId)`.
    public static var onscreenEntityResolver:
        ((String, String) -> EntityIdentifier?)?

    /// The currently-active onscreen user activity (#56).
    private static var currentOnscreenActivity: NSUserActivity?

    /// The view controller holding [currentOnscreenActivity].
    private static weak var onscreenViewController: UIViewController?

    // MARK: - App Shortcut parameters (#149)

    /// Calls the app's `AppShortcuts.updateAppShortcutParameters()`.
    ///
    /// That method is a static on the concrete `AppShortcutsProvider`, which
    /// only exists in the app target, so the plugin holds a closure for it.
    private static var shortcutParameterUpdater: (() -> Void)?

    /// Cache keys whose entities back App Shortcut parameters. A Dart
    /// `setCachedValue` / `clearCachedValue` on one of them refreshes the
    /// parameters once the write has landed.
    private static var shortcutParameterCacheKeys: Set<String> = []

    /// Registers the app's App Shortcut parameter refresh, and runs it once.
    ///
    /// The generated `AppShortcuts.registerParameterUpdater()` calls this, so
    /// AppDelegate only has to call that after `configure(appGroupIdentifier:)`
    /// and the FlutterBridge executors — the immediate refresh may reach the
    /// suggested-entities executor when the cache is empty.
    ///
    /// The immediate call matters: an App Shortcut phrase that references an
    /// entity parameter does not appear until the system has fetched the
    /// entities at least once (WWDC23 10102). After that, the parameters are
    /// refreshed after every Dart write to `entityCacheKeys` — the refresh has
    /// to come after the write, or the system re-reads the stale list — and on
    /// `AppIntents().updateAppShortcutParameters()`.
    public static func registerShortcutParameterUpdater(
        entityCacheKeys: [String],
        _ updater: @escaping () -> Void
    ) {
        shortcutParameterUpdater = updater
        shortcutParameterCacheKeys = Set(entityCacheKeys)
        updater()
    }

    /// Refreshes the App Shortcut parameters. Returns `false` when no updater
    /// has been registered.
    @discardableResult
    static func updateAppShortcutParameters() -> Bool {
        guard let updater = shortcutParameterUpdater else { return false }
        updater()
        return true
    }

    /// Refreshes the App Shortcut parameters if [key] holds their entities.
    private static func refreshShortcutParameters(afterWritingKey key: String) {
        if shortcutParameterCacheKeys.contains(key) {
            updateAppShortcutParameters()
        }
    }

    private static func resolveOnscreenEntity(
        _ entityIdentifier: String, _ entityId: String
    ) -> EntityIdentifier? {
        if onscreenEntityResolver == nil {
            NSLog("app_intents: call registerOnscreenEntities() in AppDelegate, or Siri cannot find the entities on screen.")
        }
        return onscreenEntityResolver?(entityIdentifier, entityId)
    }

    /// Binds the on-screen entity to a current `NSUserActivity` (#56).
    ///
    /// The activity is also set on the Flutter view controller, which is how
    /// UIKit ties it to what is on screen. Must run on the main thread (Flutter
    /// method-channel handlers already do).
    static func setOnscreenEntity(
        entityIdentifier: String,
        entityId: String,
        title: String?,
        in viewController: UIViewController?
    ) {
        let activity = NSUserActivity(activityType: "app_intents.onscreen.\(entityIdentifier)")
        if let title = title {
            activity.title = title
        }
        activity.targetContentIdentifier = entityId
        if #available(iOS 18.2, *) {
            activity.appEntityIdentifier = resolveOnscreenEntity(entityIdentifier, entityId)
        }
        clearOnscreenEntity()
        viewController?.userActivity = activity
        activity.becomeCurrent()
        currentOnscreenActivity = activity
        onscreenViewController = viewController
    }

    /// Clears the current onscreen user activity (#56).
    static func clearOnscreenEntity() {
        currentOnscreenActivity?.resignCurrent()
        if let activity = currentOnscreenActivity, onscreenViewController?.userActivity === activity {
            onscreenViewController?.userActivity = nil
        }
        currentOnscreenActivity = nil
    }

    /// Replaces the entities the system can find inside the Flutter view (#56).
    ///
    /// Flutter draws the whole UI in one view, so there is no view per item to
    /// annotate. UIKit asks this provider where each entity is instead.
    static func setOnscreenEntities(_ entities: [[String: Any]], in view: UIView?) {
        // The SDKs of Xcode 26 lack these types, although they are iOS 18.4.
        #if compiler(>=6.4)
        guard #available(iOS 18.4, *), let view else { return }
        let elements = entities.compactMap { entity -> AppEntityUIElement? in
            guard let entityIdentifier = entity["entityIdentifier"] as? String,
                  let entityId = entity["entityId"] as? String,
                  let bounds = entity["bounds"] as? [Double], bounds.count == 4,
                  let identifier = resolveOnscreenEntity(entityIdentifier, entityId) else {
                return nil
            }
            return AppEntityUIElement(
                identifier: identifier,
                bounds: CGRect(x: bounds[0], y: bounds[1], width: bounds[2], height: bounds[3]),
                state: .init(isSelected: entity["isSelected"] as? Bool ?? false))
        }
        view.appEntityUIElementProvider = elements.isEmpty ? nil : { _, context in
            elements.filter { element in
                context.requests.contains { request in
                    switch request {
                    case .selected: return element.state.isSelected
                    case .visible(let rect): return element.bounds.intersects(rect)
                    @unknown default: return false
                    }
                }
            }
        }
        #endif
    }

    // MARK: - Storage Configuration

    /// The App Group identifier for shared UserDefaults between the main app
    /// and App Intent extension processes (e.g., `WFIsolatedShortcutRunner`).
    ///
    /// **Must be set before any cache/pending action operations.**
    /// Without this, data written by App Intent extensions is invisible to the
    /// main app (and vice versa), causing apparent "data resets."
    ///
    /// Example (in AppDelegate):
    /// ```swift
    /// AppIntentsPlugin.configure(appGroupIdentifier: "group.com.example.app")
    /// ```
    private static var _appGroupIdentifier: String?

    /// A fixed identifier used for cache key prefixes, ensuring consistency
    /// across processes. Defaults to `"app_intents"` if not explicitly set.
    ///
    /// Unlike `Bundle.main.bundleIdentifier`, this value is stable regardless
    /// of whether code runs in the main app or an extension process.
    private static var _storageIdentifier: String?

    /// Configures shared storage for cross-process App Intents communication.
    ///
    /// - Parameters:
    ///   - appGroupIdentifier: The App Group identifier (e.g., `"group.com.example.app"`).
    ///     Required for data to persist correctly when App Intents run in extension processes.
    ///   - storageIdentifier: Optional fixed identifier for cache key prefixes.
    ///     Defaults to the main bundle identifier or `"app_intents"`.
    /// Returns `false` if validation fails (empty string).
    @discardableResult
    public static func configure(
        appGroupIdentifier: String,
        storageIdentifier: String? = nil
    ) -> Bool {
        guard !appGroupIdentifier.isEmpty else {
            NSLog("[AppIntentsPlugin] ERROR: appGroupIdentifier must not be empty.")
            assertionFailure("[AppIntentsPlugin] appGroupIdentifier must not be empty.")
            return false
        }

        // Eagerly validate that the App Group is accessible
        if UserDefaults(suiteName: appGroupIdentifier) == nil {
            NSLog("[AppIntentsPlugin] WARNING: UserDefaults(suiteName: \"%@\") returned nil. " +
                  "Verify the App Group entitlement is added in Xcode Signing & Capabilities " +
                  "and matches this identifier exactly.", appGroupIdentifier)
        }

        _appGroupIdentifier = appGroupIdentifier
        _storageIdentifier = storageIdentifier
        return true
    }

    /// The UserDefaults instance used for all storage operations.
    ///
    /// Returns the App Group suite when configured, falling back to `.standard`.
    /// Using `.standard` without App Group will cause data isolation between
    /// the main app and extension processes.
    static var storage: UserDefaults {
        if let groupId = _appGroupIdentifier {
            if let groupDefaults = UserDefaults(suiteName: groupId) {
                return groupDefaults
            }
            // The developer called configure() but the App Group is invalid.
            NSLog("[AppIntentsPlugin] ERROR: UserDefaults(suiteName: \"%@\") returned nil. " +
                  "Verify the App Group entitlement is added in Xcode Signing & Capabilities " +
                  "and matches this identifier exactly. Falling back to UserDefaults.standard, " +
                  "which will NOT share data across processes.", groupId)
            assertionFailure(
                "[AppIntentsPlugin] Invalid App Group identifier: \(groupId). " +
                "UserDefaults(suiteName:) returned nil."
            )
        } else {
            // Log once when configure() was never called
            struct Once { static var logged = false }
            if !Once.logged {
                Once.logged = true
                NSLog("[AppIntentsPlugin] WARNING: App Group not configured. " +
                      "Call AppIntentsPlugin.configure(appGroupIdentifier:) before " +
                      "using cache or pending action APIs. Without this, data will " +
                      "not be shared between the main app and extension processes.")
            }
        }
        return .standard
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "app_intents", binaryMessenger: registrar.messenger())
        let instance = AppIntentsPlugin()
        instance.channel = channel
        instance.registrar = registrar
        registrar.addMethodCallDelegate(instance, channel: channel)

        let eventChannel = FlutterEventChannel(name: "app_intents/pending_actions", binaryMessenger: registrar.messenger())
        eventChannel.setStreamHandler(notifier)

        shared = instance
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "getPlatformVersion":
            result("iOS " + UIDevice.current.systemVersion)
        case "getCachedValue":
            guard let key = Self.extractKey(from: call, result: result) else { return }
            result(AppIntentsPlugin.getCached(forKey: key))
        case "setCachedValue":
            guard let key = Self.extractKey(from: call, result: result) else { return }
            let value = (call.arguments as? [String: Any])?["value"]
            AppIntentsPlugin.setCached(value, forKey: key)
            Self.refreshShortcutParameters(afterWritingKey: key)
            result(nil)
        case "clearCachedValue":
            guard let key = Self.extractKey(from: call, result: result) else { return }
            AppIntentsPlugin.setCached(nil, forKey: key)
            Self.refreshShortcutParameters(afterWritingKey: key)
            result(nil)
        case "updateAppShortcutParameters":
            // #149: AppDelegate registers the updater through the generated
            // AppShortcuts.registerParameterUpdater(). Without it there is
            // nothing to call, and silently succeeding would hide the missing
            // wiring behind shortcuts that never appear.
            guard Self.updateAppShortcutParameters() else {
                result(FlutterError(
                    code: "SHORTCUT_UPDATER_NOT_CONFIGURED",
                    message: "No App Shortcut parameter updater registered. Call "
                        + "AppShortcuts.registerParameterUpdater() in AppDelegate.",
                    details: nil))
                return
            }
            result(nil)
        case "processPendingActions":
            result(Self.consumePendingAction())
        case "configureStorage":
            guard let args = call.arguments as? [String: Any],
                  let appGroupIdentifier = args["appGroupIdentifier"] as? String else {
                result(FlutterError(code: "INVALID_ARGS", message: "appGroupIdentifier is required", details: nil))
                return
            }
            let storageIdentifier = args["storageIdentifier"] as? String
            let success = AppIntentsPlugin.configure(
                appGroupIdentifier: appGroupIdentifier,
                storageIdentifier: storageIdentifier
            )
            if success {
                result(nil)
            } else {
                result(FlutterError(code: "INVALID_ARGS", message: "appGroupIdentifier must not be empty", details: nil))
            }
        case "donateRelevantEntities":
            // #55: forward to the reverse executor via the donation forwarder
            // wired in AppDelegate. The plugin does not depend on
            // AppIntentsBridge (consistent with the existing closure wiring);
            // AppDelegate connects this forwarder to
            // FlutterBridge.shared.donateRelevantEntities, whose generated
            // donator builds concrete entities and calls
            // RelevantEntities.shared.updateEntities.
            guard let args = call.arguments as? [String: Any],
                  let entityIdentifier = args["entityIdentifier"] as? String else {
                result(FlutterError(code: "INVALID_ARGS", message: "entityIdentifier is required", details: nil))
                return
            }
            let entities = (args["entities"] as? [[String: Any]]) ?? []
            let context = args["context"] as? String
            // #133: absent operation means the original update-only behaviour.
            let operation = args["operation"] as? String ?? "update"
            guard let forwarder = Self.relevantEntitiesDonationForwarder else {
                result(FlutterError(
                    code: "DONATION_NOT_CONFIGURED",
                    message: "RelevantEntities donation forwarder not wired. Set "
                        + "AppIntentsPlugin.relevantEntitiesDonationForwarder in AppDelegate.",
                    details: nil))
                return
            }
            Task {
                do {
                    try await forwarder(entityIdentifier, operation, entities, context)
                    result(nil)
                } catch {
                    result(FlutterError(
                        code: "DONATION_FAILED",
                        message: error.localizedDescription,
                        details: nil))
                }
            }
        case "donateRelevantIntents":
            // #55: same reverse-executor wiring as donateRelevantEntities, but
            // the payload is the app's ENTIRE donation set — the underlying
            // RelevantIntentManager call replaces everything, so an empty list
            // is the documented way to clear previous donations.
            guard let args = call.arguments as? [String: Any] else {
                result(FlutterError(code: "INVALID_ARGS", message: "arguments are required", details: nil))
                return
            }
            let donations = (args["donations"] as? [[String: Any]]) ?? []
            guard let forwarder = Self.relevantIntentDonationForwarder else {
                result(FlutterError(
                    code: "DONATION_NOT_CONFIGURED",
                    message: "RelevantIntent donation forwarder not wired. Set "
                        + "AppIntentsPlugin.relevantIntentDonationForwarder in AppDelegate.",
                    details: nil))
                return
            }
            Task {
                do {
                    try await forwarder(donations)
                    result(nil)
                } catch {
                    result(FlutterError(
                        code: "DONATION_FAILED",
                        message: error.localizedDescription,
                        details: nil))
                }
            }
        case "donateIntent":
            // #55: forward to the reverse executor via the intent donation
            // forwarder wired in AppDelegate. AppDelegate connects this
            // forwarder to FlutterBridge.shared.donateIntent, whose generated
            // donator reconstructs the concrete intent struct from params and
            // calls intent.donate().
            guard let args = call.arguments as? [String: Any],
                  let identifier = args["identifier"] as? String else {
                result(FlutterError(code: "INVALID_ARGS", message: "identifier is required", details: nil))
                return
            }
            let params = (args["params"] as? [String: Any]) ?? [:]
            guard let forwarder = Self.intentDonationForwarder else {
                result(FlutterError(
                    code: "DONATION_NOT_CONFIGURED",
                    message: "Intent donation forwarder not wired. Set "
                        + "AppIntentsPlugin.intentDonationForwarder in AppDelegate.",
                    details: nil))
                return
            }
            Task {
                do {
                    try await forwarder(identifier, params)
                    result(nil)
                } catch {
                    result(FlutterError(
                        code: "DONATION_FAILED",
                        message: error.localizedDescription,
                        details: nil))
                }
            }
        case "setOnscreenEntity":
            guard let args = call.arguments as? [String: Any],
                  let entityIdentifier = args["entityIdentifier"] as? String,
                  let entityId = args["entityId"] as? String else {
                result(FlutterError(code: "INVALID_ARGS", message: "entityIdentifier and entityId are required", details: nil))
                return
            }
            let title = args["title"] as? String
            Self.setOnscreenEntity(
                entityIdentifier: entityIdentifier,
                entityId: entityId,
                title: title,
                in: registrar?.viewController)
            result(nil)
        case "clearOnscreenEntity":
            Self.clearOnscreenEntity()
            result(nil)
        case "setOnscreenEntities":
            guard let args = call.arguments as? [String: Any],
                  let entities = args["entities"] as? [[String: Any]] else {
                result(FlutterError(code: "INVALID_ARGS", message: "entities is required", details: nil))
                return
            }
            Self.setOnscreenEntities(entities, in: registrar?.viewController?.view)
            result(nil)
        case "reportIntentProgress":
            // #130: Dart -> Swift. The generated long-running perform() opened
            // an execution scope and registered a sink writing into its own
            // `progress`; this only routes the numbers to it.
            guard let args = call.arguments as? [String: Any],
                  let executionId = args["executionId"] as? String,
                  let completed = (args["completed"] as? NSNumber)?.int64Value,
                  let total = (args["total"] as? NSNumber)?.int64Value else {
                result(FlutterError(
                    code: "INVALID_ARGS",
                    message: "executionId, completed and total are required",
                    details: nil))
                return
            }
            guard let forwarder = Self.intentProgressForwarder else {
                result(FlutterError(
                    code: "PROGRESS_NOT_CONFIGURED",
                    message: "Intent progress forwarder not wired. Set "
                        + "AppIntentsPlugin.intentProgressForwarder in AppDelegate.",
                    details: nil))
                return
            }
            Task {
                do {
                    try await forwarder(executionId, completed, total)
                    result(nil)
                } catch {
                    result(FlutterError(
                        code: "PROGRESS_FAILED",
                        message: error.localizedDescription,
                        details: nil))
                }
            }
        case "requestIntentValue":
            // #131: Dart -> Swift, and the reply only arrives after the user
            // answers the system prompt. Deliberately has no timeout: the
            // intent's own perform() is suspended on the same call.
            guard let args = call.arguments as? [String: Any],
                  let executionId = args["executionId"] as? String,
                  let parameter = args["parameter"] as? String else {
                result(FlutterError(
                    code: "INVALID_ARGS",
                    message: "executionId and parameter are required",
                    details: nil))
                return
            }
            guard let forwarder = Self.intentValueRequestForwarder else {
                result(FlutterError(
                    code: "VALUE_REQUEST_NOT_CONFIGURED",
                    message: "Intent value-request forwarder not wired. Set "
                        + "AppIntentsPlugin.intentValueRequestForwarder in AppDelegate.",
                    details: nil))
                return
            }
            Task {
                do {
                    let value = try await forwarder(executionId, parameter)
                    result(value)
                } catch {
                    result(FlutterError(
                        code: "VALUE_REQUEST_FAILED",
                        message: error.localizedDescription,
                        details: nil))
                }
            }
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    /// Extracts the "key" argument from a method call, sending an error result if missing.
    /// Returns `nil` when the key is absent (the error result is already sent).
    private static func extractKey(from call: FlutterMethodCall, result: FlutterResult) -> String? {
        guard let args = call.arguments as? [String: Any],
              let key = args["key"] as? String else {
            result(FlutterError(code: "INVALID_ARGS", message: "key is required", details: nil))
            return nil
        }
        return key
    }

    /// Key for the pending actions queue in UserDefaults.
    private static let pendingActionsKey = "app_intents_pending_actions"

    /// Reads and removes the first pending action from the queue, returning it if present.
    private static func consumePendingAction() -> [String: Any]? {
        let defaults = storage
        // Ensure we read the latest cross-process state from disk.
        // While Apple considers synchronize() unnecessary for single-process use,
        // it helps flush pending writes in the App Group cross-process scenario
        // where the extension process writes and the main app reads shortly after.
        defaults.synchronize()
        guard var pending = defaults.array(forKey: pendingActionsKey) as? [Data],
              !pending.isEmpty else {
            return nil
        }
        let data = pending.removeFirst()
        if pending.isEmpty {
            defaults.removeObject(forKey: pendingActionsKey)
        } else {
            defaults.set(pending, forKey: pendingActionsKey)
        }
        defaults.synchronize()

        guard let deserialized = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            NSLog("[AppIntentsPlugin] ERROR: Failed to deserialize pending action (data size: %d bytes). " +
                  "The action has been removed from the queue and is lost.", data.count)
            return nil
        }
        return deserialized
    }

    // MARK: - Caching API

    /// Process-stable prefix for cache keys to avoid namespace collisions.
    ///
    /// Fallback order: `_storageIdentifier` (explicit) → `Bundle.main.bundleIdentifier`
    /// (preserves pre-0.7.6 key format) → `_appGroupIdentifier` → `"app_intents"`.
    ///
    /// Note: `Bundle.main.bundleIdentifier` is preferred over `_appGroupIdentifier`
    /// to maintain backward compatibility with cache keys written before 0.7.6.
    /// In extension processes where `bundleIdentifier` differs, set `storageIdentifier`
    /// explicitly via `configure()` to ensure a consistent prefix.
    ///
    /// - Important: This format (`app_intents.<storageId>.cache.<key>`) is
    ///   public API surface. `AppIntentsEntityCache` in the `AppIntentsBridge`
    ///   Swift package mirrors it so App Extensions (which cannot start a
    ///   Flutter engine) can read the persisted entity cache without hardcoding
    ///   the key. The two modules are intentionally independent — this plugin
    ///   has no dependency on `AppIntentsBridge` — so **changing this format
    ///   requires changing `AppIntentsEntityCache.storageKey(forCacheKey:storageIdentifier:)`
    ///   too**, and is a breaking change for extensions. `EntityCacheTests`
    ///   asserts the literal format on the other side.
    private static var cachePrefix: String {
        let id = _storageIdentifier
            ?? Bundle.main.bundleIdentifier
            ?? _appGroupIdentifier
            ?? "app_intents"
        return "app_intents.\(id).cache."
    }

    /// Caches a value for later retrieval.
    public static func setCached(_ value: Any?, forKey key: String) {
        let defaults = storage
        let prefixedKey = "\(cachePrefix)\(key)"
        if let value {
            defaults.set(value, forKey: prefixedKey)
        } else {
            defaults.removeObject(forKey: prefixedKey)
        }
        // Flush to disk for cross-process visibility (App Group UserDefaults).
        defaults.synchronize()
    }

    /// Retrieves a cached value.
    public static func getCached(forKey key: String) -> Any? {
        let defaults = storage
        // Ensure we read the latest cross-process state from disk.
        defaults.synchronize()
        return defaults.object(forKey: "\(cachePrefix)\(key)")
    }

    /// Stores a pending intent action and notifies Dart via EventChannel.
    ///
    /// Parameters are cached to UserDefaults, then `notifier.push(identifier)`
    /// sends an event to Dart. If Dart isn't listening yet, the event is
    /// buffered and delivered when the stream subscription starts.
    public static func setPendingAction(
        identifier: String,
        params: [String: Any]
    ) {
        let action: [String: Any] = [
            "identifier": identifier,
            "params": params
        ]

        let defaults = storage
        do {
            let data = try JSONSerialization.data(withJSONObject: action)
            var pending = (defaults.array(forKey: pendingActionsKey) as? [Data]) ?? []
            pending.append(data)
            defaults.set(pending, forKey: pendingActionsKey)
            // Flush to disk for cross-process visibility (App Group UserDefaults).
            defaults.synchronize()

            // Only notify Dart if the action was successfully queued.
            // Notifying on failure would cause Dart to poll for a non-existent action.
            notifier.push(identifier)
        } catch {
            NSLog("[AppIntentsPlugin] ERROR: Failed to serialize pending action '%@': %@. " +
                  "The action will NOT be queued.", identifier, error.localizedDescription)
        }
    }

    // MARK: - Flutter Bridge Integration

    /// Executes an intent asynchronously for use with FlutterBridge.
    ///
    /// This method wraps `executeIntent` with async/await support for integration
    /// with FlutterBridge actor.
    ///
    /// - Parameters:
    ///   - identifier: The unique identifier of the intent.
    ///   - params: The parameters to pass to the intent handler.
    /// - Returns: The result from the Dart handler.
    /// - Throws: An error if the intent execution fails.
    @available(iOS 13.0, *)
    @MainActor
    public func executeIntentAsync(
        identifier: String,
        params: [String: Any]
    ) async throws -> Any {
        return try await withCheckedThrowingContinuation { continuation in
            executeIntent(identifier: identifier, params: params) { result in
                switch result {
                case .success(let value):
                    continuation.resume(returning: value)
                case .failure(let error):
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    /// Queries entities asynchronously for use with FlutterBridge.
    ///
    /// - Parameters:
    ///   - entityIdentifier: The type identifier of the entity.
    ///   - identifiers: The list of entity identifiers to query.
    /// - Returns: The list of entities from the Dart handler.
    /// - Throws: An error if the query fails.
    @available(iOS 13.0, *)
    @MainActor
    public func queryEntitiesAsync(
        entityIdentifier: String,
        identifiers: [String]
    ) async throws -> [[String: Any]] {
        return try await withCheckedThrowingContinuation { continuation in
            queryEntities(entityIdentifier: entityIdentifier, identifiers: identifiers) { result in
                switch result {
                case .success(let value):
                    continuation.resume(returning: value)
                case .failure(let error):
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    /// Gets suggested entities asynchronously for use with FlutterBridge.
    ///
    /// - Parameters:
    ///   - entityIdentifier: The type identifier of the entity.
    /// - Returns: The list of suggested entities from the Dart handler.
    /// - Throws: An error if the query fails.
    @available(iOS 13.0, *)
    @MainActor
    public func getSuggestedEntitiesAsync(
        entityIdentifier: String
    ) async throws -> [[String: Any]] {
        return try await withCheckedThrowingContinuation { continuation in
            getSuggestedEntities(entityIdentifier: entityIdentifier) { result in
                switch result {
                case .success(let value):
                    continuation.resume(returning: value)
                case .failure(let error):
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    /// Runs an IntentValueQuery asynchronously for use with FlutterBridge (#51).
    ///
    /// - Parameters:
    ///   - entityIdentifier: The type identifier of the entity to return.
    ///   - input: A serializable search input (e.g. `["query": "text"]`).
    /// - Returns: The list of entities from the Dart value-query handler.
    /// - Throws: An error if the query fails.
    @available(iOS 13.0, *)
    @MainActor
    public func queryValuesAsync(
        entityIdentifier: String,
        input: [String: Any]
    ) async throws -> [[String: Any]] {
        return try await withCheckedThrowingContinuation { continuation in
            queryValues(entityIdentifier: entityIdentifier, input: input) { result in
                switch result {
                case .success(let value):
                    continuation.resume(returning: value)
                case .failure(let error):
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    // MARK: - Cancellation (#130)

    /// Tells Dart that the system cancelled a running intent execution.
    ///
    /// Wired in AppDelegate to `FlutterBridge.shared.setCancellationNotifier`.
    /// Fire-and-forget: the system may suspend the process right after
    /// cancelling, so there is nothing useful to do with a reply.
    @MainActor
    public func notifyIntentCancellation(executionId: String, reason: String) {
        channel?.invokeMethod("intentCancelled", arguments: [
            "executionId": executionId,
            "reason": reason
        ])
    }

    // MARK: - Intent Execution

    /// Executes an intent by invoking the Dart handler.
    ///
    /// - Parameters:
    ///   - identifier: The unique identifier of the intent.
    ///   - params: The parameters to pass to the intent handler.
    ///   - completion: Called with the result or error from the Dart handler.
    public func executeIntent(
        identifier: String,
        params: [String: Any],
        completion: @escaping (Result<[String: Any], Error>) -> Void
    ) {
        guard let channel = channel else {
            completion(.failure(AppIntentsError.channelNotAvailable))
            return
        }

        let arguments: [String: Any] = [
            "identifier": identifier,
            "params": params
        ]

        channel.invokeMethod("executeIntent", arguments: arguments) { result in
            if let error = result as? FlutterError {
                completion(.failure(AppIntentsError.flutterError(
                    code: error.code,
                    message: error.message ?? "Unknown error",
                    details: error.details
                )))
            } else if let resultMap = result as? [String: Any] {
                completion(.success(resultMap))
            } else if result == nil || result is NSNull {
                completion(.success([:]))
            } else {
                completion(.failure(AppIntentsError.invalidResult))
            }
        }
    }

    // MARK: - Entity Queries

    /// Queries entities by their identifiers.
    ///
    /// - Parameters:
    ///   - entityIdentifier: The type identifier of the entity.
    ///   - identifiers: The list of entity identifiers to query.
    ///   - completion: Called with the list of entities or an error.
    public func queryEntities(
        entityIdentifier: String,
        identifiers: [String],
        completion: @escaping (Result<[[String: Any]], Error>) -> Void
    ) {
        guard let channel = channel else {
            completion(.failure(AppIntentsError.channelNotAvailable))
            return
        }

        let arguments: [String: Any] = [
            "entityIdentifier": entityIdentifier,
            "identifiers": identifiers
        ]

        channel.invokeMethod("queryEntities", arguments: arguments) { result in
            if let error = result as? FlutterError {
                completion(.failure(AppIntentsError.flutterError(
                    code: error.code,
                    message: error.message ?? "Unknown error",
                    details: error.details
                )))
            } else if let resultList = result as? [[String: Any]] {
                completion(.success(resultList))
            } else if result == nil || result is NSNull {
                completion(.success([]))
            } else {
                completion(.failure(AppIntentsError.invalidResult))
            }
        }
    }

    /// Gets suggested entities for the given entity type.
    ///
    /// - Parameters:
    ///   - entityIdentifier: The type identifier of the entity.
    ///   - completion: Called with the list of suggested entities or an error.
    public func getSuggestedEntities(
        entityIdentifier: String,
        completion: @escaping (Result<[[String: Any]], Error>) -> Void
    ) {
        guard let channel = channel else {
            completion(.failure(AppIntentsError.channelNotAvailable))
            return
        }

        let arguments: [String: Any] = [
            "entityIdentifier": entityIdentifier
        ]

        channel.invokeMethod("getSuggestedEntities", arguments: arguments) { result in
            if let error = result as? FlutterError {
                completion(.failure(AppIntentsError.flutterError(
                    code: error.code,
                    message: error.message ?? "Unknown error",
                    details: error.details
                )))
            } else if let resultList = result as? [[String: Any]] {
                completion(.success(resultList))
            } else if result == nil || result is NSNull {
                completion(.success([]))
            } else {
                completion(.failure(AppIntentsError.invalidResult))
            }
        }
    }

    // MARK: - Value Queries (#51)

    /// Runs an IntentValueQuery by invoking the Dart handler.
    ///
    /// - Parameters:
    ///   - entityIdentifier: The type identifier of the entity to return.
    ///   - input: A serializable search input (e.g. `["query": "text"]`).
    ///   - completion: Called with the list of entities or an error.
    public func queryValues(
        entityIdentifier: String,
        input: [String: Any],
        completion: @escaping (Result<[[String: Any]], Error>) -> Void
    ) {
        guard let channel = channel else {
            completion(.failure(AppIntentsError.channelNotAvailable))
            return
        }

        let arguments: [String: Any] = [
            "entityIdentifier": entityIdentifier,
            "input": input
        ]

        channel.invokeMethod("queryValues", arguments: arguments) { result in
            if let error = result as? FlutterError {
                completion(.failure(AppIntentsError.flutterError(
                    code: error.code,
                    message: error.message ?? "Unknown error",
                    details: error.details
                )))
            } else if let resultList = result as? [[String: Any]] {
                completion(.success(resultList))
            } else if result == nil || result is NSNull {
                completion(.success([]))
            } else {
                completion(.failure(AppIntentsError.invalidResult))
            }
        }
    }
}

// MARK: - Error Types

/// Errors that can occur during App Intents operations.
public enum AppIntentsError: Error, LocalizedError {
    /// The Flutter method channel is not available.
    case channelNotAvailable

    /// The result from Flutter was invalid or unexpected.
    case invalidResult

    /// An error occurred in the Flutter handler.
    case flutterError(code: String, message: String, details: Any?)

    /// The handler for the specified intent was not found.
    case handlerNotFound(identifier: String)

    /// The entity query handler was not found.
    case entityQueryHandlerNotFound(entityIdentifier: String)

    public var errorDescription: String? {
        switch self {
        case .channelNotAvailable:
            return "Flutter method channel is not available"
        case .invalidResult:
            return "Invalid result received from Flutter"
        case .flutterError(let code, let message, _):
            return "Flutter error (\(code)): \(message)"
        case .handlerNotFound(let identifier):
            return "No handler registered for intent: \(identifier)"
        case .entityQueryHandlerNotFound(let entityIdentifier):
            return "No entity query handler registered for: \(entityIdentifier)"
        }
    }
}

// MARK: - Pending Action Stream Handler

/// A push-only stream handler that buffers events until Dart listens.
///
/// When `push()` is called before Dart subscribes, events are buffered.
/// Once Dart calls `listen()`, all buffered events are flushed immediately.
public class PendingActionStreamHandler: NSObject, FlutterStreamHandler {
    private var sink: FlutterEventSink?
    private var buffer: [String] = []

    /// Pushes an event to Dart. Buffers if Dart isn't listening yet.
    /// Dispatches to the main thread to ensure thread safety with FlutterEventSink.
    public func push(_ value: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.buffer.append(value)
            if let sink = self.sink {
                self.flushBuffer(sink)
            }
        }
    }

    private func flushBuffer(_ sink: FlutterEventSink) {
        for item in buffer {
            sink(item)
        }
        buffer = []
    }

    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        sink = events
        flushBuffer(events)
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        sink = nil
        return nil
    }
}
