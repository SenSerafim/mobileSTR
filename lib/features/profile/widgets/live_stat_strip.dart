import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/features/profile/data/profile_stats_provider.dart';

/// Three-cell stat strip rendered as a calm white plate beneath the
/// hero. Earlier this widget was floated with `Transform.translate(-32)`
/// so it half-overlapped a tall gradient hero — that hero is gone now,
/// so it sits inline like a regular row. Each cell carries a colour-
/// coded icon chip so the row reads as "stat, not just number".
class LiveStatStrip extends ConsumerWidget {
  const LiveStatStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myProfileStatsProvider);
    final stats = async.valueOrNull;

    String fmt(int? v) => v == null ? '—' : v.toString();

    final activeHighlighted = stats != null && stats.activeRequests > 0;
    final doneHighlighted = stats != null && stats.completedRequests > 0;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs2,
        vertical: AppSpacing.sm + 2,
      ),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.cloud),
      ),
      child: Row(
        children: [
          Expanded(
            child: _StatCell(
              icon: Icons.layers_rounded,
              iconBg: AppColors.yellow,
              iconFg: AppColors.black,
              value: fmt(stats?.totalAll),
              label: 'всего',
            ),
          ),
          const _Divider(),
          Expanded(
            child: _StatCell(
              icon: Icons.bolt_rounded,
              iconBg: activeHighlighted
                  ? AppColors.warningBg
                  : AppColors.cloud,
              iconFg: activeHighlighted
                  ? AppColors.warning
                  : AppColors.darkGrey,
              value: fmt(stats?.activeRequests),
              label: 'в работе',
              valueColor: activeHighlighted ? AppColors.warning : null,
            ),
          ),
          const _Divider(),
          Expanded(
            child: _StatCell(
              icon: Icons.check_circle_rounded,
              iconBg: doneHighlighted
                  ? AppColors.successBg
                  : AppColors.cloud,
              iconFg: doneHighlighted
                  ? AppColors.success
                  : AppColors.darkGrey,
              value: fmt(stats?.completedRequests),
              label: 'готово',
              valueColor: doneHighlighted ? AppColors.success : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 36, color: AppColors.mist);
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.value,
    required this.label,
    this.valueColor,
  });
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String value;
  final String label;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 16, color: iconFg),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: AppTypography.displayLG.copyWith(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: valueColor ?? AppColors.black,
            height: 1,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label.toUpperCase(),
          style: AppTypography.caption.copyWith(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: AppColors.darkGrey,
            letterSpacing: 0.6,
          ),
        ),
      ],
    );
  }
}
