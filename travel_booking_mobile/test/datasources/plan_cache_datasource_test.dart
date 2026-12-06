import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:travel_booking_mobile/core/database/plan_cache_storage.dart';
import 'package:travel_booking_mobile/data/datasources/local/plan_cache_datasource.dart';
import 'package:travel_booking_mobile/data/models/travel_plan.dart';

import 'plan_cache_datasource_test.mocks.dart';

@GenerateMocks([PlanCacheStorage])
void main() {
  late MockPlanCacheStorage mockStorage;
  late PlanCacheDataSource dataSource;

  final mockPlan = TravelPlan(
    id: 'plan-1',
    title: '東京エクスプローラー5日間',
    description: '東京を探訪するツアー',
    destination: '東京',
    country: '日本',
    region: 'アジア',
    latitude: 35.6762,
    longitude: 139.6503,
    price: 150000,
    effectivePrice: 135000,
    discountPrice: 135000,
    durationDays: 5,
    maxParticipants: 12,
    currentBookings: 4,
    availableSpots: 8,
    category: 'city',
    difficulty: 'easy',
    rating: 4.7,
    reviewCount: 128,
    isAvailable: true,
    language: '日本語',
    tags: ['東京', '都市'],
    images: [],
    highlights: [],
    itinerary: [],
    includedItems: [],
    excludedItems: [],
    reviews: [],
    createdAt: DateTime(2024, 1, 1),
  );

  setUp(() {
    mockStorage = MockPlanCacheStorage();
    dataSource = PlanCacheDataSource(mockStorage);
  });

  group('PlanCacheDataSource', () {
    test('savePlans delegates to storage', () async {
      when(mockStorage.savePlans(any)).thenAnswer((_) async {});

      await dataSource.savePlans([mockPlan]);

      verify(mockStorage.savePlans([mockPlan])).called(1);
    });

    test(
      'getCachedPlans returns plans from storage when cache is valid',
      () async {
        when(mockStorage.getCachedPlans()).thenAnswer((_) async => [mockPlan]);

        final result = await dataSource.getCachedPlans();

        expect(result, isNotNull);
        expect(result!.length, 1);
        expect(result.first.id, 'plan-1');
      },
    );

    test('getCachedPlans returns null when cache is expired', () async {
      when(mockStorage.getCachedPlans()).thenAnswer((_) async => null);

      final result = await dataSource.getCachedPlans();

      expect(result, isNull);
    });

    test(
      'isPlansListCacheValid returns true when storage reports valid',
      () async {
        when(mockStorage.isPlansListCacheValid()).thenAnswer((_) async => true);

        final result = await dataSource.isPlansListCacheValid();

        expect(result, isTrue);
      },
    );

    test('isPlansListCacheValid returns false when no cache exists', () async {
      when(mockStorage.isPlansListCacheValid()).thenAnswer((_) async => false);

      final result = await dataSource.isPlansListCacheValid();

      expect(result, isFalse);
    });

    test('savePlan delegates to storage', () async {
      when(mockStorage.savePlan(any)).thenAnswer((_) async {});

      await dataSource.savePlan(mockPlan);

      verify(mockStorage.savePlan(mockPlan)).called(1);
    });

    test('getCachedPlan returns plan when cache is valid', () async {
      when(mockStorage.getCachedPlan('plan-1'))
          .thenAnswer((_) async => mockPlan);

      final result = await dataSource.getCachedPlan('plan-1');

      expect(result, isNotNull);
      expect(result!.id, 'plan-1');
    });

    test('getCachedPlan returns null when plan not cached', () async {
      when(mockStorage.getCachedPlan('plan-99')).thenAnswer((_) async => null);

      final result = await dataSource.getCachedPlan('plan-99');

      expect(result, isNull);
    });

    test('clearCache delegates to storage', () async {
      when(mockStorage.clearAll()).thenAnswer((_) async {});

      await dataSource.clearCache();

      verify(mockStorage.clearAll()).called(1);
    });
  });
}
