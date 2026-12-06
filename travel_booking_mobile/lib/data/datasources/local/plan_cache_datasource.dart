import '../../../core/database/plan_cache_storage.dart';
import '../../models/travel_plan.dart';

class PlanCacheDataSource {
  final PlanCacheStorage _storage;

  const PlanCacheDataSource(this._storage);

  Future<void> savePlans(List<TravelPlan> plans) => _storage.savePlans(plans);

  Future<List<TravelPlan>?> getCachedPlans() => _storage.getCachedPlans();

  Future<bool> isPlansListCacheValid() => _storage.isPlansListCacheValid();

  Future<void> savePlan(TravelPlan plan) => _storage.savePlan(plan);

  Future<TravelPlan?> getCachedPlan(String id) => _storage.getCachedPlan(id);

  Future<void> clearCache() => _storage.clearAll();
}
