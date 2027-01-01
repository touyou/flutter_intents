import Flutter
import UIKit
import app_intents
import AppIntentsBridge

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// Flag to track if executors have been set up
  private static var executorsConfigured = false

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // The App Group comes from APP_GROUP_IDENTIFIER (ios/Flutter/Signing.xcconfig)
    // through Info.plist, so it always matches the signed entitlement.
    if let appGroupIdentifier = Bundle.main.object(forInfoDictionaryKey: "AppGroupIdentifier") as? String {
      AppIntentsPlugin.configure(appGroupIdentifier: appGroupIdentifier)
    }

    // Wire FlutterBridge to AppIntentsPlugin for intent execution
    if #available(iOS 17.0, *) {
      registerOnscreenEntities()
      Self.setupFlutterBridgeExecutorsIfNeeded()
    }
  }

  @available(iOS 17.0, *)
  static func setupFlutterBridgeExecutorsIfNeeded() {
    guard !executorsConfigured else { return }
    executorsConfigured = true

    Task { @MainActor in
      // Intent executor
      await FlutterBridge.shared.setIntentExecutor { identifier, params in
        // Wait for plugin to be available (up to 2 seconds)
        let plugin = try await waitForPlugin()
        return try await plugin.executeIntentAsync(
          identifier: identifier,
          params: params
        )
      }

      // Entity query executor
      await FlutterBridge.shared.setEntityQueryExecutor { entityIdentifier, identifiers in
        let plugin = try await waitForPlugin()
        return try await plugin.queryEntitiesAsync(
          entityIdentifier: entityIdentifier,
          identifiers: identifiers
        )
      }

      // Suggested entities executor
      await FlutterBridge.shared.setSuggestedEntitiesExecutor { entityIdentifier in
        let plugin = try await waitForPlugin()
        return try await plugin.getSuggestedEntitiesAsync(
          entityIdentifier: entityIdentifier
        )
      }

      // App Shortcut phrases with an entity parameter stay hidden until the
      // system has fetched the entities once. This refreshes them now and
      // after every Dart write to the task cache. Registered after the
      // executors so a fetch the cache cannot answer still reaches Dart.
      AppShortcuts.registerParameterUpdater()
    }
  }

  /// Waits for AppIntentsPlugin to become available with timeout
  @available(iOS 17.0, *)
  private static func waitForPlugin() async throws -> AppIntentsPlugin {
    // Try immediately first
    if let plugin = AppIntentsPlugin.shared {
      return plugin
    }

    // Wait with retries
    for _ in 0..<20 {  // 20 x 100ms = 2 seconds max
      try await Task.sleep(nanoseconds: 100_000_000)  // 100ms
      if let plugin = AppIntentsPlugin.shared {
        return plugin
      }
    }

    throw AppIntentsError.channelNotAvailable
  }
}
