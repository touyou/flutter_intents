# Flutter Intents — Example App

A task-management demo that showcases the [`app_intents`](../packages/app_intents) plugin
and its code generator end to end: defining intents/entities/enums with annotations,
generating the native iOS (App Intents) and Android (AppFunctions) glue, and wiring the
generated handlers back into a Flutter app.

## What it demonstrates

- **Intents** (`lib/intents/`)
  - `CreateTaskIntentSpec` — URL-scheme execution (`taskapp://create`), with Siri dialog
    feedback and a Shortcuts parameter summary.
  - `CompleteTaskIntentSpec` — URL-scheme execution (`taskapp://complete`) using a
    `TaskEntitySpec` parameter for the entity picker UI.
  - `CreateTaskWithImageIntentSpec` — cache-mode execution (`supportedModes: foreground`)
    with an `IntentFile` (image) parameter.
- **Entity** (`lib/entities/`) — `TaskEntitySpec` with a query handler, suggested-entities
  handler, SF Symbol image, and an App Group cold-start fallback.
- **App Shortcuts** (`lib/shortcuts/`) — `TaskAppShortcuts` exposing Siri phrases via
  `@AppShortcutsProvider`.
- **Model/storage** (`lib/models/`, `lib/repositories/`) — an in-memory `TaskRepository`
  that also projects entity-shaped data into App Group UserDefaults.

Each spec file uses the `part 'xxx.intent.dart';` pattern; the generated part files
(`*.intent.dart`) are committed alongside their specs.

## Running

From the repository root:

```bash
make ios              # build & run on an iOS simulator
make android          # build & run on an Android emulator/device
make codegen          # regenerate Dart part files (build_runner)
make swift-gen        # regenerate iOS Swift (GeneratedAppIntents.swift)
make kotlin-gen       # regenerate Android Kotlin (GeneratedAppFunctions.kt)
```

### Running on your iPhone

The Bundle ID and App Group in this repository are placeholders that Apple will not
register for you. Sign the app with your own team by creating
`ios/Flutter/Signing.local.xcconfig`, which Git ignores:

```xcconfig
DEVELOPMENT_TEAM = ABCDE12345
APP_BUNDLE_IDENTIFIER = com.yourname.taskapp
APP_GROUP_IDENTIFIER = group.com.yourname.taskapp
```

The app, the widget extension (`$(APP_BUNDLE_IDENTIFIER).TaskWidget`), both entitlements
and the App Group passed to `AppIntentsPlugin.configure` in `AppDelegate.swift` all read
these settings, so nothing tracked by Git changes. The defaults are in `ios/Flutter/Signing.xcconfig`.
Without the file, the build signs with the maintainer's team, so a device build needs it.

The widget's task picker reads the App Group and storage identifier baked into
`ios/TaskWidget/GeneratedIntents/GeneratedWidgetIntents.swift`, so with your own values it
stays empty unless you regenerate that file with `--app-group` and `--storage-identifier`
(your Bundle ID) set to them.

See [`docs/usage.md`](../docs/usage.md) for the full integration guide (iOS App Groups,
AppDelegate wiring, Android AGP/KSP setup) and [`docs/architecture.md`](../docs/architecture.md)
for the design rationale.
