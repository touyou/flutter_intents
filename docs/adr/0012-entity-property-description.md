# ADR 0012: エンティティのプロパティの説明文（`@Property(title:description:)`）

- **ステータス**: Accepted — 実装済み（2026-12-28）
- **関連 issue**: #200（項目 2）
- **対象フラグ**: `--experimental=property-description`（27.3 SDK）

## コンテキスト

Siri AI は、ツールやエンティティを選ぶ手がかりに `title` と `description` を使う。Apple は
カスタムのエンティティについて、すべての `@Property` に `description` を渡すよう勧めている
（[Bringing custom actions and content to Siri](https://developer.apple.com/documentation/appintents/bringing-custom-actions-and-content-to-siri)）。

一方、このパッケージの最小 OS は iOS 17 で、説明文を受け取る init は iOS 27.3 からしか無い。

## API 事実（27.3 正式版の Apple Developer Documentation で確認、2026-12-28）

- `EntityProperty.init(title:description:authenticationPolicy:visibility:)` と
  `…:indexingKey:)` は、どちらも iOS / iPadOS / macOS / tvOS / visionOS / watchOS 27.3
  （`indexingKey:` 付きは tvOS / watchOS に無い）。引数はすべて省略できる
- ベータの表示は無い。プレビューが動かない環境（App Store、外部 TestFlight）に出しても、
  システムが無視するだけ
- 27.2 以前の SDK には init そのものが無い（#200 の swiftinterface の比較）

## 問い

格納プロパティは、それを持つ型より新しい API を使えない。`@Property(description:)` を 1 つでも
使うと、そのエンティティ全体が iOS 27.3 以降になる。エンティティを受け取る Intent と、
その Intent の App Shortcut も同じ。どう生成するか。

## 選択肢

| 案 | 内容 | 判断 |
|---|---|---|
| A | 説明文を使うエンティティを 27.3 の分岐に移し、`#else` に従来の形を残す | **採用** |
| B | 27.3 用の型を別名で足し、従来の型と並べる | 却下。同じものを指すエンティティが 2 つ見え、Intent も 2 組要る。保存済みショートカットの結び付きも割れる |
| C | 最小 SDK が 27.3 になるまで対応しない | 却下。正式版が出ていて、使える環境がある |
| D | `#available` で init を切り替える | 不可。メタデータはソースから静的に抽出されるので、実行時の分岐は届かない |

## 決定

- `@EntityProperty(description:)` を足す。`property-description` が有効で、説明文が 1 つでも
  あるエンティティだけが次の形になる。書かなければ、出力は 1 文字も変わらない

  ```swift
  #if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2)
  @available(iOS 27.3, *)
  struct PlaceEntity: AppEntity {
      @Property(title: "Rating", description: "Stars from 1 to 5")
      var rating: Int
  }
  #else
  @available(iOS 17.0, *)
  struct PlaceEntity: AppEntity {
      @Property(title: "Rating")
      var rating: Int
  }
  #endif
  ```

- 同じ条件に付いていくもの: クエリ、`IntentValueQuery`、追加の準拠（ownership / export など）、
  union、そのエンティティを受け取る Intent
- App Shortcut は `AppShortcutsProvider` を iOS 17 のまま残し、該当するものだけを
  `if #available(iOS 27.3, *)` で囲む。`AppShortcutsBuilder` がこの書き方を受け付けるのは
  iOS 17.4 からなので、囲むものがあるときだけ、同じ形の result builder
  （`AvailabilityShortcutsBuilder`）を生成して iOS 17.0 から使えるようにする
- 説明文は String Catalog に集める。Kotlin では `@param` の KDoc になり、フラグは要らない

## 引き換えにするもの

有効にしたビルドを **iOS 27.3 より前の端末**に入れると、そのエンティティと、それを受け取る
Intent・App Shortcut は出てこない。App Schema（#49）を採用したときと同じ性質のもので、
エンティティごとに選べる。古い OS でも使わせたいエンティティには、説明文を付けない。

## 対象外

- **`visibility: .internal`**: 要らない。`@EntityProperty` を付けていないフィールドは、もともと
  システムに見えない
- **`authenticationPolicy:`（プロパティ単位）と `AppEntity.authenticationPolicy`**: 下の追補で対応
- `@ComputedProperty` / `@DeferredProperty`: codegen がまだ生成していない

## 追補（2026-12-30）: 認証の指定

`@EntityProperty(authenticationPolicy:)` と `@EntitySpec(authenticationPolicy:)` を、
`authentication-policy` フラグの後ろに足した。27.3 の分岐に移る範囲は説明文と同じ。

**決まり**: 指定を出せないところでは、その値をシステムに見せない。

- 指定を出せない分岐（`#else` と、フラグを付けない生成）では、そのフィールドを `@Property` に
  しない。値はエンティティの中に残るが、システムからは見えない
- id・タイトル・サブタイトル・画像に付けたら生成時のエラーにする。`@EntityExportField` /
  `@EntityStableId` / `indexingKey` のフィールドも、エンティティの指定で守る場合を含めて
  エラーにする。どれも認証を求めずに値が渡る経路があり、指定が効かないため。Apple の説明でも、
  プロパティの指定が効くのは Siri の応答だけ（[Bringing custom actions and content to
  Siri](https://developer.apple.com/documentation/appintents/bringing-custom-actions-and-content-to-siri)、
  2026-12-30 確認）
- `schema:` のマクロは格納プロパティを自分で公開する。`schema:` のある形だけを有効にして
  `authentication-policy` を付けない生成は、指定が黙って消えるのでエラーにする
- エンティティの指定は各プロパティの最低限で、弱い指定は引き上げられる（Apple の
  [authenticationPolicy](https://developer.apple.com/documentation/appintents/appentity/authenticationpolicy)、
  2026-12-30 確認）。`alwaysAllowed` は既定値なので、指定なしと同じに扱う
