# 使用方法

## セットアップ

### 1. 依存関係の追加

```yaml
# pubspec.yaml
dependencies:
  app_intents: ^0.24.0
  app_intents_annotations: ^0.24.0

dev_dependencies:
  app_intents_codegen: ^0.24.0
  build_runner: ^2.4.0
```

### 2. プラットフォーム設定

#### iOS

`ios/Podfile`でiOSバージョンを17.0以上に設定（App Intentsフレームワーク要件）:

```ruby
platform :ios, '17.0'
```

> **Note**: App Intentsフレームワークは iOS 17.0 以上が必須です。

#### Android

Android アプリのネイティブコードで `AppIntentsPlugin` を参照している場合
（例: `MainActivity` での AppFunctions の接続処理）は、import を
`dev.touyou.app_intents.AppIntentsPlugin` に更新し、`flutter pub get` を実行してください。
生成される Kotlin コードへの影響はありません。

`appfunctions:1.0.0` は **Android Gradle Plugin 9.1.1+**、**Gradle 9.3.1+**、**compileSdk 37** を必要とします。
`android/app/build.gradle.kts` を更新します。**`minSdk` はそのままにしてください**（Flutter のデフォルトは 24）。
AppFunctions が提供されるのは Android 16（API 36）以降のみですが、アプリ全体に Android 16 を要求する必要はありません。
詳しくは後述の [minSdk を上げずに済む仕組み](#minsdk-を上げずに済む仕組み) を参照してください。

```kotlin
android {
    compileSdk = 37
    defaultConfig {
        minSdk = flutter.minSdkVersion  // もしくはアプリが既に使っている値
        targetSdk = 37
    }
}
```

KSPとAppFunctionsの依存関係を追加:

```kotlin
// android/settings.gradle.kts
id("com.android.application") version "9.2.1" apply false
id("org.jetbrains.kotlin.android") version "2.2.20" apply false
id("com.google.devtools.ksp") version "2.3.9" apply false

// android/app/build.gradle.kts
plugins {
    id("com.android.application")
    id("com.google.devtools.ksp")
    id("dev.flutter.flutter-gradle-plugin")
}
dependencies {
    implementation("androidx.appfunctions:appfunctions:1.0.0")
    ksp("androidx.appfunctions:appfunctions-compiler:1.0.0")
}
```

`android/gradle.properties` に AGP 9 互換性のための shim を追加します:

```properties
# Flutter Gradle plugin はまだ AGP 9 の new DSL をサポートしていないため legacy DSL を使う
android.newDsl=false
# built-in Kotlin を使う（Flutter 3.47 以降が必要）。KSP 2.3.12 はこれで動く
android.builtInKotlin=true
```

> Flutter 3.44〜3.46 では `android.builtInKotlin=false` にして、上の `plugins {}` に `id("kotlin-android")`
> を残してください。`app_intents` は Flutter 3.44 以上が必要です。

`android/gradle/wrapper/gradle-wrapper.properties` の Gradle wrapper を 9.3.1+ に更新します:

```properties
distributionUrl=https\://services.gradle.org/distributions/gradle-9.5.1-all.zip
```

> **Note**: AppFunctions が提供されるのは Android 16（API 36）以降のみです。それより古い端末では生成されたサービスが無効化され、
> アプリの他の部分は通常どおり動作します。`compileSdk 37` の要求は `appfunctions:1.0.0` の AAR メタデータに由来します。

生成される `GeneratedAppFunctions` は `@AppFunctionServiceEntryPoint` を付けた抽象 `AppFunctionService` です。
KSP が具象クラス `GeneratedAppFunctionService`（生成ファイルと同じ Kotlin パッケージ）と
`assets/generated_app_functions.xml` を生成するので、`android/app/src/main/AndroidManifest.xml` の
`<application>` 内でサービスを宣言します:

```xml
<!-- <manifest> needs xmlns:tools="http://schemas.android.com/tools" -->
<service
    android:name="<your.kotlin.package>.GeneratedAppFunctionService"
    android:enabled="@bool/app_intents_app_functions_service_enabled"
    android:exported="true"
    android:permission="android.permission.BIND_APP_FUNCTION_SERVICE"
    tools:targetApi="36">
    <property
        android:name="android.app.appfunctions.schema"
        android:value="app_functions_schema.xsd" />
    <property
        android:name="android.app.appfunctions.v2"
        android:value="generated_app_functions.xml" />
    <intent-filter>
        <action android:name="android.app.appfunctions.AppFunctionService" />
    </intent-filter>
</service>
```

> **`android:enabled` は必須です。** 念のための設定ではありません。これが無いと、エクスポートされた
> サービスは API 36 未満でも有効なままになります。そこでは `BIND_APP_FUNCTION_SERVICE` が
> プラットフォーム定義のパーミッションではないため、他のアプリがこのサービスにバインドでき、
> API 36 のスーパークラスを読み込めずに（`NoClassDefFoundError`）アプリがクラッシュし得ます。
> 参照先の bool は `app_intents` が同梱しています。詳しくは
> [minSdk を上げずに済む仕組み](#minsdk-を上げずに済む仕組み) を参照してください。

> 以前のこのガイドでは `appfunctions-service` と KSP 引数 `appfunctions:aggregateAppFunctions` を使っていましたが、
> どちらも不要になりました。alpha12 の compiler は `androidx.appfunctions.service.AppFunction` を認識しないため、
> 旧構成はビルドこそ通るものの関数が **1 件も** 登録されません。

生成されたブリッジは、`MainActivity` ではなく**プロセスの起動時に**プラグインの MethodChannel へ接続します。
AppFunctions の呼び出しはアプリのプロセスを起動して生成されたサービスにバインドするだけで、Activity は起動しません。
そのため `MainActivity` で接続していると、呼び出しの時点でブリッジが準備できておらず
`AppFunctionsBridge not initialized. Call initialize() first.` で失敗します。`Application` で Flutter エンジンを起動し、
`MainActivity` にはそれを使い回させます:

```kotlin
// MainApplication.kt
import android.app.Application
import dev.touyou.app_intents.AppIntentsPlugin
import <your.kotlin.package>.AppFunctionsBridge

class MainApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        // AppFunctions の呼び出しは Activity なしでプロセスを起動するので、エンジンとブリッジはここで起動する
        AppIntentsPlugin.startEngine(this) { AppFunctionsBridge.initialize(it) }
    }
}

// MainActivity.kt
import dev.touyou.app_intents.AppIntentsPlugin
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    // MainApplication が起動したエンジンを使い回す
    override fun getCachedEngineId(): String = AppIntentsPlugin.DEFAULT_ENGINE_ID
}
```

`startEngine` は Dart の既定のエントリポイントを実行し、エンジンを `AppIntentsPlugin.DEFAULT_ENGINE_ID` で
キャッシュして（別のキーにするには `engineId` を渡す）、プラグインのチャネルをコールバックに渡します。
プラグインからは生成された `AppFunctionsBridge` を参照できないため、接続はコールバックで書きます。

```xml
<!-- AndroidManifest.xml: replace android:name="${applicationName}" -->
<application android:name=".MainApplication" ...>
```

AppFunction の呼び出しには、iOS と同じく既定では時間制限がありません。上限を設けるには
`initialize` に正の `executionTimeoutMillis` を渡します:

```kotlin
AppIntentsPlugin.startEngine(this) {
    AppFunctionsBridge.initialize(it, executionTimeoutMillis = 30_000L)
}
```

上限を過ぎると呼び出しは `Intent <identifier> timed out after <n>ms` で失敗し、Dart ハンドラにも
停止が通知されます（[長時間実行 Intent](#長時間実行-intent-の進捗とキャンセル-130) を参照）。停止は
協調的なので、ハンドラは多くの場合そのまま動き続け、呼び出し側が失敗を受け取ったあとで副作用
（タスクの作成、メッセージの送信など）を確定させることがあります。エージェントが再試行すると重複が
生じます。**タイムアウトを設定するのは、対象のハンドラが冪等な場合だけにしてください。** または確定の
前に `AppIntentExecution.current?.isCancelled` を確認してください。

`@IntentSpec(longRunning: true)` を付けた Intent は上限の対象外で、生成される関数はブリッジに
`longRunning = true` を渡します。同じフラグは WWDC26 の実験的なコード生成を有効にしたとき Swift
側で `LongRunningIntent` の生成にも使われるため、両プラットフォームの挙動が変わります。

> **再生成とアップグレードは同時に。** `app_intents_codegen` 0.19.0 以降が生成する Kotlin は
> 呼び出しごとに実行スコープを開くため、Android 側の `app_intents` も 0.19.0 以降が必要です。
> 古いプラグインは `requestIntentValue` に応答しないので、`requestValue` が `null` にならずハンドラが
> 失敗します。

#### minSdk を上げずに済む仕組み

AppFunctions は Android 16（API 36）の機能ですが、導入のために公開済みアプリが Android 8〜15 を
切り捨てる必要はありません。ホストアプリの `minSdk` をそのままにできる理由は次の 3 点です:

1. **ライブラリ自体が minSdk を引き上げない。** `androidx.appfunctions` の AAR は `minSdkVersion 24`
   （Flutter のデフォルトと同じ）を宣言しているため、`tools:overrideLibrary` なしでマニフェストの
   マージが通ります（24 未満にすると `uses-sdk:minSdkVersion … cannot be smaller than version 24
   declared in library [androidx.appfunctions:appfunctions]` で失敗しますが、これはライブラリ側の
   下限であり、本プラグインの要件ではありません）。
2. **生成コードが API レベルでガードされている。** `androidx.appfunctions.AppFunctionService` は
   `@RequiresApi(36)` であり、それを継承する生成クラス `GeneratedAppFunctions` にも `@RequiresApi(36)`
   が付きます。そのため Android lint（`NewApi`）はクリーンなままで、アプリ側のコードがこのクラスを
   参照することもありません（システムは KSP が生成する `GeneratedAppFunctionService` を直接バインドします）。
3. **API 36 未満ではサービスが無効化される。** `app_intents` は
   `@bool/app_intents_app_functions_service_enabled`（`values/` では `false`、`values-v36/` では `true`）を
   同梱しています。`android:enabled` でこれを参照すると、古い端末ではコンポーネントが無効化され、バインドも
   起動もされません。そのため、スーパークラス（`android.app.appfunctions.AppFunctionService`）が無い環境で
   クラスが読み込まれることはありません。この属性は**必須**です。サービスはエクスポートされており、API 36 未満では
   バインド用のパーミッションがプラットフォームに定義されていないため、属性が無いと他のアプリがバインドして
   クラス読み込み時にクラッシュさせ得ます。

それ以外の `app_intents` はバージョンに依存しません。プラグインの Android 側は単なる `MethodChannel` で、
`MainApplication` の `AppFunctionsBridge.initialize()` もそのチャネルを保持するだけです。サンプルアプリは
`minSdk = flutter.minSdkVersion` でビルドされ、CI が APK の minSdk を確認します。

#### adb で AppFunctions を確認する

Gemini などのシステムエージェントから AppFunctions を呼べるのは Google の
[Early Access Program](https://developer.android.com/ai/appfunctions) に参加しているアプリだけですが、
登録と呼び出しは申請なしで `adb` から自分で確認できます。

1. **Android 17（API 37）のエミュレータイメージを使います**（例:
   `system-images;android-37.0;google_apis;arm64-v8a`）。Android 16 初期のイメージ
   （API 36、`BE2A.250530`）は AppFunctions のサービス自体は動いていますが、
   `cmd app_function` が `No shell command implementation.` を返します。
2. アプリをインストールして、登録された関数を一覧します:

   ```bash
   adb shell cmd app_function list-app-functions --package <your.application.id>
   ```

   関数ごとに `functionId`（`<your.kotlin.package>.GeneratedAppFunctions#<name>`）、
   KDoc から作られた説明、引数が表示されます。
3. 関数を呼びます。ブリッジをプロセスの起動時に接続していれば、アプリが起動していなくても動きます。引数は引数名をキーにした JSON です:

   ```bash
   adb shell cmd app_function execute-app-function \
     --package <your.application.id> \
     --function '<your.kotlin.package>.GeneratedAppFunctions\#createTask' \
     --parameters "'{\"title\":\"牛乳を買う\"}'"
   ```

   結果は `androidAppfunctionsReturnValue` で返ります。Dart のハンドラが投げた
   `AppIntentError` は、コードつきの `AppFunctionException` として返ります。

example app で確認してわかったこと（2026-10-29、Android 17 エミュレータ）:

- **アプリ未起動時の呼び出しが `AppFunctionsBridge not initialized. Call initialize() first.` で失敗する場合**、
  ブリッジを `MainActivity` で接続しています。呼び出しはプロセスを起動しますが Activity は起動しないので、
  プロセスの起動時に接続してください（上の `MainApplication` の設定を参照）。
- **結果は JSON で返ります。** Dart のハンドラが返した `Map` や `List` は JSON
  （`{"openCount":1,"headline":"1 tasks to go"}`）に、`String` はそのまま、戻り値なしは `{}` になります。
  0.20.0 より前の `app_intents_codegen` で生成した Kotlin は結果の `toString()`（`{openCount=1, headline=1 tasks to go}`）
  を渡していたので、この形が返ってくる場合は再生成してください。

### 3. iOSネイティブ設定 (AppIntentsBridge)

`AppIntentsBridge` Swiftパッケージは、FlutterアプリとiOS App Intentsのネイティブブリッジを提供します。
**Flutter に依存していない**ため、App Extension からもリンクできます
（Extension のケースは [AppIntentsBridge の導入](#appintentsbridge-の導入) を参照）。

#### AppIntentsBridge の導入

`AppIntentsBridge` は**プラグイン自身の Swift Package の 2 つ目の product** で、公開されている
`app_intents` pub パッケージに同梱されています。プロジェクトに合う経路を選んでください。
3 つとも同じファイルをビルドし、A と B は `pubspec.yaml` に書いた `app_intents` の
バージョンに自動的に追従します。

**A. ローカル Swift Package（推奨）**

CocoaPods を使っているかどうかに関係なく使えます。必要なのは Flutter の Swift Package Manager
サポートだけで、これは既定で有効です。

1. `flutter pub get` の後、一度 `flutter build ios` を実行し、
   `ios/Flutter/ephemeral/Packages/.packages/` を生成する
2. Xcode で **File → Add Package Dependencies… → Add Local…**
3. `ios/Flutter/ephemeral/Packages/.packages/app_intents` を選ぶ
4. **`AppIntentsBridge`** ライブラリを必要なターゲット（Widget Extension、必要なら `Runner`）に
   追加する。`app-intents` ライブラリのほうは Flutter をリンクするので、Extension ターゲットには
   **追加しないこと**

このパスは `app_intents` のバージョンを上げても変わりません（Flutter が同じ場所に symlink を
貼り直すため）。`ephemeral/` は git 管理外なので、クローン直後は一度 `flutter build ios` を
実行してから Xcode を開いてください。

**B. CocoaPods**

Swift Package の隣に、独立した `app_intents_bridge` podspec を用意しています。
Extension の依存も CocoaPods で管理したい場合はこちらを使ってください:

```ruby
target 'Runner' do
  use_frameworks!
  flutter_install_all_ios_pods File.dirname(File.realpath(__FILE__))
  # ...
end

# Runner ターゲットブロックより **後** に書くこと。`.symlinks/plugins` は Podfile 評価中に
# `flutter_install_all_ios_pods` が生成するため。
target 'MyWidgetExtension' do
  use_frameworks!
  pod 'app_intents_bridge', :path => '.symlinks/plugins/app_intents/ios'
end
```

pod 名は `app_intents_bridge` ですが `module_name = 'AppIntentsBridge'` を宣言しているので、
この経路でも import 文は `import AppIntentsBridge` です（生成コードや SPM 経路と同じ行）。
0.15.0 より前はこの宣言が無く、CocoaPods 経由だけモジュール名が `app_intents_bridge` に
なっていました（#105）。

`app_intents` 本体の pod にはこれらのソースは**含まれていない**ので、`Runner` ターゲットに
この pod を追加してもシンボルは重複しません。ただし `Runner` は既にプラグインをリンクして
いるため、通常は経路 A のほうが簡単です。

**C. リモート Swift Package**

Git でピン留めしたい場合は、リポジトリルートに同じ `AppIntentsBridge` プロダクトを持つ
マニフェストがあります:

1. **File → Add Package Dependencies**
2. `https://github.com/touyou/flutter_intents` を入力
3. `AppIntentsBridge` プロダクトを選択

`app_intents` のバージョンに対応するタグ（`vX.Y.Z`）にピン留めしてください。A / B と違い、
この依存は pub とは別管理になります。

> **経路 B は Podfile が必要ですが、経路 A は不要です。** `ios/.symlinks/` は CocoaPods が
> Podfile を評価する際に `flutter_install_all_ios_pods` が生成するもので、それ以外に生成経路は
> ありません（`pod deintegrate` 済みの構成には存在しません）。経路 A が使う
> `ios/Flutter/ephemeral/Packages/.packages/` は Flutter 自身の Swift Package Manager 統合が
> 生成するので、CocoaPods を外した後も機能します。経路 C はどちらも不要ですが、pub とは
> 別にバージョン管理する必要があります。

> **Widget Extension**: `generate_widget_swift` が生成する Swift は
> `import AppIntentsBridge` から始まるため、Extension ターゲットにも上記いずれかの導入が
> 必要です。A か B ならプラグイン本体とバージョンがずれません。
> [WidgetKit の Widget Extension](#widgetkit-の-widget-extension) も参照。

#### App Groups と AppDelegate の配線

続いて、プロセス間ストレージのための App Groups を設定します（cache モードで必須）:

1. Xcode で Runner ターゲットを選択 → **Signing & Capabilities** → **+ Capability** → **App Groups**
2. 識別子を追加（例: `group.com.example.app`）

`AppDelegate.swift` に以下を追加:

```swift
import app_intents
import AppIntentsBridge

// AppDelegate内 (FlutterImplicitEngineDelegateを使用):
if #available(iOS 17.0, *) {
  // App Group ストレージを設定 — cache モードの Intent がメインアプリと
  // App Intent 拡張プロセス間でデータを共有するために必須。
  // これがないと、キャッシュしたデータがプロセスをまたいで「リセット」されたように見える。
  AppIntentsPlugin.configure(appGroupIdentifier: "group.com.example.app")

  Task { @MainActor in
    // Intent executor
    await FlutterBridge.shared.setIntentExecutor { identifier, params in
      guard let plugin = AppIntentsPlugin.shared else {
        throw AppIntentError.intentNotFound(identifier)
      }
      return try await plugin.executeIntentAsync(identifier: identifier, params: params)
    }

    // Entity query executor
    await FlutterBridge.shared.setEntityQueryExecutor { entityIdentifier, identifiers in
      guard let plugin = AppIntentsPlugin.shared else {
        throw AppIntentError.entityQueryNotConfigured
      }
      return try await plugin.queryEntitiesAsync(
        entityIdentifier: entityIdentifier, identifiers: identifiers)
    }

    // Suggested entities executor
    await FlutterBridge.shared.setSuggestedEntitiesExecutor { entityIdentifier in
      guard let plugin = AppIntentsPlugin.shared else {
        throw AppIntentError.entityQueryNotConfigured
      }
      return try await plugin.getSuggestedEntitiesAsync(entityIdentifier: entityIdentifier)
    }

    // 画面のエンティティを Siri に伝える場合のみ（後述「オンスクリーン認識」参照）。
    registerOnscreenEntities()

    // @AppShortcutsProvider を宣言している場合のみ。ショートカットのパラメータを
    // 今すぐ、そしてエンティティキャッシュへの書き込みのたびに取得させる。これがないと
    // エンティティパラメータを含むフレーズは表示されない（後述「エンティティパラメータを
    // 含むショートカット」参照）。キャッシュで答えられない取得が Dart に届くよう、
    // executor の設定後に登録する。
    AppShortcuts.registerParameterUpdater()
  }
}
```

`FlutterBridge` は Intent やクエリを実行する前に、これらの executor が設定されるのを待ちます。
待ち時間のデフォルトは 5 秒（`FlutterBridge.defaultExecutorWaitTimeout`）です。App Intents
拡張のように executor が決して設定されないプロセスでは短くして早く失敗させ、非同期の起動処理の
あとで executor を設定するアプリでは長くします。executor を設定する前であればどこで呼んでも
構いません。値は 100 ms のポーリングごとに読み直されるため、すでに始まっている待ちにも反映されます:

```swift
await FlutterBridge.shared.setExecutorWaitTimeout(8)  // 秒
```

現在の値は `await FlutterBridge.shared.executorWaitTimeout` で読めます。1 つの値が Intent 実行、
エンティティクエリ、サジェスト、値クエリのすべてに適用され、`clearExecutors()` ではリセットされません。
本番では `.infinity` を避けてください。エンジンが起動しないままだと、Siri やショートカットはエラーを
受け取らずに永遠に待ち続けます。

#### FlutterBridge waitForPlugin パターン

App IntentsがFlutterBridgeモードで実行される場合、Flutterエンジンがまだ初期化されていない可能性があります。生成されたEntityクエリコードは内部的にリトライパターンを使用します（`FlutterBridge`はexecutorが設定されるまで `executorWaitTimeout`（デフォルト5秒）まで待機します。前述の設定を参照）。`AppIntentsPlugin.shared`にアクセスする必要があるカスタムSwiftコードでは、以下のパターンを使用してください:

```swift
private static func waitForPlugin() async throws -> AppIntentsPlugin {
    if let plugin = AppIntentsPlugin.shared { return plugin }
    // 100ms間隔で最大20回リトライ（合計最大2秒）。
    // Flutterエンジンは最新デバイスで通常0.5〜1.5秒で初期化されます。
    // 2秒は低速デバイスやデバッグビルドに対する安全マージンです。
    for _ in 0..<20 {
        try await Task.sleep(nanoseconds: 100_000_000) // 100ms
        if let plugin = AppIntentsPlugin.shared { return plugin }
    }
    // 2秒経過後もプラグインがnilの場合、Flutterエンジンの
    // 起動に失敗しています。Intentはエラーで失敗します。
    throw AppIntentError.custom(
        code: "PLUGIN_UNAVAILABLE",
        message: "Flutter engine did not initialize in time"
    )
}
```

> **タイムアウトの根拠**: 100ms間隔 x 20回リトライ = 最大2秒の待機。iOSでのFlutterエンジン起動は通常0.5〜1.5秒です。2秒のタイムアウトは低速デバイスやデバッグビルドに対して十分なマージンを提供しつつ、ユーザー体験のレスポンシブ性を保ちます。

> **失敗時の挙動**: タイムアウトを超過すると、Intentはエラーをスローします。Siri/Shortcutsはユーザーに汎用的なエラーメッセージを表示します。本番アプリでは、このタイミング問題を完全に回避するURL Schemeモードを推奨します。

## Intentの定義

### 基本的なIntent

```dart
import 'package:app_intents_annotations/app_intents_annotations.dart';

@IntentSpec(
  identifier: 'CreateTaskIntent',
  title: 'Create Task',
  description: 'Create a new task in your task list',
  implementation: IntentImplementation.dart,
)
class CreateTaskIntentSpec extends IntentSpecBase {
  @IntentParam(title: 'Task Title', description: 'The title of the task')
  final String title;

  @IntentParam(
    title: 'Due Date',
    description: 'Optional due date for the task',
    isOptional: true,
  )
  final DateTime? dueDate;

  const CreateTaskIntentSpec({required this.title, this.dueDate});
}
```

### 実装言語の選択

#### Dart実装 (推奨)

Flutter機能（UI、データベース、状態管理）へのアクセスが必要な場合:

```dart
@IntentSpec(
  identifier: 'ShowTaskDetailIntent',
  title: 'Show Task',
  implementation: IntentImplementation.dart, // Dartで実装
)
class ShowTaskDetailIntentSpec extends IntentSpecBase {
  @IntentParam(title: 'Task ID')
  final String taskId;

  const ShowTaskDetailIntentSpec({required this.taskId});
}
```

#### Swift実装

iOS固有APIやパフォーマンスが重要な場合:

```dart
@IntentSpec(
  identifier: 'QuickActionIntent',
  title: 'Quick Action',
  implementation: IntentImplementation.swift, // Swiftで実装
)
class QuickActionIntentSpec extends IntentSpecBase {}
```

`generate_swift` は intent の宣言を出しますが、`perform()` は Dart ではなく Swift で登録したハンドラを呼ぶので、Flutter エンジンは要りません。登録は起動時に、`AppDelegate` の `didFinishLaunchingWithOptions` で行います。ハンドラは Dart のハンドラと同じ params の Map を受け取ります:

```swift
import AppIntentsBridge

Task {
    await FlutterBridge.shared.registerHandler("QuickActionIntent") { params in
        // ...
        return [String: Any]()
    }
}
```

コールドスタートではハンドラの登録より先に intent が動くことがあるので、`executorWaitTimeout`（既定は 5 秒）まで登録を待ち、間に合わなければ `NATIVE_HANDLER_NOT_REGISTERED` で失敗します。`FlutterBridge.shared` はプロセスごとに別なので、App Extension で動くことがある intent は、そちらでもハンドラを登録します。`supportedModes: IntentMode.foreground` ではアプリを開いてから同じハンドラを動かします。`urlScheme` を付けた intent は URL を開くだけなので、ハンドラは要りません。Kotlin 実装の intent は Android にしか無いので、`generate_swift` は出力しません。それを指す `@AppShortcut` があると生成エラーになります。

#### Kotlin実装

Android固有APIが必要な場合:

```dart
@IntentSpec(
  identifier: 'AndroidShareIntent',
  title: 'Share',
  implementation: IntentImplementation.kotlin, // Kotlinで実装
)
class AndroidShareIntentSpec extends IntentSpecBase {}
```

`generate_kotlin` は AppFunction の宣言を出しますが、本体は Dart ではなく Kotlin で登録したハンドラを呼ぶので、Flutter エンジンは要りません。登録は `Application.onCreate` で行います（AppFunction の呼び出しは Activity なしでプロセスを起こすことがあります）。ハンドラは Dart のハンドラと同じ params の Map を受け取り、結果を JSON 文字列で返します:

```kotlin
import com.example.app.generated.AppFunctionsBridge // your -p package

AppFunctionsBridge.registerNativeHandler("AndroidShareIntent") { params ->
    // ...
    "{}"
}
```

ハンドラが登録されていないと、呼び出しは `AppFunctionAppUnknownException` で失敗します。種類のあるエラーを返すときは `AppFunctionException` のサブクラスを投げます。Swift 実装の intent は iOS にしか無いので、`generate_kotlin` は出力しません。

## Entityの定義

### 基本的なEntity

```dart
import 'package:app_intents_annotations/app_intents_annotations.dart';

// モデルクラス
class Task {
  final String id;
  final String title;
  final String? description;
  final DateTime? dueDate;
  final bool isCompleted;
  final String? thumbnailUrl;

  Task({
    required this.id,
    required this.title,
    this.description,
    this.dueDate,
    this.isCompleted = false,
    this.thumbnailUrl,
  });
}

// Entity定義
@EntitySpec(
  identifier: 'TaskEntity',
  title: 'Task',
  pluralTitle: 'Tasks',
  description: 'A task in your task list',
)
class TaskEntitySpec extends EntitySpecBase<Task> {
  // 必須: エンティティの一意ID
  @EntityId()
  String id(Task task) => task.id;

  // 必須: 表示タイトル
  @EntityTitle()
  String title(Task task) => task.title;

  // 任意: サブタイトル
  @EntitySubtitle()
  String? subtitle(Task task) {
    if (task.dueDate != null) {
      return 'Due: ${_formatDate(task.dueDate!)}';
    }
    return task.description;
  }

  // 任意: サムネイル画像
  @EntityImage()
  String? imageUrl(Task task) => task.thumbnailUrl;

  // 任意: デフォルトクエリ（エンティティ一覧取得）
  @EntityDefaultQuery()
  Future<List<Task>> defaultQuery() async {
    return TaskRepository.instance.getAllTasks();
  }

  String _formatDate(DateTime date) {
    return '${date.year}/${date.month}/${date.day}';
  }
}
```

### カスタムクエリの追加

```dart
@EntitySpec(
  identifier: 'TaskEntity',
  title: 'Task',
  pluralTitle: 'Tasks',
)
class TaskEntitySpec extends EntitySpecBase<Task> {
  @EntityId()
  String id(Task task) => task.id;

  @EntityTitle()
  String title(Task task) => task.title;

  @EntitySubtitle()
  String? subtitle(Task task) => task.description;

  // デフォルトクエリ: 全タスク
  @EntityDefaultQuery()
  Future<List<Task>> defaultQuery() async {
    return TaskRepository.instance.getAllTasks();
  }

}
```

## App Shortcutsの定義

App Shortcutsを定義すると、アプリインストール直後からSiri/Shortcutsで利用可能になります。

### AppShortcutsProviderの定義

```dart
import 'package:app_intents_annotations/app_intents_annotations.dart';

// ショートカットプロバイダを定義
@AppShortcutsProvider()
class MyAppShortcuts {
  // 各ショートカットを定義
  @AppShortcut(
    intentIdentifier: 'CreateTaskIntent',
    phrases: [
      'Create a task in {applicationName}',
      'Add task to {applicationName}',
    ],
    shortTitle: 'Create Task',
    systemImageName: 'plus.circle',
  )
  static const createTask = null;

  @AppShortcut(
    intentIdentifier: 'ShowTasksIntent',
    phrases: [
      'Show my tasks in {applicationName}',
      'List tasks in {applicationName}',
    ],
    shortTitle: 'Show Tasks',
    systemImageName: 'list.bullet',
  )
  static const showTasks = null;
}
```

### 生成されるSwiftコード

```swift
// Generated: AppShortcuts.swift
import AppIntents
import app_intents

@available(iOS 17.0, *)
struct AppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CreateTaskIntent(),
            phrases: [
                "Create a task in \(.applicationName)",
                "Add task to \(.applicationName)"
            ],
            shortTitle: "Create Task",
            systemImageName: "plus.circle"
        )
        AppShortcut(
            intent: ShowTasksIntent(),
            phrases: [
                "Show my tasks in \(.applicationName)",
                "List tasks in \(.applicationName)"
            ],
            shortTitle: "Show Tasks",
            systemImageName: "list.bullet"
        )
    }
}

@available(iOS 17.0, *)
extension AppShortcuts {
    static func registerParameterUpdater() {
        AppIntentsPlugin.registerShortcutParameterUpdater(
            entityCacheKeys: ["app_intents.entities.TaskEntity"]
        ) {
            AppShortcuts.updateAppShortcutParameters()
        }
    }
}
```

### エンティティパラメータを含むショートカット

フレーズにはエンティティパラメータを含められます（`'Complete {task} in
{applicationName}'`）。その場合、アプリ側で対応が必要なことが2つあります。

**`updateAppShortcutParameters()` は任意ではなく必須です。** こうしたフレーズは、
システムがエンティティを一度取得するまでまったく表示されず、再取得するまで内容も
変わりません。Apple は初回起動時と、エンティティの追加・削除・名前変更のたびに
呼ぶよう説明しています（WWDC23 10102）。生成される
`AppShortcuts.registerParameterUpdater()` を AppDelegate で
`AppIntentsPlugin.configure(appGroupIdentifier:)` と FlutterBridge の executor 設定の後に呼べば、これらを
すべてまかなえます:

- 呼んだ時点でパラメータを更新する（初回起動）
- Dart からエンティティキャッシュキーへの `setCachedValue` / `clearCachedValue` が
  書き込みを終えたあとに更新する。順序が重要です。生成される `suggestedEntities()` は
  App Group キャッシュを先に読むため、書き込みより前に更新すると、システムは古い
  リストを読みます
- Dart から `AppIntents().updateAppShortcutParameters()` で更新できる。キャッシュ
  ではなく Dart の suggested-entities ハンドラーがデータ源のエンティティ向けです

**提案されたエンティティの数だけ App Shortcut が作られます。** 「その型の値ごとに
App Shortcut が作られる」（WWDC25 244）ため、チームが100件あるアプリでは
ショートカットとSpotlightの一覧に100件並びます。HIG の目安（10件以内）に収めるには
`suggestedLimit` を使います:

```dart
@EntitySpec(
  identifier: 'TeamEntity',
  title: 'Team',
  pluralTitle: 'Teams',
  enumerable: true,
  suggestedLimit: 10,
)
class TeamEntitySpec extends EntitySpecBase<Team> { ... }
```

上限を指定すると `suggestedEntities()` は先頭10件だけを返します。
`allEntities()`（ショートカットエディタのピッカー）、`entities(for:)`、再インデックスは
引き続き全件を扱います。上限はクエリが本来返すもの（キャッシュでも Dart
ハンドラーでも）に適用されるので、**リストは優先度順に書いてください**。

## コード生成

### 生成の実行

```bash
# 一度だけ生成
dart run build_runner build

# 継続的に監視・生成
dart run build_runner watch
```

### 生成されるファイル（想定）

#### Swiftコード

```swift
// GeneratedAppIntents.swift内（すべての生成型は1ファイルに出力）
import AppIntents

struct TaskEntitySpec: AppEntity {
    static var typeDisplayRepresentation = TypeDisplayRepresentation(
        name: "Task",
        numericFormat: "\(placeholder: .int) Tasks"
    )

    static var defaultQuery = TaskQuery()

    var id: String
    var title: String
    var subtitle: String?
    var imageUrl: String?

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(title)",
            subtitle: subtitle.map { "\($0)" },
            image: imageUrl.map { .init(url: URL(string: $0)!) }
        )
    }
}

struct TaskQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [TaskEntity] {
        // Flutter経由でDartのdefaultQuery()を呼び出し
        return try await FlutterBridge.queryEntities(identifiers: identifiers)
    }

    func suggestedEntities() async throws -> [TaskEntity] {
        return try await FlutterBridge.suggestedEntities()
    }
}
```

```swift
// 同じくGeneratedAppIntents.swift内
import AppIntents
import UIKit

@available(iOS 17.0, *)
struct CreateTaskIntentSpec: AppIntent {
    static var title: LocalizedStringResource = "Create Task"
    static var description: IntentDescription =
        IntentDescription("Create a new task in your task list")
    static var openAppWhenRun: Bool { true }

    // ParameterSummary: Shortcuts UIでの表示を制御
    static var parameterSummary: some ParameterSummary {
        Summary("Create task \(\.$title)")
    }

    @Parameter(title: "Task Title", description: "The title of the task")
    var title: String

    @Parameter(title: "Due Date", description: "Optional due date for the task")
    var dueDate: Date?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        var components = URLComponents()
        components.scheme = "taskapp"
        components.host = "create"
        var queryItems = [URLQueryItem]()
        queryItems.append(URLQueryItem(name: "title", value: String(describing: title)))
        if let dueDate {
            queryItems.append(URLQueryItem(name: "dueDate", value: ISO8601DateFormatter().string(from: dueDate)))
        }
        if !queryItems.isEmpty { components.queryItems = queryItems }
        guard let url = components.url else {
            throw AppIntentError.custom(code: "URL_CONSTRUCTION_FAILED", message: "Failed to construct URL for intent")
        }
        await UIApplication.shared.open(url)
        // ProvidesDialog: Siri/Shortcutsでフィードバックを表示
        return .result(dialog: .init("Created task \"\(title)\""))
    }
}
```

> **Note**: URL schemeを使用する理由は、App IntentsがiOSの分離プロセスで実行される場合があり、直接MethodChannelを呼び出せないためです。URL schemeならアプリが完全に起動してからFlutter側で処理が実行されます。

### 高度な機能

#### Result Dialog Template

Intent実行後にSiri/Shortcutsでユーザーにフィードバックを表示：

```dart
@IntentSpec(
  identifier: 'CreateTaskIntent',
  title: 'Create Task',
  urlScheme: 'taskapp',
  urlAction: 'create',
  resultDialogTemplate: 'Created task "{title}"',  // Siriがこのメッセージを表示
)
```

`{paramName}` プレースホルダーは生成されたSwiftコードで実際のパラメータ値に置換されます。戻り値の型に `ProvidesDialog` が追加されます。

##### 読み上げ用と画面表示用を分ける

Siri は結果を読み上げるだけのこともあれば、画面にも出すこともあります。
`resultDialogSupportingTemplate` を足すとその2つに別の文言を与えられます。読み上げ側は、
画面を見れば分かる文脈まで含めて喋らせられます:

```dart
@IntentSpec(
  identifier: 'CompleteTaskIntent',
  title: 'Complete Task',
  resultDialogTemplate: 'I marked that task as completed',  // 読み上げ
  resultDialogSupportingTemplate: 'Completed',              // 画面表示
  resultDialogSystemImageName: 'checkmark.circle',          // 任意の SF Symbol
)
```

`IntentDialog(full:supporting:)` が生成されます。どちらのテンプレートも
`{paramName}` 補間に対応し、String Catalog にも載ります。

`resultDialogSystemImageName` が使うイニシャライザは iOS 17.2+ のため、生成コードは
`if #available(iOS 17.2, *)` で囲み、それ未満ではシンボル無しのダイアログに落とします
（Intent のデプロイメントターゲットは iOS 17.0 のままです）。

どちらのフィールドも `resultDialogTemplate` が前提です。片方だけを指定した場合は
黙って無視せず、コード生成エラーになります。

#### スニペットカード

Siri は結果の横にカードを出せます。App Intents はこれを SwiftUI で描くため Flutter
アプリからは渡せません。そこで `@IntentSpec(snippet:)` は固定レイアウトの記述を受け取り、
生成器が SwiftUI ビューに変換します:

```dart
@IntentSpec(
  identifier: 'com.example.app.taskSummary',
  title: 'Task Summary',
  resultDialogTemplate: 'You have {result.openCount} tasks left',
  snippet: SnippetTemplate(
    title: '{result.headline}',
    subtitle: 'Updated just now',
    systemImageName: 'checklist',
    rows: [
      SnippetRow(label: 'Open', value: '{result.openCount}'),
      SnippetRow(label: 'Done', value: '{result.completedCount}'),
    ],
  ),
)
```

プレースホルダは2系統あります:

| 記法 | 出典 | 実行モード |
|---|---|---|
| `{paramName}` | Intent のパラメータ | 全モード |
| `{result.key}` | Dart ハンドラが返す Map のキー | **FlutterBridge のみ** |

`{result.key}` はハンドラの戻り値を必要とし、それが返ってくるのは `perform()` が
FlutterBridge を呼ぶ場合だけです。URL scheme / foreground の Intent はアプリに引き渡して
ハンドラ実行前に return するため、そこで使うと**黙って空のカードを描くのではなく**
コード生成エラーになります。同じ記法は `resultDialogTemplate` でも使えます。

`{result.…}` を使う Intent では、生成された Dart がハンドラの戻り値を捨てずに
`intentResultPayload`（`Map` / `toJson()` を持つ値 / `null` を受け付ける）に通して返します。
他の Intent のハンドラは従来どおりです。

行ラベルはリテラルなので String Catalog でローカライズされます。値は実行ごとに補間される
ため対象外です。このレイアウトを超える表現が要る場合は `openAppWhenRun` でアプリ本体を
開いてください。

#### エンティティのカード

Siri は、どのタスクのことかを確かめるときなど、エンティティだけを見せることもあります。
ふだんはタイトル・サブタイトル・画像が出ます。27.3 SDK では、`@EntitySpec(snippet:)` に
同じテンプレートを渡すと、代わりにカードが出ます:

```dart
@EntitySpec(
  identifier: 'com.example.app.TaskEntity',
  title: 'Task',
  pluralTitle: 'Tasks',
  snippet: SnippetTemplate(
    title: '{title}',
    systemImageName: 'checklist',
    rows: [SnippetRow(label: 'Due', value: '{dueDate}')],
  ),
)
```

プレースホルダにはエンティティ自身のフィールドを書きます。使えるのは `@EntityTitle`、
`@EntitySubtitle`、`@EntityProperty` の付いた `String` / `int` / `double` / `DateTime` です。
Intent は実行されていないので、`{result.key}` は使えません。

- `--experimental=entity-snippet` を付けて生成します
  （[実験的生成の有効化](#実験的生成の有効化)）。iOS 27.3 より前では、これまでどおり
  タイトル・サブタイトル・画像が出ます。
- カードはシステムが前もって描いておき、アプリが動いていないときにアプリの外で見せる
  ことがあります。外で見えてよいものだけを入れてください。
- 小さいカードしか置けない場所では、タイトル・サブタイトル・画像が出ます。
- カードをタップするとアプリが開きます。

#### Parameter Summary

Shortcutsエディタでの表示を制御：

```dart
@IntentSpec(
  identifier: 'CreateTaskIntent',
  title: 'Create Task',
  parameterSummary: 'Create task {title}',  // Shortcuts UIで表示
)
```

`{paramName}` プレースホルダーは生成Swiftの `ParameterSummary` で `\(\.$paramName)` に変換されます。

#### 認証ポリシー

デバイスがロックされたままでも Intent を実行してよいか（Siri、Shortcuts、Spotlight など）を
指定します:

```dart
@IntentSpec(
  identifier: 'com.example.taskapp.taskSummary',
  title: 'Task Summary',
  authenticationPolicy: IntentAuthentication.requiresAuthentication,
)
```

生成される Intent に `static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication`
が追加されます。3 つの値は Swift の case と 1 対 1 で対応します:

| Dart | 挙動 |
|------|------|
| `IntentAuthentication.alwaysAllowed` | ロック中も含め、いつでも実行できます。 |
| `IntentAuthentication.requiresAuthentication` | 実行前にユーザーの認証が必要です。 |
| `IntentAuthentication.requiresLocalDeviceAuthentication` | 認証済みの Apple Watch など別のデバイスからのリクエストでも、Intent を実行するデバイス自体のロック解除を求めます。ロック中は暗号化されるデータをハンドラが読む場合に使います。 |

省略すると何も生成されず、システムのデフォルト（Apple のドキュメントでは `alwaysAllowed`）が
そのまま適用されます。`IntentAuthenticationPolicy` は iOS 16+ の API なので availability ガードは
生成されず、Intent は iOS 17.0 のままです。iOS 専用の設定で、Kotlin 生成器は無視します。

#### 検索キーワード

タイトルや説明に入っていない、使う人が思いつきそうな言葉を足せます:

```dart
@IntentSpec(
  identifier: 'com.example.taskapp.createTask',
  title: 'Create Task',
  description: 'Create a new task in your task list',
  searchKeywords: ['todo', 'reminder'],
)
```

`IntentDescription("…", searchKeywords: ["todo", "reminder"])` が生成されます。
ショートカットの編集画面の検索に使われ、Apple のツール用コーディングスキルによると、
Siri が[ツール](#siri-ai-ツールと-app-skills)を探すときにも使われます。
この init は iOS 16+ なのでフラグは不要です。キーワードは説明の一部なので
`description` が必須です。`--xcstrings` を付けると各キーワードが String Catalog の
キーになり、翻訳できます。Kotlin 生成器は無視します。

#### AppEnum サポート

選択式パラメータ用の列挙型定義：

```dart
@EnumSpec(identifier: 'com.example.taskapp.TaskPriority', title: 'Priority')
enum TaskPriority {
  @EnumCaseDisplay(title: 'High')
  high,
  @EnumCaseDisplay(title: 'Medium')
  medium,
  @EnumCaseDisplay(title: 'Low')
  low,
}
```

`@IntentParam` と組み合わせて使用：

```dart
@IntentParam(title: 'Priority', enumType: 'TaskPriority')
final TaskPriority priority;
```

適切な `typeDisplayRepresentation` と `caseDisplayRepresentations` を持つSwift `AppEnum` が生成されます。

各ケースには画像も付けられます。システムの SF Symbol か、アセットカタログの画像を指定します：

```dart
@EnumCaseDisplay(title: 'Home', systemImageName: 'house') // SF Symbol
home,
@EnumCaseDisplay(title: 'Team', imageName: 'team') // asset catalog image
team,
```

`@EntitySpec` にも、Entity 型に付ける同じ組み合わせ（`displaySystemImageName` と `displayImageName`）があります。1 つの宣言に両方を指定すると生成時にエラーになります。

## 実行モード

コードジェネレータは `@IntentSpec` の設定に基づいて、3つの実行モードのいずれかを自動選択します。各モードは、生成されるSwiftコードがFlutterアプリとどのように通信するかを決定します。

### モード選択

| 設定 | モード | ファイルパラメータ | ユースケース |
|------|--------|------------------|------------|
| `urlScheme` 設定あり | **URL Scheme** | 非対応 | 最も一般的。Deep linkでアプリを起動して処理。 |
| `supportedModes: foreground`、`urlScheme` なし | **Cache** | 対応 | `IntentFile`パラメータ（画像、ファイル）が必要な場合。 |
| どちらも未設定 | **FlutterBridge** | 対応 | バックグラウンド実行（Flutterエンジンが起動済みであることが前提）。 |

### URL Schemeモード

最も一般的なモードです。`urlScheme` と `urlAction` を設定すると有効になります:

```dart
@IntentSpec(
  identifier: 'com.example.createTask',
  title: 'Create Task',
  urlScheme: 'taskapp',    // アプリのURLスキーム
  urlAction: 'create',     // アクションセグメント (taskapp://create?...)
  resultDialogTemplate: 'Created task "{title}"',
)
class CreateTaskIntentSpec extends IntentSpecBase {
  @IntentParam(title: 'Title')
  final String title;

  const CreateTaskIntentSpec({required this.title});
}
```

生成されるSwiftコードは `UIApplication.shared.open(url)` で `taskapp://create?title=xxx` を開きます。Flutter側は `app_links` パッケージでこのURLを受信します（下記の [Deep Link受信](#deep-link受信-flutter側) を参照）。

**制限事項**: ファイルデータはURLクエリパラメータに含められません。ファイルパラメータが必要な場合はCacheモードを使用してください。

### Cacheモード (Foreground)

Intentのファイルパラメータ（`IntentFile`）を受け取る場合に使用します。`urlScheme` を設定せずに `supportedModes: IntentMode.foreground` を設定します:

```dart
@IntentSpec(
  identifier: 'com.example.createTaskWithImage',
  title: 'Create Task with Image',
  description: 'Create a new task with an optional image attachment',
  supportedModes: IntentMode.foreground,
  parameterSummary: 'Create task {title} {image}',
)
class CreateTaskWithImageIntentSpec extends IntentSpecBase {
  @IntentParam(title: 'Title', description: 'The title of the task')
  final String title;

  @IntentParam(
    title: 'Image',
    description: 'An image to attach to the task',
    isOptional: true,
    fileType: 'public.image',
  )
  final IntentFile? image;

  CreateTaskWithImageIntentSpec({required this.title, this.image});
}

Future<void> createTaskWithImageHandler({
  required String title,
  IntentFile? image,
}) async {
  // image?.path にはSwift側が書き込んだ一時ファイルのパスが入る
  await TaskRepository.instance.createTask(
    title: title,
    imagePath: image?.path,
  );
}
```

**動作フロー**:

```
Siri/Shortcuts → 生成されたAppIntent.perform()
  → IntentFileデータを一時ファイルに書き込み
  → AppIntentsPlugin.setPendingAction(identifier, params) を呼び出し
  → .result() を返す → iOS がアプリを起動 (supportedModes: .foreground)
  → Flutterエンジン起動 → ハンドラー登録
  → processPendingActions() がUserDefaultsから読み出し
  → 登録済みハンドラーにパラメータを配信
```

**必須**:
- AppDelegate で `AppIntentsPlugin.configure(appGroupIdentifier:)` を呼び出す（[iOSネイティブ設定](#3-iosネイティブ設定-appintentsbridge) を参照）
- `main()` で `configureStorage()` と `processPendingActions()` を呼び出す（[プラグインの使用](#プラグインの使用) を参照）

### FlutterBridgeモード (Background)

`urlScheme` も `supportedModes` も設定しない場合のデフォルトモードです:

```dart
@IntentSpec(
  identifier: 'com.example.quickLookup',
  title: 'Quick Lookup',
)
class QuickLookupIntentSpec extends IntentSpecBase {
  @IntentParam(title: 'Query')
  final String query;

  const QuickLookupIntentSpec({required this.query});
}
```

生成されるSwiftコードは `FlutterBridge.shared.invoke()` を通じて直接MethodChannelを呼び出します。

> **注意**: このモードはFlutterエンジンが既に起動していることが前提です。App Intentsは分離プロセス（`WFIsolatedShortcutRunner`）で実行される場合があり、その場合Flutterエンジンは利用できません。ほとんどのユースケースでは、URL SchemeモードまたはCacheモードを推奨します。

### ファイルパラメータ (IntentFile)

`@IntentParam(fileType:)` を使用してSiri/Shortcutsからファイル入力を受け取ります:

```dart
@IntentParam(
  title: 'Photo',
  isOptional: true,
  fileType: 'public.image',  // UTType識別子
)
final IntentFile? photo;
```

`IntentFile` クラスのプロパティ:
- `path` — 一時ファイルパス（Swift側が書き込み）
- `mimeType` — MIMEタイプ（例: `image/jpeg`）、nullable
- `filename` — 元のファイル名、nullable

一般的なUTType識別子: `public.image`, `public.movie`, `public.audio`, `public.data`, `public.pdf`

ファイルパラメータは **Cacheモード** (`urlScheme` なしの `supportedModes: IntentMode.foreground`) が必要です。Androidでは、生成されるKotlinコードで `IntentFile` は `String`（ファイルURI）にマッピングされます。

## Deep Link受信 (Flutter側)

生成されたSwift IntentからのURL schemeを受信するため、`app_links`パッケージを使用します。

### セットアップ

```yaml
# pubspec.yaml
dependencies:
  app_links: ^6.3.3
```

### Info.plist設定

```xml
<!-- ios/Runner/Info.plist -->
<key>CFBundleURLTypes</key>
<array>
    <dict>
        <key>CFBundleTypeRole</key>
        <string>Editor</string>
        <key>CFBundleURLName</key>
        <string>com.example.app</string>
        <key>CFBundleURLSchemes</key>
        <array>
            <string>taskapp</string>  <!-- アプリ固有のスキーム -->
        </array>
    </dict>
</array>
<key>FlutterDeepLinkingEnabled</key>
<false/>  <!-- app_linksパッケージを使う場合はfalse -->
```

### Flutter実装

```dart
import 'package:app_links/app_links.dart';

class _MyAppState extends State<MyApp> {
  late AppLinks _appLinks;

  @override
  void initState() {
    super.initState();
    _initAppLinks();
  }

  Future<void> _initAppLinks() async {
    _appLinks = AppLinks();

    // アプリ起動時の初期リンク
    final initialUri = await _appLinks.getInitialLink();
    if (initialUri != null) {
      _handleDeepLink(initialUri);
    }

    // アプリ実行中のリンク
    _appLinks.uriLinkStream.listen((uri) {
      _handleDeepLink(uri);
    });
  }

  void _handleDeepLink(Uri uri) {
    switch (uri.host) {
      case 'create':
        // taskapp://create?title=xxx&dueDate=xxx
        _handleCreateTask(uri.queryParameters);
        break;
      case 'complete':
        // taskapp://complete?taskId=xxx
        _handleCompleteTask(uri.queryParameters);
        break;
    }
  }
}
```

## プラグインの使用

### ハンドラーの初期化

`main.dart`で生成された初期化関数を呼び出します。各specファイルは独自の `initializeXxxAppIntents()` 関数を生成し、Intentハンドラー、Entityクエリハンドラー、推奨Entityハンドラーを登録します。

```dart
import 'package:app_intents/app_intents.dart';
import 'intents/create_task_intent.dart';
import 'intents/create_task_with_image_intent.dart';
import 'entities/task_entity.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // App Group ストレージを設定（iOS、cache モードで必須）。
  // AppDelegate.swift の appGroupIdentifier と一致させること。
  await AppIntents().configureStorage(
    appGroupIdentifier: 'group.com.example.app',
  );

  // Intent/Entityハンドラーを登録（生成コード）
  initializeCreateTaskAppIntents();
  initializeCreateTaskWithImageAppIntents();
  initializeTaskEntityAppIntents();

  // Cache実行モードに必要:
  // setPendingAction()によりUserDefaultsに保存されたアクションを読み出し、
  // 登録済みハンドラーにexecuteIntent経由で配信する。
  AppIntents().processPendingActions();

  // アプリ実行中に到着するペンディングアクションを監視。
  // Flutter初期化後にIntentが発火した場合に対応。
  AppIntents().pendingActionsStream.listen((identifier) {
    AppIntents().processPendingActions();
  });

  runApp(MyApp());
}
```

> **Note**: `processPendingActions()` はCache実行モード（`urlScheme` なしの `supportedModes: IntentMode.foreground`）を使用する場合に必要です。ペンディングアクションが存在しなくても呼び出しは安全です。

### 初期化順序 (コールドスタート)

`processPendingActions()` を使用する場合、`main()` での初期化順序が重要です。Intentハンドラーは `processPendingActions()` を呼び出す**前に**登録する必要があります。そうしないと、ペンディングアクションがディスパッチされてもハンドラーが受信できません。

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 0. App Group ストレージを設定（最初に行う必要がある）
  await AppIntents().configureStorage(
    appGroupIdentifier: 'group.com.example.app',
  );

  // 1. すべてのハンドラーを先に登録
  initializeCreateTaskAppIntents();
  initializeTaskEntityAppIntents();

  // 2. その後でペンディングアクションを処理（登録済みハンドラーにディスパッチ）
  AppIntents().processPendingActions();

  // 3. 今後のペンディングアクションをリッスン
  AppIntents().pendingActionsStream.listen((_) {
    AppIntents().processPendingActions();
  });

  runApp(MyApp());
}
```

> **警告**: Cacheモードを使用する場合、ウィジェットの `initState()` やその他のライフサイクルコールバック内でIntentハンドラーを登録しないでください。コールドスタート時、`processPendingActions()` はウィジェットツリーが構築される前に実行されるため、ウィジェットレベルのハンドラーはまだ登録されていません。常に `main()` で `processPendingActions()` を呼ぶ前にハンドラーを登録してください。

> **バッファリング**: `pendingActionsStream` はネイティブ側で `FlutterEventChannel` のバッファードプッシュを使用するため、Dartリスナーがアタッチされる前に到着したイベントは失われません。一方、`registerIntentHandler` で登録するハンドラーはバッファリング**されません**。`processPendingActions()` がディスパッチした時点でハンドラーが未登録なら、そのハンドラーは実行されません。その時点でネイティブ側はアクションを消費済みなので、ハンドラーは `main()` で登録してください。

> **Android**: 保留中アクションは iOS のみの仕組みです。Android の `pendingActionsStream` はリスナーを受け付けますが何も流さず、`processPendingActions()` は `false` を返します。上のリスナーに `Platform.isIOS` のガードは不要です。

### コールドスタートでの Intent からの画面遷移

コールドスタートでは `registerIntentHandler` と `onIntentExecution` の振る舞いが
異なり、Intent への反応が画面遷移のときにこの違いが効いてきます:

| | 設定する場所 | コールドスタート |
|---|---|---|
| `registerIntentHandler` | `main()`（`processPendingActions()` より前） | 間に合えば実行される |
| `onIntentExecution` | どこでも（ウィジェット内も可） | 最初の購読者にリプレイされる |

画面遷移にはルーターか `BuildContext` が必要で、どちらも `main()` にはありません。
そこで、処理（タスク作成やデータ保存）はハンドラーで行い、画面遷移はルーターを
持つウィジェットの `onIntentExecution` リスナーで行います。`onIntentExecution` は、
**一度も**リスナーが付いていない間に発行されたリクエストを最大16件保持し、最初の
購読者に順番どおりリプレイします:

```dart
class _AppShellState extends State<AppShell> {
  StreamSubscription<IntentExecutionRequest>? _intents;

  @override
  void initState() {
    super.initState();
    // コールドスタートでは、このウィジェットができる前に main() の
    // processPendingActions() がディスパッチした Intent もここで受け取れる。
    _intents = AppIntents().onIntentExecution.listen((request) {
      if (request.identifier == 'com.example.openTask') {
        router.go('/tasks/${request.params['taskId']}');
      }
    });
  }

  @override
  void dispose() {
    _intents?.cancel();
    super.dispose();
  }
}
```

リプレイを受け取るのは最初の購読者だけです。`main()` のロガーなど別の箇所が先に
`onIntentExecution` を購読していると、リプレイはそちらに流れ、ウィジェットには以降の
リクエストしか届きません。その場合は先に付けたリスナーから自前で転送してください。
一度でもリスナーが付いたあとは、通常の broadcast stream と同じく誰も聞いていない
リクエストは破棄されます。数分後に開いた画面が古い Intent で遷移することはありません。
バッファはメモリ上だけにあり、再起動をまたいでは残りません。

### App Shortcutsパラメータの更新

AppDelegate から `AppShortcuts.registerParameterUpdater()` を呼んでください
（[エンティティパラメータを含むショートカット](#エンティティパラメータを含むショートカット)
参照）。エンティティパラメータを含むフレーズには必須です。起動時と、エンティティ
キャッシュへの書き込みのたびにパラメータを更新します。キャッシュへの書き込みなしに
エンティティが変わる場合は、Dart から更新します:

```dart
// Dart の suggested-entities ハンドラーが返すデータが変わったあとで。
await AppIntents().updateAppShortcutParameters();
```

iOS では、AppDelegate で updater を登録していないと、コード
`SHORTCUT_UPDATER_NOT_CONFIGURED` の `PlatformException` を投げます。配線漏れが
「ショートカットが黙って表示されない」ように見えるのを防ぐためです。Android では
何もしません。

## IntentValueQuery (#51) — 構造化検索

> **実験的機能ではありません。** `IntentValueQuery` はリリース済み SDK に iOS 26.0 で
> 宣言されているため、クエリ型は既定で生成されます（`@available(iOS 26.0, *)` で
> ガード、`#if` も `--experimental` フラグも不要）。
> `--experimental=value-query` は互換のため受け付けますが no-op として通知します。

事前インデックスが難しいコンテンツ（大規模・サーバーサイド・高頻度更新）向けに、
`IntentValueQuery` は検索入力を受け取り一致エンティティを返します。エンティティ単位で
`valueQuery: true` を指定し、`<entity>ValueQuery` という名前のハンドラを定義します:

```dart
@EntitySpec(
  identifier: 'com.example.app.ProductEntity',
  title: 'Product',
  pluralTitle: 'Products',
  valueQuery: true,
)
class ProductEntitySpec extends EntitySpecBase<Product> { /* ... */ }

// 同じ spec ファイル内のハンドラ（システムのテキストクエリを受け取る）:
Future<List<Product>> productEntityValueQuery(String input) async {
  return ProductRepository.instance.search(input);
}
```

生成 Dart がハンドラを自動登録します。ネイティブ側では value-query executor を配線します
（[ネイティブ配線](#実験的ブリッジのネイティブ配線)参照）。ビジュアル（カメラ/スクリーン
ショット、`SemanticContentDescriptor`）版は**対象外**で、ネイティブ完結（別途管理）です。

## ターゲット間で Intent を共有する（`AppIntentsPackage`）

生成した Intent をアプリターゲットと Extension（Widget 等）の両方から使いたい場合は、
同じファイルを両ターゲットにコンパイルするのではなく、**共有 Swift パッケージ**に置いて
両方がリンクします。同じ Intent 型が2つあると `Metadata.appIntents` に重複し、iOS が
intent を解決できなくなります。

**Xcode 既定の静的リンクなら、パッケージ用のフラグは付けないでください。** 共有パッケージに
普通に生成するだけで、リンクした各ターゲットにメタデータがマージされます:

```bash
# 共有パッケージ側 — 静的リンク（Xcode SPM の既定）
dart run app_intents_codegen:generate_swift \
  -o ../SharedIntents/Sources/SharedIntents
```

エンティティ、App Shortcut、フォアグラウンドの Intent があるファイルは `app_intents` を import
するので、リンクできるのは Flutter をリンクするターゲットだけです。そうでない Widget
Extension では `generate_widget_swift` を使ってください。

共有パッケージを**動的**リンク境界越しに使う場合（dynamic framework / `type: .dynamic`
の product）に限り、宣言を足します:

```bash
# 動的リンク専用 — 静的リンクのターゲットでは使わない（後述）
# 共有パッケージ側
dart run app_intents_codegen:generate_swift \
  -o ../SharedIntents/Sources/SharedIntents \
  --app-intents-package SharedIntentsPackage

# 利用側ターゲット
dart run app_intents_codegen:generate_widget_swift \
  -o ios/TaskWidget/GeneratedIntents \
  --app-group group.com.example.app \
  --storage-identifier com.example.app \
  --app-intents-package TaskWidgetAppIntentsPackage \
  --include-package SharedIntents.SharedIntentsPackage
```

`--include-package` はモジュール修飾名を取り、接頭辞が `import` になります。

**この宣言が何をして何をしないか。** あるターゲットが別モジュールの Intent を見えるか
どうかは**リンクの形**で決まり、この宣言では決まりません。Xcode の SPM は既定で静的
リンクで、静的リンクした依存先の抽出済みメタデータは宣言ゼロで利用側にマージされます。
宣言が生むのは**動的**リンク境界で必要になる `extract.packagedata` のエントリだけです
（Apple の案内も「静的ライブラリにコンパイルされていないコードを参照するとき」という
条件付き）。メタデータに型が出てこない場合に見るべきはターゲットメンバシップとリンク
形態であって、`includedPackages` の足し引きでは変わりません。

2点だけ注意:

- 宣言は**1ターゲットにつき1つ**。メインターゲットでの重複宣言が Shortcuts の intent
  ルーティングを壊した事例があります。
- `@AppShortcutsProvider` は**アプリターゲット直下**に置いてください。パッケージ内に移すと
  自動ショートカットが 0 件になります。

> **静的リンク構成では App Intents Package を宣言しないでください。**
> 姉妹プロジェクトで、この宣言を入れたビルドが **App Store / TestFlight 経由の
> インストールでだけ** App Intents を一切取り込まれなくなる事象が起きました。
> 「ショートカットが1つ出ない」ではなく、**ショートカットアプリにアプリ名すら出ない**
> 状態で、同じビルドを Xcode から実行すると正常でした。ビルド二分で宣言を足した
> コミットまで確定しています。この宣言が出荷バンドルに足すのは
> `extract.packagedata` だけで、中身は `includedPackages` の**マングル名**です
> — App Intents メタデータの中で型を実行時にマングル名で引く唯一の経路で、失敗した
> ときの巻き添えがバンドル全体になりうる箇所です。`STRIP_SWIFT_SYMBOLS` が効くのも
> 配布ビルドだけです。
>
> 静的リンクなら宣言**なし**で既にメタデータはマージされるので、そこに宣言を足すのは
> リスクだけで利得がありません。これらのフラグは**動的リンク境界を跨ぐとき**にだけ
> 使ってください。宣言を外した TestFlight ビルドで App Intents が再び取り込まれることも
> 確認済みです。

## WWDC26 実験的機能（opt-in）

codegen は WWDC26 の App Intents API（iOS 26.4 / iOS 27+）を出力できます。これらの
シンボルは**安定 SDK に存在しない**ため、**opt-in・デフォルト OFF** であり、生成された
Swift は `#if APP_INTENTS_WWDC26` で囲まれビルド設定からも切り替えられます。既存の安定
出力は変わりません。

### 実験的生成の有効化

```bash
# マスタースイッチ + 機能選択（カンマ区切り）。マスター OFF なら一切出力しない。
dart run app_intents_codegen:generate_swift \
  --experimental-wwdc26 \
  --experimental=value-representation,donation,long-running,app-schema,ownership,rich-types,reindexing,tool,property-description,generable,authentication-policy,entity-snippet
```

出力された WWDC26 形をコンパイルするには、Xcode のターゲットの **Active Compilation
Conditions**（Swift フラグ）に `APP_INTENTS_WWDC26` を追加します。未設定なら生成された
`#else`（安定）分岐がコンパイルされる — つまり実験的 codegen を有効にしてもフラグ未設定の
プロジェクトはそのままビルドできます。

| フラグ | 機能 |
|------|---------|
| `app-schema` | `@AppEntity/@AppIntent/@AppEnum(schema:)` ドメイン準拠 (#49) |
| `ownership` | `@EntitySpec(ownership:)` による `OwnershipProvidingEntity` 準拠 (#55) |
| `long-running` | `LongRunningIntent` / `CancellableIntent` / 実行ターゲット (#52) |
| `rich-types` | ネイティブ `Duration` / `PersonNameComponents` / `EntityCollection` / `@UnionValue` パラメータ (#53)、union を返す value query (#133) |
| `value-representation` | `ValueRepresentation` によるアプリ間エンティティ export / import (#54, #129) |
| `donation` | `SyncableEntity`（dual id 含む #132） + `RelevantEntities` ドネーション (#55, #133) |
| `reindexing` | `IndexedEntityQuery` — システムからの再インデックス要求 (#133) |
| `tool` | `@IntentSpec(tool: true)` による `ToolIntent` 準拠 — Siri が呼べるツールになる（27.3 SDK、#200） |
| `property-description` | `@EntityProperty(description:)` を `@Property(title:description:)` として生成 — そのエンティティは iOS 27.3 以降になる（27.3 SDK、#200） |
| `generable` | `@GenerableEntitySpec` を `@AppEntity(.generable)` として生成 — Siri が依頼の文から値を埋める（27.3 SDK、#200） |
| `authentication-policy` | `@EntitySpec` と `@EntityProperty` の `authenticationPolicy` — そのエンティティは iOS 27.3 以降になる（27.3 SDK、#200） |
| `entity-snippet` | `@EntitySpec(snippet:)` による `SnippetRepresentableEntity` 準拠 — Siri がエンティティを見せるときのカード（27.3 SDK、#202） |

#### 27.3 SDK が必要な機能

`video` スキーマドメイン、`ToolIntent`、プロパティの説明文、generable エンティティ、
エンティティのカードは iOS 27.3 SDK で追加されました。
生成コードは
`#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2)` で囲まれます。後半は
27.3 SDK 以降で真になります（27.2 の AppIntents は 301.1 で、Swift コンパイラは同じなので
`compiler(>=)` では区別できません）。古い SDK では、追加の設定なしで安定形がコンパイル
されます。

- `@IntentSpec(tool: true)` は、iOS / macOS / visionOS 27.3 で
  `extension <Intent>: ToolIntent {}` を足します（watchOS / tvOS は対象外）。構造体
  そのものは変わらないので、ほかの環境では普通の Intent として動きます。FlutterBridge
  （バックグラウンド）モードが必要です。`schema` と併用できるのは、Siri が自分では
  呼ばないもの（`books` / `browser` / `files` / `journal` / `presentation` / `reader` /
  `spreadsheet` / `whiteboard` / `wordProcessor`）だけです。ほかのスキーマと組み合わせると
  ターゲットの App Intents メタデータがビルドで落ちるので、生成時のエラーになります。
  [Siri AI: ツールと app skills](#siri-ai-ツールと-app-skills)
  も見てください。
- `@EntityProperty(description:)` を付けると、そのエンティティは iOS 27.3 以降になります。
  [エンティティのプロパティの説明文](#エンティティのプロパティの説明文)を見てください。
- エンティティやプロパティに `authenticationPolicy` を付けた場合も、そのエンティティは
  iOS 27.3 以降になります。[プロパティを認証で守る](#プロパティを認証で守る)を見てください。
- `@GenerableEntitySpec` は、iOS / macOS / visionOS 27.3 では `@AppEntity(.generable)`、
  ほかでは普通の `TransientAppEntity` になります。
  [Siri が値を埋める型](#siri-が値を埋める型)を見てください。
- `@EntitySpec(snippet:)` は 27.3 で準拠を 1 つ足すだけで、エンティティそのものは
  変わりません。[エンティティのカード](#エンティティのカード)を見てください。
- `video` のエンティティ、説明文や認証の指定の付いたエンティティ（`rich-types` ではそれらを含む union も）、generable
  エンティティを受け取る Intent は、一緒に 27.3 の分岐へ移ります。その App Shortcut は
  `if #available(iOS 27.3, *)` で囲まれます。同じように、`schema` 付きのエンティティや
  enum を受け取る Intent は、`app-schema` を有効にすると iOS 27.0 からになります。`indexingKey` 付きの
  エンティティを受け取る Intent は、実験的な生成を使うかどうかに関係なく iOS 18.4 からです。

### Siri AI: ツールと app skills

27.3 から、システムのスキーマに当てはまらない Intent も、`@IntentSpec(tool: true)` で
ツールにすると Siri AI が呼べます。Apple はこれを
[Siri AI Developer Preview](https://developer.apple.com/documentation/appintents/siri-ai-developer-preview)
と呼んでいます:

- **動く場所**: Apple Intelligence に対応した端末の iOS / iPadOS / macOS / visionOS 27.3
  以降で、開発用プロファイルで署名したビルドと、TestFlight の内部テスターだけです。
  外部テスターと App Store では無視されるので、同じコードをそのまま出荷できます。
- **App Shortcuts**: ツールを 1 つでも足すと、App Shortcuts は Siri から使えなくなります。
  ショートカットでできていたことを、ツールでもできるようにしてください。Spotlight や
  アクションボタンでは使われ続けるので、ショートカットは消さないでください。

#### よいツールの書き方

Siri は文章を手がかりにツールを選び、値を埋めます。アプリを知らない人に向けて書きます:

- Intent とすべての `@IntentParam` に `title` と `description` を付け、値の形式・範囲・
  単位を書く。
- 1 文で頼める操作を選ぶ。ショートカットの途中でしか意味がない手順や、支払いのように
  本人が始めるべき操作はツールにしない。
- 自分のエンティティを探すだけのツールは作らない。Siri は Spotlight（`indexed: true`）や
  `enumerable: true` から自分で探します。

Xcode 27.3 には、ビルドしたアプリを読んで、説明のないパラメータのように Siri が迷う文章を
教えてくれるツールがあります:

```bash
flutter build ios --simulator
xcrun sirimetadataanalyzer build/ios/iphonesimulator/Runner.app
```

`--language ja` を付けると翻訳した文章を調べます。英語だけを見る決まりもあるので、付けない
ほうも実行してください。知らせるだけで、指摘があっても CI は
失敗しません。`--format json` の出力を使えば自分で判定できます。

依頼に対して Siri が実際に何をするかは、Apple の
[Siri Evaluations](https://developer.apple.com/documentation/sirievaluations) で会話の台本を
実機に流して確かめられます。生成される Intent とエンティティは普通の Swift の型なので、
Apple の手順がそのまま使えます。

#### エンティティのプロパティの説明文

Siri は、プロパティのタイトルと説明文を手がかりに、アプリの中身と依頼を結び付けます。
`@EntityProperty` を付けたフィールドはシステムに公開されるので、何が入っているかを
`description` に書きます:

```dart
@EntityProperty(title: 'Rating', description: 'Stars from 1 to 5')
final int rating;
```

`--experimental=property-description` を付けると
`@Property(title: "Rating", description: "Stars from 1 to 5")` になります。この init は
iOS 27.3 以降で、Swift の構造体は格納プロパティが使う API より古い OS には出せません。
そのため、`APP_INTENTS_WWDC26` を設定して 27.3 SDK でビルドすると、そのエンティティと、
それを受け取る Intent・App Shortcut は iOS 27.3 以降だけのものになります。選ぶのは
エンティティごとです。古い OS の人にも使わせたいエンティティには、説明文を付けないで
ください。理由は [ADR 0012](adr/0012-entity-property-description.md) にあります。

Android では、`@EntityId` / `@EntityTitle` / `@EntitySubtitle` のフィールドに付けた説明文が、
生成される KDoc の文に置き換わります。フラグは要りません。

#### プロパティを認証で守る

iOS 27.3 からは、システムがプロパティを読む前に認証を求められます:

```dart
@EntityProperty(
  title: 'Balance',
  authenticationPolicy: IntentAuthentication.requiresAuthentication,
)
final double balance;
```

`@EntitySpec(authenticationPolicy:)` を付けると、そのエンティティの `@EntityProperty` 全部の
最低限になります。プロパティごとに、より厳しくすることもできます。

- この指定を出せないビルドでは、守りたいプロパティはシステムから見えなくなります。
  `--experimental=authentication-policy`、`APP_INTENTS_WWDC26`、27.3 SDK のどれかが無い
  ビルドのことです。確認なしで表に出ることはありません。
- id・タイトル・サブタイトル・画像はエンティティを見分けるためのもので、いつも渡されます。
  人に見せたくない値は入れないでください。
- これらに指定を付けると生成時のエラーになります。`indexingKey` / `@EntityExportField` /
  `@EntityStableId` を付けたフィールドを守ろうとしたときも同じです。Spotlight やほかのアプリ、
  識別子には、確認なしで値が渡るためです。
- この指定が効くのは、システムがエンティティから読む値です。Intent が返す値は
  `@IntentSpec(authenticationPolicy:)` でも守ってください。
- 説明文と同じように、この指定が入ったビルドでは、エンティティと、それを受け取る Intent は
  iOS 27.3 以降だけのものになります。

#### Siri が値を埋める型

「金曜に羽田から札幌への便」のように、1 文からいくつもの値が要るツールがあります。
それらを `@GenerableEntitySpec` を付けたクラスにまとめると、Siri が説明文を手がかりに
フィールドを埋めます:

```dart
@GenerableEntitySpec(
  title: 'Flight Search',
  displayTemplate: '{origin} to {destination}',
)
class FlightSearch {
  @EntityProperty(title: 'Origin', description: 'IATA code of the departure airport')
  final String origin;

  @EntityProperty(title: 'Destination', description: 'IATA code of the arrival airport')
  final String destination;

  @EntityProperty(title: 'Date', description: 'The day to depart')
  final DateTime? date;

  const FlightSearch({required this.origin, required this.destination, this.date});
}

@IntentSpec(
  identifier: 'com.example.searchFlights',
  title: 'Search Flights',
  description: 'Finds flights between two airports',
  tool: true,
)
class SearchFlightsIntent extends IntentSpecBase {
  @IntentParam(title: 'Search')
  final FlightSearch search;

  const SearchFlightsIntent({required this.search});
}
```

ハンドラーには `FlightSearch` が届きます。生成される `flightSearchFromMap` が、名前なし
コンストラクターにプロパティごとの名前付き引数を渡して組み立てます。クラスと Intent を
別のファイルに置くときは、クラスのファイルにも `part` を書き、Intent のファイルから
import してください。入れ子のクラスを別のファイルに置くときも同じで、それを持つクラスの
ファイルから import します。

- 依頼の中にしかない値に使います。アプリがすでに持っているものは `@EntitySpec` の
  エンティティで受け取ると、Siri が値を作らずに探してくれます。
- `@EntityProperty` にはすべて `description` が要ります。型は `String` / `int` / `double` /
  `bool` / `DateTime` / `@EnumSpec` の enum、別の `@GenerableEntitySpec` のクラス、または
  そのどれかの `List` で、null 許容にもできます。自分自身を含むクラスは作れません。
  `@EntitySpec` のエンティティは使えないので、それだけの `@IntentParam` として受け取ります。
- Siri が値を間違えることもあります。ほかの入力と同じように、ハンドラーで確かめてください。
- Intent は FlutterBridge（バックグラウンド）モードにします。
- `--experimental=generable` を付け、`APP_INTENTS_WWDC26` を設定して 27.3 SDK でビルド
  すると、このクラスとそれを受け取る Intent は iOS 27.3 以降だけのものになります。理由は
  プロパティの説明文と同じです。

Android では、説明文を KDoc に持つ `@AppFunctionSerializable` の data class になり、AI
エージェントも同じように値を埋められます。フラグは要りません。

#### App skills

app skill は、何手順もかかる依頼でツールをどう組み合わせるかを Siri に伝える Markdown
ファイルです。どのツールを優先するか、先に何を聞くか、何を避けるかを書きます。手引きで
あって、決まった順に実行されるスクリプトではありません。Xcode プロジェクトの一部なので、
codegen が生成するものはありません:

1. Xcode 27.3 以降で `ios/Runner.xcworkspace` を開く。
2. **File > New > File from Template** の Resource から **Skills Bundle** を選ぶ。名前は
   `Skills` のまま、ターゲットは **Runner** にする。Copy Bundle Resources には Xcode が
   入れてくれます。
3. スキルごとにフォルダを 1 つ作り、`SKILL.md` を 1 つだけ入れる:

```
ios/Skills.skillsbundle/
└── Skills/
    └── plan-day/
        └── SKILL.md
```

```markdown
---
name: plan-day
description: Plans the day by picking open tasks and giving each one a due time.
---
Look at the open tasks first. Ask which ones matter today before you change
anything. Then set a due time for each task the person picked, one at a time,
and finish by reading the plan back.
```

- `name` はフォルダ名と同じにする。1〜64 文字の英小文字・数字・ハイフンで、ハイフンは
  連続させず、先頭と末尾にも置かない。
- `description` は 1 行、1,024 文字まで。スキルを使うかどうかを、Siri はここだけを読んで
  決めます。
- 本文は 1 万文字まで。ツールは Swift の名前ではなく、何をするか（「タスクを作るツール」）で
  書く。Siri がすでに持っているタイトルや説明は繰り返さない。
- frontmatter のほかの項目や、ほかのファイルは入れない。`.skillsbundle` はターゲットに
  1 つ、スキル名はアプリ・拡張・埋め込みフレームワーク全体で重ならないようにする。

検証はビルド時に Xcode がします。エラーが 1 つでもあるか、Copy Bundle Resources に入って
いないと、スキルは **1 本も**出荷されません。ビルドログと、できあがった `Runner.app` に
`Skills.skillsbundle` があることを確かめてください。動くのは実機だけで、シミュレータでは
動きません。詳細:
[Orchestrating complex actions with app skills](https://developer.apple.com/documentation/appintents/orchestrating-complex-actions-with-app-skills)

### App Schema (#49) — カタログの利用

スキーマを渡すと、Siri/Apple Intelligence が既知の語彙でエンティティ/インテントを理解
します:

```dart
@EntitySpec(
  identifier: 'com.example.app.BoardEntity',
  title: 'Board',
  pluralTitle: 'Boards',
  schema: 'whiteboard.board',
  indexed: true, // 下の「検索できるエンティティ」を参照
)
class BoardEntitySpec extends EntitySpecBase<Board> {
  @EntityId()
  final String id;

  @EntityTitle()
  final String title;

  @EntityProperty(title: 'Created')
  final DateTime creationDate;

  @EntityProperty(title: 'Modified')
  final DateTime lastModificationDate;

  BoardEntitySpec({
    required this.id,
    required this.title,
    required this.creationDate,
    required this.lastModificationDate,
  });
}

@IntentSpec(
  identifier: 'com.example.app.renameBoard',
  title: 'Rename Board',
  schema: 'whiteboard.updateBoard',
)
class RenameBoardIntentSpec extends IntentSpecBase {
  @IntentParam(title: 'Board', entityType: 'BoardEntitySpec')
  final String target;

  @IntentParam(title: 'Title', isOptional: true)
  final String? title;

  RenameBoardIntentSpec({required this.target, this.title});
}
```

フィールドの名前は自由に決めるものではなく、スキーマに合わせます。求められるプロパティや
パラメータは、スキーマごとの
[Apple のページ](https://developer.apple.com/documentation/appintents/app-schema-domains)に
載っています。`app-schema` を有効にすると、`generate_swift` はその一覧の写しと宣言を見比べて、足りないものを名前つきで
警告します。足りなくても Swift のコンパイルは通り、ビルドの最後、Xcode が App Intents の
メタデータを書き出すところで初めて止まるので、警告が出たら直してください
（`Missing required property 'title' from AppSchemaEntity 'video.movie'`）。

- **省略できる項目も含めて、全部を宣言します。** 値は空でもかまいませんが、宣言は必要で、
  null を許すかどうかもスキーマと同じにします。エンティティには独自のプロパティを足せます。
  Intent に足せるのは、省略できるパラメータだけです。
- **検索できるエンティティ**: スキーマつきの Intent が受け取る、スキーマつきのエンティティには、
  Siri が名前で探せるように `indexed: true` か `valueQuery: true` が必要です。
  `enumerable: true` だけでは足りません。
- enum と union のケースは見比べません。
- このパッケージがまだ生成できないものを求めるスキーマも多くあります。文字やファイルの
  リスト、`AttributedString`、人物、ほかのエンティティを持つプロパティ、値を返す Intent
  などです。警告に「not supported by this package」と出たら、対応するまで `schema:` を
  外してください。Intent はショートカットでそのまま使えます。
- `AppSchemas.<domain>.<schema>` には `messages` / `mail` / `photos` / `system` / `video` の
  主なものがあり、ほかも `'domain.schema'` の文字列で渡せます。カタログにあるのは名前が
  正しいという意味で、いま満たせるとは限りません。`messages.message` と `video` の大半は
  まだ満たせません。
- `video`（iOS / tvOS / visionOS 27.3）は 27.3 SDK でだけコンパイルされます。

### アプリ間エンティティ export (#54)

エンティティをシステム標準型として export し、他アプリが受け取れるようにします。MVP は
`IntentPerson`（エンティティの id/title から構築）として export します:

```dart
@EntitySpec(
  identifier: 'com.example.app.ContactEntity',
  title: 'Contact',
  pluralTitle: 'Contacts',
  exportAs: EntityExportType.person,
)
class ContactEntitySpec extends EntitySpecBase<Contact> { /* ... */ }
```

**場所**として export する場合は表示ロールでは表現できない位置情報が要るので、
`@EntityExportField` でフィールドを指定します:

```dart
@EntitySpec(
  identifier: 'com.example.app.StoreEntity',
  title: 'Store', pluralTitle: 'Stores',
  exportAs: EntityExportType.place,
)
class StoreEntitySpec extends EntitySpecBase<Store> {
  @EntityId final String id;
  @EntityTitle final String name;              // commonName になる
  @EntityExportField(EntityExportRole.latitude) final double? lat;
  @EntityExportField(EntityExportRole.longitude) final double? lng;
  @EntityExportField(EntityExportRole.address) final String? address;
  // …
}
```

座標のペアと住所は、どちらか一方だけでも構いません（緯度だけ・経度だけは生成時エラー）。
export フィールドは生成エンティティの通常の格納プロパティになり、クエリが返すのと同じ
エンティティ辞書から読み戻されるので、**キャッシュ投影にも含めてください**。含めないと
export 時に nil になり、そのフレーバーは提示されません。

`ValueRepresentation` を伴う `Transferable` 準拠が生成されます。export はシステム向き
（Flutter 往復なし）のため、ネイティブ配線は不要です。

**カタログは SDK 側で閉じています。** `ValueRepresentation(exporting:)` は
`IntentPerson` と `_SystemIntentValue` 準拠型にしか存在しません。手が伸びそうな型で言うと
`PlaceDescriptor` は使えて、`IntentCurrencyAmount` / `IntentFile` / `EntityCollection` は
**使えません** — SDK に型はあるが export はできないので、enum のケースも用意していません。

### アプリ間エンティティ import (#129)

`importable: true` を足すと、他アプリから渡ってきたシステム標準型を受け取れます。
どのエンティティに対応するかはアプリのデータ次第なので、生成される `importing:`
クロージャは Dart に問い合わせます:

```dart
@EntitySpec(
  identifier: 'com.example.app.ContactEntity',
  title: 'Contact', pluralTitle: 'Contacts',
  exportAs: EntityExportType.person,
  importable: true,
)
class ContactEntitySpec extends EntitySpecBase<Contact> { /* ... */ }
```

```dart
AppIntents().registerValueImportHandler(
  'com.example.app.ContactEntity',
  (value) async {
    // value['kind'] は 'person' | 'place'。残りは平坦化された値
    // （person: displayName / nameComponents / handle、
    //   place: commonName / address / latitude / longitude）
    final match = await contacts.findByName(value['displayName'] as String?);
    return match?.toJson();   // null なら import を辞退
  },
);
```

`null` を返すと生成された `importing:` クロージャが throw し、import を辞退します（でっち上げのエンティティを作らない）。
その場で新規作成して、作ったものの Map を返すのも正しい答えです。

### ドネーションと発見性 (#55)

**SyncableEntity** — エンティティの `@EntityId` が既にデバイス間で安定（例: サーバー
UUID）な場合に `syncable: true` を指定すると、会話がデバイス間を移動しても Siri が一貫
して参照できます:

```dart
@EntitySpec(identifier: '…', title: '…', pluralTitle: '…', syncable: true)
```

id が**ローカル**で、別に付くサーバー側 id が安定 id であるケースでは、そのフィールドに
`@EntityStableId` を付けます（#132）。生成エンティティの Swift `id` が
`SyncableEntityIdentifier<String, String>` になります:

```dart
@EntitySpec(identifier: '…', title: '…', pluralTitle: '…', syncable: true)
class DeviceEntitySpec extends EntitySpecBase<Device> {
  @EntityId final String localId;
  @EntityTitle final String name;
  @EntityStableId final String serverId;
  // …
}
```

id の型が変わるのでエンティティとクエリ全体が dual-branch になります。クエリは問い合わせ
られた識別子の**両方の半分**を Dart ハンドラに渡すので、自分のレコードが持っているほうで
突き合わせてください。dual-id エンティティは `@IntentParam(entityType:)` の値としては
使えません（生成時エラー）。識別子に単一の文字列表現がなく、ハンドラ側で突き合わせられ
ないためです。

**RelevantEntities ドネーション** — `relevantEntities: true` で
`register<Entity>RelevantEntitiesDonator()` 関数が生成されます。起動時に一度呼び（ネイ
ティブ配線参照）、ユーザーの文脈変化に応じて Dart から donate します:

```dart
@EntitySpec(identifier: 'com.example.app.SongEntity', title: '…',
    pluralTitle: '…', relevantEntities: true)
// …
await AppIntents().donateRelevantEntities(
  'com.example.app.SongEntity',
  currentlyPlaying.map((s) => s.toJson()).toList(),
  context: 'audio.nowPlaying', // ステートフル上書き; [] でクリア
);

// #133: 明示的な削除。context を省くと全 context が対象になります（空ドネーションでは
// 名指しした 1 つの context しか消せません）。
await AppIntents().removeRelevantEntities(
  'com.example.app.SongEntity', [stale.toJson()]);
await AppIntents().removeAllRelevantEntities('com.example.app.SongEntity');
```

### 長時間実行 Intent の進捗とキャンセル (#130)

`@IntentSpec(longRunning: true, cancellable: true)` を付けると、システムの進捗 UI と
キャンセルのフックが得られます。Dart ハンドラはどちらにも `AppIntentExecution.current`
から触ります（ハンドラのシグネチャは変わりません。コンテキストは呼び出しを包む `Zone`
に入っています）:

```dart
Future<void> exportTasksHandler({required String format}) async {
  final execution = AppIntentExecution.current;
  for (var i = 0; i < tasks.length; i++) {
    if (execution?.isCancelled ?? false) return;   // 協調的: きれいに止める
    await exportOne(tasks[i]);
    await execution?.reportProgress((i + 1) / tasks.length);
  }
}
```

実行スコープを開かない Intent では `current` は null です（長時間実行でもキャンセル可能
でも値要求パラメータも無い Intent、および長時間実行 Intent の安定 `#else` ビルド。進捗と
キャンセルは iOS 27 のシンボルなので）。上の例のように optional 扱いにしてください。
そうしたビルドでは `execution?.reportProgress(…)` が単に何もしません。

`AppIntents().onIntentCancellation` は同じ通知をストリームでも流します。ハンドラが投げ
っぱなしにした処理を外側から畳むときに使えます。

Android では生成される `AppFunctionsBridge` が **すべての** AppFunction 呼び出しで実行スコープを
開くので、`AppIntentExecution.current` が null になることはありません。オプトインした呼び出しごとの
タイムアウトが切れたとき（`reason: timeout`。`longRunning` を付けた Intent には上限がありません）、
または呼び出し側が AppFunction をキャンセルしたとき（`reason: cancelled`）に `isCancelled` が true に
なります。その時点で Kotlin 側は既に呼び出しを失敗として返していますが、処理を続けたハンドラが副作用を
確定させ、呼び出し側が再試行することはあり得ます。確定の前に `isCancelled` を確認するか、ハンドラを
冪等にしてください。Android では `reportProgress` は何もせず、`requestValue` は
AppFunctions に表示できるプロンプトが無いため `null` を返します。下の
`note ?? await …requestValue` のパターンは Android ではそのまま `null` になります。

### 実行中にユーザーへ値を聞く (#131)

`@IntentParam(requestValue: true)` を付けると、呼び出し側が省略した **optional** パラメータ
についてシステムに聞き返してもらえます:

```dart
@IntentSpec(identifier: 'com.example.app.addNote', title: 'Add Note')
class AddNoteIntentSpec extends IntentSpecBase {
  @IntentParam(title: 'Note', isOptional: true, requestValue: true)
  final String? note;
  // …
}

Future<void> addNoteHandler({String? note}) async {
  final text = note ?? await AppIntentExecution.current?.requestValue<String>('note');
  // … ユーザーが答えるまで perform() は中断したままです …
}
```

対象は optional パラメータだけ（非 optional はシステムが自動で聞き返すため）で、型も
プリミティブ（`String`/`int`/`double`/`bool`/`DateTime`）に限られます（答えが
MethodChannel を渡るため）。それ以外は生成時に弾かれます。これは**実験的機能ではありません**
— `requestValue` は iOS 16 なので両ブランチで動きます。

### 1つのクエリで複数のエンティティ型を返す (#133)

入力型ごとに `IntentValueQuery` はアプリに1つしか置けないので、複数種類のエンティティを
返したい検索は union で答える必要があります。union 側に `valueQuery: true` を指定します:

```dart
@UnionValueSpec(identifier: 'com.example.app.SearchResult', valueQuery: true)
sealed class SearchResult { const SearchResult(); }

@UnionCase(entityType: 'TaskEntitySpec')
class TaskResult extends SearchResult { final String id; const TaskResult(this.id); }

@UnionCase(entityType: 'ProjectEntitySpec')
class ProjectResult extends SearchResult { final String id; const ProjectResult(this.id); }
```

Dart ハンドラは union の識別子で登録し、各結果に `_type`（`@UnionCase` のサブクラス名）を
付けて、そのエンティティのフィールドと一緒に返します:

```dart
AppIntents().registerValueQueryHandler(
  'com.example.app.SearchResult',
  (input) async {
    final query = input['query'] as String? ?? '';
    return [
      for (final t in await tasks.search(query))
        {'_type': 'TaskResult', ...t.toEntityJson()},
      for (final p in await projects.search(query))
        {'_type': 'ProjectResult', ...p.toEntityJson()},
    ];
  },
);
```

各ケースのエンティティは同じ生成ランに `@EntitySpec` が無ければなりません（クエリが
ハンドラの結果からそのエンティティを組み立てるため）。

### 要求に応じた再インデックス (#133)

`indexed: true` に加えて `reindexing` フィーチャーを有効にすると、生成クエリが
`IndexedEntityQuery` にも準拠し、システムから Spotlight の写しを更新するよう要求できる
ようになります。生成される実装は既存のクエリ経路（＝ Dart に届く経路）で読み直し、結果を
`CSSearchableIndex.indexAppEntities` に渡します。追加のハンドラ実装は不要です。

### オンスクリーン認識 (#56)

画面に出ているエンティティを Siri に伝え、「これ」「2 番目の」で見つけられるようにします。
安定 API（iOS 18.2 / 18.4）を使うので、実験的フラグは要りません。画面上の場所を伝えるには
Xcode 27 以降が必要です。Xcode 26 でビルドしたアプリでは `setOnscreenEntity` だけが働きます。生成される登録関数を
`AppDelegate` で 1 回呼びます:

```swift
if #available(iOS 17.0, *) {
  registerOnscreenEntities()
}
```

そのうえで、エンティティを見せている部分を包みます。リストやグリッドなら項目を 1 つずつ、
1 つのエンティティの画面なら本文全体です。見えているものとその位置を、スクロール中や画面が
変わったときもパッケージが伝えます。

```dart
OnscreenEntityRegion(
  entityIdentifier: 'com.example.app.TaskEntity',
  entityId: task.id,
  isSelected: task.id == selectedId,
  child: TaskTile(task: task),
)
```

Flutter は全体を 1 つのビューに描くので、独自に描画するビューのための Apple の API
[`appEntityUIElementProvider`](https://developer.apple.com/documentation/uikit/uiview/appentityuielementprovider)
を使います。位置を自分で管理しているなら、ウィジェットの代わりに
`AppIntents().setOnscreenEntities([...])` を呼びます。

`AppIntents().setOnscreenEntity(type, id, title:)` は、1 つのエンティティを
`NSUserActivity` に載せます。iOS 18.2 から使えますが、画面の移動には追従しません。その画面が
前に出るたびに呼び、`clearOnscreenEntity()` は、あとから別の画面が設定していないときだけ
呼びます。

- 伝わるのは見えているものだけです。選択した項目がスクロールで隠れていても「選んだものを
  共有して」に答えたいときは、`setOnscreenEntities` で自分で伝えます。一覧を丸ごと置き換える
  ので、同じ画面で `OnscreenEntityRegion` と一緒には使わないでください。
- Siri はエンティティをクエリで引くので、その id に答えられるクエリが必要です。
- 二重の識別子（`@EntityStableId`）を持つエンティティは、`donation` を有効にすると伝わりません。
- iOS 27.3.1 の iPhone で確かめたのは、画面全体を 1 つの `OnscreenEntityRegion` で包み、
  Intent に `ToolIntent` を足した形です。Siri は「これ」で、そのエンティティを見つけました。
  外部 TestFlight と App Store から入れたアプリでは、[ツール](#siri-ai-ツールと-app-skills)はまだ無視されます。
  リストの行を指す形と `setOnscreenEntity` は、まだ実機で試していません。

### 実験的ブリッジのネイティブ配線

新しい inbound/outbound 経路は、既存の executor と並べて `AppDelegate` で配線します。
iOS-27 シンボルを参照するものは `#if APP_INTENTS_WWDC26` でゲートします:

```swift
Task { @MainActor in
  // … 既存の intent/entity/suggested executor …

  // #51 IntentValueQuery
  await FlutterBridge.shared.setValueQueryExecutor { entityIdentifier, input in
    guard let plugin = AppIntentsPlugin.shared else {
      throw AppIntentError.entityQueryNotConfigured
    }
    return try await plugin.queryValuesAsync(entityIdentifier: entityIdentifier, input: input)
  }
}

// #130/#131 実行コンテキスト。ゲートしない: 値要求は iOS 16 で、キャンセルは
// スコープを開いたどのビルドでも届きうる。
AppIntentsPlugin.intentProgressForwarder = { executionId, completed, total in
  try await FlutterBridge.shared.updateProgress(
    executionId: executionId, completed: completed, total: total)
}
AppIntentsPlugin.intentValueRequestForwarder = { executionId, parameter in
  try await FlutterBridge.shared.requestValue(
    executionId: executionId, parameter: parameter)
}
Task {
  await FlutterBridge.shared.setCancellationNotifier { executionId, reason in
    await MainActor.run {
      AppIntentsPlugin.shared?.notifyIntentCancellation(
        executionId: executionId, reason: reason)
    }
  }
}

#if APP_INTENTS_WWDC26
// #55 RelevantEntities ドネーション: Dart → 生成 donator へ転送。
// `operation` は "update" / "remove" / "removeAll" (#133)。
AppIntentsPlugin.relevantEntitiesDonationForwarder = { id, operation, entities, context in
  try await FlutterBridge.shared.donateRelevantEntities(
    entityIdentifier: id, operation: operation, entities: entities, context: context)
}
// 各エンティティの生成 donator を登録（relevantEntities エンティティごとに1回）:
if #available(iOS 27.0, *) {
  registerSongEntityRelevantEntitiesDonator()
}
#endif
```

> 生成 Swift の検証: `scripts/verify_experimental_swift.sh` を `DEVELOPER_DIR` で
> **両方の Xcode** に対して実行します。Xcode 27 では `-D APP_INTENTS_WWDC26` の有/無で
> 2回 type-check するため、WWDC26 形と安定フォールバック形の両方がコンパイル可能である
> ことが分かります。安定版 Xcode では `#if` の付かない分岐だけを検証します（WWDC26 側は
> その SDK に無い iOS 27 シンボルを名指すため）。**ゲート無しの機能が iOS 27 SDK 無しで
> コンパイルできることを証明するのはこちらの実行です。** 型チェックは SDK のバージョン
> ではなく**デプロイメントターゲット iOS 17.0** で行うので、`@available` のガード漏れは
> 実アプリではなくここで落ちます。

## WidgetKit の Widget Extension

### ウィジェット Intent の関連性ドネーション (#55)

設定済みのウィジェット Intent のうち、いま Smart Stack に出す価値があるものをシステムに
伝えます。設定を opt-in してから Dart で donate します:

```dart
@WidgetConfigurationSpec(
  identifier: 'com.example.app.selectTask',
  title: 'Displayed task',
  relevantIntents: true,
)
class SelectTaskWidgetConfig extends WidgetConfigurationSpecBase { /* ... */ }
```

```dart
await AppIntents().donateRelevantIntents([
  RelevantIntentDonation(
    configurationIdentifier: 'com.example.app.selectTask',
    widgetKind: 'TaskWidget',
    parameters: {'task': 'task-123'},
    relevance: RelevantContextSpec.inferredLocation(InferredLocation.home),
  ),
]);
```

呼び出しごとに**アプリ全体の集合が置き換わります**。毎回すべてを渡し、消すときは空リストを
渡してください。これは下層の `RelevantIntentManager.updateRelevantIntents` の形であり、
1件ずつ donate すると最後の1件しか残りません。

使える文脈: `date` / `dateRange`（`kind` の指定は iOS 26 が必要）/ `inferredLocation`
（home / work / school / commute）/ `sleep` / `fitness` / `headphonesConnected`。
`RelevantContext.location(_ exact: CLRegion)` は意図的に提供していません。`CLRegion` は
マップから復元できず、システムに黙って捨てられるドネーションになるためです。

**生成される登録関数は設定 Intent を構築する**ので、それを呼ぶターゲットからその型が見えて
いる必要があります。これは素の Swift のモジュール可視性の話で、App Intents のメタデータとは
別問題です。生成ファイルを「アプリと Widget Extension の両方がリンクする1つのモジュール」に
置いてください（それぞれにコンパイルすると `Metadata.appIntents` で Intent が重複します）。

その共有コピーは `--public` で生成します。Swift の既定は `internal` なので、付けないと
生成された宣言が import 側から一切見えません:

```bash
dart run app_intents_codegen:generate_widget_swift \
  -o ../SharedIntents/Sources/SharedIntents \
  --app-group group.com.example.app \
  --storage-identifier com.example.app \
  --public
```

その上で配線します:

```swift
// AppDelegate
if #available(iOS 17.0, *) {
  registerRelevantIntentDonator()   // 生成される
  AppIntentsPlugin.relevantIntentDonationForwarder = { donations in
    try await FlutterBridge.shared.donateRelevantIntents(donations)
  }
}
```


Widget Extension は **Flutter エンジンを起動できない**ため、アプリ本体ターゲットの
生成 Intent が使う `FlutterBridge` 往復は Extension からは使えません。Extension が必要とする
データは、`app_intents` が cold-start fallback のために永続化している
**App Group のエンティティキャッシュ**から取るしかありません。

これを支える仕組みが 2 つあります。

- `AppIntentsEntityCache` — キャッシュを読む read-only の Swift API。手書きの Extension
  コードがキー命名をハードコードしなくて済みます（issue #97）
- `@WidgetConfigurationSpec` — `WidgetConfigurationIntent` とキャッシュ参照のエンティティ
  ピッカーを codegen。手書き自体が不要になります（issue #98）

### 前提条件

キャッシュはアプリが書き込んで初めて存在します。

1. アプリ本体と Extension の**両方**のターゲットで App Groups を設定
   （Signing & Capabilities → App Groups）。識別子は同一にすること
2. アプリ側で `AppIntentsPlugin.configure(appGroupIdentifier:)`（Swift）と
   `AppIntents().configureStorage(appGroupIdentifier:)`（Dart）を呼ぶ
3. エンティティに永続キャッシュを持たせる（`@EntitySpec(enumerable: true)` または
   明示的な `persistedCacheKey:`）。そして Dart からエンティティ一覧を書き込む:

   ```dart
   await AppIntents().setCachedValue(
     AppIntentsEntityCacheKey.forEntity('com.example.joinedTeam'),
     jsonEncode(teams.map((t) => {'id': t.id, 'name': t.name}).toList()),
   );
   ```

   `AppIntentsEntityCacheKey.forEntity` は codegen が使う既定キー
   （`app_intents.entities.<identifier>`）と同じ文字列を返します。リテラル直書きより
   こちらを使ってください。

4. **Extension** ターゲットに `AppIntentsBridge` を追加する
   （[AppIntentsBridge の導入](#appintentsbridge-の導入)）。Extension はアプリ本体の
   依存を引き継がず、生成される Widget Swift は `import AppIntentsBridge` で始まります

### 手書き Swift からキャッシュを読む (#97)

Widget Extension ターゲットに `AppIntentsBridge` を追加したうえで
（[導入方法](#appintentsbridge-の導入)）:

```swift
import AppIntentsBridge

let cache = AppIntentsEntityCache(
    appGroupIdentifier: "group.com.example.app",
    storageIdentifier: "com.example.app"  // ホストアプリ の bundle identifier
)

let teams = cache.entities(
    forEntityIdentifier: "com.example.joinedTeam",
    idKey: "id",
    titleKey: "name"
)
// -> [AppIntentsCachedEntity]（id / title / subtitle / imageName / values を持つ）
```

`storageIdentifier` は**ホストアプリの** bundle identifier
（または `AppIntentsPlugin.configure` に明示的に渡した `storageIdentifier`）でなければ
なりません。Extension 自身の `Bundle.main.bundleIdentifier` は
`com.example.app.MyWidget` のように異なり、キーの名前空間がずれます。推論せず**必須引数に
している**のはこのためです。

値を自前で読む・監視したい場合のメンバー:

| メンバー | 戻り値 |
|----------|--------|
| `AppIntentsEntityCache.defaultCacheKey(forEntityIdentifier:)` | `app_intents.entities.<identifier>` |
| `AppIntentsEntityCache.storageKey(forCacheKey:storageIdentifier:)` | 生の `UserDefaults` キー |
| `cache.storageKey(forEntityIdentifier:)` | このインスタンスの storage identifier を使った生キー |
| `cache.entries(forCacheKey:)` | 生の `[[String: Any]]` ペイロード |
| `cache.isAccessible` | App Group を開けなかった場合に `false` |

> **キャッシュキーと `UserDefaults` キーは別物です。**
> `defaultCacheKey(forEntityIdentifier:)`（および Dart 側の
> `AppIntentsEntityCacheKey.forEntity`）が返すのは `setCachedValue` に渡すキーで、
> プラグインは書き込み前にこれを名前空間化します。生キーは
> `app_intents.<storageIdentifier>.cache.<cacheKey>`、つまり既定のエンティティキーなら:
>
> ```text
> app_intents.com.example.app.cache.app_intents.entities.com.example.joinedTeam
> ```
>
> 名前空間化していないキーで読んでもエラーにはならず、静かに nil が返るだけなので、
> 「設定画面の候補が空」という形でしか気付けません。
> `storageKey(forCacheKey:storageIdentifier:)` を使うか、
> `entries(forCacheKey:)` / `entities(forCacheKey:)` 経由で読んでください。

`isAccessible` が要るのは、空の結果だけでは区別がつかないためです。Extension に
App Groups の entitlement が無いと `UserDefaults(suiteName:)` は nil を返し、
すべての読み取りが `[]` になります。これは「アプリがまだ何も書いていない」状態と
同じ見た目です。この場合はエラーログを出しますが、空リストを正常扱いする前に
`isAccessible` を確認してください。


`AppIntentsEntityCache(userDefaults:storageIdentifier:)` は解決済みの suite を受け取るので、
テストで便利です。

### 設定 Intent の生成 (#98)

Dart 側で設定を宣言します。ハンドラも `part` ディレクティブもありません
（Dart では何も動かないので、Dart コードは生成されません）:

```dart
import 'package:app_intents_annotations/app_intents_annotations.dart';

@WidgetConfigurationSpec(
  identifier: 'com.example.selectTeam',
  title: 'Displayed team',
  description: 'Choose which team this widget shows.',
)
class SelectTeamWidgetConfig extends WidgetConfigurationSpecBase {
  @WidgetParameter(title: 'Team')
  final TeamEntitySpec? team;

  @WidgetParameter(title: 'Show completed')
  final bool showCompleted;

  const SelectTeamWidgetConfig({this.team, this.showCompleted = false});
}
```

Extension ターゲット用のディレクトリへ生成します:

```bash
cd app && dart run app_intents_codegen:generate_widget_swift \
  -o ios/MyWidget/GeneratedIntents \
  --app-group group.com.example.app \
  --storage-identifier com.example.app
```

| オプション | 説明 |
|-----------|------|
| `-i, --input` | 入力ディレクトリ（既定: `lib`） |
| `-o, --output` | 出力ディレクトリ（必須） |
| `-f, --file` | 出力ファイル名（既定: `GeneratedWidgetIntents.swift`） |
| `--app-group` | App Group 識別子（必須） |
| `--storage-identifier` | ホストアプリの bundle identifier（必須） |

生成物は `<Entity>WidgetEntity`（`AppEntity`）、
`<Entity>WidgetQuery`（`EnumerableEntityQuery`、キャッシュのみ参照）、
そして `WidgetConfigurationIntent` 本体です。

> **生成ファイルは Widget Extension ターゲットにのみ追加してください。**
> 同じ App Intent 型をアプリ本体ターゲットと Extension ターゲットの両方に含めると
> `Metadata.appIntents` が重複し、実行時に Intent を解決できなくなります。
> 生成エンティティを本体側の `<Entity>` ではなく `<Entity>WidgetEntity` という名前に
> しているのはこのためで、誤って同一ターゲットに入れた場合は実行時の静かな失敗ではなく
> コンパイルエラーになります。

ウィジェット本体はアプリごとに違うため生成しません:

```swift
struct TeamWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: "TeamWidget",
            intent: SelectTeamWidgetConfig.self,
            provider: TeamTimelineProvider()
        ) { entry in
            TeamWidgetView(entry: entry)
        }
    }
}
```

### 知っておきたい 2 つの既定値

**`isDiscoverable` の既定は `false`。** 設定 Intent はウィジェットを設定するためのもので、
ショートカットアプリの単独アクションとして出るのは大抵ノイズです。単体でも意味がある場合のみ
`isDiscoverable: true` にしてください。

**`defaultResult()` は既定で生成しません。** 実装すると、未編集のウィジェットインスタンスの
設定値が*ウィジェットを追加した時点の値*で埋まります。これは「未設定のウィジェットは
アプリ内のグローバル設定に追従する」という一般的なフォールバック設計と両立しません
（値が焼き付いた後はアプリ内設定を変えてもウィジェットが動かない）。追加時点のスナップショットを
既定値にしたい場合のみ `@WidgetConfigurationSpec(generateDefaultResult: true)` で
opt-in してください。既定では未設定パラメータは `nil` で届き、フォールバックは
timeline provider が決めます。
エンティティごとに query は1つしか生成しないため、同じエンティティを参照する
configuration はこのフラグの値を揃える必要があります。食い違いは codegen が
エラーで落とします（片方が黙ってもう片方の挙動を引き継ぐのを防ぐため）。

### 対応パラメータ型

`String` / `int` / `double` / `bool` / `DateTime`（および nullable 形）と、
`@EntitySpec` を付けたクラス。エンティティパラメータは常に optional で出力されます
（必須にするとユーザーが選ぶまでウィジェットが描画されなくなるため）。

参照先エンティティの role フィールドは `String` である必要があります
（`@EntitySubtitle` / `@EntityImage` は `String?` も可）。App Group のキャッシュは
文字列しか運ばないためです。

セットアップが成立しない場合は codegen が明示的なエラーで落ちます:

- 参照先のエンティティが存在しない / 永続キャッシュを持たない
- エンティティが `@EntityId` / `@EntityTitle` を欠く
- role フィールドの型が `String` / `String?` でない
- id 以外の role フィールドの名前が `id`（生成される `Identifiable` プロパティと衝突する）
- 同じエンティティを共有する configuration が `generateDefaultResult` で食い違う

これは意図的で、放置すると「候補が何も出ないピッカー」という静かな失敗になるか、
Xcode でしか気づけないコンパイルエラーになるためです。

## ベストプラクティス

### 1. Intent識別子の命名

```dart
// Good: 明確で一意な識別子
@IntentSpec(identifier: 'com.myapp.CreateTaskIntent', ...)

// Good: シンプルな識別子（小規模アプリ向け）
@IntentSpec(identifier: 'CreateTaskIntent', ...)

// Avoid: 曖昧な識別子
@IntentSpec(identifier: 'Create', ...)
```

### 2. パラメータの設計

```dart
// Good: 適切なオプショナル設定
@IntentParam(title: 'Title')  // 必須
final String title;

@IntentParam(title: 'Due Date', isOptional: true)  // 任意
final DateTime? dueDate;

// Good: 説明的なタイトル
@IntentParam(
  title: 'Task Priority',
  description: 'Set the priority level (1-5)',
)
final int priority;
```

### 3. Entityのプロパティマッピング

```dart
// Good: 意味のあるサブタイトル
@EntitySubtitle()
String? subtitle(Task task) {
  if (task.isOverdue) return 'Overdue!';
  if (task.dueDate != null) return 'Due: ${formatDate(task.dueDate!)}';
  return task.description;
}

// Good: フォールバック付きの画像
@EntityImage()
String? imageUrl(Task task) {
  return task.thumbnailUrl ?? task.categoryIconUrl;
}
```

### 4. エラーハンドリング

```dart
@EntityDefaultQuery()
Future<List<Task>> defaultQuery() async {
  try {
    return await TaskRepository.instance.getAllTasks();
  } catch (e) {
    // エラーログを記録
    debugPrint('Failed to fetch tasks: $e');
    // 空リストを返す（クラッシュを防ぐ）
    return [];
  }
}
```

失敗を呼び出し元へ伝えたい場合は、代わりに既知の `AppIntentErrorCode` を持つ
`AppIntentError` を throw します。コードは `PlatformException` のコードとしてそのまま
MethodChannel を越えるので、ネイティブ側で型付きのエラーに変換できます:

```dart
Future<Task> completeTaskIntentHandler({required String task}) async {
  final toggled = await TaskRepository.instance.toggleTaskCompletion(task);
  if (toggled == null) {
    throw AppIntentError.fromCode(
      AppIntentErrorCode.notFound,
      message: 'No task with id $task',
    );
  }
  return toggled;
}
```

`details` も、標準メッセージコーデックでエンコードできる値（Map、List、文字列、数値、真偽値）
であればそのまま届きます。エンコードできない値が含まれている場合は `details` が捨てられ、
コードとメッセージだけが届きます。

Android では、生成された `AppFunctionsBridge` がこのコードを対応する
`androidx.appfunctions` の例外へ変換し、呼び出し元のエージェントはその例外を受け取ります:

| `AppIntentErrorCode` | AppFunctions の例外 |
|---|---|
| `invalidParameters` | `AppFunctionInvalidArgumentException` |
| `notFound` | `AppFunctionElementNotFoundException` |
| `alreadyExists` | `AppFunctionElementAlreadyExistsException` |
| `denied` | `AppFunctionDeniedException` |
| `permissionRequired` | `AppFunctionPermissionRequiredException` |
| `notSupported` | `AppFunctionNotSupportedException` |
| `disabled` | `AppFunctionDisabledException` |
| `limitExceeded` | `AppFunctionLimitExceededException` |
| `handlerNotFound`（プラグインが送出） | `AppFunctionAppUnknownException`（関数自体は存在し、アプリ側のハンドラが未登録） |
| `userCancelled` | `AppFunctionCancelledException`（ディスパッチャが呼び出し側のキャンセルにも使うクラス） |
| 上記以外のコード | `AppFunctionAppUnknownException`（メッセージは `"<code>: <message>"`） |

ハンドラから漏れたその他の例外は `execution_error` として報告され、最後の行に該当します。
iOS ではコードをシステムのエラー型には対応付けず、Intent が throw するエラーの説明文に
そのまま現れます（`Flutter error (notFound): …`）。

## トラブルシューティング

### ビルドエラー

**問題**: `undefined class 'IntentSpec'`

**解決**: `app_intents_annotations`パッケージをインポート

```dart
import 'package:app_intents_annotations/app_intents_annotations.dart';
```

### iOSビルドエラー

**問題**: `Deployment target below iOS 17.0`

**解決**: `ios/Podfile`を更新

```ruby
platform :ios, '17.0'
```

> **Note**: App Intentsフレームワークは iOS 17.0 以上が必須です。

### コード生成が動作しない

**問題**: 生成ファイルが作成されない

**解決**:
1. `build_runner`が`dev_dependencies`にあることを確認
2. `dart run build_runner build --delete-conflicting-outputs`を実行
3. アノテーションが正しく適用されているか確認
