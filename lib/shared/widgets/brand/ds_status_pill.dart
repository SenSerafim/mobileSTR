import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';

/// Order-status pill from the brandbook (page "Статус заказа").
///
/// Accepts a [DsStatus] enum and renders a light background + saturated
/// foreground pair with a leading circular icon bubble.
class DsStatusPill extends StatelessWidget {
  const DsStatusPill({
    required this.status,
    this.label,
    this.icon,
    this.dense = false,
    super.key,
  });

  final DsStatus status;
  final String? label;
  final IconData? icon;
  final bool dense;

  static const Map<DsStatus, String> _defaultLabels = {
    DsStatus.accepted: 'Заказ принят',
    DsStatus.found: 'Нашли мастера',
    DsStatus.soon: 'Почти у вас',
    DsStatus.working: 'Идет работа',
    DsStatus.done: 'Все готово',
  };

  static const Map<DsStatus, IconData> _defaultIcons = {
    DsStatus.accepted: Icons.add_rounded,
    DsStatus.found: Icons.search_rounded,
    DsStatus.soon: Icons.access_time_rounded,
    DsStatus.working: Icons.autorenew_rounded,
    DsStatus.done: Icons.check_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final bg = status.background;
    final fg = status.foreground;
    final text = label ?? _defaultLabels[status]!;
    final ic = icon ?? _defaultIcons[status]!;

    final bubbleSize = dense ? 22.0 : 28.0;
    final iconSize = dense ? 14.0 : 18.0;
    final verticalPad = dense ? AppSpacing.xs2 : AppSpacing.xs;

    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xs,
        verticalPad,
        AppSpacing.md,
        verticalPad,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadii.borderFull,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: bubbleSize,
            height: bubbleSize,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Icon(ic, size: iconSize, color: bg),
          ),
          SizedBox(width: dense ? AppSpacing.xs : AppSpacing.sm),
          Text(
            text,
            style: (dense ? AppTypography.bodySM : AppTypography.headingSM)
                .copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}
