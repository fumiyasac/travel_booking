# ADR-010: Claude Code スキル設計方針

## ステータス

承認済み

## 日付

2026-12-06

## 背景

本プロジェクトでは Claude Code（Anthropic の AI コーディングアシスタント CLI）を開発の中心的なツールとして活用している。開発を進める中で、繰り返し行われる作業パターン（Riverpod コード生成の実行、スキーマ変更時の影響範囲の修正、テストの追加・修復など）が多数出てきた。

これらを毎回自然文で指示するのではなく、プロジェクト固有のコンテキストを持った「スキル」として `.claude/skills/` に定義することで、以下を実現したかった。

- **再現性**：同じ操作を何度行っても同じ手順・品質で実行される
- **コンテキスト継承**：スキルがプロジェクトのアーキテクチャ（MVVM + Repository）・命名規則・ファイル構成を知っている
- **自動起動**：ユーザーが明示的に `/skill-name` を書かなくても、自然文から「このスキルが該当する」と判断して自動実行できる

## スキルの種類と設計方針

### スキル一覧（2026-12 時点）

| スキル名 | 起動方法 | 概要 | 自動起動 |
|---|---|---|:---:|
| `flutter-gen` | `/flutter-gen` または自然文 | Riverpod `.g.dart` コード生成 | ✓ |
| `backend-up` | `/backend-up` のみ | Docker バックエンド起動 | — |
| `db-reset` | `/db-reset` のみ | 開発用 DB 初期化（破壊的操作） | — |
| `fix-endpoint` | `/fix-endpoint [IP]` のみ | GraphQL 接続先変更 | — |
| `graphql-check` | `/graphql-check` または自然文 | GraphQL 整合性チェック | ✓ |
| `add-feature` | `/add-feature <機能名>` | MVVM+Repository 雛形生成 | — |
| `add-route` | `/add-route` または自然文 | GoRoute 追加・ボトムナビ更新 | ✓ |
| `backend-resolver` | `/backend-resolver` または自然文 | GraphQL Resolver & typeDefs 生成 | ✓ |
| `schema-update` | `/schema-update` または自然文 | 全レイヤースキーマ変更（8ステップ） | ✓ |
| `bug-trace` | `/bug-trace <エラー>` または自然文 | バグ原因特定と修正 | ✓ |
| `add-viewmodel-test` | `/add-viewmodel-test` または自然文 | ViewModel テスト追加 | ✓ |
| `add-widget-test` | `/add-widget-test` または自然文 | Widget テスト自動生成 | ✓ |
| `add-mock-data` | `/add-mock-data` または自然文 | 条件付きテストデータ DB 投入 | ✓ |
| `state-audit` | `/state-audit` または自然文 | 状態管理監査 | ✓ |
| `perf-audit` | `/perf-audit` または自然文 | パフォーマンス静的監査 | ✓ |
| `widget-gen` | `/widget-gen` または自然文 | 共通ウィジェット雛形生成 | ✓ |
| `preview-setup` | `/preview-setup` または自然文 | Widgetbook Preview 初期化・ケース追加 | ✓ |
| `refactor-screen` | `/refactor-screen` または自然文 | Screen のリファクタリング | ✓ |
| `test-fix` | `/test-fix` または自然文 | 壊れたテストの自動検出・修復 | ✓ |
| `doc-sync` | `/doc-sync` または自然文 | ドキュメント更新漏れ検出・修復 | ✓ |
| `impact-analysis` | `/impact-analysis` または自然文 | 変更前の影響範囲を事前分析 | ✓ |

### 自動起動 vs 手動のみの分類基準

**手動のみ（`/skill-name` でのみ起動）**のスキルは以下の条件を満たすものを対象とした。

1. **破壊的操作を含む**：`db-reset` は DB を完全にリセットするため、自然文から誤って起動されると取り返しがつかない。`backend-up` は Docker デーモンへの操作であり、意図せず起動されるべきでない
2. **環境依存の具体的な引数が必要**：`fix-endpoint [IP]` はホスト PC の IP アドレスを引数として取るため、自然文からの推論ではなく明示的な指定が必要

それ以外の生成・確認・テスト系スキルはすべて自動起動を許可している。「ViewModel テストを追加して」「ルートを追加して」「スキーマを変更して」などの自然文から CLAUDE.md のスキル一覧と照合して自動実行される。

### スキルの構成要素

各スキルファイル（`.claude/skills/<name>.md`）は以下のセクションで構成される。

```
# <スキル名> — <概要一行>

対象: <引数またはコンテキスト>

## 前処理（必須）
実行前に必ず Read する参照ファイル一覧

## モード判定
引数に応じた動作モードの切り替えロジック

## 実行手順
ステップ番号付きの手順（Read → Edit/Write → Bash の順序）

## 完了条件
スキルが完了したとみなす基準
```

特に「前処理（必須）」セクションが重要で、スキルが実行される前に必ず読み込むべきファイル（Repository インターフェース、ViewModel のパターン例、既存スキーマ定義など）を列挙する。これにより、スキルが「現在のコード実態」に基づいて動作し、推測や古い情報に頼らないようにしている。

### references/ ディレクトリ

`.claude/skills/references/` には各スキルが参照するテンプレートや仕様書を置く。

- `preview-structure.md` — Widgetbook Preview のディレクトリ構成仕様
- `preview-case-template.md` — Preview ケースファイルのコードテンプレート
- `error-patterns.md` — バグ種別とその診断パターンのテーブル

これらを外部ファイルに分離することで、スキルファイル本体が肥大化せず、テンプレートを複数スキルで共有できる。

## 決定

**スキルは `.claude/skills/<name>.md` に定義し、CLAUDE.md の「カスタムスキル一覧」に登録する。** スキルは「前処理で参照ファイルを読む → コードを生成・変更する → 静的解析で確認する」の3フェーズ構造を原則とする。破壊的操作を含むスキルのみ手動起動に限定し、それ以外は自然文からの自動起動を許可する。

## 理由

### プロジェクト固有コンテキストの事前ロード

汎用の Claude Code は「このプロジェクトでは Repository インターフェースと実装クラスをペアで作る」「`.g.dart` は手動編集禁止」「Riverpod の Provider は `plan_list_viewmodel.dart` に定義する」といった規約を知らない。スキルの「前処理」セクションで毎回 `travel_plan_repository.dart` / `plan_list_viewmodel.dart` を Read するよう強制することで、スキルが常に「現在のコード実態」に基づいて動作する。

### 段階的なステップ定義

`schema-update` スキルは「8ステップ」で全レイヤーの変更を行う。各ステップが独立したアクション（Prisma スキーマ変更 → バックエンド型定義 → Resolver → Dart モデル → DataSource → ビルドランナー → テスト更新 → マイグレーション）として定義されており、どのステップまで完了したかが明確になる。これにより、スキルが途中で中断しても「どこから再開すればよいか」が分かる。

### 生成・確認・修正の一貫フロー

多くのスキルは以下のフローを踏む。

```
1. 既存コードを Read（コンテキスト取得）
2. 新しいファイルを Write / 既存ファイルを Edit
3. dart run melos run build_runner（コード生成）
4. dart run melos run analyze（静的解析で確認）
5. 関連テストがあれば dart run melos run test
```

このフローを各スキルが共通で踏むことで、「生成後に静的解析を忘れた」「build_runner を実行し忘れた」というミスがなくなる。

### skill_guidance.md によるスキル選択ガイド

`.claude/skill_guidance.md` に「どの状況でどのスキルを使うか」の判断フローを定義している。複数のスキルが候補になりうる曖昧なリクエスト（例: 「テストを書いて」→ add-viewmodel-test か add-widget-test か）を正しく分類するための補助情報として機能する。

## 結果

### 得られたもの

- **繰り返し作業の自動化**：「ViewModel テストを追加して」という一言で `@GenerateMocks` / `ProviderContainer` / テストケース実装 / build_runner 実行まで一貫して実行される
- **規約の実行時強制**：スキルが「前処理で既存コードを読む」ことで、プロジェクト規約（Repository ペア構成、MVVM パターン、命名規則）が生成コードに自動的に反映される
- **ADR・ドキュメントとの同期**：`doc-sync` スキルが README / ADR / CLAUDE.md の更新漏れを検出して修復するため、コード変更とドキュメントの乖離が最小化される
- **新機能開発のフロー標準化**：CLAUDE.md に「推奨フロー: `/add-feature` → `/add-route` → `/widget-gen` → `/preview-setup` → `/add-viewmodel-test`」として記載することで、新画面追加の手順が定義されている

### トレードオフ

- **スキルファイルのメンテナンス**：コードの構造が変わった場合（例: Repository インターフェースのシグネチャ変更、新しい ViewModel パターンの導入）、スキルの前処理に読み込むファイルやテンプレートを更新する必要がある。コードとスキルの乖離が生じると、スキルが誤ったコードを生成する
- **スキル数の増加**：現在 20 以上のスキルが存在し、各スキルの適用範囲が重複する場面もある（例: `add-route` と `add-feature` の組み合わせ）。`skill_guidance.md` でカバーしているが、スキル数が増えるほど選択の複雑さも増す
- **自動起動の誤検出リスク**：「バグを修正して」というリクエストに `bug-trace` が起動するのは正しいが、より複雑な文脈では別のスキルが適切な場合もある。スキルの `対象:` セクションの記述精度がマッチング精度に直結する

## 参考

- [Claude Code 公式ドキュメント](https://docs.anthropic.com/en/docs/claude-code)
- `.claude/skills/` — 全スキルの定義ファイル
- `.claude/skill_guidance.md` — スキル選択ガイド
- `travel_booking/CLAUDE.md` — スキル一覧と起動方法の全体リスト
