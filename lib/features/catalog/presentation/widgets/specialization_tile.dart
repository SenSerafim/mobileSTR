import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/theme/brand_assets.dart';
import 'package:str_mobile/features/catalog/presentation/utils/plural.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

/// Vibrant 2-column tile for master specializations.
///
/// Differs from `SubcategoryTile` in three ways:
/// - palette is picked from a dedicated specialization palette (saturated,
///   not the muted DsSubVariant ramp);
/// - the brand SVG icon is huge (54×54), tilted -8°, and lives in the bottom
///   half so the title can occupy the top without competing;
/// - the master count is shown as a chip in the top-right corner instead of
///   a faded line under the title — easier to scan in a 2-column grid.
class SpecializationTile extends StatelessWidget {
  const SpecializationTile({
    required this.name,
    required this.count,
    required this.paletteIndex,
    required this.onTap,
    super.key,
  });

  final String name;
  final int count;
  final int paletteIndex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = _SpecPalette.forIndex(paletteIndex);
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
              // Decorative ring + halo for depth — matches the home tile
              // language so the masters branch reads as «one of the four».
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
              // Big tilted glyph — visual anchor.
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
                    padding: const EdgeInsets.all(20),
                    child: SvgPicture.asset(
                      iconForSpecialization(name),
                      colorFilter: ColorFilter.mode(
                        palette.discFg,
                        BlendMode.srcIn,
                      ),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              if (count > 0)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: palette.foreground.withValues(alpha: 0.92),
                      borderRadius: AppRadii.borderFull,
                    ),
                    child: Text(
                      '$count ${plural(count, "мастер", "мастера", "мастеров")}',
                      style: AppTypography.caption.copyWith(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                        color: palette.background,
                        letterSpacing: 0.2,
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
                      'СПЕЦИАЛИСТ',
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

/// Pick a brand SVG icon for a specialization label. Centralises the keyword
/// heuristics so [SpecializationTile] stays presentational.
String iconForSpecialization(String spec) {
  final s = spec.toLowerCase();
  if (s.contains('электр') || s.contains('энерг')) return BrandIcons.lightning;
  if (s.contains('сантехн') || s.contains('водопров') || s.contains('пайщик')) {
    return 'assets/brand/icons/ui/icon_pipe_snake.svg';
  }
  if (s.contains('маляр') || s.contains('фасадч')) {
    return 'assets/brand/icons/ui/icon_paint_roller.svg';
  }
  if (s.contains('плотник') ||
      s.contains('мебельщик') ||
      s.contains('паркетч') ||
      s.contains('столяр')) {
    return BrandIcons.drill;
  }
  if (s.contains('плиточник') ||
      s.contains('штукатур') ||
      s.contains('каменщ') ||
      s.contains('бетонщ') ||
      s.contains('отделочн') ||
      s.contains('гипсокарт')) {
    return BrandIcons.bucket;
  }
  if (s.contains('кровельщ') ||
      s.contains('сварщ') ||
      s.contains('монтаж') ||
      s.contains('демонтаж')) {
    return BrandIcons.drill;
  }
  if (s.contains('грузч') ||
      s.contains('разнораб') ||
      s.contains('такелаж')) {
    return BrandIcons.truck;
  }
  if (s.contains('клин') || s.contains('убор')) {
    return 'assets/brand/icons/ui/icon_cleaning_brush.svg';
  }
  if (s.contains('окно') || s.contains('двери') || s.contains('двер')) {
    return BrandIcons.drill;
  }
  return BrandIcons.person;
}

class _SpecPalette {
  const _SpecPalette({
    required this.gradient,
    required this.background,
    required this.foreground,
    required this.discBg,
    required this.discFg,
  });

  final Gradient gradient;
  final Color background;
  final Color foreground;
  final Color discBg;
  final Color discFg;

  /// Cycles through 8 saturated palettes by index. Pure function — no global
  /// state, so caller can pass `i % 8` deterministically.
  static _SpecPalette forIndex(int i) {
    final idx = i.abs() % _palettes.length;
    return _palettes[idx];
  }

  static const _palettes = <_SpecPalette>[
    // 0 — bright yellow (electrician)
    _SpecPalette(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFCEF5C), Color(0xFFEAD92F)],
      ),
      background: Color(0xFFEAD92F),
      foreground: AppColors.black,
      discBg: AppColors.black,
      discFg: AppColors.yellow,
    ),
    // 1 — deep blue (plumber, water)
    _SpecPalette(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF4F8FBE), Color(0xFFB7D2E5)],
      ),
      background: Color(0xFF4F8FBE),
      foreground: AppColors.black,
      discBg: AppColors.black,
      discFg: AppColors.yellow,
    ),
    // 2 — graphite (heavy tools)
    _SpecPalette(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1F2125), Color(0xFF0B0B0C)],
      ),
      background: Color(0xFF0B0B0C),
      foreground: AppColors.white,
      discBg: AppColors.yellow,
      discFg: AppColors.black,
    ),
    // 3 — copper / warm
    _SpecPalette(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF7C25C), Color(0xFFEFE2C9)],
      ),
      background: Color(0xFFF7C25C),
      foreground: AppColors.black,
      discBg: AppColors.black,
      discFg: AppColors.yellow,
    ),
    // 4 — rose (decorators / paint)
    _SpecPalette(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFBCBCD), Color(0xFFFDDDE0)],
      ),
      background: Color(0xFFFBCBCD),
      foreground: AppColors.black,
      discBg: AppColors.black,
      discFg: AppColors.yellow,
    ),
    // 5 — green (foundation / earth)
    _SpecPalette(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFB9EBC8), Color(0xFFDEF5E3)],
      ),
      background: Color(0xFFB9EBC8),
      foreground: AppColors.black,
      discBg: AppColors.black,
      discFg: AppColors.yellow,
    ),
    // 6 — violet (specialty / smart-home)
    _SpecPalette(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFE6CCFF), Color(0xFFF1DBFF)],
      ),
      background: Color(0xFFE6CCFF),
      foreground: AppColors.black,
      discBg: AppColors.black,
      discFg: AppColors.yellow,
    ),
    // 7 — peach (logistics)
    _SpecPalette(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFDDAD), Color(0xFFFFE8C4)],
      ),
      background: Color(0xFFFFDDAD),
      foreground: AppColors.black,
      discBg: AppColors.black,
      discFg: AppColors.yellow,
    ),
  ];
}
