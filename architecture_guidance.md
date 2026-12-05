# アーキテクチャガイド

`travel_booking` モノレポを構成する **Flutter モバイルアプリ**（`travel_booking_mobile`）と **Node.js バックエンド**（`travel_booking_backend`）のアーキテクチャをまとめたドキュメントです。

---

## 目次

1. [システム全体像](#1-システム全体像)
2. [Mobile アーキテクチャ](#2-mobile-アーキテクチャ)
   - 2-7. [認証フロー](#2-7-認証フロー)
3. [Backend アーキテクチャ](#3-backend-アーキテクチャ)
4. [Mobile ↔ Backend 通信設計](#4-mobile--backend-通信設計)
5. [テスト戦略](#5-テスト戦略)
6. [Widgetbook Preview 環境](#6-widgetbook-preview-環境)

---

## 1. システム全体像

```mermaid
graph LR
    subgraph monorepo["travel_booking  (Melos monorepo)"]
        subgraph mobile["travel_booking_mobile"]
            Flutter["Flutter / Dart 3.x"]
        end
        subgraph backend["travel_booking_backend"]
            Apollo["Apollo Server 5\nport 4000"]
            Prisma["Prisma 5"]
            MySQL["MySQL 8.0"]
            Apollo --> Prisma --> MySQL
        end
    end

    Flutter -->|"POST /graphql (HTTP)"| Apollo
    Apollo -->|"JSON レスポンス"| Flutter
```

| | Mobile | Backend |
|---|---|---|
| 言語 | Dart 3.x | TypeScript 5.x |
| フレームワーク | Flutter 3.x | Apollo Server 5.x |
| 状態管理 | Riverpod 3.x | — |
| 通信 | `dart:io HttpClient`（手書き GraphQL） | — |
| ローカル永続化 | SharedPreferences | — |
| DB | — | MySQL 8.0 + Prisma 5.x |
| インフラ | — | Docker Compose |

---

## 2. Mobile アーキテクチャ

### 2-1. レイヤー構成

採用パターンは **MVVM + Repository** の 3 層構造です。依存方向は常に **上から下** の一方向です。

```mermaid
graph TD
    subgraph Presentation["Presentation Layer"]
        Screen["Screen (Widget)"]
        ViewModel["ViewModel (@riverpod Notifier)"]
        Screen <-->|"ref.watch / ref.read"| ViewModel
    end

    subgraph Data["Data Layer"]
        RepoIF["Repository Interface"]
        RepoImpl["Repository Impl"]
        DS["DataSource (Remote / Local)"]
        RepoIF -->|"実装"| RepoImpl -->|"使用"| DS
    end

    subgraph Core["Core Layer"]
        CoreItems["GraphQLHttpClient / FavoritesStorage\nAppRouter / AppTheme"]
    end

    Presentation -->|"依存"| Data
    Data -->|"依存"| Core
```

### 2-2. ディレクトリ構成

```
lib/
├── main.dart
├── app.dart                              # ProviderScope + MaterialApp.router
│
├── core/
│   ├── auth/
│   │   ├── auth_service.dart             # flutter_secure_storage トークン管理（@keepAlive）
│   │   ├── auth_state.dart               # AuthState + AuthStateNotifier（login/register/logout）
│   │   └── auth_state.g.dart             # build_runner 自動生成
│   ├── config/graphql_config.dart        # GraphQLHttpClient（authTokenGetter で Bearer 付与）
│   ├── database/app_database.dart        # FavoritesStorage（SharedPreferences ラッパー）
│   ├── router/app_router.dart            # go_router 設定（認証ガード・refreshListenable）
│   └── theme/app_theme.dart             # テーマ定数
│
├── data/
│   ├── models/                           # データモデル（手書き fromJson / toJson）
│   │   ├── auth_user.dart                # AuthUser（id / email / name / token）
│   │   ├── travel_plan.dart
│   │   ├── favorite_plan.dart
│   │   ├── booking.dart
│   │   ├── plan_filter.dart
│   │   ├── travel_plan_image.dart
│   │   ├── itinerary_day.dart / itinerary_activity.dart
│   │   └── review.dart
│   ├── datasources/
│   │   ├── remote/
│   │   │   ├── auth_remote_data_source.dart         # Login / Register GraphQL ミューテーション
│   │   │   └── travel_plan_remote_datasource.dart   # プラン / 予約 GraphQL クエリ
│   │   └── local/favorite_local_datasource.dart     # SharedPreferences + Stream
│   └── repositories/
│       ├── auth_repository.dart                 # インターフェース
│       ├── auth_repository_impl.dart            # 実装（エラーコードを AppError にマッピング）
│       ├── travel_plan_repository.dart          # インターフェース
│       ├── travel_plan_repository_impl.dart     # 実装
│       ├── favorite_repository.dart             # インターフェース
│       ├── favorite_repository_impl.dart        # 実装
│       ├── recently_viewed_repository.dart      # インターフェース
│       └── recently_viewed_repository_impl.dart # 実装
│
└── presentation/
    ├── viewmodels/                        # @riverpod Notifier（.g.dart 自動生成）
    │   ├── plan_list_viewmodel.dart       # Provider 定義も集約
    │   ├── plan_detail_viewmodel.dart
    │   ├── booking_viewmodel.dart
    │   ├── favorite_viewmodel.dart
    │   ├── booking_history_viewmodel.dart
    │   └── recently_viewed_viewmodel.dart
    ├── screens/
    │   ├── auth/                          # 認証画面
    │   │   ├── login_screen.dart          # ログインフォーム
    │   │   ├── register_screen.dart       # アカウント登録フォーム
    │   │   └── _auth_helpers.dart         # authTextField / AuthFormHeader / AuthSubmitButton / AuthInlineError
    │   ├── home/                          # プラン一覧 + フィルター
    │   ├── plan_detail/                   # プラン詳細
    │   ├── booking/                       # 予約フォーム + 完了画面
    │   ├── favorites/                     # お気に入り一覧
    │   ├── booking_history/               # 予約履歴一覧
    │   └── recently_viewed/              # 最近閲覧したプラン
    └── widgets/                           # 共通ウィジェット
        ├── rating_stars.dart
        ├── loading_indicator.dart
        └── app_error_widget.dart

preview/                                   # Widgetbook Preview 環境（開発用）
├── main.dart                              # Widgetbook エントリポイント（@widgetbook.App）
├── mock_data.dart                         # プレビュー用モックプラン 3 件
├── mock_providers.dart                    # FakeInMemoryFavoritesStorage + previewProviderOverrides
├── main.directories.g.dart               # build_runner 自動生成 ← 手動編集禁止
└── components/                            # UseCase 定義（@widgetbook.UseCase）
    ├── rating_stars_preview.dart          # 3 UseCase
    ├── loading_indicator_preview.dart     # 2 UseCase
    ├── app_error_widget_preview.dart      # 2 UseCase
    └── plan_card_preview.dart             # 3 UseCase
```

---

### 2-3. Data Layer

#### モデル

freezed は使用せず、すべて手書きの `fromJson` / `toJson` / `copyWith` で実装しています。

| モデル | 用途 | 備考 |
|---|---|---|
| `TravelPlan` | プラン全体（一覧・詳細で共通） | `hasDiscount`, `primaryImageUrl` を computed property として定義 |
| `FavoritePlan` | お気に入り保存用 | `TravelPlan` のサブセット。`savedAt` を追加保持 |
| `Booking` | 予約情報 | `status: PENDING → CONFIRMED → CANCELLED` |
| `PlanFilter` | 検索フィルター条件 | `toGraphQLVariables()` で GraphQL 変数に変換 |
| `ItineraryDay` / `ItineraryActivity` | 旅程の日程・アクティビティ | ネスト構造 |
| `Review` | 口コミ | `reviewerName`, `rating`, `comment` |

#### DataSource

**`AuthRemoteDataSource`**

ログイン・登録ミューテーション文字列を `static const` として保持し、`GraphQLHttpClient` 経由で実行します。

| メソッド | GraphQL オペレーション | 戻り値 |
|---|---|---|
| `login(email, password)` | `mutation Login` | `(String token, AuthUser user)` ※ Record 型 |
| `register(email, password, name)` | `mutation Register` | `(String token, AuthUser user)` ※ Record 型 |

**`TravelPlanRemoteDataSource`**

GraphQL のクエリ・ミューテーション文字列を `static const` として保持し、`GraphQLHttpClient` 経由で実行します。

| メソッド | GraphQL オペレーション | 戻り値 |
|---|---|---|
| `getTravelPlans(filter, page, pageSize)` | `query GetTravelPlans` | `(List<TravelPlan>, totalCount, hasNextPage, totalPages)` ※ Record 型 |
| `getTravelPlan(id)` | `query GetTravelPlan` | `TravelPlan` |
| `createBooking(...)` | `mutation CreateBooking` | `Booking` |
| `cancelBooking(id)` | `mutation CancelBooking` | `void` |

**`FavoriteLocalDataSource`**

`FavoritesStorage`（SharedPreferences）を保持し、`StreamController.broadcast()` で変更をリアルタイム通知します。

```mermaid
flowchart TD
    Storage["FavoritesStorage\n(SharedPreferences)"]
    DS["FavoriteLocalDataSource\n_controller: StreamController.broadcast()"]
    FavVM["FavoriteViewModel\n(subscribe)"]

    Storage -->|"read / write"| DS
    DS -->|"Stream&lt;List&lt;FavoritePlan&gt;&gt;"| FavVM
```

`watchFavorites()` は呼び出し時に `_emitCurrent()` を実行するため、新規サブスクライバーが購読直後に最新状態を受け取れます。

#### Repository

インターフェースと実装をペアで定義し、Riverpod Provider で DI します。

| インターフェース | 実装クラス | 主なメソッド |
|---|---|---|
| `AuthRepository` | `AuthRepositoryImpl` | `login`, `register`, `logout`, `getCurrentUser`, `getToken` |
| `TravelPlanRepository` | `TravelPlanRepositoryImpl` | `getPlans`, `getPlan`, `createBooking`, `cancelBooking` |
| `FavoriteRepository` | `FavoriteRepositoryImpl` | `watchFavorites`, `isFavorite`, `addFavorite`, `removeFavorite`, `clearFavorites` |
| `RecentlyViewedRepository` | `RecentlyViewedRepositoryImpl` | `watchRecentlyViewed`, `addViewedPlan`, `getRecentlyViewedPlans`, `clearHistory` |

---

### 2-4. Presentation Layer

#### ViewModel 一覧

| ViewModel | State クラス | 主な責務 |
|---|---|---|
| `PlanListViewModel` | `PlanListState` | プラン一覧取得・ページネーション・フィルター管理 |
| `PlanDetailViewModel(planId)` | `PlanDetailState` | プラン詳細取得・お気に入りトグル |
| `BookingViewModel` | `BookingFormState` | フォーム入力管理・バリデーション・予約送信 |
| `FavoriteViewModel` | `FavoriteState` | お気に入りリストのストリーム購読・削除・全件削除 |
| `BookingHistoryViewModel` | `BookingHistoryState` | メール指定で予約履歴一覧取得 |
| `RecentlyViewedViewModel` | `RecentlyViewedState` | 最近閲覧プランの Stream 購読・履歴クリア |

各 State は `copyWith` を持つ**イミュータブルオブジェクト**です。エラーは `error: String?` フィールドで管理し、`clearError: true` フラグで明示的にリセットします。

**`BookingFormState` のバリデーション設計**

`_validate()` がフィールドごとに `Map<String, String> validationErrors` を返し、各 `updateXxx()` が対応するエラーキーを `_removeError(key)` で削除します。

#### Screen 一覧

| Screen | ルート | Widget 種別 |
|---|---|---|
| `HomeScreen` | `/` | `ConsumerStatefulWidget`（ScrollController 管理） |
| `PlanDetailScreen` | `/plan/:id`, `/favorites/plan/:id`, `/recently-viewed/plan/:id` | `ConsumerStatefulWidget` |
| `BookingScreen` | `/plan/:id/booking` | `ConsumerWidget` |
| `BookingConfirmationScreen` | `/booking/confirmation/:bookingId`（Shell 外） | `ConsumerWidget` |
| `FavoritesScreen` | `/favorites` | `ConsumerWidget` |
| `BookingHistoryScreen` | `/booking-history` | `ConsumerStatefulWidget` |
| `RecentlyViewedScreen` | `/recently-viewed`（Shell 外） | `ConsumerWidget` |
| `LoginScreen` | `/login`（Shell 外） | `ConsumerStatefulWidget` |
| `RegisterScreen` | `/register`（Shell 外） | `ConsumerStatefulWidget` |

---

### 2-5. Core Layer

#### `GraphQLHttpClient`

`dart:io` の `HttpClient` を直接使用しています（iOS での Keep-Alive 問題を避けるため、`http` パッケージの `IOClient` は不使用）。

| 設定項目 | 値 |
|---|---|
| Content-Type | `application/json; charset=utf-8` |
| `persistentConnection` | `false` |
| `connectionTimeout` | 30 秒 |
| デフォルト接続先（iOS） | `http://localhost:4000/graphql` |
| デフォルト接続先（Android） | `http://10.0.2.2:4000/graphql`（`Platform.isAndroid` で自動切替） |

`authTokenGetter` に `AuthService.getToken` を渡すことで、リクエスト毎に `Authorization: Bearer <token>` ヘッダーを付与します。トークン取得（Keychain アクセス）は TCP 接続を開く前に実行し、iOS でのプラットフォームチャネル / ネットワーク競合を回避しています。

| 実行環境 | URL |
|---|---|
| iOS シミュレーター | `http://localhost:4000/graphql`（自動） |
| Android エミュレーター | `http://10.0.2.2:4000/graphql`（自動） |
| 実機 | `http://<ホスト PC の IP>:4000/graphql`（手動設定） |

#### `AuthService`

`flutter_secure_storage` を使ってトークンとユーザー情報を iOS Keychain / Android Keystore に保存します。

| キー | 保存内容 |
|---|---|
| `auth_token` | JWT（文字列） |
| `auth_user` | AuthUser の JSON シリアライズ |

```dart
// 主なメソッド
Future<void> saveAuth(String token, AuthUser user)  // ログイン / 登録後に呼ぶ
Future<String?> getToken()                           // GraphQLHttpClient に authTokenGetter として渡す
Future<AuthUser?> restoreSession()                   // アプリ起動時に AuthStateNotifier.build() が呼ぶ
Future<void> logout()                                // 両キーを削除して _currentUser をクリア
```

#### `FavoritesStorage`

SharedPreferences のキー `favorite_plans` に `List<String>`（JSON シリアライズ済み）として保存します。`SharedPreferences` インスタンスを初回取得後にキャッシュして再利用します。

---

### 2-6. 状態管理（Riverpod 3.x）

`riverpod_generator` を使用し、`@riverpod` / `@Riverpod(keepAlive: true)` アノテーションから `.g.dart` ファイルを自動生成します。

#### Provider 一覧

| Provider | keepAlive | 種別 | 用途 |
|---|:---:|---|---|
| `authServiceProvider` | ✓ | 関数 Provider | `AuthService`（flutter_secure_storage トークン管理） |
| `authRemoteDataSourceProvider` | — | 関数 Provider | `AuthRemoteDataSource`（Login / Register GraphQL） |
| `authRepositoryProvider` | ✓ | 関数 Provider | `AuthRepositoryImpl` シングルトン |
| `authStateProvider` | ✓ | Notifier | 認証状態（isLoggedIn / currentUser / isLoading / error） |
| `appRouterProvider` | ✓ | 関数 Provider | `GoRouter`（認証ガード付き、refreshListenable で再評価） |
| `favoritesStorageProvider` | ✓ | 関数 Provider | `FavoritesStorage` シングルトン |
| `favoriteLocalDataSourceProvider` | ✓ | 関数 Provider | `FavoriteLocalDataSource`（StreamController を維持） |
| `favoriteRepositoryProvider` | ✓ | 関数 Provider | `FavoriteRepositoryImpl` シングルトン |
| `recentlyViewedStorageProvider` | ✓ | 関数 Provider | `RecentlyViewedStorage` シングルトン |
| `recentlyViewedLocalDataSourceProvider` | ✓ | 関数 Provider | `RecentlyViewedLocalDataSource`（StreamController を維持） |
| `recentlyViewedRepositoryProvider` | ✓ | 関数 Provider | `RecentlyViewedRepositoryImpl` シングルトン |
| `graphQLHttpClientProvider` | — | 関数 Provider | `GraphQLHttpClient`（authTokenGetter 経由で Bearer ヘッダー付与） |
| `travelPlanRemoteDataSourceProvider` | — | 関数 Provider | `TravelPlanRemoteDataSource`（autoDispose） |
| `travelPlanRepositoryProvider` | — | 関数 Provider | `TravelPlanRepositoryImpl`（autoDispose） |
| `planListViewModelProvider` | — | Notifier | プラン一覧の状態管理 |
| `planDetailViewModelProvider(planId)` | — | Notifier (family) | プラン詳細の状態管理 |
| `bookingViewModelProvider` | — | Notifier | 予約フォームの状態管理（currentUser で初期値設定） |
| `favoriteViewModelProvider` | — | Notifier | お気に入り一覧の状態管理 |
| `bookingHistoryViewModelProvider` | — | Notifier | 予約履歴一覧（currentUser.email でフィルタ） |
| `recentlyViewedViewModelProvider` | — | Notifier | 最近閲覧プランの状態管理 |
| `planIsFavoriteProvider(planId)` | — | Stream Provider (family) | カード単位のお気に入り boolean |

**keepAlive を使う理由**

認証系（`authService` / `authRepository` / `authState` / `appRouter`）を `keepAlive: true` にすることで、ログイン状態がアプリ起動中に維持されます。
`favoritesStorage` / `favoriteLocalDataSource` / `favoriteRepository` を `keepAlive: true` にすることで、`StreamController` がアプリ起動中に破棄されず、お気に入りの変更がリアルタイムで全 Widget に伝播します。

#### Provider 依存関係グラフ

```mermaid
graph TD
    subgraph keep["keepAlive: true（アプリ生存中は破棄されない）"]
        AuthSvc["authServiceProvider"]
        AuthRepo["authRepositoryProvider"]
        AuthState["authStateProvider"]
        AppRouter["appRouterProvider"]
        AuthSvc --> AuthRepo --> AuthState
        AuthState --> AppRouter
        FavStorage["favoritesStorageProvider"]
        FavDS["favoriteLocalDataSourceProvider"]
        FavRepo["favoriteRepositoryProvider"]
        FavStorage --> FavDS --> FavRepo
        RVStorage["recentlyViewedStorageProvider"]
        RVDS["recentlyViewedLocalDataSourceProvider"]
        RVRepo["recentlyViewedRepositoryProvider"]
        RVStorage --> RVDS --> RVRepo
    end

    subgraph auto["autoDispose（画面離脱時に破棄）"]
        GQL["graphQLHttpClientProvider"]
        TPRemoteDS["travelPlanRemoteDataSourceProvider"]
        TPRepo["travelPlanRepositoryProvider"]
        AuthSvc --> GQL
        GQL --> TPRemoteDS --> TPRepo
    end

    subgraph notifiers["Notifier / Stream Provider（autoDispose）"]
        PlanListVM["planListViewModelProvider"]
        PlanDetailVM["planDetailViewModelProvider(planId)"]
        BookingVM["bookingViewModelProvider"]
        FavVM["favoriteViewModelProvider"]
        BookingHistVM["bookingHistoryViewModelProvider"]
        RVVM["recentlyViewedViewModelProvider"]
        PlanIsFav["planIsFavoriteProvider(planId)"]
    end

    TPRepo --> PlanListVM
    TPRepo --> PlanDetailVM
    FavRepo --> PlanDetailVM
    TPRepo --> BookingVM
    AuthState --> BookingVM
    FavDS --> FavVM
    FavRepo --> FavVM
    TPRepo --> BookingHistVM
    AuthState --> BookingHistVM
    RVDS --> RVVM
    RVRepo --> RVVM
    FavDS --> PlanIsFav
```

#### お気に入りのリアルタイム更新フロー

```mermaid
flowchart TD
    Action["addFavorite() / removeFavorite()"]
    Emit["FavoriteLocalDataSource._emitCurrent()"]
    Stream["StreamController.broadcast().add(favorites)"]
    FavVM["FavoriteViewModel (subscribe)"]
    FavScreen["FavoritesScreen 再描画"]
    PlanProv["planIsFavoriteProvider(planId) × N件 (subscribe)"]
    PlanCard["PlanCard._FavoriteButton 再描画"]

    Action --> Emit --> Stream
    Stream --> FavVM --> FavScreen
    Stream --> PlanProv --> PlanCard
```

---

### 2-7. 認証フロー

#### 登録 / ログイン

```mermaid
sequenceDiagram
    actor User
    participant Screen as LoginScreen / RegisterScreen
    participant Notifier as AuthStateNotifier
    participant Repo as AuthRepositoryImpl
    participant DS as AuthRemoteDataSource
    participant Backend as Apollo Server
    participant Storage as AuthService (Keychain)

    User->>Screen: メール / パスワード入力 → 送信
    Screen->>Notifier: login() / register()
    Notifier->>Repo: login(email, password)
    Repo->>DS: mutate(loginMutation)
    DS->>Backend: POST /graphql { mutation Login }
    Backend-->>DS: { token, user }
    DS-->>Repo: (token, AuthUser)
    Repo->>Storage: saveAuth(token, user)
    Repo-->>Notifier: AuthUser
    Notifier-->>Screen: state.isLoggedIn = true
    Screen->>Screen: context.go(redirectTo)
```

#### アプリ起動時のセッション復元

```mermaid
sequenceDiagram
    participant App as app.dart (ProviderScope)
    participant Notifier as AuthStateNotifier.build()
    participant Storage as AuthService (Keychain)

    App->>Notifier: build() で _restoreSession() 呼び出し
    Notifier->>Storage: restoreSession()
    Storage-->>Notifier: AuthUser? (null = 未ログイン)
    Notifier-->>App: state.isLoggedIn = true / false
```

#### 認証が必要なルートへのリダイレクト

GoRouter の `redirect` コールバックが `refreshListenable`（`loginNotifier`）の変化を検知して再評価します。

```
未ログイン状態で /booking-history または /plan/:id/booking にアクセス
  → redirect: /login?from=<元のパス>
ログイン後
  → redirect: from パラメータが示す元のパスへ復帰
```

認証が必要なルートは `_requiresAuth(path)` で判定します（現在: `/booking-history` と `/plan/:id/booking`）。

---

### 2-8. ナビゲーション（go_router 14.x）

`StatefulShellRoute.indexedStack` でボトムナビ 3 タブを実装しています。

```mermaid
graph TD
    Shell["StatefulShellRoute.indexedStack"]

    subgraph Branch0["Branch 0（プランタブ）"]
        Home["/\nHomeScreen"]
        PlanDetail["/plan/:id\nPlanDetailScreen"]
        Booking["/plan/:id/booking\nBookingScreen"]
        Home --> PlanDetail --> Booking
    end

    subgraph Branch1["Branch 1（お気に入りタブ）"]
        Favorites["/favorites\nFavoritesScreen"]
        FavDetail["/favorites/plan/:id\nPlanDetailScreen"]
        Favorites --> FavDetail
    end

    subgraph Branch2["Branch 2（予約履歴タブ）"]
        BookingHist["/booking-history\nBookingHistoryScreen"]
    end

    Conf["/booking/confirmation/:bookingId\nBookingConfirmationScreen\n※ Shell 外のトップレベルルート"]
    RV["/recently-viewed\nRecentlyViewedScreen\n※ Shell 外のトップレベルルート"]
    RVDetail["/recently-viewed/plan/:id\nPlanDetailScreen"]

    Shell --> Branch0
    Shell --> Branch1
    Shell --> Branch2
    Booking -.->|"予約完了後に push"| Conf
    RV --> RVDetail
```

> **`indexedStack` の重要な挙動**
> 一度訪問したブランチのウィジェットツリーはタブ切り替え後も**破棄されません**。
> そのため `FavoriteViewModel` / `BookingHistoryViewModel` は初回訪問後、アプリ終了まで生存し続けます。

---

### 2-9. データフロー

#### プラン一覧取得（ページネーション付き）

```mermaid
flowchart TD
    HS["HomeScreen (initState)"]
    LP["planListViewModel.loadPlans()"]
    Repo["TravelPlanRepository.getPlans\n(filter, page=1, pageSize=20)"]
    DS["TravelPlanRemoteDataSource.getTravelPlans()"]
    Client["GraphQLHttpClient.query\n('GetTravelPlans', variables)"]
    HTTP["POST http://…/graphql"]
    Parse["TravelPlan.fromJson() × N 件"]
    State["PlanListState.copyWith(plans: [...])"]
    Redraw["HomeScreen 再描画 (ListView.builder)"]

    HS --> LP --> Repo --> DS --> Client --> HTTP --> Parse --> State --> Redraw
```

スクロールが末尾から 300px 以内になると `loadMore()` が呼ばれ、次ページのプランをリストに**追記**します。

#### お気に入り追加（プラン詳細から）

```mermaid
flowchart TD
    Tap["PlanDetailScreen (♡ タップ)"]
    Toggle["planDetailViewModel.toggleFavorite()"]
    FavRepo["FavoriteRepository.addFavorite(plan)"]
    FavDS["FavoriteLocalDataSource.addFavorite(plan)"]
    Storage["FavoritesStorage.add\n(FavoritePlan.fromTravelPlan(plan))"]
    Emit["_emitCurrent()"]
    Stream["StreamController.add(updatedFavorites)"]
    FavVM["FavoriteViewModel.state 更新"]
    FavScreen["FavoritesScreen 再描画\n(♡ 一覧に反映)"]
    PlanProv["planIsFavoriteProvider 更新"]
    PlanCard["PlanCard._FavoriteButton 再描画\n(♡ ボタンに反映)"]

    Tap --> Toggle --> FavRepo --> FavDS
    FavDS --> Storage
    FavDS --> Emit --> Stream
    Stream --> FavVM --> FavScreen
    Stream --> PlanProv --> PlanCard
```

---

## 3. Backend アーキテクチャ

### 3-1. レイヤー構成

```mermaid
graph TD
    subgraph Transport["Transport Layer"]
        Apollo["Apollo Server 4 (HTTP standalone)\nformatError でエラー整形して返す"]
    end
    subgraph Schema["Schema Layer"]
        TypeDefs["typeDefs.ts\n(SDL 形式の型・Query 定義)"]
    end
    subgraph Resolver["Resolver Layer"]
        Resolvers["planResolver / bookingResolver\nContext 経由で PrismaClient を受け取る"]
    end
    subgraph DAL["Data Access Layer"]
        Prisma["Prisma Client 5.x (ORM)"]
    end
    subgraph DB["Database Layer"]
        MySQL["MySQL 8.0 (Docker コンテナ)"]
    end

    Transport --> Schema --> Resolver --> DAL --> DB
```

`PrismaClient` インスタンスは `index.ts` でシングルトンとして生成し、Apollo Context 経由で全 Resolver に注入します。

```typescript
export interface Context {
  prisma: PrismaClient;
  currentUser: { id: string; email: string; name: string } | null;
}
context: async ({ req }): Promise<Context> => {
  if (!req.user) return { prisma, currentUser: null };
  const user = await prisma.user.findUnique({ where: { id: req.user.userId } });
  return { prisma, currentUser: user ? { id: user.id, email: user.email, name: user.name } : null };
}
```

### 3-2. ディレクトリ構成

```
src/
├── index.ts                            # Apollo Server エントリポイント（port 4000）
├── middleware/
│   ├── healthCheck.ts                  # GET /health — DB 接続確認（status/timestamp/uptime）
│   ├── rateLimit.ts                    # レート制限（15分/100リクエスト、standardHeaders: true）
│   ├── auth.ts                         # JWT 検証 Express ミドルウェア（Bearer → req.user）
│   └── requestLogger.ts               # Apollo プラグイン — オペレーション名・実行時間ログ
├── utils/
│   ├── logger.ts                       # pino ロガー（開発: pino-pretty / 本番: JSON）
│   └── auth.ts                         # generateToken / verifyToken / hashPassword / comparePassword / requireAuth
└── graphql/
    ├── typeDefs.ts                     # GraphQL スキーマ定義（SDL）
    └── resolvers/
        ├── index.ts                    # 全 Resolver をマージ
        ├── planResolver.ts             # Query: travelPlans, travelPlan
        ├── bookingResolver.ts          # Query: bookings, booking
        │                               # Mutation: createBooking, cancelBooking
        └── authResolver.ts             # Mutation: login, register
prisma/
├── schema.prisma                       # Prisma スキーマ（MySQL）
├── seed.ts                             # 初期データ投入スクリプト
└── migrations/                         # マイグレーション履歴
```

#### ミドルウェア構成

| レイヤー | ファイル | 登録方法 | 適用範囲 |
|---|---|---|---|
| ヘルスチェック | `middleware/healthCheck.ts` | `app.get('/health', ...)` | `/health` のみ |
| レート制限 | `middleware/rateLimit.ts` | `app.use('/graphql', rateLimit, ...)` | GraphQL エンドポイント |
| JWT 認証 | `middleware/auth.ts` | `app.use('/graphql', rateLimit, auth, ...)` | GraphQL エンドポイント |
| 構造化ログ | `middleware/requestLogger.ts` | `ApolloServer plugins: [...]` | 全 GraphQL オペレーション |

Express ミドルウェアの適用順は **rateLimit → authMiddleware → Apollo**。
`authMiddleware` は Bearer トークンを検証し `req.user` にセットする（失敗時も `next()` を呼ぶ）。
Resolver 側で `requireAuth(context)` を呼ぶことで認証が必要な操作を保護する。

---

### 3-3. GraphQL スキーマ

#### Query

| フィールド | 引数 | 戻り値 | 用途 |
|---|---|---|---|
| `travelPlans` | `filter`, `page`, `pageSize` | `TravelPlansResult!` | プラン一覧（ページネーション・フィルター） |
| `travelPlan` | `id: ID!` | `TravelPlan` | プラン詳細 |
| `bookings` | `customerEmail` | `[Booking!]!` | 予約一覧（メール絞り込み任意） |
| `booking` | `id: ID!` | `Booking` | 予約詳細 |

#### Mutation

| フィールド | 引数 | 戻り値 | 用途 |
|---|---|---|---|
| `createBooking` | `input: CreateBookingInput!` | `BookingResult!` | 予約作成 |
| `cancelBooking` | `id: ID!` | `BookingResult!` | 予約キャンセル |
| `login` | `input: LoginInput!` | `AuthResult!` | メール/パスワード認証・JWT 発行 |
| `register` | `input: RegisterInput!` | `AuthResult!` | 新規ユーザー登録・JWT 発行 |

#### 主要な型

**`TravelPlansResult`** — ページネーション情報を含むラッパー型

```graphql
type TravelPlansResult {
  plans:       [TravelPlan!]!
  totalCount:  Int!
  hasNextPage: Boolean!
  currentPage: Int!
  totalPages:  Int!
}
```

**`BookingResult`** — 成功・失敗を HTTP 200 で統一して返す

```graphql
type BookingResult {
  success: Boolean!
  message: String!
  booking: Booking
}
```

**`PlanFilterInput`** — フィルター・ソート条件

| フィールド | 型 | 説明 |
|---|---|---|
| `keyword` | `String` | title / description / destination / country / tags に対する部分一致 |
| `category` | `String` | カテゴリ完全一致 |
| `region` | `String` | 地域完全一致 |
| `minPrice` / `maxPrice` | `Float` | 価格範囲 |
| `maxDuration` | `Int` | 最大日数 |
| `difficulty` | `String` | 難易度完全一致 |
| `sortBy` | `String` | `price` / `rating` / `duration` / `createdAt`（デフォルト: `rating`） |
| `sortOrder` | `String` | `asc` / `desc`（デフォルト: `desc`） |

#### `TravelPlan` のサーバー側算出フィールド

| フィールド | 算出方法 |
|---|---|
| `availableSpots` | `maxParticipants - currentBookings` |
| `effectivePrice` | `discountPrice ?? price` |
| `tags` | DB の JSON 文字列を `JSON.parse()` で `string[]` に変換 |
| 日付系フィールド | `Date` → ISO 8601 文字列（`toISOString()`） |

---

### 3-4. Resolver 設計

#### `planResolver.ts`

**`travelPlans`** — フィルタリングとページネーション

```
buildPlanWhereClause(filter)
  → keyword があれば OR 条件（title / description / destination / country / tags）
  → isAvailable: true を常に付加

buildOrderByClause(sortBy, sortOrder)
  → price / rating / durationDays / createdAt を指定可能

Promise.all([
  prisma.travelPlan.findMany({ where, orderBy, skip, take, include: PLAN_INCLUDE }),
  prisma.travelPlan.count({ where })
])
→ TravelPlansResult を返す
```

`PLAN_INCLUDE` でリレーション（images / highlights / itinerary.activities / reviews）を一括 Eager Load します。

**`travelPlan`** — 単一プランの詳細取得

`prisma.travelPlan.findUnique()` で同じ `PLAN_INCLUDE` を使って全リレーションを取得します。

#### `bookingResolver.ts`

**`createBooking`** — Prisma トランザクションで予約作成と空き枠更新をアトミックに実行

```
prisma.$transaction(async (tx) => {
  1. travelPlan.findUnique()      → プランの存在確認
  2. plan.isAvailable チェック    → 予約受付中かどうか確認
  3. availableSpots チェック      → 空き枠が足りるか確認
  4. booking.create()             → 予約レコード作成（status: 'CONFIRMED'）
  5. travelPlan.update()          → currentBookings をインクリメント
})
```

バリデーション（空文字・メール形式・参加人数）はリゾルバ内で実施し、エラー時は `success: false` の `BookingResult` を返すことで **HTTP 200 を維持**します。

**`cancelBooking`** — トランザクションでキャンセルと空き枠復元をアトミックに実行

```
prisma.$transaction(async (tx) => {
  1. booking.findUnique()          → 予約の存在確認
  2. status === 'CANCELLED' チェック → 二重キャンセル防止
  3. booking.update('CANCELLED')   → ステータス更新
  4. travelPlan.update()           → currentBookings をデクリメント
})
```

---

### 3-5. データベース設計（Prisma + MySQL）

#### ER 図

```mermaid
erDiagram
    TravelPlan ||--o{ TravelPlanImage : "1:N"
    TravelPlan ||--o{ TravelPlanHighlight : "1:N"
    TravelPlan ||--o{ ItineraryDay : "1:N"
    ItineraryDay ||--o{ ItineraryActivity : "1:N"
    TravelPlan ||--o{ IncludedItem : "1:N"
    TravelPlan ||--o{ ExcludedItem : "1:N"
    TravelPlan ||--o{ Review : "1:N"
    TravelPlan ||--o{ Booking : "1:N"

    TravelPlan {
        String id PK "UUID"
        String title
        String tags "JSON配列を文字列として保存"
        Int currentBookings "予約数（トランザクションで増減）"
        Float discountPrice "null の場合は price が実売価格"
        Boolean isAvailable "false で一覧・予約から除外"
    }

    Booking {
        String id PK "UUID"
        String status "CONFIRMED or CANCELLED"
        String customerEmail
        Int numberOfPeople
        DateTime createdAt
    }
```

`TravelPlan` を親として、すべての子テーブルに `onDelete: Cascade` を設定（`Booking` を除く）。プラン削除時に関連データがすべて自動削除されます。

#### `Booking` のステータス遷移

```mermaid
stateDiagram-v2
    [*] --> CONFIRMED : createBooking 成功
    CONFIRMED --> CANCELLED : cancelBooking
    CANCELLED --> [*]

    note right of CONFIRMED
        PENDING は定義上存在するが
        createBooking 成功時は
        直接 CONFIRMED で作成される
    end note
```

---

### 3-6. インフラ構成（Docker Compose）

| サービス | イメージ | ポート | 用途 |
|---|---|---|---|
| `mysql` | `mysql:8.0` | 3306 | データベース本体 |
| `backend`（任意） | ローカルビルド | 4000 | バックエンドサーバー |

バックエンド単体は `npm run dev`（ts-node + nodemon）でも起動でき、開発中はホットリロードが有効です。

---

## 4. Mobile ↔ Backend 通信設計

### 通信方式

HTTP POST に GraphQL リクエストを乗せる方式です。Apollo Client や graphql ライブラリは使用せず、`dart:io HttpClient` で直接実装しています。

### リクエスト / レスポンス形式

**リクエスト**
```json
{
  "query": "query GetTravelPlans($filter: PlanFilterInput, $page: Int, $pageSize: Int) { ... }",
  "variables": { "filter": { "keyword": "東京" }, "page": 1, "pageSize": 20 }
}
```

**正常レスポンス**
```json
{ "data": { "travelPlans": { "plans": [...], "totalCount": 42, ... } } }
```

**エラーレスポンス**
```json
{ "errors": [{ "message": "指定したプランが見つかりません", "extensions": { "code": "NOT_FOUND" } }] }
```

### エラーハンドリング

| 条件 | `GraphQLHttpClient` の処理 | Repository でのマッピング |
|---|---|---|
| HTTP ステータスが 200 以外 | `Exception('GraphQL request failed: {status}')` をスロー | `catch (e)` → `GraphQLError(message)` |
| レスポンスに `errors` フィールドあり | `errors[0].extensions.code` を抽出して `GraphQLResponseException(message, code: code)` をスロー | `on GraphQLResponseException` → `GraphQLError(message, code: code)` |
| ネットワーク接続不可 | `SocketException` がそのまま伝播 | `on SocketException` → `NetworkError()` |

各 Repository の catch チェーン順は **`SocketException` → `HttpException` → `GraphQLResponseException` → `AppError` (rethrow) → `catch (e)`** です。  
`AuthStateNotifier._doAuth()` と各 ViewModel の catch ブロックが `AppError` を検知して `state.error` にセットします。

#### バックエンドの GraphQL エラーコード

| code | 意味 | 発生箇所 |
|---|---|---|
| `UNAUTHORIZED` | メール / パスワード不一致 | `authResolver.login` |
| `CONFLICT` | メールアドレス重複 | `authResolver.register` |
| `UNAUTHENTICATED` | 認証トークンなし / 無効 | `requireAuth()` ヘルパー |
| `VALIDATION_ERROR` | 入力値バリデーション失敗（Zod） | `validate()` ヘルパー |
| `NOT_FOUND` | 対象リソースが存在しない | 各 Resolver |
| `INTERNAL_SERVER_ERROR` | 未分類のサーバーエラー | `formatError` フォールバック |

### スキーマ変更時の更新順序

フィールドを 1 つ追加するだけで、以下のすべてのレイヤーに変更が必要です。

```mermaid
flowchart TD
    Step1["① prisma/schema.prisma\nPrisma スキーマにフィールド追加"]
    Step2["② src/graphql/typeDefs.ts\nGraphQL 型定義にフィールド追加"]
    Step3["③ Resolver の formatXxx()\nフォーマット関数にフィールド追加"]
    Step4["④ Dart モデルの fromJson()\nモデルクラスにフィールド追加"]
    Step5["⑤ DataSource のクエリ文字列\nGraphQL クエリにフィールド追加"]
    Step6["⑥ assets/graphql/*.graphql\nアセット側のクエリを同期"]
    Step7["⑦ npm run db:migrate\nDB マイグレーション実行"]
    Step8["⑧ dart run melos run build_runner\n.g.dart 再生成"]

    Step1 --> Step2 --> Step3 --> Step4 --> Step5 --> Step6 --> Step7 --> Step8

    style Step1 fill:#dbeafe
    style Step2 fill:#dbeafe
    style Step3 fill:#dbeafe
    style Step7 fill:#fef9c3
    style Step8 fill:#fef9c3
```

> **凡例**: 青 = Backend 変更、黄 = コマンド実行、白 = Mobile 変更

---

## 5. テスト戦略

### ViewModel テスト（test/viewmodels/）

```
test/viewmodels/
├── plan_list_viewmodel_test.dart               # PlanListViewModel
├── plan_list_viewmodel_test.mocks.dart         # 自動生成（@GenerateMocks）
├── plan_detail_viewmodel_test.dart
├── plan_detail_viewmodel_test.mocks.dart
├── booking_viewmodel_test.dart
├── booking_viewmodel_test.mocks.dart
├── favorite_viewmodel_test.dart
├── favorite_viewmodel_test.mocks.dart
├── booking_history_viewmodel_test.dart         # BookingHistoryViewModel
├── booking_history_viewmodel_test.mocks.dart   # 自動生成（@GenerateMocks）
├── recently_viewed_viewmodel_test.dart         # RecentlyViewedViewModel（Stream 制御）
└── recently_viewed_viewmodel_test.mocks.dart   # 自動生成（@GenerateMocks）
```

### Widget テスト（test/widgets/）

```
test/widgets/
├── rating_stars_test.dart               # RatingStars
├── loading_indicator_test.dart          # LoadingIndicator
├── plan_map_view_test.dart              # PlanMapView
├── app_error_widget_test.dart           # AppErrorWidget
├── async_state_builder_test.dart        # AsyncStateBuilder
└── booking_step_indicator_test.dart     # BookingStepIndicator
```

---

### テストの基本構造

```dart
@GenerateMocks([TravelPlanRepository])
void main() {
  late MockTravelPlanRepository mockRepository;
  late ProviderContainer container;

  setUp(() {
    mockRepository = MockTravelPlanRepository();
    container = ProviderContainer(
      overrides: [
        travelPlanRepositoryProvider.overrideWithValue(mockRepository),
      ],
    );
  });

  tearDown(() => container.dispose());
}
```

`FavoriteViewModel` のテストは `MockFavoriteLocalDataSource` も override し、`StreamController` 経由でストリームを手動制御します。

### テストカバレッジの観点

| カテゴリ | 確認内容 |
|---|---|
| 初期状態 | `isLoading`, `plans / favorites` が期待する初期値であること |
| 成功時 | API / Stream から返ったデータが `state` に正しく反映されること |
| 失敗時 | 例外が `state.error` にセットされ `isLoading: false` になること |
| エッジケース | 空リスト・ページネーション境界値・バリデーションエラーの組み合わせ |

---

## 6. Widgetbook Preview 環境

### 概要

[Widgetbook 3.x](https://docs.widgetbook.io/) を使ったウィジェット Preview 環境です。  
GraphQL バックエンド・GoRouter・SharedPreferences に依存せず、ウィジェットのバリエーションをブラウザ上で確認できます。

```mermaid
graph TD
    subgraph preview["lib/preview/（開発専用 entrypoint）"]
        Main["main.dart\nWidgetbook.material()"]
        MockData["mock_data.dart\nモックプランデータ"]
        MockProv["mock_providers.dart\nFakeInMemoryFavoritesStorage"]
        Gen["main.directories.g.dart\n自動生成（build_runner）"]
        Cases["components/*_preview.dart\n@widgetbook.UseCase 定義"]

        Main --> Gen
        Gen --> Cases
        Cases --> MockData
        Cases --> MockProv
    end

    subgraph app["lib/（本体）"]
        Widgets["presentation/widgets/\nScreens/widgets"]
    end

    Cases -->|"表示する Widget"| Widgets
```

### モック戦略

`PlanCard` は `planIsFavoriteProvider` → `favoriteLocalDataSourceProvider` → `favoritesStorageProvider` のチェーンを持つ `ConsumerWidget` です。  
SharedPreferences を呼び出さない `FakeInMemoryFavoritesStorage` で `favoritesStorageProvider` をオーバーライドすることで、チェーン全体が自動的にモックに切り替わります。

```dart
// mock_providers.dart
final previewProviderOverrides = [
  favoritesStorageProvider.overrideWith(
    (ref) => FakeInMemoryFavoritesStorage(),
  ),
];

// components/plan_card_preview.dart
@widgetbook.UseCase(name: '通常プラン（お気に入りなし）', type: PlanCard)
Widget buildPlanCardDefault(BuildContext context) {
  return ProviderScope(
    overrides: previewProviderOverrides,
    child: PlanCard(plan: mockPlanTokyo),
  );
}
```

### アドオン構成

| アドオン | 機能 |
|---|---|
| `MaterialThemeAddon` | `AppTheme.lightTheme`（本番と同じテーマ） |
| `ViewportAddon` | iPhone 13 / Samsung Galaxy A50 |
| `TextScaleAddon` | 0.85〜2.0 倍（アクセシビリティ確認） |
| `LocalizationAddon` | ja_JP |

### 起動コマンド

```bash
dart run melos run "preview:web"   # Chrome（推奨：サイズ調整しやすい）
dart run melos run preview         # デフォルトデバイス
```

### 新しい UseCase の追加手順

1. `lib/preview/components/xxx_preview.dart` を作成
2. `@widgetbook.UseCase(name: '...', type: TargetWidget)` アノテーションを付与
3. `dart run melos run build_runner` で `main.directories.g.dart` を再生成
4. `dart run melos run "preview:web"` で動作確認
