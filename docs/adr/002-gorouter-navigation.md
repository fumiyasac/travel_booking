# ADR-002: ナビゲーションに go_router を採用した理由

## ステータス

承認済み

## 日付

2026-12-06

## 背景

Flutter のナビゲーションには Navigator 1.0（`push` / `pop`）と Navigator 2.0（Router API）があり、後者を抽象化したパッケージが複数存在する。本プロジェクトでは以下の要求があった。

- **ボトムナビゲーションバーの各タブが独立したナビゲーションスタックを持つ**：プラン一覧 → プラン詳細 → 予約の遷移が「プラン」タブ内で完結し、「お気に入り」タブへ切り替えても戻れるようにしたい
- **URL ライクなパスで画面を参照できる**：`/plan/abc123` のようなパスでディープリンクや認証後リダイレクトを実現したい
- **認証が必要なルートをガードできる**：未ログイン状態でアクセスしたら `/login?from=<元のパス>` にリダイレクトしたい
- **Riverpod との統合**：ナビゲーション状態（ログイン状態の変化）を Riverpod Provider で管理したい

## 検討した選択肢

### 1. go_router 14.x（採用）

Flutter 公式（Google）が開発するルーターパッケージ。Navigator 2.0 ベースで URL ライクなパスを扱い、`StatefulShellRoute` でタブ独立スタックを実現できる。`redirect` コールバックで認証ガードを宣言的に記述できる。

### 2. AutoRoute

コード生成ベースのルーターパッケージ。型安全なルート参照が特徴。`@AutoRoute` アノテーションから `.gr.dart` を生成するが、go_router と同様に `riverpod_generator` との組み合わせでコード生成が二重になる。タブ独立スタックは対応しているが、設定の複雑さが go_router より高い。

### 3. Navigator 1.0（`push` / `pop` 直接使用）

追加パッケージ不要だがディープリンク・認証ガード・タブ独立スタックを自前で実装する必要がある。保守性・拡張性の観点から採用しなかった。

### 4. Beamer

Navigator 2.0 ラッパー。go_router より先に普及したが、現在は go_router が Flutter 公式のサポートを受けており、エコシステムの主流は go_router に移っている。

## 決定

**go_router 14.x を採用する。** ボトムナビゲーションバーの各タブを `StatefulShellRoute.indexedStack` で管理し、スタンドアロン画面はトップレベルの `GoRoute` として定義する。認証ガードは `redirect` コールバックで実装する。

## 理由

### StatefulShellRoute.indexedStack によるタブ独立スタック

ボトムナビゲーションの3タブ（プラン / お気に入り / 予約履歴）はそれぞれ独立したナビゲーションスタックを持つ。`StatefulShellRoute.indexedStack` がタブごとにスタックを保持するため、「プラン」タブでプラン詳細を開いた状態で「お気に入り」タブに切り替えても「プラン」タブのスタックは維持される。

```dart
// lib/core/router/app_router.dart
StatefulShellRoute.indexedStack(
  builder: (context, state, navigationShell) =>
      _ScaffoldWithBottomNav(navigationShell: navigationShell),
  branches: [
    StatefulShellBranch(routes: [
      GoRoute(
        path: '/',
        name: 'home',
        builder: (_, __) => const HomeScreen(),
        routes: [
          GoRoute(
            path: 'plan/:id',
            name: 'plan-detail',
            builder: (_, state) => PlanDetailScreen(planId: state.pathParameters['id']!),
            routes: [
              GoRoute(path: 'booking', name: 'booking', ...),
            ],
          ),
        ],
      ),
    ]),
    StatefulShellBranch(routes: [GoRoute(path: '/favorites', ...)]),
    StatefulShellBranch(routes: [GoRoute(path: '/booking-history', ...)]),
  ],
)
```

### トップレベル GoRoute でのスタンドアロン画面

ボトムナビに属さない画面（プラン比較・最近見たプラン・ログイン・登録・予約確認）はトップレベルの `GoRoute` として `StatefulShellRoute` の外に定義する。これらはどのタブからでもアクセスできるモーダル的な画面として扱われる。

```dart
// StatefulShellRoute の外側
GoRoute(path: '/compare', name: 'compare', builder: (_, __) => const ComparisonScreen()),
GoRoute(path: '/recently-viewed', name: 'recently-viewed', ...),
GoRoute(path: '/login', name: 'login', ...),
GoRoute(path: '/register', name: 'register', ...),
GoRoute(path: '/booking/confirmation/:bookingId', name: 'booking-confirmation', ...),
```

### redirect による宣言的な認証ガード

認証が必要なルートへの未ログインアクセスを `redirect` コールバックで制御する。ガード対象のパス判定は `_requiresAuth()` ヘルパーに集約しており、ルートを追加する際にガードが必要かどうかをここだけ変更すればよい。

```dart
// 認証が必要なルートの判定
bool _requiresAuth(String path) {
  return path == '/booking-history' ||
      RegExp(r'^/plan/[^/]+/booking$').hasMatch(path);
}

// GoRouter の redirect コールバック
redirect: (context, routerState) {
  final isLoggedIn = loginNotifier.value;
  final path = routerState.uri.path;

  // 未ログイン → 認証必須ルート: /login?from=<元のパス> へリダイレクト
  if (!isLoggedIn && _requiresAuth(path)) {
    return Uri(path: '/login', queryParameters: {'from': routerState.uri.toString()}).toString();
  }

  // ログイン済み → 認証ページ: from パラメータがあればそこへ、なければ /
  if (isLoggedIn && (path == '/login' || path == '/register')) {
    final from = routerState.uri.queryParameters['from'];
    return (from != null && from.isNotEmpty) ? from : '/';
  }

  return null;
},
```

### Riverpod との統合

`appRouter` Provider は `@Riverpod(keepAlive: true)` で定義し、`ref.listen(authStateProvider, ...)` でログイン状態の変化を受けて `loginNotifier` を更新する。go_router の `refreshListenable` にこの `ValueNotifier` を渡すことで、ログイン状態が変わると自動的に `redirect` が再評価される。

```dart
@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) {
  final loginNotifier = ValueNotifier<bool>(ref.read(authStateProvider).isLoggedIn);

  ref.listen<AuthState>(authStateProvider, (_, next) {
    loginNotifier.value = next.isLoggedIn;
  });
  ref.onDispose(loginNotifier.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: loginNotifier,
    redirect: ...
  );
}
```

### 名前付きルートによる呼び出し

`context.push('/plan/$id')` のようなパス文字列でも遷移できるが、名前付きルートを使うと将来のパス変更に強くなる。本プロジェクトでは主に `context.push('/path')` を使っているが、名前 (`name: 'plan-detail'`) を定義しておくことで `context.goNamed('plan-detail', pathParameters: {'id': id})` への移行が可能。

## 結果

### 得られたもの

- **タブ独立スタック**：「プラン」「お気に入り」各タブが独自のナビゲーション履歴を維持し、タブ切り替え時に状態が保持される
- **宣言的な認証ガード**：`redirect` コールバックに集約されており、認証が必要なルートの追加・変更が `_requiresAuth()` のみで対応できる
- **ログイン後の元ページ復帰**：`?from=` パラメータで元のパスを保持し、ログイン完了後に正確に戻れる（例: `/booking-history` → `/login?from=/booking-history` → 認証後 `/booking-history`）
- **Riverpod との自然な統合**：`ref.listen(authStateProvider, ...)` + `refreshListenable` により、認証状態変化とナビゲーションが疎結合で連携している
- **Preview 環境での利用**：Widgetbook Preview では `GoRouter` を使わず `ProviderScope` のみで Screen をラップするため、Preview 専用ルーターの定義が不要

### トレードオフ

- **go_router のバージョン間 API 変化**：go_router は比較的頻繁に breaking change が入るパッケージであり、メジャーバージョンアップ時に `StatefulShellRoute` 周辺の API 変更が必要になることがある（現在 14.x）
- **ネストルートの深さ**：`/ → plan/:id → booking` のように3階層になると、`context.pop()` のスタック管理が複雑になる場面がある。現在は `context.go('/plan/$id')` のように絶対パスで回避している
- **ディープリンク**：現時点でディープリンク（外部からのアプリ起動）は設定していない。iOS の `Info.plist` と Android の `AndroidManifest.xml` にスキーム登録が必要であり、追加作業となる

## 参考

- [go_router 公式ドキュメント](https://pub.dev/packages/go_router)
- [Flutter 公式: Deep linking](https://docs.flutter.dev/ui/navigation/deep-linking)
- 本プロジェクトの [ADR-007: MVVM + Repository パターンの採用](./007-mvvm-repository-pattern.md)
- 本プロジェクトの [ADR-011: 認証・認可の設計方針](./011-authentication-authorization.md) — redirect ガードの認証連携
- `travel_booking_mobile/lib/core/router/app_router.dart` — ルート定義の全体
