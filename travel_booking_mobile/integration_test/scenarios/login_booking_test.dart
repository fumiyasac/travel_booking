import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:travel_booking_mobile/main.dart' as app;

import '../helpers/app_driver.dart';

/// シナリオ 2: ログイン → 予約作成 → 予約履歴の確認
///
/// 前提:
/// - E2E バックエンド（localhost:4001）が起動済み
/// - seed.e2e.ts で e2e@example.com / E2eTest123 のユーザーが投入済み
/// - seed.e2e.ts で "[E2E] 東京シティツアー3日間" が投入済み
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('シナリオ 2: ログイン → 予約作成 → 予約履歴', () {
    setUp(() async {
      await AppDriver.clearSharedPreferences();
    });

    testWidgets('ログインに成功するとアカウントアイコンが表示される', (tester) async {
      unawaited(app.main());
      final driver = AppDriver(tester);

      await driver.waitForText('旅行プラン');

      // ログイン前: ログインアイコンが表示されている
      expect(find.byIcon(Icons.login), findsOneWidget);

      // ログイン実行
      await driver.login('e2e@example.com', 'E2eTest123');

      // ログイン後: アカウントアイコンに切り替わる
      expect(find.byIcon(Icons.account_circle), findsOneWidget);
      expect(find.byIcon(Icons.login), findsNothing);
    });

    testWidgets('ログイン後に予約フォームの Step 1（旅行者情報）を入力して次へ進める', (tester) async {
      unawaited(app.main());
      final driver = AppDriver(tester);

      await driver.waitForText('旅行プラン');
      await driver.login('e2e@example.com', 'E2eTest123');

      // プラン一覧からプラン詳細へ遷移
      await driver.waitForText('[E2E] 東京シティツアー3日間');
      await tester.tap(find.text('[E2E] 東京シティツアー3日間'));
      await driver.settle();

      // 予約するボタンをタップ
      expect(find.text('予約する'), findsOneWidget);
      await tester.tap(find.text('予約する'));
      await driver.settle();

      // 予約フォーム画面が表示される
      expect(find.text('予約する'), findsOneWidget); // AppBar タイトル

      // Step 1: 旅行者情報の各フィールドを入力
      // ログイン済みのため名前・メールは自動入力されている可能性があるが、上書きする
      final nameField = find.ancestor(
        of: find.text('お名前（代表者）'),
        matching: find.byType(TextField),
      );
      if (tester.any(nameField)) {
        await tester.tap(nameField);
        await tester.pump();
        await tester.enterText(nameField, 'E2Eテスト太郎');
        await tester.pump();
      }

      // メールアドレスフィールド
      final emailField = find.ancestor(
        of: find.text('メールアドレス'),
        matching: find.byType(TextField),
      );
      if (tester.any(emailField)) {
        await tester.tap(emailField);
        await tester.pump();
        await tester.enterText(emailField, 'e2e@example.com');
        await tester.pump();
      }

      // 電話番号フィールド
      final phoneField = find.ancestor(
        of: find.text('電話番号'),
        matching: find.byType(TextField),
      );
      if (tester.any(phoneField)) {
        await tester.tap(phoneField);
        await tester.pump();
        await tester.enterText(phoneField, '090-1234-5678');
        await tester.pump();
      }

      // 次へボタンをタップ
      await tester.tap(find.text('次へ: 日程・人数を選択'));
      await driver.settle();

      // Step 2 が表示されることを確認（「予約内容」セクションタイトル）
      expect(find.text('予約内容'), findsOneWidget);
    });

    testWidgets('予約完了後に予約履歴に予約が表示される', (tester) async {
      unawaited(app.main());
      final driver = AppDriver(tester);

      await driver.waitForText('旅行プラン');
      await driver.login('e2e@example.com', 'E2eTest123');

      // プラン詳細→予約フォームへ
      await driver.waitForText('[E2E] 東京シティツアー3日間');
      await tester.tap(find.text('[E2E] 東京シティツアー3日間'));
      await driver.settle();
      await tester.tap(find.text('予約する'));
      await driver.settle();

      // Step 1: 旅行者情報入力
      // TravelerInfoStep では TextFormField ベースのフィールドを使用
      // find.byType(TextFormField) または find.byType(TextField) でアクセス
      final textFields = find.byType(TextFormField);

      if (tester.widgetList(textFields).length >= 3) {
        await tester.enterText(textFields.at(0), 'E2Eテスト太郎');
        await tester.pump();
        await tester.enterText(textFields.at(1), 'e2e@example.com');
        await tester.pump();
        await tester.enterText(textFields.at(2), '090-1234-5678');
        await tester.pump();
      }

      await tester.tap(find.text('次へ: 日程・人数を選択'));
      await driver.settle();

      // Step 2: 日程選択 — DatePicker を開いてデフォルト日付で確定
      expect(find.text('予約内容'), findsOneWidget);
      // 旅行日選択タイルをタップ
      await tester.tap(find.text('旅行日を選択'));
      await driver.settle();

      // DatePicker が開く → OK ボタンをタップ（デフォルト日付 = 30日後）
      // Material DatePicker のボタンテキストは 'OK'
      if (tester.any(find.text('OK'))) {
        await tester.tap(find.text('OK'));
        await driver.settle();
      }

      await tester.tap(find.text('次へ: 内容を確認'));
      await driver.settle();

      // Step 3: 確認画面が表示される
      expect(find.text('予約を確定する'), findsOneWidget);
      await tester.tap(find.text('予約を確定する'));
      await driver.settle();

      // 予約確認画面（BookingConfirmationScreen）に遷移
      // AppBar タイトルや確認メッセージで確認
      expect(find.text('予約が完了しました'), findsOneWidget);

      // 予約履歴タブへ切り替え
      await driver.switchTab('予約履歴');

      // 予約したプランが一覧に表示されることを確認
      await driver.waitForText('[E2E] 東京シティツアー3日間');
      expect(find.text('[E2E] 東京シティツアー3日間'), findsOneWidget);
    });
  });
}
