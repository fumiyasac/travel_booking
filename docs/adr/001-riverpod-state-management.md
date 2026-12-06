# ADR-001: 状態管理に Riverpod を採用した理由

## ステータス

承認済み

## 日付

2026-12-06

## 背景

Flutter アプリにおける状態管理は選択肢が多く、プロジェクト開始時に慎重に選定する必要があった。本プロジェクトは MVVM + Repository パターン（ADR-007）を採用しており、ViewModel が状態を保持・更新し、Screen がそれを監視して再描画する構成をとる。この構成を実現する状態管理ライブラリとして何を選ぶかが最初の重要な意思決定だった。

具体的な要求事項は以下のとおりである。

- ViewModel の依存オブジェクト（Repository, DataSource）を DI（依存性注入）できること
- 状態の変化を効率的に画面へ伝播できること（全体再描画ではなく必要な箇所だけ）
- テスト時に依存オブジェクトをモックに差し替えられること
- コード補完・静的解析が効くこと（文字列キーでの Provider 参照を避けたい）

## 検討した選択肢

### 1. Riverpod 3.x + riverpod_generator（採用）

Provider をコード生成で定義する。`@riverpod` / `@Riverpod(keepAlive: true)` アノテーションを付けた関数・クラスから `.g.dart` が自動生成され、型安全な Provider 参照が得られる。ViewModel は `Notifier<State>` を継承し、`state = state.copyWith(...)` で状態を更新する。

### 2. Provider パッケージ（旧 Riverpod）

Riverpod の前身。`BuildContext` に依存し、テスト時に `ProviderContainer` を使えない。Riverpod の登場により事実上置き換えられた。

### 3. BLoC / flutter_bloc

BLoC パターンは Stream + Event + State の3要素で構成され、ロジックのテストがしやすい。一方、ボイラープレート量が多く、小・中規模のアプリでは過剰になりやすい。今回の MVVM パターンとは相性が悪い（BLoC は本来 MVVM ではなく BLoC パターン専用）。

### 4. GetX

シンプルな API で習得コストが低い。ただし文字列キーでの依存管理・マジックナンバー的なルーティングなど、静的解析が効かない箇所が多い。コンパイルエラーで問題を検出できない点がチーム開発には向かなかった。

### 5. InheritedWidget（生の Flutter 標準）

追加パッケージ不要だが、DI と状態管理を自前で組む必要がある。ViewModel のライフサイクル管理・テスト時の差し替えを実装するコストが高い。

## 決定

**Riverpod 3.x + riverpod_generator を採用する。** ViewModel は `Notifier<State>` パターン（`@riverpod` アノテーション付きクラス）で実装し、Provider の定義・参照はすべてコード生成経由とする。

## 理由

### @riverpod アノテーションによる型安全な Provider

`riverpod_generator` が `@riverpod` アノテーションを読み取り、`.g.dart` ファイルに `xxxProvider` 変数を生成する。これにより Provider の参照は文字列でなく変数になり、コンパイルエラーとして誤参照を検出できる。

```dart
// plan_list_viewmodel.dart
@riverpod
class PlanListViewModel extends _$PlanListViewModel {
  @override
  PlanListState build() => const PlanListState();

  Future<void> loadPlans({bool refresh = false}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final repo = ref.read(travelPlanRepositoryProvider);  // 型安全な参照
    final (plans, totalCount, hasNextPage, totalPages, isFromCache) =
        await repo.getPlans(filter: state.filter, page: 1, pageSize: 20);
    state = state.copyWith(plans: plans, isLoading: false, isOfflineCache: isFromCache);
  }
}
```

### keepAlive vs autoDispose の使い分け

Riverpod 3.x はデフォルトで autoDispose（監視ウィジェットが画面から消えたら Provider を破棄）。これにより不要なメモリ保持を防げる。一方、アプリ全体で共有すべきオブジェクト（Repository, Storage, ComparisonViewModel）には `@Riverpod(keepAlive: true)` を付けて破棄されないようにする。

```dart
// 破棄されないべき永続 Provider
@Riverpod(keepAlive: true)
FavoritesStorage favoritesStorage(Ref ref) => FavoritesStorage();

@Riverpod(keepAlive: true)
ConnectivityService connectivityService(Ref ref) => ConnectivityService();

// autoDispose（画面を離れたら破棄）
@riverpod
class PlanListViewModel extends _$PlanListViewModel { ... }

@riverpod
class PlanDetailViewModel extends _$PlanDetailViewModel { ... }
```

### ProviderContainer による DI とテスト

テストでは `ProviderContainer(overrides: [...])` を使い、実際の Repository をモックに差し替える。Widget テスト・統合テストでは `ProviderScope(overrides: [...])` が対応する。

```dart
// test/viewmodels/plan_list_viewmodel_test.dart の例
final container = ProviderContainer(overrides: [
  travelPlanRepositoryProvider.overrideWithValue(mockRepository),
]);
addTearDown(container.dispose);

// モックの設定
when(mockRepository.getPlans(page: 1, pageSize: 20))
    .thenAnswer((_) async => ([mockPlan], 1, false, 1, false));

// ViewModel のメソッド呼び出し
await container.read(planListViewModelProvider.notifier).loadPlans();

// 状態の検証
final state = container.read(planListViewModelProvider);
expect(state.plans, [mockPlan]);
expect(state.isLoading, false);
```

### ref.watch / ref.read / ref.listen の使い分け

Riverpod 3.x では、依存関係の種類に応じて3つの API を使い分ける。

| API | 用途 | 再描画 |
|---|---|---|
| `ref.watch(p)` | Provider の値を監視（build 内） | 変化時に再描画 |
| `ref.read(p)` | 一度だけ値を取得（イベントハンドラ内） | しない |
| `ref.listen(p, (prev, next) => ...)` | 変化を受けて副作用を実行 | しない |

### Stream Provider との組み合わせ

お気に入り状態のようにリアルタイム更新が必要なケースには、Stream を返す Provider を使う。`favoriteLocalDataSource.watchFavorites()` は SharedPreferences の変更を Stream で流し、カード単位で監視する `planIsFavoriteProvider` がそれを受け取る。

```dart
@riverpod
Stream<bool> planIsFavorite(Ref ref, String planId) {
  final dataSource = ref.watch(favoriteLocalDataSourceProvider);
  return dataSource.watchFavorites().map(
    (favorites) => favorites.any((f) => f.planId == planId),
  );
}
```

## 結果

### 得られたもの

- **型安全な Provider 参照**：コンパイルエラーで参照ミスを検出できる。リファクタリング時の安全網として機能している
- **DI の一元管理**：依存オブジェクトのグラフが Provider として宣言的に記述されており、`plan_list_viewmodel.dart` の冒頭を読むだけで全依存関係が把握できる
- **テストの容易さ**：`ProviderContainer(overrides: [...])` によりモック差し替えが簡単で、6 ViewModel すべてにユニットテストが書けている
- **Stream との統合**：お気に入り状態のリアルタイム反映が `planIsFavoriteProvider` として自然に表現できている
- **Preview 環境での活用**：Widgetbook Preview で `ProviderScope(overrides: [...])` を使い、FakeRepository でモック状態を注入できている

### トレードオフ

- **コード生成必須**：モデルや ViewModel を変更したら `dart run melos run build_runner` を実行しなければならない。これを忘れると `The getter 'xxxProvider' isn't defined` エラーが出る
- **`.g.dart` ファイルの管理**：自動生成ファイルがリポジトリに含まれる（`.gitignore` しない）ため、コンフリクトが起きやすい。PR マージ後に `build_runner` を再実行する習慣が必要
- **Riverpod 3.x の学習コスト**：`ref.watch` / `ref.read` の使い分け、keepAlive の判断、`onDispose` のリソース解放など、正しく使うための知識が必要

## 参考

- [Riverpod 公式ドキュメント](https://riverpod.dev/)
- [riverpod_generator](https://pub.dev/packages/riverpod_generator)
- 本プロジェクトの [ADR-007: MVVM + Repository パターンの採用](./007-mvvm-repository-pattern.md)
- `travel_booking_mobile/lib/presentation/viewmodels/plan_list_viewmodel.dart` — Provider 定義と ViewModel の実装例
