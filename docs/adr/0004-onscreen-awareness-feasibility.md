# ADR 0004: オンスクリーン認識・スニペットビューの実現可能性 (#56)

- **ステータス**: Accepted — 実装済み（2026-12-30）。画面単位の紐付けに加え、**リストの項目単位も対応**（NO-GO を取り消し。末尾の追記）。画面全体を 1 つの `OnscreenEntityRegion` で包んだ形では、Siri が「これ」を解決することを実機で確認済み（2027-01-01、iPhone 17 Pro / iOS 27.3.1、Intent に `ToolIntent` を手で足して）。リストの行を指す形と、`setOnscreenEntity`（`NSUserActivity`）は実機で未確認
- **関連 issue**: #56
- **形式**: 他の ADR と異なり、これは **GO / NO-GO 判定**であって実装ブループリントではない

## コンテキスト

オンスクリーン認識（「これ」「あれ」の解決）とカスタムスニペットビューに対応できるか調査する。
**これらは SwiftUI のビュー注釈／スニペットビュー API** であり、Flutter は単一の
`FlutterView`（Metal/Impeller の描画サーフェス）に全 UI を描く。SwiftUI のビューツリーが存在しない。
したがって「SwiftUI 前提の API」が Flutter のレンダリングモデルに乗るかどうかが判定の核心になる。

### 対象 API（issue ドラフト）

- オンスクリーン認識
  - `NSUserActivity` — 単一の主要エンティティを画面に紐付け
  - `.appEntityIdentifier` ビュー修飾子 — 個別ビューにエンティティ参照を注釈
  - `.appEntityIdentifier(forSelectionType:)` — コレクション/リスト向け
- カスタムスニペットビュー
  - `ShowsSnippetView` — デフォルトの Siri 結果カードを独自 SwiftUI ビューで置換 [SDK検証済: 名称存在]

## 判定の核心: Flutter は SwiftUI ビューツリーを持たない

| サブ機能 | 仕組み | Flutter での成立性 | 判定 |
|----------|--------|-------------------|------|
| `NSUserActivity` 画面単位の単一エンティティ紐付け | Foundation/UIKit。SwiftUI 非依存 | プラグインで `NSUserActivity` を作り、Flutter の画面遷移に同期できる | **GO（PoC 推奨）** |
| `.appEntityIdentifier` 個別ビュー/コレクション注釈 | **SwiftUI ビュー修飾子**。個々の SwiftUI View に付与 | Flutter は要素ごとの SwiftUI View を持たない。要素単位の PlatformView 化は非現実的（性能/複雑性） | **NO-GO** |
| `ShowsSnippetView` カスタムスニペット | **Swift がレンダリングする独立 SwiftUI ビュー**。Siri がアプリ外文脈で表示 | Flutter ウィジェットをその SwiftUI ビューに描けない | **条件付き / 後続**（下記） |

## サブ機能ごとの判定

### 1. `NSUserActivity` 画面単位の単一エンティティ紐付け — **GO（PoC 推奨）**

- `NSUserActivity` は Foundation/UIKit の仕組みで SwiftUI 非依存。**完全にブリッジ可能**。
- 設計案: プラグインに `setCurrentOnscreenEntity(entityIdentifier, entityType)` /
  `clearCurrentOnscreenEntity()` を追加。Flutter のルート遷移（`NavigatorObserver` 等）で
  「今この画面が表す主要エンティティ」を通知 → ネイティブ側で `NSUserActivity` を生成・
  `becomeCurrent()` し、エンティティ参照を関連付ける。これにより Siri が「これ」を画面の
  主要エンティティとして解決できる。
- iOS 27 シンボルが絡むのは「アクティビティへのエンティティ関連付け」部分のみ。プラグイン本体に
  入れる場合は ADR 0003 と同じ「シンボル存在の壁」を点検し、必要なら逆向き executor で生成コードに逃がす。
- **[SDK検証済]** `NSUserActivity.appEntityIdentifier: EntityIdentifier?`（Foundation、nil でクリア）。`EntityIdentifier` の構築は `init(for: Entity.Type, identifier: Entity.ID)`（**具体エンティティ型が必要**）。文字列だけの `AppEntityIdentifier(entityType:instanceIdentifier:)` は別型で `appEntityIdentifier`(型 `EntityIdentifier`) には直接代入不可。→ #55 と同じ逆向き executor で具体型を生成コードに置く必要。`becomeCurrent()`/`targetContentIdentifier` は安定 API。
- **実機 PoC で確認すべきこと**: スキャフォルドが作る NSUserActivity に AppDelegate 経由で `appEntityIdentifier = EntityIdentifier(for: <Entity>.self, identifier: id)` を設定し、Siri が「これ」を解決できるか。`onscreenEntityBinder` フック（プラグイン）はこの配線点として用意済み。

### 2. `.appEntityIdentifier` 個別ビュー/コレクション注釈 — **NO-GO**

- これは SwiftUI の View 修飾子で、画面上の**個々の SwiftUI 要素**にエンティティ参照を付ける。
  Flutter は全 UI を 1 つの `FlutterView` に描くため、注釈できる SwiftUI 要素が存在しない。
- 要素ごとに PlatformView（ネイティブビュー埋め込み）化すれば理屈上は可能だが、
  リスト/コレクションの各セルを PlatformView 化するのは性能・実装複雑性の両面で非現実的。
- → **汎用 Flutter UI では非対応**。画面単位（サブ機能1）でカバーできる範囲に留める。

### 3. `ShowsSnippetView` カスタムスニペット — **条件付き / 後続**

- スニペットは Siri がアプリ外で表示する**独立した SwiftUI ビュー**。Flutter ウィジェットを
  そこに直接描く手段はない。検討した経路:
  - **(a) 宣言的テンプレート方式**: Dart 側で「タイトル/サブタイトル/画像/数行のキー値」など
    **限定的なスニペット仕様**を宣言し、codegen が静的な SwiftUI ビューを生成する。
    任意の Flutter ウィジェットではなく**データ駆動のテンプレート**。→ **現実的な唯一の経路**。
    別機能として後続で検討する価値がある。
  - **(b) Flutter を画像化してスニペット画像に**: ヘッドレス Flutter エンジンの起動タイミング、
    非インタラクティブ、レイアウト不整合の問題が大きい。→ **NO-GO**。
- → **任意の Flutter ウィジェットをスニペット化するのは NO-GO**。宣言的テンプレート (a) のみ
  将来の候補として残す。

## 総合推奨

- **GO**: `NSUserActivity` による**画面単位の単一エンティティ紐付け**。Flutter の画面遷移と同期する
  プラグイン API を PoC で検証してから着手する。#56 の中で唯一、汎用 Flutter で素直に成立する経路。
- **NO-GO**: `.appEntityIdentifier` の**個別ビュー/コレクション注釈**。Flutter のレンダリングモデルと
  非互換。対応しない（画面単位でカバー）。
- **条件付き/後続**: カスタムスニペットは**宣言的テンプレート方式 (a)** に限り将来検討。
  任意ウィジェットのスニペット化は NO-GO。

この ADR は調査結果であり、**実装着手は (1) の PoC 成功を条件**とする。
(2) は対応しないことを明記し、(3) は別途テンプレート機能として再起票するのが妥当。

## 追記（2026-12-30）: 項目単位の注釈は NO-GO ではなかった

上の判定 2 は SwiftUI の修飾子だけを見ていた。UIKit には、独自に描画するビューのための
API がある。

- [`UIView.appEntityUIElementProvider`](https://developer.apple.com/documentation/uikit/uiview/appentityuielementprovider)
  （iOS 18.4）。ビュー 1 つの中のどこに何があるかを、`AppEntityUIElement`（識別子・矩形・選択状態）の
  配列で返す。Apple の例は Metal で描く写真グリッドで、`FlutterView` と同じ条件
- [Providing contextual cues…](https://developer.apple.com/documentation/appintents/providing-contextual-cues-to-apple-intelligence-and-siri)
  も「すべてを 1 つのビューに描くアプリ」にこの方法を挙げている

`NSUserActivity.appEntityIdentifier` は iOS 18.2 からで、上の本文にある iOS 26 は誤り。
どちらも安定 API なので実験的フラグは要らない。ただし項目単位の `AppEntityUIElement` は
Xcode 26 の SDK に無いので、プラグインは `#if compiler(>=6.4)` で囲む。

### 決定

- **具体型の壁**: codegen が `registerOnscreenEntities()` を出し、「文字列の組 →
  `EntityIdentifier`」のクロージャをプラグインに渡す。画面単位と項目単位の両方がこれを使う。
  手書きの `onscreenEntityBinder` は消した
- **画面単位**: アクティビティを `FlutterViewController.userActivity` にも置く。Apple は、
  ビューかレスポンダに付けるよう案内している
- **項目単位**: プロバイダは同期で呼ばれ、MethodChannel では Dart に聞き返せない。そこで
  `OnscreenEntityRegion` が、フレームのあとに見えている項目の矩形を先に送っておく
  （変わったときだけ、最短 300 ms 間隔）
- PoC の成功を待ってから配線する、という条件は外した。配線が無いと実機で確かめられないため
