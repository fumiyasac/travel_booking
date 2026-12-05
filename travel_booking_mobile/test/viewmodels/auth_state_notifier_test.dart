import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:travel_booking_mobile/core/auth/auth_service.dart';
import 'package:travel_booking_mobile/core/auth/auth_state.dart';
import 'package:travel_booking_mobile/core/error/app_error.dart';
import 'package:travel_booking_mobile/data/models/auth_user.dart';
import 'package:travel_booking_mobile/data/repositories/auth_repository.dart';

import 'auth_state_notifier_test.mocks.dart';

@GenerateMocks([AuthRepository, AuthService])
void main() {
  late MockAuthRepository mockRepository;
  late MockAuthService mockService;
  late ProviderContainer container;

  const mockUser = AuthUser(
    id: 'user-1',
    email: 'test@example.com',
    name: 'テスト太郎',
    token: 'jwt-token',
  );

  ProviderContainer makeContainer() {
    return ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(mockRepository),
        authServiceProvider.overrideWithValue(mockService),
      ],
    );
  }

  setUp(() {
    mockRepository = MockAuthRepository();
    mockService = MockAuthService();
    when(mockService.restoreSession()).thenAnswer((_) async => null);
    container = makeContainer();
  });

  tearDown(() {
    container.dispose();
  });

  group('AuthStateNotifier', () {
    test('初期状態は isLoggedIn: false, isLoading: false, error: null', () {
      final state = container.read(authStateProvider);
      expect(state.isLoggedIn, isFalse);
      expect(state.isLoading, isFalse);
      expect(state.error, isNull);
      expect(state.currentUser, isNull);
    });

    test(
      'login 成功 → isLoggedIn: true, currentUser がセットされ true を返すこと',
      () async {
        when(
          mockRepository.login(email: 'test@example.com', password: 'pass1234'),
        ).thenAnswer((_) async => mockUser);

        final result = await container
            .read(authStateProvider.notifier)
            .login('test@example.com', 'pass1234');

        final state = container.read(authStateProvider);
        expect(result, isTrue);
        expect(state.isLoggedIn, isTrue);
        expect(state.currentUser?.email, 'test@example.com');
        expect(state.isLoading, isFalse);
        expect(state.error, isNull);
      },
    );

    test('login GraphQLError → false を返し error が GraphQLError になること', () async {
      when(
        mockRepository.login(
          email: anyNamed('email'),
          password: anyNamed('password'),
        ),
      ).thenThrow(const GraphQLError('メールアドレスまたはパスワードが正しくありません'));

      final result = await container
          .read(authStateProvider.notifier)
          .login('wrong@example.com', 'wrongpass');

      final state = container.read(authStateProvider);
      expect(result, isFalse);
      expect(state.isLoggedIn, isFalse);
      expect(state.isLoading, isFalse);
      expect(state.error, isA<GraphQLError>());
      expect(
        (state.error! as GraphQLError).message,
        'メールアドレスまたはパスワードが正しくありません',
      );
    });

    test('login NetworkError → false を返し error が NetworkError になること', () async {
      when(
        mockRepository.login(
          email: anyNamed('email'),
          password: anyNamed('password'),
        ),
      ).thenThrow(const NetworkError());

      final result = await container
          .read(authStateProvider.notifier)
          .login('test@example.com', 'pass1234');

      final state = container.read(authStateProvider);
      expect(result, isFalse);
      expect(state.isLoggedIn, isFalse);
      expect(state.error, isA<NetworkError>());
    });

    test(
      'register 成功 → isLoggedIn: true, currentUser がセットされ true を返すこと',
      () async {
        when(
          mockRepository.register(
            email: 'new@example.com',
            password: 'pass1234',
            name: '新規ユーザー',
          ),
        ).thenAnswer((_) async => mockUser);

        final result = await container
            .read(authStateProvider.notifier)
            .register('new@example.com', 'pass1234', '新規ユーザー');

        final state = container.read(authStateProvider);
        expect(result, isTrue);
        expect(state.isLoggedIn, isTrue);
        expect(state.isLoading, isFalse);
        expect(state.error, isNull);
      },
    );

    test('register GraphQLError → false を返し error がセットされること', () async {
      when(
        mockRepository.register(
          email: anyNamed('email'),
          password: anyNamed('password'),
          name: anyNamed('name'),
        ),
      ).thenThrow(const GraphQLError('このメールアドレスはすでに登録されています'));

      final result = await container
          .read(authStateProvider.notifier)
          .register('dup@example.com', 'pass1234', 'テスト');

      final state = container.read(authStateProvider);
      expect(result, isFalse);
      expect(state.isLoggedIn, isFalse);
      expect(state.error, isA<GraphQLError>());
      expect((state.error! as GraphQLError).message, 'このメールアドレスはすでに登録されています');
    });

    test('login 後に logout すると状態が初期値にリセットされること', () async {
      when(
        mockRepository.login(
          email: anyNamed('email'),
          password: anyNamed('password'),
        ),
      ).thenAnswer((_) async => mockUser);
      when(mockRepository.logout()).thenAnswer((_) async {});

      await container
          .read(authStateProvider.notifier)
          .login('test@example.com', 'pass1234');
      expect(container.read(authStateProvider).isLoggedIn, isTrue);

      await container.read(authStateProvider.notifier).logout();

      final state = container.read(authStateProvider);
      expect(state.isLoggedIn, isFalse);
      expect(state.currentUser, isNull);
      expect(state.error, isNull);
    });

    test('_restoreSession: 保存済みセッションがあれば isLoggedIn: true になること', () async {
      final container2 = makeContainer();
      addTearDown(container2.dispose);

      when(mockService.restoreSession()).thenAnswer((_) async => mockUser);

      container2.read(authStateProvider);
      await Future<void>.delayed(Duration.zero);

      final state = container2.read(authStateProvider);
      expect(state.isLoggedIn, isTrue);
      expect(state.currentUser?.email, 'test@example.com');
    });

    test('_restoreSession: 保存済みセッションがなければ isLoggedIn: false のまま', () async {
      when(mockService.restoreSession()).thenAnswer((_) async => null);

      container.read(authStateProvider);
      await Future<void>.delayed(Duration.zero);

      final state = container.read(authStateProvider);
      expect(state.isLoggedIn, isFalse);
    });

    test('login 中は isLoading: true になること', () async {
      when(
        mockRepository.login(
          email: anyNamed('email'),
          password: anyNamed('password'),
        ),
      ).thenAnswer((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return mockUser;
      });

      final future = container
          .read(authStateProvider.notifier)
          .login('test@example.com', 'pass1234');

      expect(container.read(authStateProvider).isLoading, isTrue);

      await future;

      expect(container.read(authStateProvider).isLoading, isFalse);
    });

    test('エラー後の再 login で前回エラーがクリアされること', () async {
      when(
        mockRepository.login(
          email: anyNamed('email'),
          password: anyNamed('password'),
        ),
      ).thenThrow(const GraphQLError('認証エラー'));

      await container
          .read(authStateProvider.notifier)
          .login('test@example.com', 'pass1234');
      expect(container.read(authStateProvider).error, isNotNull);

      when(
        mockRepository.login(
          email: anyNamed('email'),
          password: anyNamed('password'),
        ),
      ).thenAnswer((_) async => mockUser);

      await container
          .read(authStateProvider.notifier)
          .login('test@example.com', 'pass1234');

      final state = container.read(authStateProvider);
      expect(state.error, isNull);
      expect(state.isLoggedIn, isTrue);
    });
  });
}
