# ADR-008: バリデーション戦略（二層バリデーション）

## ステータス

承認済み

## 日付

2026-12-06

## 背景

旅行予約フォームの入力値を検証するにあたり、「どの層でどのようにバリデーションを行うか」を決める必要があった。本システムは Flutter モバイルクライアントとバックエンド（Apollo Server / Prisma）の2層構造であり、両層でのバリデーションをどう設計・実装するかが問題となった。

具体的なバリデーション対象は以下のとおりである。

- **予約フォーム**（`CreateBookingInput`）：customerName / customerEmail / customerPhone / numberOfPeople / travelDate
- **プランフィルター**（`PlanFilterInput`）：category / difficulty / minPrice / maxPrice / maxDuration / sortBy / sortOrder
- **ページネーション**（page / pageSize）

ユーザー体験の観点では、フォームに入力するたびにサーバーまでリクエストを送るのは遅すぎる。一方、クライアント側のバリデーションのみでは、直接 API を叩くクライアントからの不正な入力を防げない。

## 検討した選択肢

### 1. バックエンド Zod + フロントエンド手動バリデーション Map（採用）

バックエンドは Zod で GraphQL 引数を検証し、エラーを `GraphQLError` として返す。フロントエンドは ViewModel でフィールドごとに手動でバリデーションを行い、`Map<String, String> validationErrors` として State に保持する。

### 2. バックエンドのみ Zod、フロントエンドはサーバーエラー表示

フロントエンドでは事前検証を行わず、送信してからサーバーエラーを表示する。UX が悪い（ネットワーク往復後にエラーが分かる）ため採用しなかった。

### 3. バックエンド・フロントエンドともに同じバリデーションライブラリを使う

フロントエンドに JavaScript のバリデーションライブラリを持ち込む（Dart の `validators` パッケージ等）。ライブラリの追加と API の学習コストに見合う複雑なバリデーションがなく、過剰と判断した。

### 4. GraphQL スキーマ側でバリデーション（カスタムスカラー）

`EmailAddress` / `PhoneNumber` 等のカスタムスカラーを GraphQL に定義する。型システムでバリデーションを表現できるが、エラーメッセージのカスタマイズが難しく、実装コストも高い。

## 決定

**バックエンドは Zod、フロントエンドはステップ別 Map バリデーションの二層構造を採用する。** 両層は独立して実装し、バリデーションルールは原則一致させる（例: 電話番号の正規表現パターン）。

## 理由

### バックエンド: Zod による一元的なスキーマ定義

バックエンドのバリデーションは `travel_booking_backend/src/graphql/validations/schemas.ts` に Zod スキーマとして集約している。3つのスキーマを定義し、TypeScript の型も同時にエクスポートする。

```typescript
// validations/schemas.ts

// 予約入力のバリデーション
export const createBookingSchema = z.object({
  planId:         z.string().min(1, { message: 'planId is required' }),
  customerName:   z.string().min(1, { message: 'customerName is required' }),
  customerEmail:  z.string().email({ message: 'customerEmail: invalid email address' }),
  customerPhone:  z.string()
    .min(1, { message: 'customerPhone is required' })
    .regex(/^[\d\-\+\(\)\s]{10,15}$/, { message: 'customerPhone must be a valid phone number (10–15 digits)' }),
  numberOfPeople: z.number().int().min(1, { message: 'numberOfPeople must be >= 1' }),
  travelDate:     z.string().min(1).refine((s) => !isNaN(Date.parse(s)), {
    message: 'travelDate must be a valid date string',
  }),
  specialRequests: z.string().optional(),
  paymentMethod:   z.string().optional(),
});

// プランフィルターのバリデーション（category / difficulty の enum 制約を含む）
export const planFilterSchema = z.object({
  category:    z.enum(['city', 'cultural', 'nature', 'adventure', 'leisure']).optional(),
  difficulty:  z.enum(['easy', 'moderate', 'hard']).optional(),
  minPrice:    z.number().min(0).optional(),
  maxPrice:    z.number().min(0).optional(),
  maxDuration: z.number().int().min(1).optional(),
  sortBy:      z.enum(['rating', 'price', 'duration', 'createdAt']).optional(),
  sortOrder:   z.enum(['asc', 'desc']).optional(),
}).refine(
  (data) => data.minPrice === undefined || data.maxPrice === undefined || data.minPrice <= data.maxPrice,
  { message: 'minPrice must be <= maxPrice', path: ['minPrice'] },
);

// ページネーションのバリデーション（上限 50 件）
export const paginationSchema = z.object({
  page:     z.number().int().min(1).default(1),
  pageSize: z.number().int().min(1).max(50).default(20),
});
```

各スキーマは GraphQL Resolver の冒頭で `schema.parse(args)` を呼び出して検証される。失敗すると `ZodError` が発生し、`GraphQLError` として `VALIDATION_ERROR` コードとともにクライアントに返される。

### フロントエンド: ステップ別 Map バリデーション

フロントエンドの予約フォームは3ステップのウィザード形式（Step 0: 旅行者情報 / Step 1: 日程・人数 / Step 2: 確認）である。各ステップの「次へ」ボタン押下時に `BookingViewModel._validateStep(step)` が呼ばれ、エラーがあれば `Map<String, String> validationErrors` として State に設定される。

```dart
// booking_viewmodel.dart — ステップ別バリデーション
Map<String, String> _validateStep(int step) {
  final errors = <String, String>{};
  if (step == 0) {
    // 旅行者情報
    if (state.customerName.trim().isEmpty) {
      errors['customerName'] = 'お名前を入力してください';
    }
    final email = state.customerEmail.trim();
    if (email.isEmpty) {
      errors['customerEmail'] = 'メールアドレスを入力してください';
    } else if (!RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(email)) {
      errors['customerEmail'] = '有効なメールアドレスを入力してください';
    }
    final phone = state.customerPhone.trim();
    if (phone.isEmpty) {
      errors['customerPhone'] = '電話番号を入力してください';
    } else if (!RegExp(r'^[\d\-\+\(\)\s]{10,15}$').hasMatch(phone)) {
      errors['customerPhone'] = '有効な電話番号を入力してください（10〜15桁）';
    }
  } else if (step == 1) {
    // 日程・人数
    if (state.travelDate == null) {
      errors['travelDate'] = '旅行日を選択してください';
    } else if (state.travelDate!.isBefore(DateTime.now())) {
      errors['travelDate'] = '旅行日は本日以降の日付を選択してください';
    }
    if (state.numberOfPeople < 1) {
      errors['numberOfPeople'] = '人数は1人以上を選択してください';
    }
  }
  return errors;
}
```

フィールドを更新するたびに `_removeError(key)` を呼んで対応するエラーをクリアし、ユーザーが修正した瞬間にエラーが消えるようにしている。

```dart
void updateCustomerName(String value) {
  state = state.copyWith(
    customerName: value,
    validationErrors: _removeError('customerName'),  // 入力開始でエラークリア
  );
}
```

### バリデーションルールの一致

電話番号の正規表現パターンは両層で同じ `/^[\d\-\+\(\)\s]{10,15}$/` を使用している。メールアドレスの検証はフロントエンドが簡易正規表現（`[^@]+@[^@]+\.[^@]+`）、バックエンドが Zod の `z.string().email()` と厳密さが異なるが、フロントエンドで基本的な形式チェックを行い、厳密な検証はバックエンドに委ねる分担にしている。

## 結果

### 得られたもの

- **即時フィードバック**：「次へ」ボタン押下時にネットワーク往復なしでバリデーションエラーを表示できる
- **バックエンドによる防衛的検証**：クライアントを介さない直接 API アクセス時もバックエンドで不正入力を弾ける
- **エラーの局所化**：`Map<String, String> validationErrors` のキーがフィールド名なので、各フォームフィールドの直下にエラーメッセージを表示できる
- **ステップごとの検証**：全フィールドを一度に検証するのではなく、各ステップで必要なフィールドのみ検証するため、ユーザーは現在のステップに集中できる
- **Zod スキーマの型エクスポート**：`PlanFilterInput` / `CreateBookingInput` 型が Zod から生成されるため、Resolver の引数型と一致が保証される

### トレードオフ

- **バリデーションルールの二重管理**：フロントエンドとバックエンドでバリデーションルールが重複しており、変更時に両方を更新する必要がある。電話番号の正規表現を変更する場合、`schemas.ts` と `booking_viewmodel.dart` の両方を修正しなければならない
- **バックエンドエラーの表示先マッピング**：サーバーバリデーションエラーが返ってきた場合、エラーメッセージをどのフォームフィールドに表示するかのマッピングが現状未実装。バックエンドエラーは `AppErrorWidget` として画面上部に表示されるが、フィールドレベルでの表示はできていない

## 参考

- [Zod 公式ドキュメント](https://zod.dev/)
- 本プロジェクトの [ADR-003: API 通信に GraphQL を採用した理由](./003-graphql-api-design.md)
- 本プロジェクトの [ADR-004: エラーハンドリングに sealed class を採用した理由](./004-sealed-class-error-handling.md)
- `travel_booking_backend/src/graphql/validations/schemas.ts` — Zod スキーマ定義
- `travel_booking_mobile/lib/presentation/viewmodels/booking_viewmodel.dart` — フロントエンドバリデーション実装
