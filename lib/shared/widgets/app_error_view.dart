import 'package:flutter/material.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/shared/widgets/brand/ds_mascot.dart';
import 'package:str_mobile/shared/widgets/brand/ds_primary_button.dart';

/// Error view — red icon bubble, message, optional retry CTA.
class AppErrorView extends StatelessWidget {
  const AppErrorView({
    required this.message,
    this.onRetry,
    super.key,
  });

  final String message;
  final VoidCallback? onRetry;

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
                color: AppColors.dangerBg,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const DsMascot(
                emotion: DsMascotEmotion.angry,
                size: 120,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              'Что-то пошло не так',
              textAlign: TextAlign.center,
              style: AppTypography.headingLG.copyWith(color: textPrimary),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.bodyMD.copyWith(color: textSecondary),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.xl),
              DsPrimaryButton(
                label: 'Повторить',
                onPressed: onRetry,
                icon: Icons.refresh_rounded,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
