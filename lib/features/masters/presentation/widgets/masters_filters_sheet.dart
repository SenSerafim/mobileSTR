import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';
import 'package:str_mobile/shared/widgets/brand/ds_primary_button.dart';

/// Snapshot of selected filters exposed by [showMastersFiltersSheet].
class MastersFiltersValue {
  const MastersFiltersValue({
    this.specialization,
    this.minRating = 0,
  });

  final String? specialization;
  final double minRating;

  MastersFiltersValue copyWith({
    Object? specialization = _sentinel,
    double? minRating,
  }) {
    return MastersFiltersValue(
      specialization: specialization == _sentinel
          ? this.specialization
          : specialization as String?,
      minRating: minRating ?? this.minRating,
    );
  }

  bool get isEmpty => specialization == null && minRating == 0;

  int get activeCount {
    var n = 0;
    if (specialization != null) n++;
    if (minRating > 0) n++;
    return n;
  }

  static const Object _sentinel = Object();
}

const List<String> _masterSpecializations = [
  'Сантехник',
  'Электрик',
  'Муж на час',
  'Плиточник',
  'Плотник',
  'Маляр',
  'Сварщик',
  'Клининг',
];

const List<double> _ratingOptions = [0, 4.0, 4.5, 4.8];

Future<MastersFiltersValue?> showMastersFiltersSheet(
  BuildContext context, {
  required MastersFiltersValue initial,
}) {
  return showModalBottomSheet<MastersFiltersValue>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xl)),
    ),
    builder: (_) => _MastersFiltersSheet(initial: initial),
  );
}

class _MastersFiltersSheet extends StatefulWidget {
  const _MastersFiltersSheet({required this.initial});
  final MastersFiltersValue initial;

  @override
  State<_MastersFiltersSheet> createState() => _MastersFiltersSheetState();
}

class _MastersFiltersSheetState extends State<_MastersFiltersSheet> {
  late MastersFiltersValue _value = widget.initial;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewPadding.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.mist,
                  borderRadius: AppRadii.borderFull,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Фильтры',
                    style: AppTypography.headingLG.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (!_value.isEmpty)
                  DsPressable(
                    onTap: () => setState(
                      () => _value = const MastersFiltersValue(),
                    ),
                    child: Text(
                      'Сбросить',
                      style: AppTypography.caption.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.darkGrey,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xs,
            ),
            child: Text(
              'Специализация',
              style: AppTypography.caption.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: AppColors.darkGrey,
                letterSpacing: 0.8,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                _chip(
                  label: 'Любая',
                  selected: _value.specialization == null,
                  onTap: () => setState(
                    () => _value = _value.copyWith(specialization: null),
                  ),
                ),
                for (final s in _masterSpecializations)
                  _chip(
                    label: s,
                    selected: _value.specialization == s,
                    onTap: () => setState(
                      () => _value = _value.copyWith(specialization: s),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.xs,
            ),
            child: Text(
              'Рейтинг',
              style: AppTypography.caption.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: AppColors.darkGrey,
                letterSpacing: 0.8,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Row(
              children: [
                for (final r in _ratingOptions) ...[
                  Expanded(
                    child: _ratingPill(
                      value: r,
                      selected: _value.minRating == r,
                      onTap: () => setState(
                        () => _value = _value.copyWith(minRating: r),
                      ),
                    ),
                  ),
                  if (r != _ratingOptions.last)
                    const SizedBox(width: AppSpacing.xs),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: DsPrimaryButton(
              label: 'Показать мастеров',
              expanded: true,
              onPressed: () => Navigator.of(context).pop(_value),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return DsPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs + 2,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.black : AppColors.cloud,
          borderRadius: AppRadii.borderFull,
        ),
        child: Text(
          label,
          style: AppTypography.caption.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: selected ? AppColors.yellow : AppColors.black,
          ),
        ),
      ),
    );
  }

  Widget _ratingPill({
    required double value,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final label = value == 0 ? 'Любой' : '${value.toStringAsFixed(1)}+';
    return DsPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: selected ? AppColors.yellow : AppColors.cloud,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(
            color: selected ? AppColors.yellowDeep : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (value > 0) ...[
              const Icon(Icons.star_rounded, size: 14, color: AppColors.black),
              const SizedBox(width: 3),
            ],
            Text(
              label,
              style: AppTypography.caption.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: AppColors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
