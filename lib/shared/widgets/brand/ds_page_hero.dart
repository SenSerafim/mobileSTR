import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/shared/widgets/brand/ds_app_bar.dart';
import 'package:str_mobile/shared/widgets/brand/ds_brand_logo.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

/// Yellow page-hero block used at the top of feature screens to match the
/// brandbook cover / section-intro aesthetic (pages 2/7/18/20).
///
///   ┌────────────────────────────────────────────┐
///   │  ДС   ДОКТОР СТРОЙ       (optional trailing)│
///   │                                            │
///   │  <display headline in w900 Manrope>        │
///   │  <optional subtitle>                       │
///   └────────────────────────────────────────────┘
///
/// Place as the first child inside a `SingleChildScrollView` or `CustomScrollView`
/// — it's full-width, with a rounded bottom edge that flows into the page body.
class DsPageHero extends StatelessWidget {
  const DsPageHero({
    required this.title,
    super.key,
    this.subtitle,
    this.trailing,
    this.showLogo = true,
    this.dense = false,
    this.showBack = false,
    this.onBack,
  });

  final String title;
  final String? subtitle;

  /// Widget placed in the top-right corner (e.g. avatar, city chip, badge).
  final Widget? trailing;

  /// Whether to render the «ДС» app-icon + wordmark row above the title.
  final bool showLogo;

  /// Compact variant — tighter padding, smaller title.
  final bool dense;

  /// Whether to render a circular back button in the top-left. Use for
  /// standalone pages that don't sit under a [DsAppBar] so the user can
  /// return (falls back to the home branch when the stack is empty).
  final bool showBack;

  /// Optional override for the back button tap handler.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    // Only render the back button when the page actually has a parent to
    // return to. Pages used both as a bottom-nav branch root AND as a
    // standalone route (e.g. NotificationsFeaturePage) opt in with
    // `showBack: true`; on the branch root `canPop` is false so we
    // gracefully skip it.
    final canPop = GoRouter.maybeOf(context)?.canPop() ?? false;
    final renderBack = showBack && canPop;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: dense ? AppSpacing.lg : AppSpacing.xl2,
      ),
      decoration: const BoxDecoration(
        color: AppColors.yellow,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(AppRadii.xl),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showLogo)
            Row(
              children: [
                if (renderBack) ...[
                  _HeroBackButton(onBack: onBack),
                  const SizedBox(width: AppSpacing.sm),
                ] else
                  const DsBrandLogo(
                    variant: DsBrandLogoVariant.appIconBlack,
                    size: 48,
                  ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'ДОКТОР СТРОЙ',
                    style: AppTypography.caption.copyWith(
                      color: AppColors.black,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            )
          else if (renderBack || trailing != null)
            Row(
              children: [
                if (renderBack) _HeroBackButton(onBack: onBack),
                const Spacer(),
                if (trailing != null) trailing!,
              ],
            ),
          if (showLogo || renderBack || trailing != null)
            const SizedBox(height: AppSpacing.lg),
          Text(
            title,
            style: (dense ? AppTypography.headingLG : AppTypography.headingXL)
                .copyWith(color: AppColors.black),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              subtitle!,
              style: AppTypography.bodyMD.copyWith(color: AppColors.black),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroBackButton extends StatelessWidget {
  const _HeroBackButton({this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onBack ?? () => dsDefaultBack(context),
      child: Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          color: AppColors.black,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: const Icon(
          Icons.chevron_left_rounded,
          size: 24,
          color: AppColors.yellow,
        ),
      ),
    );
  }
}
