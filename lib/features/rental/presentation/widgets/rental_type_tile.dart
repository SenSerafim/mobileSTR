import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

/// 2-column tile for a rental category (a tool or piece of equipment).
///
/// Shares the silhouette of `SpecializationTile` from the masters branch so
/// the catalog reads consistently across the «services» and «rental» hubs,
/// but uses Material icons (rental categories are heuristic-iconed via
/// `iconForRentalCategory`) instead of brand SVGs.
class RentalTypeTile extends StatelessWidget {
  const RentalTypeTile({
    required this.name,
    required this.eyebrow,
    required this.icon,
    required this.paletteIndex,
    required this.onTap,
    super.key,
  });

  final String name;
  final String eyebrow;
  final IconData icon;
  final int paletteIndex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = _RentalPalette.forIndex(paletteIndex);
    return DsPressable(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: palette.gradient,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            boxShadow: [
              BoxShadow(
                color: AppColors.black.withValues(alpha: 0.08),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: -28,
                top: -28,
                child: Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: palette.foreground.withValues(alpha: 0.10),
                      width: 1.4,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: -22,
                bottom: -22,
                child: Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        palette.discBg.withValues(alpha: 0.32),
                        palette.discBg.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                right: -10,
                bottom: -10,
                child: Transform.rotate(
                  angle: -0.14,
                  child: Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(
                      color: palette.discBg,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.black.withValues(alpha: 0.18),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      icon,
                      size: 42,
                      color: palette.discFg,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.sm + 2,
                  AppSpacing.sm + 2,
                  AppSpacing.sm + 2,
                  AppSpacing.sm + 2,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      eyebrow,
                      style: AppTypography.caption.copyWith(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: palette.foreground.withValues(alpha: 0.55),
                        letterSpacing: 1.1,
                      ),
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.headingMD.copyWith(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: palette.foreground,
                          height: 1.05,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RentalPalette {
  const _RentalPalette({
    required this.gradient,
    required this.foreground,
    required this.discBg,
    required this.discFg,
  });

  final Gradient gradient;
  final Color foreground;
  final Color discBg;
  final Color discFg;

  /// Cycles through 6 palettes by index. Same idea as `_SpecPalette` in the
  /// masters tile — keeps the «catalog of tiles» language consistent.
  static _RentalPalette forIndex(int i) {
    final idx = i.abs() % _palettes.length;
    return _palettes[idx];
  }

  static const _palettes = <_RentalPalette>[
    // 0 — graphite (heavy tools — perforator, drill)
    _RentalPalette(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1F2125), Color(0xFF0B0B0C)],
      ),
      foreground: AppColors.white,
      discBg: AppColors.yellow,
      discFg: AppColors.black,
    ),
    // 1 — bright yellow
    _RentalPalette(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFCEF5C), Color(0xFFEAD92F)],
      ),
      foreground: AppColors.black,
      discBg: AppColors.black,
      discFg: AppColors.yellow,
    ),
    // 2 — copper / warm
    _RentalPalette(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF7C25C), Color(0xFFEFE2C9)],
      ),
      foreground: AppColors.black,
      discBg: AppColors.black,
      discFg: AppColors.yellow,
    ),
    // 3 — deep blue (cables, pipes, water)
    _RentalPalette(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF4F8FBE), Color(0xFFB7D2E5)],
      ),
      foreground: AppColors.black,
      discBg: AppColors.black,
      discFg: AppColors.yellow,
    ),
    // 4 — peach (logistics, delivery)
    _RentalPalette(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFDDAD), Color(0xFFFFE8C4)],
      ),
      foreground: AppColors.black,
      discBg: AppColors.black,
      discFg: AppColors.yellow,
    ),
    // 5 — sage (foundation, ground)
    _RentalPalette(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFB9EBC8), Color(0xFFDEF5E3)],
      ),
      foreground: AppColors.black,
      discBg: AppColors.black,
      discFg: AppColors.yellow,
    ),
  ];
}
