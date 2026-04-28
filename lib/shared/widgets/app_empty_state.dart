import 'package:flutter/material.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/shared/widgets/brand/ds_mascot.dart';

/// Empty state — «Доктор Строй» mascot on a yellow bubble, brand headline,
/// optional action. Matches the empathic tone of pages 24/26 of the brandbook.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    required this.title,
    this.message,
    this.icon,
    this.mascot = DsMascotEmotion.neutral,
    this.action,
    super.key,
  });

  final String title;
  final String? message;

  /// Optional override — when provided, a Material icon is shown on the
  /// yellow bubble instead of the mascot. Prefer leaving `null` so the
  /// branded mascot appears.
  final IconData? icon;
  final DsMascotEmotion mascot;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<AppColorsExt>();
    final textPrimary = ext?.textPrimary ?? AppColors.black;
    final textSecondary = ext?.textSecondary ?? AppColors.darkGrey;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 160,
              height: 160,
              decoration: const BoxDecoration(
                color: AppColors.yellow,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: icon != null
                  ? Icon(icon, size: 72, color: AppColors.black)
                  : DsMascot(emotion: mascot, size: 120),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTypography.headingLG.copyWith(color: textPrimary),
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: AppTypography.bodyMD.copyWith(color: textSecondary),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppSpacing.xl),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
