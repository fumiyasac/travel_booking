# ADR-009: モノレポ管理に Melos を採用した理由

## ステータス

承認済み

## 日付

2026-12-06

## 背景

本プロジェクトは Flutter モバイルアプリ（`travel_booking_mobile`）と Node.js/TypeScript バックエンド（`travel_booking_backend`）の2パッケージを1リポジトリで管理するモノレポ構成をとっている。

プロジェクト初期は `travel_booking_mobile/` と `travel_booking_backend/` を別々に `cd` して操作していたが、開発が進むにつれて以下の問題が顕在化した。

- **コマンドの実行場所を誤る**：`flutter analyze` を `travel_booking/` ルートから誤って実行するミスが繰り返された
- **CI スクリプトの冗長さ**：`cd travel_booking_mobile && flutter test && cd ../travel_booking_backend && npm test` のようなシェルスクリプトが CI/CD 設定に散在した
- **build_runner の実行忘れ**：Riverpod のコード生成を忘れて古い `.g.dart` のまま開発してしまう問題が起きた
- **新規メンバー（Claude Code）のオンボーディング**：「このプロジェクトでよく使うコマンドは何か」を CLAUDE.md に書く必要があり、コマンドを標準化したかった

## 検討した選択肢

### 1. Melos（採用）

Dart/Flutter プロジェクト向けのモノレポ管理ツール。`melos.yaml` にスクリプトを定義し、`dart run melos run <script>` で実行できる。`packageFilters` でスクリプトの実行対象パッケージをフィルタリングできる。

### 2. npm workspace（Node.js モノレポ）

`package.json` の `workspaces` フィールドでモノレポを管理する。バックエンドは Node.js だが、Flutter パッケージとの統合に向いていない。

### 3. Makefile

`make mobile-test`、`make backend-dev` のようなターゲットを定義する。シンプルだが Dart/Flutter 固有の機能（`packageFilters`、bootstrap 等）がなく、パッケージの管理は手動。

### 4. 管理ツールなし（ルート直下のシェルスクリプト）

`scripts/test.sh` のようなスクリプトを手書きする。Makefile と同様に Dart 固有の利点がない。

## 決定

**Melos を採用する。** `melos.yaml` を `travel_booking/` ルートに置き、開発でよく使うコマンドをすべてスクリプトとして定義する。

## 理由

### Dart/Flutter との親和性

Melos は Dart/Flutter プロジェクト専用に設計されており、`dart pub get` / `flutter test` / `dart run build_runner` 等のコマンドを `exec` フィールドで自然に記述できる。`sdkPath: auto` 設定により、`.dart_tool/` や FVM などの SDK 管理ツールと自動的に連携する。

```yaml
# melos.yaml
name: travel_booking
repository: https://github.com/fumiyasac/travel_booking

packages:
  - travel_booking_mobile  # Melos が管理するパッケージ（今後追加可能）

sdkPath: auto  # FVM 等の SDK 管理ツールと自動連携

command:
  bootstrap:
    usePubspecOverrides: true  # dependency_overrides を使ったローカル開発に対応
```

### packageFilters によるターゲット指定

`packageFilters.dirExists: lib` のように「`lib/` ディレクトリが存在するパッケージのみ」という条件でスクリプトの実行対象を絞り込める。これにより `melos run analyze` を実行すると Dart パッケージにのみ `flutter analyze` が実行され、Node.js バックエンドには適用されない。

```yaml
scripts:
  analyze:
    description: Run static analysis
    exec: flutter analyze
    packageFilters:
      dirExists: lib  # lib/ が存在するパッケージ（travel_booking_mobile）のみ対象

  preview:
    description: Widgetbook プレビューをデフォルトデバイスで起動
    exec: flutter run -t lib/preview/main.dart
    packageFilters:
      dirExists: lib/preview  # lib/preview/ が存在するパッケージのみ（Widgetbook が導入済みの場合）
```

### 標準化されたコマンドセット

`melos.yaml` に定義されたスクリプトが「このプロジェクトの標準コマンド」となる。CLAUDE.md / README / CI 設定のすべてが同じ `dart run melos run <script>` 形式を参照するため、コマンドの散在を防ぐ。

| スクリプト名 | 内容 |
|---|---|
| `build_runner` | Riverpod `.g.dart` コード生成（`--delete-conflicting-outputs`）|
| `build_runner:watch` | ウォッチモードでコード生成（開発中の常時起動用）|
| `test` | 全ユニットテスト実行 |
| `analyze` | 静的解析 |
| `format` | コードフォーマット |
| `clean` | ビルドキャッシュ削除 |
| `get` | 依存関係取得 |
| `preview` | Widgetbook Preview 起動（デバイス） |
| `preview:web` | Widgetbook Preview 起動（Chrome） |
| `setup-hooks` | Git pre-commit フック有効化（初回のみ） |

### Git フックとの統合

`setup-hooks` スクリプトが `git config core.hooksPath .githooks` を設定し、コミット前に自動でコード検証が走るようにしている。このスクリプトも `melos run setup-hooks` として標準化されており、新規メンバーのオンボーディング手順が CLAUDE.md の「初回セットアップ」に1コマンドで記述できる。

```yaml
setup-hooks:
  description: Git pre-commit フックを有効化する（初回セットアップ時に一度だけ実行）
  run: git config core.hooksPath .githooks && chmod +x .githooks/pre-commit && echo "✅ pre-commit フックを有効化しました"
```

### Claude Code スキルとの連携

CLAUDE.md に定義した Claude Code スキル（ADR-010）はすべて `dart run melos run <script>` を使ってコマンドを実行する。スキルからは「Melos 経由でコマンドを呼ぶ」というルールが一貫しているため、スキルの実装が簡潔になる。

## 結果

### 得られたもの

- **単一のコマンドエントリポイント**：`dart run melos run <script>` という形式が CLAUDE.md / README / CI 設定 / Claude Code スキルの全体で統一されている
- **コマンド実行場所の標準化**：すべてのコマンドをルートディレクトリから実行できる。`cd travel_booking_mobile` を忘れて失敗するミスがなくなった
- **新規メンバーのオンボーディング簡略化**：CLAUDE.md の「初回セットアップ」セクションを実行するだけでプロジェクトが動く状態になる
- **CI/CD の簡潔化**：GitHub Actions のワークフローが `dart run melos bootstrap && dart run melos run test` の形式で記述できる

### トレードオフ

- **Melos 自体のグローバルインストールが必要**：`dart pub global activate melos` と PATH への追加が初回セットアップで必要。これを忘れると `melos` コマンドが見つからないエラーが出る
- **現状 1 Dart パッケージのみ**：`packages:` に `travel_booking_mobile` しか登録されておらず、Melos のモノレポ管理能力（複数パッケージ間の依存解決、並列実行）が活用できていない。将来的にパッケージを分割する場合に真価を発揮する
- **バックエンドコマンドは対象外**：Node.js バックエンドのコマンド（`npm run dev` / `npm run db:migrate`）は Melos のスクリプトに含まれていない。バックエンド操作は `cd travel_booking_backend && npm run ...` で行う必要がある

## 参考

- [Melos 公式ドキュメント](https://melos.invertase.dev/)
- `travel_booking/melos.yaml` — スクリプト定義の全体
- `travel_booking/CLAUDE.md` — Melos コマンドを参照した開発手順
