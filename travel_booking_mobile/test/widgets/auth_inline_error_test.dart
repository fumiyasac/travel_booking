import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travel_booking_mobile/core/error/app_error.dart';
import 'package:travel_booking_mobile/presentation/screens/auth/_auth_helpers.dart';

void main() {
  Widget wrap({required AppError error}) => MaterialApp(
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: AuthInlineError(error: error),
      ),
    ),
  );

  group('NetworkError', () {
    testWidgets('固定の通信エラーメッセージが表示されること', (tester) async {
      await tester.pumpWidget(wrap(error: const NetworkError()));

      expect(find.text('通信エラーが発生しました。接続を確認してください。'), findsOneWidget);
    });

    testWidgets('error_outline アイコンが表示されること', (tester) async {
      await tester.pumpWidget(wrap(error: const NetworkError()));

      expect(find.byIcon(Icons.error_outline), findsOneWidget);
    });
  });

  group('GraphQLError', () {
    testWidgets('バックエンドのメッセージがそのまま表示されること', (tester) async {
      await tester.pumpWidget(
        wrap(error: const GraphQLError('メールアドレスまたはパスワードが正しくありません')),
      );

      expect(find.text('メールアドレスまたはパスワードが正しくありません'), findsOneWidget);
    });

    testWidgets('重複メールのエラーメッセージが表示されること', (tester) async {
      await tester.pumpWidget(
        wrap(error: const GraphQLError('このメールアドレスはすでに登録されています')),
      );

      expect(find.text('このメールアドレスはすでに登録されています'), findsOneWidget);
    });

    testWidgets('error_outline アイコンが表示されること', (tester) async {
      await tester.pumpWidget(wrap(error: const GraphQLError('エラー')));

      expect(find.byIcon(Icons.error_outline), findsOneWidget);
    });
  });

  group('ValidationError', () {
    testWidgets('バリデーションエラーメッセージが表示されること', (tester) async {
      await tester.pumpWidget(
        wrap(error: const ValidationError('メールアドレスの形式が正しくありません')),
      );

      expect(find.text('メールアドレスの形式が正しくありません'), findsOneWidget);
    });
  });

  group('UnknownError', () {
    testWidgets('不明エラーのメッセージが表示されること', (tester) async {
      await tester.pumpWidget(
        wrap(error: const UnknownError('予期しない問題が発生しました')),
      );

      expect(find.text('予期しない問題が発生しました'), findsOneWidget);
    });

    testWidgets('メッセージなし → デフォルトメッセージが表示されること', (tester) async {
      await tester.pumpWidget(wrap(error: const UnknownError()));

      expect(find.text('予期しないエラーが発生しました'), findsOneWidget);
    });
  });

  group('スタイル', () {
    testWidgets('背景色が赤系であること', (tester) async {
      await tester.pumpWidget(wrap(error: const NetworkError()));

      final container = tester.widget<Container>(
        find
            .ancestor(
              of: find.byIcon(Icons.error_outline),
              matching: find.byType(Container),
            )
            .first,
      );
      final decoration = container.decoration as BoxDecoration?;
      expect(decoration?.color, const Color(0xFFFFEBEE));
    });

    testWidgets('テキスト色が赤系であること', (tester) async {
      await tester.pumpWidget(wrap(error: const NetworkError()));

      final text = tester.widget<Text>(find.text('通信エラーが発生しました。接続を確認してください。'));
      expect(text.style?.color, const Color(0xFFC62828));
    });
  });
}
