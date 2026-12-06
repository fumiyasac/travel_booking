# Architecture Decision Records (ADR)

このディレクトリはプロジェクトの重要なアーキテクチャ上の決定を記録します。

## ADR とは

ADR（Architecture Decision Record）は「なぜそのアーキテクチャを選んだか」を記録するドキュメントです。
コードを読んでも分からない判断の背景・トレードオフ・却下した代替案を残すことで、
将来の自分やチームメンバーが同じ議論を繰り返さずに済みます。

## ファイル命名規則

```
NNN-kebab-case-title.md
```

- `NNN`: 3桁のゼロ埋め連番（001, 002, ...）
- タイトル: 決定内容を端的に表す kebab-case

## ステータス

| 値 | 意味 |
|---|---|
| 提案中 | 議論中・未確定 |
| 承認済み | 採用・実装済み |
| 廃止 | 別の ADR に置き換えられた |
| 非推奨 | 使用を避けるべきだが削除はしない |

## 一覧

| 番号 | タイトル | ステータス |
|---|---|---|
| [ADR-001](001-riverpod-state-management.md) | 状態管理に Riverpod を採用した理由 | 承認済み |
| [ADR-002](002-gorouter-navigation.md) | ナビゲーションに go_router を採用した理由 | 承認済み |
| [ADR-003](003-graphql-api-design.md) | API 通信に GraphQL を採用した理由 | 承認済み |
| [ADR-004](004-sealed-class-error-handling.md) | エラーハンドリングに sealed class を採用した理由 | 承認済み |
| [ADR-005](005-prisma-orm.md) | ORM に Prisma を採用した理由 | 承認済み |
| [ADR-006](006-freezed-not-adopted.md) | データモデルに freezed を採用しなかった理由 | 承認済み |
| [ADR-007](007-mvvm-repository-pattern.md) | MVVM + Repository パターンの採用 | 承認済み |
| [ADR-008](008-validation-strategy.md) | バリデーション戦略（二層バリデーション） | 承認済み |
| [ADR-009](009-melos-monorepo.md) | モノレポ管理に Melos を採用した理由 | 承認済み |
| [ADR-010](010-claude-code-skill-design.md) | Claude Code スキル設計方針 | 承認済み |
| [ADR-011](011-authentication-authorization.md) | 認証・認可の設計方針 | 承認済み |
