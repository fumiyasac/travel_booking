# ADR-006: データモデルに freezed を採用しなかった理由

## ステータス

承認済み

## 日付

2026-12-06

## 背景

Flutter プロジェクトでイミュータブルなデータモデルを定義する際、`freezed` パッケージがデファクトスタンダードとして広く使われている。freezed は `fromJson` / `toJson` / `copyWith` / `==` / `hashCode` / `toString` を自動生成し、さらに union 型（バリアント型）まで対応する強力なコード生成ツールである。

本プロジェクトでも freezed の採用を検討したが、最終的に採用しないことにした。その決定の背景と理由を記録する。

プロジェクト初期に `TravelPlan` モデルが定義され、以下の実装が手書きで作成された。

- `TravelPlan(...)` コンストラクタ（32 フィールド）
- `factory TravelPlan.fromJson(Map<String, dynamic> json)`
- `Map<String, dynamic> toJson()`
- `TravelPlan copyWith({...})`
- `bool operator ==(Object other)` / `int get hashCode`
- `String toString()`

## 検討した選択肢

### 1. 手書き実装（採用）

freezed を使わず、すべてのメソッドを手書きする。コード量は増えるが、コード生成への依存がなく、変換ロジックの制御が完全にコード上に現れる。

### 2. freezed パッケージ（非採用）

`@freezed` アノテーションから `fromJson` / `toJson` / `copyWith` / `==` / `hashCode` を自動生成する。union 型にも対応し、`when` / `map` パターンマッチも提供する。

### 3. json_serializable のみ

`@JsonSerializable()` アノテーションで `fromJson` / `toJson` のみを生成し、`copyWith` と `==` / `hashCode` は手書きする。freezed と json_serializable の中間的な選択肢。

## 決定

**freezed を採用せず、手書き実装を維持する。**

## 理由

### GraphQL レスポンスのカスタム変換が必要

`TravelPlan.fromJson()` には GraphQL 特有の変換ロジックが含まれており、単純なフィールドマッピングでは表現できない箇所がいくつかある。

```dart
// highlights は { id, text } のオブジェクト配列 → String 配列へ変換
highlights:
    (json['highlights'] as List<dynamic>?)
        ?.map((h) => (h as Map<String, dynamic>)['text'] as String)
        .toList() ?? [],

// includedItems は { id, item } のオブジェクト配列 → String 配列へ変換
includedItems:
    (json['includedItems'] as List<dynamic>?)
        ?.map((item) => (item as Map<String, dynamic>)['item'] as String)
        .toList() ?? [],

// effectivePrice は GraphQL から来ることもあるが、来ない場合は discountPrice ?? price で計算
effectivePrice:
    (json['effectivePrice'] as num?)?.toDouble() ??
    (json['discountPrice'] as num?)?.toDouble() ??
    (json['price'] as num).toDouble(),
```

freezed + json_serializable の `@JsonKey` / `fromJson` / `toJson` カスタマイザーでこれを表現することは不可能ではないが、コードが断片化して可読性が下がる。手書きの `fromJson` ならすべての変換ロジックが1つのファクトリメソッドに集中している。

### コード生成の二重依存を避ける

本プロジェクトはすでに `riverpod_generator` によるコード生成（`.g.dart`）を使っている。freezed を追加すると `build_runner` が生成するファイルが増え、`build_runner` の実行時間が延びるとともに、`.g.dart` / `.freezed.dart` の2種類の生成ファイルを管理する必要が生じる。

また、freezed と json_serializable の組み合わせ（`@freezed` + `@JsonSerializable` 相当の `fromJson`）はオプション設定が複雑で、`build.yaml` のカスタマイズが必要になることがある。コード生成の依存関係を最小限に抑える判断をした。

### union 型が不要

freezed の主な強みの一つは union 型（複数のバリアントを1つの型で表現）にある。例えば `sealed class` を使わずに `@freezed` で。

```dart
// freezed の union 型の例（本プロジェクトでは使用しない）
@freezed
class ApiState<T> with _$ApiState<T> {
  const factory ApiState.loading() = Loading;
  const factory ApiState.data(T value) = Data;
  const factory ApiState.error(String message) = Error;
}
```

本プロジェクトでは Dart 3.0 の `sealed class` を使ったエラー表現（ADR-004）を採用しており、union 型のユースケースは sealed class で対応できている。freezed の union 型機能が活きる場面がない。

### モデルが安定している

`TravelPlan` / `Booking` / `PlanFilter` 等のモデルは GraphQL スキーマ（`typeDefs.ts`）と Prisma スキーマ（`schema.prisma`）に規定されており、スキーマ変更が起きない限りモデルのフィールドは変わらない。フィールドが頻繁に変わるモデルであれば freezed によるコード生成の恩恵が大きいが、安定したモデルでは手書きコードのメンテナンスコストは許容範囲である。

### == と hashCode の実装が単純

`TravelPlan` の等価比較は ID のみで判定している。これは freezed が生成する「全フィールド比較」とは異なるが、業務上「同じ ID のプランが2つ存在することはない」という前提のもとで意図した実装である。

```dart
@override
bool operator ==(Object other) =>
    identical(this, other) ||
    other is TravelPlan && runtimeType == other.runtimeType && id == other.id;

@override
int get hashCode => id.hashCode;
```

freezed を使うと全フィールド比較になるため、このカスタムロジックを維持するには `@override` と実装を別途記述する必要がある。

## 結果

### 得られたもの

- **カスタム変換の集中管理**：`fromJson` / `toJson` の全ロジックが1つのファクトリメソッド・1つのメソッドに集約され、GraphQL レスポンスのフィールド変換が追跡しやすい
- **コード生成の単純化**：`build_runner` が生成するファイルは `.g.dart`（Riverpod）のみで、`.freezed.dart` が増えない
- **カスタム等価比較**：ID のみで等価判定するロジックを freezed の生成コードに干渉されずに維持できる

### トレードオフ

- **手書きボイラープレート**：`TravelPlan` の `copyWith` は 32 フィールド分の引数を持ち、コード量が多い。フィールドを追加するたびに `copyWith` を手動で更新する必要がある
- **freezed 採用プロジェクトとのギャップ**：Flutter コミュニティでは freezed が広く使われているため、freezed を前提とした知識がそのまま使えない場面がある
- **テストデータ作成の冗長さ**：テストや Preview の mock_data.dart でモデルのインスタンスを作る際、すべての必須フィールドを指定する必要がある（freezed の `copyWith` からデフォルト値を派生させるパターンが使えない）

## 参考

- [freezed パッケージ](https://pub.dev/packages/freezed)
- [json_serializable パッケージ](https://pub.dev/packages/json_serializable)
- 本プロジェクトの [ADR-004: エラーハンドリングに sealed class を採用した理由](./004-sealed-class-error-handling.md) — union 型相当の用途に sealed class を使う
- `travel_booking_mobile/lib/data/models/travel_plan.dart` — 手書きモデルの実装例
