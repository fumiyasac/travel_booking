# ADR-005: ORM に Prisma を採用した理由

## ステータス

承認済み

## 日付

2026-12-06

## 背景

バックエンド（Node.js / TypeScript + Apollo Server）のデータアクセス層で ORM を選定する必要があった。本プロジェクトは MySQL 8.0 を使用し、以下の要求があった。

- **TypeScript との型統合**：クエリ結果の型が TypeScript で自動的に得られ、実行時の型エラーを防ぎたい
- **スキーマをコードで管理**：DB スキーマをバージョン管理下に置き、マイグレーションをコマンドで実行できること
- **リレーション操作の簡潔な記述**：TravelPlan が Image / Highlight / ItineraryDay / Review など多くのリレーションを持つため、JOIN を手書き SQL なしで扱いたい
- **開発効率**：スキーマを変更した際に API 型・クエリ型が自動更新されること

## 検討した選択肢

### 1. Prisma 5.x（採用）

`schema.prisma` にモデルを定義すると、TypeScript の型定義と Prisma Client が自動生成される。クエリは `prisma.travelPlan.findMany({ include: { images: true, reviews: true } })` のように書き、戻り値は TypeScript の型として完全に推論される。マイグレーションは `prisma migrate dev` で管理し、`migrations/` ディレクトリに SQL 履歴が残る。

### 2. TypeORM

TypeScript 向け ORM として広く使われてきた。デコレータベースのエンティティ定義が特徴だが、デコレータは TypeScript の実験的機能であり、設定が煩雑になる。また、Prisma の `schema.prisma` のような単一のスキーマファイルが存在せず、エンティティクラス自体がスキーマ定義を兼ねるため、スキーマ全体の俯瞰が難しい。

### 3. Knex.js（クエリビルダー）

SQL に近い記述でクエリを組み立てられる。軽量だが型推論が弱く、クエリ結果の型を手動で定義する必要がある。リレーションの処理も自前実装が必要。

### 4. 生の MySQL2 ドライバ（SQL 直接実行）

最大の自由度を持つが、SQL インジェクション対策・型定義・マイグレーション管理をすべて自前で行う必要がある。開発速度と保守性の観点から採用しなかった。

### 5. Sequelize

JavaScript ORM として老舗だが TypeScript サポートが後付けで、型推論の質は Prisma に劣る。

## 決定

**Prisma 5.x を採用する。** `schema.prisma` を唯一のスキーマ定義ソースとし、マイグレーションは `prisma migrate dev` で管理する。クエリはすべて Prisma Client を通じて実行し、SQL を直接書かない。

## 理由

### schema.prisma による全体俯瞰

`prisma/schema.prisma` にすべてのモデルが宣言されており、DB スキーマの全体像を1ファイルで把握できる。本プロジェクトの主要モデル構造は以下のとおり。

```prisma
model TravelPlan {
  id              String                @id @default(uuid())
  title           String
  description     String                @db.Text
  price           Float
  discountPrice   Float?
  durationDays    Int
  maxParticipants Int
  currentBookings Int                   @default(0)
  category        String
  difficulty      String
  rating          Float                 @default(0.0)
  tags            String                @db.Text   // JSON 文字列として格納
  images          TravelPlanImage[]
  highlights      TravelPlanHighlight[]
  itinerary       ItineraryDay[]
  reviews         Review[]
  bookings        Booking[]
  createdAt       DateTime              @default(now())
  updatedAt       DateTime              @updatedAt
}
```

`@default(uuid())` で主キーを UUID 自動生成し、`@default(now())` と `@updatedAt` で監査フィールドを宣言的に定義している。

### 型安全なクエリと include によるリレーション取得

Prisma Client は `findMany` / `findUnique` の戻り値型を `include` オプションの内容に応じて推論する。存在しないフィールドを指定するとコンパイルエラーになる。

```typescript
// planResolver.ts — include で関連モデルをまとめて取得
const plan = await prisma.travelPlan.findUnique({
  where: { id },
  include: {
    images: { orderBy: { displayOrder: 'asc' } },
    highlights: true,
    itinerary: {
      orderBy: { dayNumber: 'asc' },
      include: { activities: { orderBy: { startTime: 'asc' } } },
    },
    includedItems: true,
    excludedItems: true,
    reviews: { orderBy: { createdAt: 'desc' } },
  },
});
// plan の型は Prisma が自動的に推論。plan.images は TravelPlanImage[] として型付けられる
```

### カスケード削除の宣言

リレーションに `onDelete: Cascade` を指定することで、TravelPlan が削除されたときに関連レコード（Image, Highlight, ItineraryDay 等）が自動削除される。SQL の `ON DELETE CASCADE` と同義だが、`schema.prisma` に宣言することでリレーション仕様が明示的になる。

```prisma
model TravelPlanImage {
  plan   TravelPlan @relation(fields: [planId], references: [id], onDelete: Cascade)
  planId String
}
```

### マイグレーション管理

スキーマ変更は以下のフローで行う。

```bash
# schema.prisma を編集後
npm run db:migrate    # → prisma migrate dev（開発時）
# SQL ファイルが prisma/migrations/ に追記される
```

`prisma/migrations/` ディレクトリにマイグレーション SQL が蓄積されるため、DB スキーマの変更履歴を git で管理できる。本番環境では `prisma migrate deploy` で未適用のマイグレーションのみを順に実行する。

### binaryTargets による Docker 対応

Prisma Client は実行環境のバイナリに対応したエンジンを使う。Docker コンテナ（linux-musl-openssl-3.0.x）と開発マシン（native）の両方で動作させるため、`binaryTargets` を両方指定している。

```prisma
generator client {
  provider      = "prisma-client-js"
  binaryTargets = ["native", "linux-musl-openssl-3.0.x"]
}
```

### tags フィールドの JSON 文字列格納

`TravelPlan.tags` は `String[] @db.Text` ではなく `String @db.Text` として、JSON 文字列（`["東京", "文化", "グルメ"]`）で格納している。MySQL 8.0 の `JSON` 型を使わない理由は、Prisma の JSON 型フィルタリングが MySQL 8.0 の制約を受けやすいためである。バックエンドの `formatPlan()` ヘルパーが `JSON.parse()` / `JSON.stringify()` で変換する。

```typescript
// planResolver.ts
export function parseTags(raw: string | null): string[] {
  if (!raw) return [];
  try { return JSON.parse(raw); } catch { return []; }
}
```

## 結果

### 得られたもの

- **型安全なクエリ**：存在しないフィールドや誤った型の値をコンパイルエラーとして検出できる
- **スキーマの単一ソース**：`schema.prisma` を見るだけで DB の全テーブル・フィールド・リレーションを把握できる
- **マイグレーション履歴**：`prisma/migrations/` に SQL 履歴が残り、スキーマ変更の経緯を追跡できる
- **Prisma Studio**：`npm run db:studio` でブラウザからデータを閲覧・編集できる（開発時のデバッグに便利）
- **DataLoader との統合**：`prisma.travelPlan.findMany({ where: { id: { in: ids } } })` による一括取得が DataLoader の `batchLoadFn` と自然に組み合わせられる

### トレードオフ

- **生 SQL が難しい**：複雑な集計クエリや Window 関数を使いたい場合、`prisma.$queryRaw` を使う必要があり、型推論が失われる。現在のクエリは Prisma Client で表現できているが、将来の要件によっては制約になりうる
- **N+1 問題への注意**：`include` で一度に関連を取得できるが、Resolver 内で不用意にネストした `findMany` を呼ぶと N+1 問題が発生する。現在は DataLoader（`planLoader.load(id)`）でプラン一覧のバッチ取得を行い、N+1 を回避している
- **全レイヤーへの変更波及**：フィールドを1つ追加すると `schema.prisma` → `typeDefs.ts` → Resolver → Dart モデル → DataSource クエリ文字列 → DB マイグレーションの順に変更が必要（CLAUDE.md の「Prisma スキーマ変更の影響範囲」に記載済み）
- **Docker ビルドサイズ**：`binaryTargets` を複数指定するとコンテナイメージに複数のエンジンバイナリが含まれ、イメージサイズが増加する

## 参考

- [Prisma 公式ドキュメント](https://www.prisma.io/docs)
- [Prisma with Apollo Server](https://www.apollographql.com/docs/apollo-server/integrations/building-integrations)
- 本プロジェクトの [ADR-003: API 通信に GraphQL を採用した理由](./003-graphql-api-design.md) — Resolver からの Prisma 利用
- `travel_booking_backend/prisma/schema.prisma` — スキーマ全体
- `travel_booking_backend/prisma/seed.ts` — 初期データ投入スクリプト
