import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../core/auth/auth_service.dart';
import '../../core/config/graphql_client_interface.dart';
import '../../core/config/graphql_config.dart';
import '../../core/database/app_database.dart';
import '../../core/database/plan_cache_storage.dart';
import '../../core/database/recently_viewed_storage.dart';
import '../../core/error/app_error.dart';
import '../../core/network/connectivity_service.dart';
import '../../data/datasources/local/favorite_local_datasource.dart';
import '../../data/datasources/local/plan_cache_datasource.dart';
import '../../data/datasources/local/recently_viewed_local_data_source.dart';
import '../../data/datasources/remote/travel_plan_remote_datasource.dart';
import '../../data/models/plan_filter.dart';
import '../../data/models/travel_plan.dart';
import '../../data/repositories/favorite_repository.dart';
import '../../data/repositories/favorite_repository_impl.dart';
import '../../data/repositories/recently_viewed_repository.dart';
import '../../data/repositories/recently_viewed_repository_impl.dart';
import '../../data/repositories/travel_plan_repository.dart';
import '../../data/repositories/travel_plan_repository_impl.dart';

part 'plan_list_viewmodel.g.dart';

// Run: dart run build_runner build --delete-conflicting-outputs

// --- Providers ---

@Riverpod(keepAlive: true)
FavoritesStorage favoritesStorage(Ref ref) {
  return FavoritesStorage();
}

@riverpod
GraphQLClientInterface graphQLHttpClient(Ref ref) {
  final auth = ref.watch(authServiceProvider);
  final client = GraphQLHttpClient(authTokenGetter: auth.getToken);
  ref.onDispose(client.dispose);
  return client;
}

@riverpod
TravelPlanRemoteDataSource travelPlanRemoteDataSource(Ref ref) {
  return TravelPlanRemoteDataSource(ref.watch(graphQLHttpClientProvider));
}

@Riverpod(keepAlive: true)
PlanCacheStorage planCacheStorage(Ref ref) {
  return PlanCacheStorage();
}

@Riverpod(keepAlive: true)
PlanCacheDataSource planCacheDataSource(Ref ref) {
  return PlanCacheDataSource(ref.watch(planCacheStorageProvider));
}

@Riverpod(keepAlive: true)
ConnectivityService connectivityService(Ref ref) {
  return ConnectivityService();
}

@riverpod
TravelPlanRepository travelPlanRepository(Ref ref) {
  return TravelPlanRepositoryImpl(
    ref.watch(travelPlanRemoteDataSourceProvider),
    ref.watch(planCacheDataSourceProvider),
    ref.watch(connectivityServiceProvider),
  );
}

@Riverpod(keepAlive: true)
FavoriteLocalDataSource favoriteLocalDataSource(Ref ref) {
  final ds = FavoriteLocalDataSource(ref.watch(favoritesStorageProvider));
  ref.onDispose(ds.dispose);
  return ds;
}

@Riverpod(keepAlive: true)
FavoriteRepository favoriteRepository(Ref ref) {
  return FavoriteRepositoryImpl(ref.watch(favoriteLocalDataSourceProvider));
}

@Riverpod(keepAlive: true)
RecentlyViewedStorage recentlyViewedStorage(Ref ref) {
  final storage = RecentlyViewedStorage();
  ref.onDispose(storage.dispose);
  return storage;
}

@Riverpod(keepAlive: true)
RecentlyViewedLocalDataSource recentlyViewedLocalDataSource(Ref ref) {
  return RecentlyViewedLocalDataSource(
    ref.watch(recentlyViewedStorageProvider),
  );
}

@Riverpod(keepAlive: true)
RecentlyViewedRepository recentlyViewedRepository(Ref ref) {
  return RecentlyViewedRepositoryImpl(
    ref.watch(recentlyViewedLocalDataSourceProvider),
    ref.watch(travelPlanRemoteDataSourceProvider),
  );
}

// autoDispose: カード単位で必要な間だけ生存すれば十分
@riverpod
Stream<bool> planIsFavorite(Ref ref, String planId) {
  final dataSource = ref.watch(favoriteLocalDataSourceProvider);
  return dataSource.watchFavorites().map(
    (favorites) => favorites.any((f) => f.planId == planId),
  );
}

// --- State ---

class PlanListState {
  final List<TravelPlan> plans;
  final bool isLoading;
  final bool isLoadingMore;
  final AppError? error;
  final PlanFilter filter;
  final int currentPage;
  final bool hasNextPage;
  final int totalCount;
  final int totalPages;
  final bool isOfflineCache;

  const PlanListState({
    this.plans = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.filter = const PlanFilter(),
    this.currentPage = 1,
    this.hasNextPage = false,
    this.totalCount = 0,
    this.totalPages = 1,
    this.isOfflineCache = false,
  });

  PlanListState copyWith({
    List<TravelPlan>? plans,
    bool? isLoading,
    bool? isLoadingMore,
    AppError? error,
    PlanFilter? filter,
    int? currentPage,
    bool? hasNextPage,
    int? totalCount,
    int? totalPages,
    bool? isOfflineCache,
    bool clearError = false,
  }) {
    return PlanListState(
      plans: plans ?? this.plans,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : (error ?? this.error),
      filter: filter ?? this.filter,
      currentPage: currentPage ?? this.currentPage,
      hasNextPage: hasNextPage ?? this.hasNextPage,
      totalCount: totalCount ?? this.totalCount,
      totalPages: totalPages ?? this.totalPages,
      isOfflineCache: isOfflineCache ?? this.isOfflineCache,
    );
  }
}

// --- ViewModel ---

@riverpod
class PlanListViewModel extends _$PlanListViewModel {
  static const int _pageSize = 20;

  @override
  PlanListState build() {
    return const PlanListState();
  }

  Future<void> loadPlans({bool refresh = false}) async {
    if (state.isLoading || state.isLoadingMore) return;

    state = state.copyWith(
      isLoading: true,
      clearError: true,
      plans: refresh ? [] : state.plans,
      currentPage: 1,
    );

    try {
      final repo = ref.read(travelPlanRepositoryProvider);
      final (
        plans,
        totalCount,
        hasNextPage,
        totalPages,
        isFromCache,
      ) = await repo.getPlans(
        filter: state.filter,
        page: 1,
        pageSize: _pageSize,
      );

      state = state.copyWith(
        plans: plans,
        totalCount: totalCount,
        hasNextPage: hasNextPage,
        totalPages: totalPages,
        currentPage: 1,
        isLoading: false,
        isOfflineCache: isFromCache,
      );
    } catch (e, st) {
      // ignore: avoid_print
      print('[PlanListVM] loadPlans error: $e\n$st');
      state = state.copyWith(
        isLoading: false,
        error: e is AppError ? e : UnknownError(e.toString()),
      );
    }
  }

  Future<void> loadMore() async {
    if (!state.hasNextPage || state.isLoadingMore || state.isLoading) return;

    state = state.copyWith(isLoadingMore: true);

    try {
      final repo = ref.read(travelPlanRepositoryProvider);
      final nextPage = state.currentPage + 1;
      final (newPlans, totalCount, hasNextPage, totalPages, _) = await repo
          .getPlans(filter: state.filter, page: nextPage, pageSize: _pageSize);

      state = state.copyWith(
        plans: [...state.plans, ...newPlans],
        totalCount: totalCount,
        hasNextPage: hasNextPage,
        totalPages: totalPages,
        currentPage: nextPage,
        isLoadingMore: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoadingMore: false,
        error: e is AppError ? e : UnknownError(e.toString()),
      );
    }
  }

  Future<void> updateFilter(PlanFilter filter) async {
    state = state.copyWith(filter: filter);
    await loadPlans(refresh: true);
  }

  Future<void> updateKeyword(String keyword) async {
    final newFilter = keyword.isEmpty
        ? state.filter.copyWith(clearKeyword: true)
        : state.filter.copyWith(keyword: keyword);
    await updateFilter(newFilter);
  }

  Future<void> resetFilter() async {
    await updateFilter(const PlanFilter());
  }

  Future<void> toggleFavorite(TravelPlan plan) async {
    try {
      final favRepo = ref.read(favoriteRepositoryProvider);
      final isFav = await favRepo.isFavorite(plan.id);
      if (isFav) {
        await favRepo.removeFavorite(plan.id);
      } else {
        await favRepo.addFavorite(plan);
      }
    } catch (e) {
      state = state.copyWith(
        error: e is AppError ? e : UnknownError(e.toString()),
      );
    }
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}
