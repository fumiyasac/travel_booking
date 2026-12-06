import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// E2E テスト共通ヘルパー。
/// ネットワーク待機・ウィジェット操作を集約する。
class AppDriver {
  final WidgetTester tester;

  AppDriver(this.tester);

  // ── 待機ユーティリティ ───────────────────────────────────────────

  /// ネットワーク応答込みでアニメーションが落ち着くまで待機。
  Future<void> settle({Duration timeout = const Duration(seconds: 30)}) async {
    await tester.pumpAndSettle(timeout);
  }

  /// 指定テキストが表示されるまで最大 [timeout] 待機してポンプする。
  Future<void> waitForText(String text, {Duration timeout = const Duration(seconds: 30)}) async {
    final end = DateTime.now().add(timeout);
    while (!tester.any(find.text(text))) {
      if (DateTime.now().isAfter(end)) {
        throw Exception('waitForText("$text") がタイムアウトしました');
      }
      await tester.pump(const Duration(milliseconds: 500));
    }
    await tester.pump();
  }

  /// 指定 Key を持つウィジェットが表示されるまで待機。
  Future<void> waitForKey(Key key, {Duration timeout = const Duration(seconds: 30)}) async {
    final end = DateTime.now().add(timeout);
    while (!tester.any(find.byKey(key))) {
      if (DateTime.now().isAfter(end)) {
        throw Exception('waitForKey($key) がタイムアウトしました');
      }
      await tester.pump(const Duration(milliseconds: 500));
    }
    await tester.pump();
  }

  // ── テキスト入力 ─────────────────────────────────────────────────

  /// [finder] で特定したフィールドにテキストを入力する。
  Future<void> enterText(Finder finder, String text) async {
    await tester.tap(finder);
    await tester.pump();
    await tester.enterText(finder, text);
    await tester.pump();
  }

  // ── タップ ───────────────────────────────────────────────────────

  /// テキストでウィジェットを探してタップする。
  Future<void> tapText(String text) async {
    await tester.tap(find.text(text));
    await tester.pump();
  }

  /// アイコンでウィジェットを探してタップする（最初の1件）。
  Future<void> tapIcon(IconData icon) async {
    await tester.tap(find.byIcon(icon).first);
    await tester.pump();
  }

  // ── ナビゲーション ───────────────────────────────────────────────

  /// ボトムナビゲーションの指定ラベルをタップしてタブを切り替える。
  Future<void> switchTab(String label) async {
    await tester.tap(find.text(label));
    await settle();
  }

  // ── ログイン ─────────────────────────────────────────────────────

  /// AppBar のログインアイコンをタップしてログイン画面へ遷移し、
  /// [email] と [password] でログインする。
  Future<void> login(String email, String password) async {
    // AppBar の login アイコンをタップ
    await tester.tap(find.byIcon(Icons.login));
    await settle();

    // メールアドレスフィールド（1番目の TextField）
    final emailField = find.byType(TextField).at(0);
    await tester.tap(emailField);
    await tester.pump();
    await tester.enterText(emailField, email);
    await tester.pump();

    // パスワードフィールド（2番目の TextField）
    final passwordField = find.byType(TextField).at(1);
    await tester.tap(passwordField);
    await tester.pump();
    await tester.enterText(passwordField, password);
    await tester.pump();

    // ログインボタンをタップ
    await tester.tap(find.text('ログイン'));
    await settle();
  }

  // ── 状態クリーンアップ ───────────────────────────────────────────

  /// SharedPreferences をクリアしてテスト間の状態汚染を防ぐ。
  static Future<void> clearSharedPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }
}
