import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:travel_booking_mobile/main.dart' as app;

import '../helpers/app_driver.dart';

/// シナリオ 1: プラン一覧の表示 → プラン詳細の表示
///
/// 前提:
/// - E2E バックエンド（localhost:4001）が起動済み
/// - seed.e2e.ts で "[E2E] 東京シティツアー3日間" が投入済み
/// - 起動時に --dart-define=GRAPHQL_URL=http://localhost:4001/graphql を指定
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('シナリオ 1: プラン一覧 → プラン詳細', () {
    setUp(() async {
      await AppDriver.clearSharedPreferences();
    });

    testWidgets('プラン一覧が表示され、カードをタップするとプラン詳細が開く', (tester) async {
      unawaited(app.main());
      final driver = AppDriver(tester);

      // ── ホーム画面のロード ─────────────────────────────────────
      // AppBar タイトル「旅行プラン」が表示されるまで待機
      await driver.waitForText('旅行プラン');

      // E2E シードプランが一覧に表示されるまで待機
      await driver.waitForText('[E2E] 東京シティツアー3日間');

      // プランカードが少なくとも 1 件存在することを確認
      expect(find.text('[E2E] 東京シティツアー3日間'), findsOneWidget);

      // ── プラン詳細への遷移 ────────────────────────────────────
      await tester.tap(find.text('[E2E] 東京シティツアー3日間'));
      await driver.settle();

      // プラン詳細画面に遷移したことを確認（タイトルが詳細画面の AppBar に表示される）
      expect(find.text('[E2E] 東京シティツアー3日間'), findsWidgets);

      // 詳細情報の要素が表示されていることを確認
      expect(find.text('東京'), findsWidgets); // destination
      expect(find.text('日本'), findsWidgets); // country
      // 予約ボタンが存在することを確認
      expect(find.text('予約する'), findsOneWidget);
    });

    testWidgets('複数のプランが一覧に表示される', (tester) async {
      unawaited(app.main());
      final driver = AppDriver(tester);

      await driver.waitForText('旅行プラン');
      await driver.waitForText('[E2E] 東京シティツアー3日間');

      // E2E シードデータは 3 件のプランを含む
      expect(find.text('[E2E] 京都文化体験2日間'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('[E2E] 沖縄マリンリゾート4日間'),
        100.0,
      );
      expect(find.text('[E2E] 沖縄マリンリゾート4日間'), findsOneWidget);
    });

    testWidgets('プラン詳細から戻るボタンで一覧に戻れる', (tester) async {
      unawaited(app.main());
      final driver = AppDriver(tester);

      await driver.waitForText('旅行プラン');
      await driver.waitForText('[E2E] 東京シティツアー3日間');

      // 詳細へ遷移
      await tester.tap(find.text('[E2E] 東京シティツアー3日間'));
      await driver.settle();

      expect(find.text('予約する'), findsOneWidget);

      // 戻るボタンをタップ
      await driver.tapIcon(Icons.arrow_back);
      await driver.settle();

      // ホーム画面に戻ったことを確認
      expect(find.text('旅行プラン'), findsOneWidget);
    });
  });
}
