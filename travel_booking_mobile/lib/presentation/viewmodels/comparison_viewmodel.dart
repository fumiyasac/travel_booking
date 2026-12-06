import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../core/error/app_error.dart';
import '../../data/models/travel_plan.dart';
import 'plan_list_viewmodel.dart';

part 'comparison_viewmodel.g.dart';

// Run: dart run build_runner build --delete-conflicting-outputs

const int comparisonMaxPlans = 4;

class ComparisonState {
  final List<String> selectedIds;
  final List<TravelPlan> plans;
  final bool isLoading;
  final AppError? error;

  const ComparisonState({
    this.selectedIds = const [],
    this.plans = const [],
    this.isLoading = false,
    this.error,
  });

  bool get isEmpty => selectedIds.isEmpty;

  bool contains(String planId) => selectedIds.contains(planId);

  bool get isFull => selectedIds.length >= comparisonMaxPlans;

  ComparisonState copyWith({
    List<String>? selectedIds,
    List<TravelPlan>? plans,
    bool? isLoading,
    AppError? error,
    bool clearError = false,
  }) {
    return ComparisonState(
      selectedIds: selectedIds ?? this.selectedIds,
      plans: plans ?? this.plans,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

@Riverpod(keepAlive: true)
class ComparisonViewModel extends _$ComparisonViewModel {
  @override
  ComparisonState build() => const ComparisonState();

  void addPlan(String planId) {
    if (state.contains(planId) || state.isFull) return;
    state = state.copyWith(selectedIds: [...state.selectedIds, planId]);
  }

  void removePlan(String planId) {
    state = state.copyWith(
      selectedIds: state.selectedIds.where((id) => id != planId).toList(),
      plans: state.plans.where((p) => p.id != planId).toList(),
    );
  }

  void togglePlan(String planId) {
    if (state.contains(planId)) {
      removePlan(planId);
    } else {
      addPlan(planId);
    }
  }

  Future<void> loadPlans() async {
    if (state.selectedIds.isEmpty || state.isLoading) return;

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final repo = ref.read(travelPlanRepositoryProvider);
      final plans = await repo.comparePlans(state.selectedIds);

      // maintain selection order
      final orderedPlans = state.selectedIds
          .map(
            (id) => plans.firstWhere(
              (p) => p.id == id,
              orElse: () => plans.firstWhere((_) => true),
            ),
          )
          .where((p) => plans.contains(p))
          .toList();

      state = state.copyWith(
        plans: orderedPlans.isNotEmpty ? orderedPlans : plans,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e is AppError ? e : UnknownError(e.toString()),
      );
    }
  }

  void clearAll() {
    state = const ComparisonState();
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}
