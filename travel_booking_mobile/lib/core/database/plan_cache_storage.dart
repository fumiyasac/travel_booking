import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/travel_plan.dart';

class PlanCacheStorage {
  static const _plansKey = 'plan_cache_plans';
  static const _plansExpiryKey = 'plan_cache_plans_expired_at';
  static const _planKeyPrefix = 'plan_cache_plan_';
  static const _planExpiryKeyPrefix = 'plan_cache_plan_expired_at_';
  static const _ttlDuration = Duration(hours: 24);

  SharedPreferences? _prefs;

  Future<SharedPreferences> _getPrefs() async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<void> savePlans(List<TravelPlan> plans) async {
    final prefs = await _getPrefs();
    final jsonList = plans.map((p) => jsonEncode(p.toJson())).toList();
    final expiryMs = DateTime.now().add(_ttlDuration).millisecondsSinceEpoch;
    await prefs.setStringList(_plansKey, jsonList);
    await prefs.setInt(_plansExpiryKey, expiryMs);
  }

  Future<List<TravelPlan>?> getCachedPlans() async {
    final prefs = await _getPrefs();
    final expiryMs = prefs.getInt(_plansExpiryKey);
    if (expiryMs == null) return null;
    if (DateTime.now().millisecondsSinceEpoch > expiryMs) return null;

    final jsonList = prefs.getStringList(_plansKey);
    if (jsonList == null) return null;
    try {
      return jsonList
          .map(
            (s) => TravelPlan.fromJson(jsonDecode(s) as Map<String, dynamic>),
          )
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<bool> isPlansListCacheValid() async {
    final prefs = await _getPrefs();
    final expiryMs = prefs.getInt(_plansExpiryKey);
    if (expiryMs == null) return false;
    return DateTime.now().millisecondsSinceEpoch <= expiryMs;
  }

  Future<void> savePlan(TravelPlan plan) async {
    final prefs = await _getPrefs();
    final expiryMs = DateTime.now().add(_ttlDuration).millisecondsSinceEpoch;
    await prefs.setString(
      '$_planKeyPrefix${plan.id}',
      jsonEncode(plan.toJson()),
    );
    await prefs.setInt('$_planExpiryKeyPrefix${plan.id}', expiryMs);
  }

  Future<TravelPlan?> getCachedPlan(String id) async {
    final prefs = await _getPrefs();
    final expiryMs = prefs.getInt('$_planExpiryKeyPrefix$id');
    if (expiryMs == null) return null;
    if (DateTime.now().millisecondsSinceEpoch > expiryMs) return null;

    final raw = prefs.getString('$_planKeyPrefix$id');
    if (raw == null) return null;
    try {
      return TravelPlan.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearAll() async {
    final prefs = await _getPrefs();
    final keys = prefs.getKeys().where((k) => k.startsWith('plan_cache_'));
    for (final key in keys) {
      await prefs.remove(key);
    }
  }
}
