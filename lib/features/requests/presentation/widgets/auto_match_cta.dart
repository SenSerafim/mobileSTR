import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/motion/ds_motion.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_shadows.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Promotional CTA banner that opens the «general request» flow — i.e. the
/// user describes a task and the backend dispatcher finds a master/equipment.
///
/// Renders the same dark-with-yellow-glow language as `DsHeroDark` (the brand
/// signature) so it reads as a feature, not as a banner ad. Used in three
/// spots:
///   • masters branch page — over the specialization grid, no preset
///   • single-specialization page — over a single-spec list, with preset
///   • rental branch / rental form — over the equipment hub, no preset
class AutoMatchCta extends StatelessWidget {
  const AutoMatchCta({
    this.specialization,
    this.titleOverride,
    this.subtitleOverride,
    this.onTap,
    super.key,
  });

  /// Preselects the spec on the create-general form and personalises the
  /// banner copy («Подберём мастера: Электрик»).
  final String? specialization;

  /// Optional override for the banner title (rental flows use it).
  final String? titleOverride;

  /// Optional override for the banner subtitle.
  final String? subtitleOverride;

  /// Override the default tap behaviour. By default taps open
  /// [AppRoutes.requestCreateGeneralPath] with the optional `specialization`
  /// query param — rental flows pass their own callback.
  final VoidCallback? onTap;

  String get _title {
    if (titleOverride != null) return titleOverride!;
    if (specialization != null && specialization!.isNotEmpty) {
      return 'Подберём мастера: $specialization';
    }
    return 'Опишите задачу — найдём мастера';
  }

  String get _subtitle {
    if (subtitleOverride != null) return subtitleOverride!;
    if (specialization != null && specialization!.isNotEmpty) {
      return 'Не выбирайте сами — мы найдём свободного за 5 минут';
    }
    return 'Не знаете, кого выбрать? Мы подберём специалиста';
  }

  void _handleTap(BuildContext context) {
    if (onTap != null) {
      onTap!();
      return;
    }
    final spec = specialization;
    context.pushNamed(
      AppRoutes.requestCreateGeneralName,
      queryParameters: {
        if (spec != null && spec.isNotEmpty) 'specialization': spec,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DsMotion.fadeUp(
      delay: const Duration(milliseconds: 60),
      child: DsPressable(
        onTap: () => _handleTap(context),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment(-0.9, -0.9),
              end: Alignment(0.9, 0.9),
              colors: [Color(0xFF0B0B0C), Color(0xFF1A1A1E)],
            ),
            borderRadius: BorderRadius.circular(AppRadii.lg),
            boxShadow: AppShadows.lg,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.lg),
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                // Yellow glow blob — quotes DsHeroDark's signature.
                Positioned(
                  top: -60,
                  right: -40,
                  child: IgnorePointer(
                    child: Container(
                      width: 160,
                      height: 160,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.yellow.withValues(alpha: 0.25),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.yellow.withValues(alpha: 0.18),
                            blurRadius: 60,
                            spreadRadius: 16,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: AppColors.yellow,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: AppColors.black,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm + 2),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xs,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.yellow.withValues(alpha: 0.18),
                              borderRadius: AppRadii.borderFull,
                              border: Border.all(
                                color: AppColors.yellow.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const DsLiveDot(
                                  color: AppColors.yellow,
                                  size: 5,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'АВТОПОДБОР',
                                  style: AppTypography.caption.copyWith(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.2,
                                    color: AppColors.yellow,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            _title,
                            style: AppTypography.headingSM.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: AppColors.white,
                              letterSpacing: -0.3,
                              height: 1.15,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _subtitle,
                            style: AppTypography.caption.copyWith(
                              fontSize: 11,
                              color: AppColors.white.withValues(alpha: 0.65),
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: AppColors.yellow,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: AppColors.black,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
