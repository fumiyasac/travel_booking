import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/travel_plan.dart';
import '../../../presentation/viewmodels/comparison_viewmodel.dart';
import '../../../presentation/widgets/loading_indicator.dart';

class ComparisonScreen extends ConsumerStatefulWidget {
  const ComparisonScreen({super.key});

  @override
  ConsumerState<ComparisonScreen> createState() => _ComparisonScreenState();
}

class _ComparisonScreenState extends ConsumerState<ComparisonScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(comparisonViewModelProvider.notifier).loadPlans();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(comparisonViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('プラン比較'),
        actions: [
          if (!state.isEmpty)
            TextButton(
              onPressed: () =>
                  ref.read(comparisonViewModelProvider.notifier).clearAll(),
              child: const Text('クリア', style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: _buildBody(state),
    );
  }

  Widget _buildBody(ComparisonState state) {
    if (state.isEmpty) {
      return _buildEmptyState();
    }

    if (state.isLoading) {
      return const LoadingIndicator(message: 'プランを読み込んでいます...');
    }

    if (state.error != null && state.plans.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 48,
              color: AppTheme.errorColor,
            ),
            const SizedBox(height: 16),
            Text(
              state.error!.message,
              style: const TextStyle(color: AppTheme.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () =>
                  ref.read(comparisonViewModelProvider.notifier).loadPlans(),
              child: const Text('再読み込み'),
            ),
          ],
        ),
      );
    }

    if (state.plans.isEmpty) {
      return _buildEmptyState();
    }

    return _buildComparisonTable(state.plans);
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.compare_arrows, size: 72, color: AppTheme.textHint),
          const SizedBox(height: 16),
          const Text(
            '比較するプランがありません',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'プラン詳細画面から「比較に追加」を\nタップしてください（最大4件）',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            icon: const Icon(Icons.explore_outlined),
            label: const Text('プランを探す'),
            onPressed: () => context.go('/'),
          ),
        ],
      ),
    );
  }

  Widget _buildComparisonTable(List<TravelPlan> plans) {
    const double labelWidth = 90;
    const double planWidth = 160;

    final rows = _comparisonRows(plans);

    return SingleChildScrollView(
      child: Column(
        children: [
          // Header row (plan names + images)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: labelWidth,
                child: Container(height: 80, color: AppTheme.surfaceColor),
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: plans
                        .map(
                          (p) => _PlanHeaderCell(
                            plan: p,
                            width: planWidth,
                            onRemove: () => ref
                                .read(comparisonViewModelProvider.notifier)
                                .removePlan(p.id),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 1),
          // Data rows
          ...rows.map(
            (row) => _ComparisonRowWidget(
              label: row.label,
              icon: row.icon,
              labelWidth: labelWidth,
              planWidth: planWidth,
              values: row.values,
              highlights: row.highlights,
            ),
          ),
          // Footer: plan detail links
          const Divider(height: 1),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: labelWidth,
                child: Container(height: 56, color: AppTheme.surfaceColor),
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: plans
                        .map(
                          (p) => SizedBox(
                            width: planWidth,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  textStyle: const TextStyle(fontSize: 12),
                                ),
                                onPressed: () => context.push('/plan/${p.id}'),
                                child: const Text('詳細を見る'),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  List<_ComparisonRow> _comparisonRows(List<TravelPlan> plans) {
    // Helper: index of best (lowest for price/duration, highest for rating)
    int? bestIndex(List<double> vals, {required bool lower}) {
      if (vals.isEmpty) return null;
      double best = vals.first;
      int idx = 0;
      for (int i = 1; i < vals.length; i++) {
        if (lower ? vals[i] < best : vals[i] > best) {
          best = vals[i];
          idx = i;
        }
      }
      return idx;
    }

    final prices = plans.map((p) => p.effectivePrice).toList();
    final durations = plans.map((p) => p.durationDays.toDouble()).toList();
    final ratings = plans.map((p) => p.rating).toList();
    final bestPrice = bestIndex(prices, lower: true);
    final bestDuration = bestIndex(durations, lower: true);
    final bestRating = bestIndex(ratings, lower: false);

    return [
      _ComparisonRow(
        label: '価格',
        icon: Icons.attach_money,
        values: plans
            .map((p) => '¥${_formatPrice(p.effectivePrice.toInt())}〜')
            .toList(),
        highlights: List.generate(plans.length, (i) => i == bestPrice),
      ),
      _ComparisonRow(
        label: '日数',
        icon: Icons.calendar_today_outlined,
        values: plans.map((p) => '${p.durationDays}日間').toList(),
        highlights: List.generate(plans.length, (i) => i == bestDuration),
      ),
      _ComparisonRow(
        label: '難易度',
        icon: Icons.signal_cellular_alt,
        values: plans.map((p) => _difficultyLabel(p.difficulty)).toList(),
        highlights: List.filled(plans.length, false),
      ),
      _ComparisonRow(
        label: 'カテゴリ',
        icon: Icons.category_outlined,
        values: plans.map((p) => _categoryLabel(p.category)).toList(),
        highlights: List.filled(plans.length, false),
      ),
      _ComparisonRow(
        label: '地域',
        icon: Icons.public_outlined,
        values: plans.map((p) => p.region).toList(),
        highlights: List.filled(plans.length, false),
      ),
      _ComparisonRow(
        label: 'レビュー',
        icon: Icons.star_outline,
        values: plans
            .map((p) => '${p.rating.toStringAsFixed(1)}（${p.reviewCount}件）')
            .toList(),
        highlights: List.generate(plans.length, (i) => i == bestRating),
      ),
    ];
  }

  String _formatPrice(int price) => price.toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]},',
  );

  String _difficultyLabel(String d) {
    const map = {'easy': 'やさしい', 'moderate': 'ふつう', 'hard': 'ハード'};
    return map[d] ?? d;
  }

  String _categoryLabel(String c) {
    const map = {
      'city': '都市観光',
      'cultural': '文化体験',
      'nature': '自然',
      'adventure': 'アドベンチャー',
      'leisure': 'リゾート',
    };
    return map[c] ?? c;
  }
}

// ── Data classes ─────────────────────────────────────────────────────────────

class _ComparisonRow {
  final String label;
  final IconData icon;
  final List<String> values;
  final List<bool> highlights;

  const _ComparisonRow({
    required this.label,
    required this.icon,
    required this.values,
    required this.highlights,
  });
}

// ── Widgets ───────────────────────────────────────────────────────────────────

class _PlanHeaderCell extends StatelessWidget {
  final TravelPlan plan;
  final double width;
  final VoidCallback onRemove;

  const _PlanHeaderCell({
    required this.plan,
    required this.width,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Container(
        height: 80,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: const BoxDecoration(
          border: Border(left: BorderSide(color: AppTheme.dividerColor)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    plan.title,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                GestureDetector(
                  onTap: onRemove,
                  child: const Icon(
                    Icons.close,
                    size: 16,
                    color: AppTheme.textHint,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '${plan.destination}・${plan.country}',
              style: const TextStyle(
                fontSize: 10,
                color: AppTheme.textSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _ComparisonRowWidget extends StatelessWidget {
  final String label;
  final IconData icon;
  final double labelWidth;
  final double planWidth;
  final List<String> values;
  final List<bool> highlights;

  const _ComparisonRowWidget({
    required this.label,
    required this.icon,
    required this.labelWidth,
    required this.planWidth,
    required this.values,
    required this.highlights,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.dividerColor)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Label column (fixed)
          SizedBox(
            width: labelWidth,
            child: Container(
              color: AppTheme.surfaceColor,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 16, color: AppTheme.textSecondary),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          // Value columns (scrollable)
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(values.length, (i) {
                  final highlight = highlights[i];
                  return SizedBox(
                    width: planWidth,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: highlight
                            ? AppTheme.primaryColor.withValues(alpha: 0.06)
                            : null,
                        border: const Border(
                          left: BorderSide(color: AppTheme.dividerColor),
                        ),
                      ),
                      child: Row(
                        children: [
                          if (highlight)
                            const Padding(
                              padding: EdgeInsets.only(right: 4),
                              child: Icon(
                                Icons.thumb_up,
                                size: 12,
                                color: AppTheme.primaryColor,
                              ),
                            ),
                          Expanded(
                            child: Text(
                              values[i],
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: highlight
                                    ? FontWeight.w700
                                    : FontWeight.normal,
                                color: highlight
                                    ? AppTheme.primaryColor
                                    : AppTheme.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
