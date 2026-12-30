import 'intent_authentication.dart';
import 'intent_execution_target.dart';
import 'intent_mode.dart';
import 'snippet_template.dart';

/// Annotation to specify an app intent.
class IntentSpec {
  /// A unique identifier for the intent.
  final String identifier;

  /// A human-readable title for the intent.
  final String title;

  /// An optional description of the intent.
  final String? description;

  /// Extra words people may use when they look for this intent.
  ///
  /// Emitted as `IntentDescription(_:searchKeywords:)` (iOS 16+), so they work
  /// at the plugin's iOS 17 floor with no experimental flag. The Shortcuts
  /// editor searches them. They live on the description, so [description] is
  /// required when this is not empty. iOS only; the Kotlin generator ignores
  /// them.
  final List<String> searchKeywords;

  /// The implementation language for the intent.
  final IntentImplementation implementation;

  /// The URL scheme for intent execution (e.g., 'taskapp').
  ///
  /// When set, the generated Swift `perform()` method opens a URL
  /// (e.g., `taskapp://create?title=Hello`) instead of calling FlutterBridge.
  /// The Flutter app receives it via the `app_links` package.
  /// This avoids Flutter engine timing issues with Shortcuts/Siri.
  final String? urlScheme;

  /// The action segment in the URL (e.g., 'create' for 'taskapp://create?...').
  ///
  /// If null and [urlScheme] is set, the last segment of [identifier] is used.
  /// For example, identifier 'com.example.taskapp.createTask' becomes 'createTask'.
  final String? urlAction;

  /// Template for the dialog shown after intent execution.
  ///
  /// Supports `{paramName}` interpolation for parameter values.
  /// When set, `perform()` returns `some IntentResult & ProvidesDialog`.
  /// Example: `'Created task "{title}"'`
  ///
  /// When [resultDialogSupportingTemplate] is also set, this becomes the
  /// *spoken* half of an `IntentDialog(full:supporting:)`.
  final String? resultDialogTemplate;

  /// The on-screen half of the result dialog.
  ///
  /// Siri speaks [resultDialogTemplate] and, when it also shows the result,
  /// displays this shorter text next to it — so the spoken line can carry the
  /// context a reader already gets from the screen. Requires
  /// [resultDialogTemplate]; supports the same `{paramName}` interpolation.
  ///
  /// Example: `resultDialogTemplate: 'I created the task {title}'` +
  /// `resultDialogSupportingTemplate: 'Task created'`.
  final String? resultDialogSupportingTemplate;

  /// A declarative card shown alongside the result in Siri.
  ///
  /// Generates a SwiftUI snippet view from a fixed layout, because Flutter
  /// widgets cannot be handed to Siri. See [SnippetTemplate] for the
  /// placeholder syntax and the FlutterBridge-only restriction on
  /// `{result.key}`.
  final SnippetTemplate? snippet;

  /// SF Symbol shown alongside the result dialog (e.g. `'checkmark.circle'`).
  ///
  /// Requires [resultDialogTemplate]. The symbol form of `IntentDialog` is
  /// iOS 17.2+, so the generated code falls back to the plain dialog below
  /// that version rather than raising the intent's deployment target.
  final String? resultDialogSystemImageName;

  /// Template for the parameter summary shown in Shortcuts UI.
  ///
  /// Supports `{paramName}` references to parameters.
  /// Example: `'Create "{title}"'` generates `Summary("Create \(\.$title)")`
  final String? parameterSummary;

  /// The execution mode for the intent.
  ///
  /// Controls whether the app opens in the foreground when the intent runs.
  /// - [IntentMode.foreground]: Generates `supportedModes: .foreground` (iOS 26+)
  ///   and `openAppWhenRun = true` (iOS < 26) for backward compatibility.
  /// - [IntentMode.background]: Default behavior, no explicit properties generated.
  ///
  /// When [urlScheme] is set, foreground mode is implied automatically.
  final IntentMode? supportedModes;

  /// How much authentication iOS demands before this intent runs.
  ///
  /// Emits `static let authenticationPolicy: IntentAuthenticationPolicy` on
  /// the generated Swift intent. The type is iOS 16+, so it compiles at the
  /// plugin's iOS 17 floor without an availability guard. Leave it `null` to
  /// emit nothing and keep the system default, which Apple documents as
  /// [IntentAuthentication.alwaysAllowed]. iOS only; the Kotlin generator
  /// ignores it.
  final IntentAuthentication? authenticationPolicy;

  /// **Experimental (WWDC26, iOS 27+).** Marks the intent as long-running so it
  /// can exceed the standard 30-second background limit.
  ///
  /// When experimental code generation is enabled, the generated Swift conforms
  /// to `LongRunningIntent` and wraps the work in `performBackgroundTask(...)`.
  /// Long-running intents must run in the background (no [urlScheme], no
  /// [IntentMode.foreground]). On iOS it has no effect unless experimental
  /// generation is enabled. On Android it always exempts the intent from the
  /// opt-in `AppFunctionsBridge` call timeout.
  final bool longRunning;

  /// **Experimental (WWDC26, iOS 26.4+).** Marks the intent as cancellable so it
  /// can respond to graceful cancellation.
  ///
  /// When experimental code generation is enabled, the generated Swift conforms
  /// to `CancellableIntent` and wraps the work in a cancellation handler that
  /// receives an `IntentCancellationReason`. Cancellable intents must run in the
  /// background. Has no effect unless experimental generation is enabled.
  final bool cancellable;

  /// **Experimental (WWDC26, iOS 27+).** Restricts which processes may run this
  /// intent.
  ///
  /// When experimental code generation is enabled, the generated Swift emits
  /// `static var allowedExecutionTargets: IntentExecutionTargets`. Has no effect
  /// unless experimental generation is enabled.
  final List<IntentExecutionTarget>? executionTargets;

  /// **Experimental (WWDC26, iOS 27+).** The App Schema this intent conforms to,
  /// as a dotted `domain.schema` path (e.g. `'messages.setMessageReadStatus'`).
  ///
  /// When experimental code generation is enabled, the generated Swift adds the
  /// `@AppIntent(schema: .messages.setMessageReadStatus)` macro. Emitted in a
  /// `#if APP_INTENTS_WWDC26` block with a stable `AppIntent`-only fallback. Has
  /// no effect unless experimental generation is enabled.
  final String? schema;

  /// **Experimental (WWDC26).** Marks this intent as donatable so Siri / Apple
  /// Intelligence can learn that the user performed the action in-app (not just
  /// via Siri).
  ///
  /// `AppIntent.donate()` is a stable iOS 16+ API. We gate the generated
  /// `register<Intent>Donator()` reverse executor behind the `donation`
  /// experimental feature for consistency with the rest of #55 — the call site
  /// is additive (no `#else`), so released-SDK builds without the flag just
  /// don't emit the donator.
  ///
  /// The Dart side calls `AppIntents().donateIntent(identifier, params)`; the
  /// plugin forwards via `AppIntentsPlugin.intentDonationForwarder` to
  /// `FlutterBridge.shared.donateIntent`, which invokes the generated closure
  /// that reconstructs the concrete intent from `params` and calls
  /// `intent.donate()`.
  ///
  /// **MVP restriction**: only intents whose parameters are all primitive
  /// (`String`/`int`/`double`/`bool`/`DateTime`, with optionals allowed) can be
  /// marked donatable. Entity/file/enum/union/collection params are rejected at
  /// codegen time; they need richer reconstruction logic that's deferred to a
  /// follow-up issue. See `docs/adr/0003-donations-and-discovery.md`.
  final bool donatable;

  /// **Experimental (Siri AI, iOS / macOS / visionOS 27.3).** Lets Siri call
  /// this intent as a tool, even though it fits no system schema.
  ///
  /// Emits `extension <Intent>: ToolIntent {}` behind
  /// `#if canImport(AppIntents, _version: 301.2)`, so the conformance exists
  /// only when building against the 27.3 SDK or newer and the intent itself is
  /// unchanged everywhere else. Needs the `tool` experimental feature.
  ///
  /// Siri can call a tool whenever it can reach the app, so the intent must use
  /// the FlutterBridge (background) mode: `urlScheme` and
  /// `supportedModes: IntentMode.foreground` are rejected. So is a [schema]
  /// that Siri already calls, such as one in `messages`: Siri needs no tool
  /// there, and the build would drop the target's App Intents metadata. A schema
  /// that only Shortcuts uses, such as one in `journal`, works with it.
  ///
  /// Do not make search intents tools: Siri finds entities itself through the
  /// entity queries and Spotlight.
  final bool tool;

  const IntentSpec({
    required this.identifier,
    required this.title,
    this.description,
    this.searchKeywords = const [],
    this.implementation = IntentImplementation.dart,
    this.urlScheme,
    this.urlAction,
    this.resultDialogTemplate,
    this.resultDialogSupportingTemplate,
    this.resultDialogSystemImageName,
    this.snippet,
    this.parameterSummary,
    this.supportedModes,
    this.authenticationPolicy,
    this.longRunning = false,
    this.cancellable = false,
    this.executionTargets,
    this.schema,
    this.donatable = false,
    this.tool = false,
  });
}

/// The implementation language for the intent.
enum IntentImplementation {
  /// Dart implementation (logic runs in Flutter).
  dart,

  /// Swift implementation (iOS native).
  swift,

  /// Kotlin implementation (Android native).
  kotlin,
}
