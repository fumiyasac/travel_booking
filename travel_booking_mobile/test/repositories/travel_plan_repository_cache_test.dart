import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:travel_booking_mobile/core/error/app_error.dart';
import 'package:travel_booking_mobile/core/network/connectivity_service.dart';
import 'package:travel_booking_mobile/data/datasources/local/plan_cache_datasource.dart';
import 'package:travel_booking_mobile/data/datasources/remote/travel_plan_remote_datasource.dart';
import 'package:travel_booking_mobile/data/models/plan_filter.dart';
import 'package:travel_booking_mobile/data/models/travel_plan.dart';
import 'package:travel_booking_mobile/data/repositories/travel_plan_repository_impl.dart';

import 'travel_plan_repository_cache_test.mocks.dart';

@GenerateMocks([
  TravelPlanRemoteDataSource,
  PlanCacheDataSource,
  ConnectivityService,
])
void main() {
  late MockTravelPlanRemoteDataSource mockRemote;
  late MockPlanCacheDataSource mockCache;
  late MockConnectivityService mockConnectivity;
  late TravelPlanRepositoryImpl repository;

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
    mockRemote = MockTravelPlanRemoteDataSource();
    mockCache = MockPlanCacheDataSource();
    mockConnectivity = MockConnectivityService();
    repository = TravelPlanRepositoryImpl(
      mockRemote,
      mockCache,
      mockConnectivity,
    );
  });

  group('TravelPlanRepositoryImpl (cache strategy)', () {
    test('online: fetches from remote and returns isFromCache=false', () async {
      when(mockConnectivity.isOnline()).thenAnswer((_) async => true);
      when(
        mockRemote.getTravelPlans(
          filter: anyNamed('filter'),
          page: anyNamed('page'),
          pageSize: anyNamed('pageSize'),
        ),
      ).thenAnswer((_) async => ([mockPlan], 1, false, 1));
      when(mockCache.savePlans(any)).thenAnswer((_) async {});

      final (plans, totalCount, hasNextPage, totalPages, isFromCache) =
          await repository.getPlans();

      expect(plans.length, 1);
      expect(totalCount, 1);
      expect(isFromCache, isFalse);
      verify(
        mockRemote.getTravelPlans(
          filter: anyNamed('filter'),
          page: anyNamed('page'),
          pageSize: anyNamed('pageSize'),
        ),
      ).called(1);
    });

    test('online page=1 no filter: saves plans to cache', () async {
      when(mockConnectivity.isOnline()).thenAnswer((_) async => true);
      when(
        mockRemote.getTravelPlans(
          filter: anyNamed('filter'),
          page: anyNamed('page'),
          pageSize: anyNamed('pageSize'),
        ),
      ).thenAnswer((_) async => ([mockPlan], 1, false, 1));
      when(mockCache.savePlans(any)).thenAnswer((_) async {});

      await repository.getPlans(page: 1);

      verify(mockCache.savePlans([mockPlan])).called(1);
    });

    test('online page=2: does not save to cache', () async {
      when(mockConnectivity.isOnline()).thenAnswer((_) async => true);
      when(
        mockRemote.getTravelPlans(
          filter: anyNamed('filter'),
          page: anyNamed('page'),
          pageSize: anyNamed('pageSize'),
        ),
      ).thenAnswer((_) async => ([mockPlan], 2, false, 1));
      when(mockCache.savePlans(any)).thenAnswer((_) async {});

      await repository.getPlans(page: 2);

      verifyNever(mockCache.savePlans(any));
    });

    test('online with active filter: does not save to cache', () async {
      when(mockConnectivity.isOnline()).thenAnswer((_) async => true);
      when(
        mockRemote.getTravelPlans(
          filter: anyNamed('filter'),
          page: anyNamed('page'),
          pageSize: anyNamed('pageSize'),
        ),
      ).thenAnswer((_) async => ([mockPlan], 1, false, 1));
      when(mockCache.savePlans(any)).thenAnswer((_) async {});

      await repository.getPlans(
        page: 1,
        filter: const PlanFilter(category: 'city'),
      );

      verifyNever(mockCache.savePlans(any));
    });

    test(
      'offline with valid cache: returns cached plans and isFromCache=true',
      () async {
        when(mockConnectivity.isOnline()).thenAnswer((_) async => false);
        when(mockCache.getCachedPlans()).thenAnswer((_) async => [mockPlan]);

        final (plans, totalCount, hasNextPage, totalPages, isFromCache) =
            await repository.getPlans();

        expect(plans.length, 1);
        expect(plans.first.id, 'plan-1');
        expect(isFromCache, isTrue);
        expect(hasNextPage, isFalse);
        verifyNever(
          mockRemote.getTravelPlans(
            filter: anyNamed('filter'),
            page: anyNamed('page'),
            pageSize: anyNamed('pageSize'),
          ),
        );
      },
    );

    test('offline with no cache: throws NetworkError', () async {
      when(mockConnectivity.isOnline()).thenAnswer((_) async => false);
      when(mockCache.getCachedPlans()).thenAnswer((_) async => null);

      expect(() => repository.getPlans(), throwsA(isA<NetworkError>()));
    });

    test(
      'online but remote throws SocketException: throws NetworkError',
      () async {
        when(mockConnectivity.isOnline()).thenAnswer((_) async => true);
        when(
          mockRemote.getTravelPlans(
            filter: anyNamed('filter'),
            page: anyNamed('page'),
            pageSize: anyNamed('pageSize'),
          ),
        ).thenThrow(const SocketException('no network'));

        expect(() => repository.getPlans(), throwsA(isA<NetworkError>()));
      },
    );
  });
}
