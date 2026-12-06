import 'dart:io';

import '../../core/config/graphql_config.dart';
import '../../core/error/app_error.dart';
import '../../core/network/connectivity_service.dart';
import '../datasources/local/plan_cache_datasource.dart';
import '../datasources/remote/travel_plan_remote_datasource.dart';
import '../models/booking.dart';
import '../models/plan_filter.dart';
import '../models/travel_plan.dart';
import 'travel_plan_repository.dart';

class TravelPlanRepositoryImpl implements TravelPlanRepository {
  final TravelPlanRemoteDataSource _remoteDataSource;
  final PlanCacheDataSource _cacheDataSource;
  final ConnectivityService _connectivity;

  const TravelPlanRepositoryImpl(
    this._remoteDataSource,
    this._cacheDataSource,
    this._connectivity,
  );

  @override
  Future<(List<TravelPlan>, int, bool, int, bool)> getPlans({
    PlanFilter? filter,
    int page = 1,
    int pageSize = 20,
  }) async {
    final online = await _connectivity.isOnline();

    if (online) {
      try {
        final (
          plans,
          totalCount,
          hasNextPage,
          totalPages,
        ) = await _remoteDataSource.getTravelPlans(
          filter: filter,
          page: page,
          pageSize: pageSize,
        );
        // Cache only the first page with no filter applied
        if (page == 1 && (filter == null || filter == const PlanFilter())) {
          await _cacheDataSource.savePlans(plans);
        }
        return (plans, totalCount, hasNextPage, totalPages, false);
      } on SocketException {
        throw const NetworkError();
      } on HttpException catch (e) {
        throw NetworkError(e.message.isNotEmpty ? e.message : '通信エラーが発生しました');
      } on GraphQLResponseException catch (e) {
        throw GraphQLError(e.message);
      } on AppError {
        rethrow;
      } catch (e) {
        throw GraphQLError(e.toString().replaceAll('Exception: ', ''));
      }
    }

    // Offline: return cache if valid
    final cached = await _cacheDataSource.getCachedPlans();
    if (cached != null) {
      return (cached, cached.length, false, 1, true);
    }

    throw const NetworkError();
  }

  @override
  Future<TravelPlan> getPlan(String id) async {
    final online = await _connectivity.isOnline();

    if (online) {
      try {
        final plan = await _remoteDataSource.getTravelPlan(id);
        await _cacheDataSource.savePlan(plan);
        return plan;
      } on SocketException {
        throw const NetworkError();
      } on HttpException catch (e) {
        throw NetworkError(e.message.isNotEmpty ? e.message : '通信エラーが発生しました');
      } on GraphQLResponseException catch (e) {
        throw GraphQLError(e.message);
      } on AppError {
        rethrow;
      } catch (e) {
        throw GraphQLError(e.toString().replaceAll('Exception: ', ''));
      }
    }

    final cached = await _cacheDataSource.getCachedPlan(id);
    if (cached != null) return cached;

    throw const NetworkError();
  }

  @override
  Future<Booking> createBooking({
    required String planId,
    required String customerName,
    required String customerEmail,
    required String customerPhone,
    required int numberOfPeople,
    required DateTime travelDate,
    String? specialRequests,
    String? paymentMethod,
  }) async {
    try {
      return await _remoteDataSource.createBooking(
        planId: planId,
        customerName: customerName,
        customerEmail: customerEmail,
        customerPhone: customerPhone,
        numberOfPeople: numberOfPeople,
        travelDate: travelDate,
        specialRequests: specialRequests,
        paymentMethod: paymentMethod,
      );
    } on SocketException {
      throw const NetworkError();
    } on HttpException catch (e) {
      throw NetworkError(e.message.isNotEmpty ? e.message : '通信エラーが発生しました');
    } on GraphQLResponseException catch (e) {
      throw GraphQLError(e.message);
    } on AppError {
      rethrow;
    } catch (e) {
      throw GraphQLError(e.toString().replaceAll('Exception: ', ''));
    }
  }

  @override
  Future<void> cancelBooking(String bookingId) async {
    try {
      return await _remoteDataSource.cancelBooking(bookingId);
    } on SocketException {
      throw const NetworkError();
    } on HttpException catch (e) {
      throw NetworkError(e.message.isNotEmpty ? e.message : '通信エラーが発生しました');
    } on GraphQLResponseException catch (e) {
      throw GraphQLError(e.message);
    } on AppError {
      rethrow;
    } catch (e) {
      throw GraphQLError(e.toString().replaceAll('Exception: ', ''));
    }
  }

  @override
  Future<List<TravelPlan>> comparePlans(List<String> ids) async {
    try {
      return await _remoteDataSource.comparePlans(ids);
    } on SocketException {
      throw const NetworkError();
    } on HttpException catch (e) {
      throw NetworkError(e.message.isNotEmpty ? e.message : '通信エラーが発生しました');
    } on GraphQLResponseException catch (e) {
      throw GraphQLError(e.message);
    } on AppError {
      rethrow;
    } catch (e) {
      throw GraphQLError(e.toString().replaceAll('Exception: ', ''));
    }
  }

  @override
  Future<List<Booking>> fetchBookings(String customerEmail) async {
    try {
      return await _remoteDataSource.fetchBookings(customerEmail);
    } on SocketException {
      throw const NetworkError();
    } on HttpException catch (e) {
      throw NetworkError(e.message.isNotEmpty ? e.message : '通信エラーが発生しました');
    } on GraphQLResponseException catch (e) {
      throw GraphQLError(e.message);
    } on AppError {
      rethrow;
    } catch (e) {
      throw GraphQLError(e.toString().replaceAll('Exception: ', ''));
    }
  }
}
