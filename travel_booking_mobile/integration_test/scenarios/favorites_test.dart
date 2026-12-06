import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:travel_booking_mobile/main.dart' as app;

import '../helpers/app_driver.dart';

/// シナリオ 3: お気に入り追加 → お気に入り一覧の確認
///
/// 前提:
/// - E2E バックエンド（localhost:4001）が起動済み
/// - seed.e2e.ts で "[E2E] 東京シティツアー3日間" が投入済み
/// - お気に入りは SharedPreferences に保存されるため、各テスト前に clear 済み
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('シナリオ 3: お気に入り追加 → お気に入り一覧', () {
    setUp(() async {
      await AppDriver.clearSharedPreferences();
    });

    testWidgets('プランカードのハートアイコンをタップするとお気に入り登録される', (tester) async {
      unawaited(app.main());
      final driver = AppDriver(tester);

      await driver.waitForText('旅行プラン');
      await driver.waitForText('[E2E] 東京シティツアー3日間');

      // 初期状態: ハートアウトライン（未登録）
      expect(find.byIcon(Icons.favorite_border), findsWidgets);

      // 最初のプランカードのハートアイコンをタップ
      await tester.tap(find.byIcon(Icons.favorite_border).first);
      await driver.settle();

      // ハートが塗りつぶし（登録済み）に変わる
      expect(find.byIcon(Icons.favorite), findsAtLeastNWidgets(1));
    });

    testWidgets('お気に入り登録したプランがお気に入りタブに表示される', (tester) async {
      unawaited(app.main());
      final driver = AppDriver(tester);

      await driver.waitForText('旅行プラン');
      await driver.waitForText('[E2E] 東京シティツアー3日間');

      // お気に入りに追加
      await tester.tap(find.byIcon(Icons.favorite_border).first);
      await driver.settle();

      // お気に入りタブへ切り替え
      await driver.switchTab('お気に入り');

      // AppBar に「お気に入り (1件)」と表示される
      expect(find.text('お気に入り (1件)'), findsOneWidget);
      // 追加したプランが表示される
      expect(find.text('[E2E] 東京シティツアー3日間'), findsOneWidget);
    });

    testWidgets('お気に入り画面からプラン詳細へ遷移できる', (tester) async {
      unawaited(app.main());
      final driver = AppDriver(tester);

      await driver.waitForText('旅行プラン');
      await driver.waitForText('[E2E] 東京シティツアー3日間');

      // お気に入りに追加してタブへ移動
      await tester.tap(find.byIcon(Icons.favorite_border).first);
      await driver.settle();
      await driver.switchTab('お気に入り');

      expect(find.text('[E2E] 東京シティツアー3日間'), findsOneWidget);

      // お気に入り一覧からプランをタップ
      await tester.tap(find.text('[E2E] 東京シティツアー3日間'));
      await driver.settle();

      // プラン詳細画面が開く
      expect(find.text('予約する'), findsOneWidget);
    });

    testWidgets('お気に入りから削除するとお気に入りタブから消える', (tester) async {
      unawaited(app.main());
      final driver = AppDriver(tester);

      await driver.waitForText('旅行プラン');
      await driver.waitForText('[E2E] 東京シティツアー3日間');

      // お気に入りに追加
      await tester.tap(find.byIcon(Icons.favorite_border).first);
      await driver.settle();

      // 追加済みのハートをタップして削除
      await tester.tap(find.byIcon(Icons.favorite).first);
      await driver.settle();

      // お気に入りタブへ切り替え
      await driver.switchTab('お気に入り');

      // お気に入りが空になっていることを確認
      expect(find.text('お気に入り (0件)'), findsOneWidget);
    });
  });
}
