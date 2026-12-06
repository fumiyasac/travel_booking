import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:travel_booking_mobile/core/error/app_error.dart';
import 'package:travel_booking_mobile/data/models/travel_plan.dart';
import 'package:travel_booking_mobile/data/repositories/travel_plan_repository.dart';
import 'package:travel_booking_mobile/presentation/viewmodels/comparison_viewmodel.dart';
import 'package:travel_booking_mobile/presentation/viewmodels/plan_list_viewmodel.dart';

import 'comparison_viewmodel_test.mocks.dart';

@GenerateMocks([TravelPlanRepository])
void main() {
  late MockTravelPlanRepository mockRepository;
  late ProviderContainer container;

  TravelPlan makePlan(String id, {double price = 100000}) => TravelPlan(
    id: id,
    title: 'プラン $id',
    description: 'テスト説明',
    destination: '東京',
    country: '日本',
    region: 'アジア',
    latitude: 35.6,
    longitude: 139.6,
    price: price,
    effectivePrice: price,
    durationDays: 5,
    maxParticipants: 10,
    currentBookings: 2,
    availableSpots: 8,
    category: 'city',
    difficulty: 'easy',
    rating: 4.5,
    reviewCount: 100,
    isAvailable: true,
    language: '日本語',
    tags: const ['東京'],
    images: const [],
    highlights: const [],
    itinerary: const [],
    includedItems: const [],
    excludedItems: const [],
    reviews: const [],
    createdAt: DateTime(2024, 1, 1),
  );

  setUp(() {
    mockRepository = MockTravelPlanRepository();
    container = ProviderContainer(
      overrides: [
        travelPlanRepositoryProvider.overrideWithValue(mockRepository),
      ],
    );
  });

  tearDown(() => container.dispose());

  group('ComparisonViewModel — 選択管理', () {
    test('初期状態は空', () {
      final state = container.read(comparisonViewModelProvider);
      expect(state.selectedIds, isEmpty);
      expect(state.plans, isEmpty);
      expect(state.isLoading, isFalse);
      expect(state.error, isNull);
    });

    test('addPlan でプランIDが追加される', () {
      container.read(comparisonViewModelProvider.notifier).addPlan('p1');
      expect(container.read(comparisonViewModelProvider).selectedIds, ['p1']);
    });

    test('同じIDを2回追加しても重複しない', () {
      final notifier = container.read(comparisonViewModelProvider.notifier);
      notifier.addPlan('p1');
      notifier.addPlan('p1');
      expect(container.read(comparisonViewModelProvider).selectedIds.length, 1);
    });

    test('4件を超えるIDは追加されない', () {
      final notifier = container.read(comparisonViewModelProvider.notifier);
      notifier.addPlan('p1');
      notifier.addPlan('p2');
      notifier.addPlan('p3');
      notifier.addPlan('p4');
      notifier.addPlan('p5');
      expect(container.read(comparisonViewModelProvider).selectedIds.length, 4);
    });

    test('removePlan でプランIDが削除される', () {
      final notifier = container.read(comparisonViewModelProvider.notifier);
      notifier.addPlan('p1');
      notifier.addPlan('p2');
      notifier.removePlan('p1');
      expect(container.read(comparisonViewModelProvider).selectedIds, ['p2']);
    });

    test('togglePlan — 未選択のプランを選択する', () {
      container.read(comparisonViewModelProvider.notifier).togglePlan('p1');
      expect(container.read(comparisonViewModelProvider).selectedIds, ['p1']);
    });

    test('togglePlan — 選択済みプランを解除する', () {
      final notifier = container.read(comparisonViewModelProvider.notifier);
      notifier.addPlan('p1');
      notifier.togglePlan('p1');
      expect(container.read(comparisonViewModelProvider).selectedIds, isEmpty);
    });

    test('clearAll でselectedIds・plansがリセットされる', () {
      final notifier = container.read(comparisonViewModelProvider.notifier);
      notifier.addPlan('p1');
      notifier.clearAll();
      final state = container.read(comparisonViewModelProvider);
      expect(state.selectedIds, isEmpty);
      expect(state.plans, isEmpty);
    });

    test('contains が正しく判定する', () {
      container.read(comparisonViewModelProvider.notifier).addPlan('p1');
      final state = container.read(comparisonViewModelProvider);
      expect(state.contains('p1'), isTrue);
      expect(state.contains('p2'), isFalse);
    });

    test('isFull は4件で true になる', () {
      final notifier = container.read(comparisonViewModelProvider.notifier);
      notifier.addPlan('p1');
      notifier.addPlan('p2');
      notifier.addPlan('p3');
      expect(container.read(comparisonViewModelProvider).isFull, isFalse);
      notifier.addPlan('p4');
      expect(container.read(comparisonViewModelProvider).isFull, isTrue);
    });
  });

  group('ComparisonViewModel — loadPlans', () {
    test('loadPlans が成功するとplansに結果が格納される', () async {
      final plan1 = makePlan('p1');
      final plan2 = makePlan('p2');

      when(mockRepository.comparePlans(['p1', 'p2']))
          .thenAnswer((_) async => [plan1, plan2]);

      final notifier = container.read(comparisonViewModelProvider.notifier);
      notifier.addPlan('p1');
      notifier.addPlan('p2');
      await notifier.loadPlans();

      final state = container.read(comparisonViewModelProvider);
      expect(state.plans.length, 2);
      expect(state.isLoading, isFalse);
      expect(state.error, isNull);
    });

    test('loadPlans が失敗するとerrorがセットされる', () async {
      when(mockRepository.comparePlans(any)).thenThrow(const NetworkError());

      final notifier = container.read(comparisonViewModelProvider.notifier);
      notifier.addPlan('p1');
      await notifier.loadPlans();

      final state = container.read(comparisonViewModelProvider);
      expect(state.isLoading, isFalse);
      expect(state.error, isA<NetworkError>());
    });

    test('selectedIds が空の場合 loadPlans は何もしない', () async {
      await container.read(comparisonViewModelProvider.notifier).loadPlans();
      verifyNever(mockRepository.comparePlans(any));
    });

    test('clearError でエラーがクリアされる', () async {
      when(mockRepository.comparePlans(any)).thenThrow(Exception('error'));

      final notifier = container.read(comparisonViewModelProvider.notifier);
      notifier.addPlan('p1');
      await notifier.loadPlans();
      expect(container.read(comparisonViewModelProvider).error, isNotNull);

      notifier.clearError();
      expect(container.read(comparisonViewModelProvider).error, isNull);
    });
  });
}
