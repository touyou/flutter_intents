# Flutter Intents - Development Commands
# Usage: make <target>

.PHONY: help ios ios-build android android-build codegen swift-gen widget-gen kotlin-gen describe test verify-swift clean

# Default target
help:
	@echo "Flutter Intents - Available Commands"
	@echo ""
	@echo "  make ios            Build and run Example App on iOS simulator"
	@echo "  make ios-build      Build iOS app only (no run)"
	@echo "  make android        Build and run Example App on Android emulator/device"
	@echo "  make android-build  Build Android APK only (no run)"
	@echo "  make codegen        Run Dart code generation (build_runner)"
	@echo "  make swift-gen      Generate Swift code from annotations"
	@echo "  make widget-gen     Generate Widget Extension Swift code (WidgetConfigurationIntent)"
	@echo "  make kotlin-gen     Generate Kotlin code for Android AppFunctions"
	@echo "  make describe       Write the intent manifest (JSON Schema) the test harness reads"
	@echo "  make test           Run all Dart / Flutter tests (Swift package test omitted; see RELEASING.md)"
	@echo "  make verify-swift   Type-check the generated Swift against both Xcodes"
	@echo "  make clean          Clean build artifacts"
	@echo ""

# Build and run on iOS simulator
ios:
	@./scripts/run_ios.sh

# Build iOS app only
ios-build:
	@./scripts/run_ios.sh --no-run

# Build and run on Android emulator/device
android:
	@./scripts/run_android.sh

# Build Android APK only
android-build:
	@./scripts/run_android.sh --no-run

# Run Dart code generation
codegen:
	@cd app && dart run build_runner build --delete-conflicting-outputs

# Generate Swift code
swift-gen:
	@cd app && dart run app_intents_codegen:generate_swift \
	  --xcstrings ios/Runner/Localizable.xcstrings \
	  -t translations.yaml

# Generate Widget Extension Swift code from @WidgetConfigurationSpec.
# Output goes to a directory meant for the Widget Extension target ONLY -
# including the same App Intent type in both the app and an extension target
# duplicates it in Metadata.appIntents and breaks intent resolution.
widget-gen:
	@cd app && dart run app_intents_codegen:generate_widget_swift \
	  -o ios/TaskWidget/GeneratedIntents \
	  --app-group group.com.example.taskapp \
	  --storage-identifier com.example.app

# Generate Kotlin code for Android AppFunctions
kotlin-gen:
	@cd app && dart run app_intents_codegen:generate_kotlin \
	  -i lib \
	  -o android/app/src/main/kotlin/com/example/app/generated \
	  -p com.example.app.generated

describe:
	@cd app && dart run app_intents_codegen:describe -o test/app_intents.json

# Run all tests
test:
	@echo "Running codegen tests..."
	@cd packages/app_intents_codegen && dart test
	@echo ""
	@echo "Running annotations tests..."
	@cd packages/app_intents_annotations && dart test
	@echo ""
	@echo "Running plugin tests..."
	@cd packages/app_intents && flutter test
	@echo ""
	@echo "Running app tests..."
	@cd app && flutter test

# Type-check the generated Swift. Unit tests only assert the strings we emitted;
# they stay green while emitting Swift that will not compile, so this is the
# load-bearing check. Runs against both Xcodes, and at the plugin's MINIMUM
# deployment target rather than the SDK's own version — compiling at the SDK
# version satisfies every `@available` and hides missing guards.
verify-swift:
	@echo "==> Stable Xcode (non-#if branch + widget output)"
	@DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
	  ./scripts/verify_experimental_swift.sh
	@echo ""
	@echo "==> Xcode 27 (both branches)"
	@DEVELOPER_DIR=/Applications/Xcode-27.0.0-release.candidate.app/Contents/Developer \
	  ./scripts/verify_experimental_swift.sh
	@echo ""
	@echo "==> Shared-module output (generate_widget_swift --public)"
	@./scripts/verify_widget_module_swift.sh

# Clean build artifacts
clean:
	@echo "Cleaning app..."
	@cd app && flutter clean
	@echo "Cleaning codegen..."
	@cd packages/app_intents_codegen && dart run build_runner clean 2>/dev/null || true
	@echo "Done!"
