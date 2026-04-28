import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/theme/brand_assets.dart';
import 'package:str_mobile/features/catalog/data/providers.dart';
import 'package:str_mobile/features/catalog/data/root_providers.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_branch.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

/// 2×2 catalog directions grid — shared between the home page and the
/// catalog root.
///
/// Renders 4 «premium» tiles (materials / equipment / masters / tools) with:
/// - a saturated gradient backdrop,
/// - decorative ornament (radial halo + ring) for depth,
/// - a brand-native bottom-right photo (or a giant tinted SVG fallback),
/// - eyebrow + bold title + meta on the top-left, icon disc on the bottom.
///
/// Slug resolution is centralised here: materials / equipment / tools come
/// from `categoriesTreeProvider` via [findRootCategoryForBranch]; masters is
/// the virtual [kMastersBranchSlug]. The caller passes `onTap(kind, slug)` —
/// `slug` is `null` only when the catalog tree is still loading and the
/// caller should fall back to the catalog root.
class BranchTilesGrid extends ConsumerWidget {
  const BranchTilesGrid({required this.onTap, super.key});

  final void Function(BranchKind kind, String? slug) onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tree = ref.watch(categoriesTreeProvider).valueOrNull ?? const [];
    final mastersAsync = ref.watch(catalogMastersRailProvider);
    final mastersCount = mastersAsync.valueOrNull?.length;

    String mastersMeta() {
      if (mastersAsync.isLoading) return 'Подбираем команду';
      if (mastersCount == null || mastersCount == 0) return 'Скоро в городе';
      return '$mastersCount мастер${_plural(mastersCount, '', 'а', 'ов')}';
    }

    String? slugFor(BranchKind kind) {
      if (kind == BranchKind.masters) return kMastersBranchSlug;
      final cat = findRootCategoryForBranch(tree, kind);
      return cat?.slug;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: GridView.count(
        // Inheriting MediaQuery padding adds ~25dp phantom gap above the
        // first row — pin to zero (mirrors the original home implementation).
        padding: EdgeInsets.zero,
        crossAxisCount: 2,
        crossAxisSpacing: AppSpacing.xs + 2,
        mainAxisSpacing: AppSpacing.xs + 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 1,
        children: [
          _BranchTile(
            number: '01',
            kicker: 'покупка',
            title: 'Строй-\nматериалы',
            meta: 'Большой выбор',
            variant: _TileVariant.deepBlue,
            iconAsset: BrandIcons.bucket,
            photoAsset: BrandCatalogTilePhotos.materials,
            photoWidthFactor: 0.62,
            onTap: () => onTap(BranchKind.materials, slugFor(BranchKind.materials)),
          ),
          _BranchTile(
            number: '02',
            kicker: 'аренда',
            title: 'Аренда\nтехники',
            meta: 'Самосвалы, краны',
            variant: _TileVariant.graphite,
            iconAsset: BrandIcons.truck,
            photoAsset: BrandCatalogTilePhotos.equipment,
            photoWidthFactor: 0.58,
            onTap: () => onTap(BranchKind.equipment, slugFor(BranchKind.equipment)),
          ),
          _BranchTile(
            number: '03',
            kicker: 'услуга',
            title: 'Мастера',
            meta: mastersMeta(),
            variant: _TileVariant.copper,
            iconAsset: BrandIcons.lightning,
            photoAsset: BrandCatalogTilePhotos.masters,
            photoWidthFactor: 0.56,
            onTap: () => onTap(BranchKind.masters, slugFor(BranchKind.masters)),
          ),
          _BranchTile(
            number: '04',
            kicker: 'аренда',
            title: 'Инструмент',
            meta: 'Дрели, перфораторы',
            variant: _TileVariant.yellow,
            iconAsset: BrandIcons.drill,
            decorativeIconAsset: BrandIcons.drill,
            photoAsset: null,
            photoWidthFactor: 0.6,
            onTap: () => onTap(BranchKind.tools, slugFor(BranchKind.tools)),
          ),
        ],
      ),
    );
  }

  String _plural(int n, String one, String few, String many) {
    final mod10 = n % 10;
    final mod100 = n % 100;
    if (mod10 == 1 && mod100 != 11) return one;
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return few;
    return many;
  }
}

// ───────────────────────── tile internals ─────────────────────────

enum _TileVariant { deepBlue, graphite, copper, yellow }

class _Palette {
  const _Palette({
    required this.gradient,
    required this.ink,
    required this.muted,
    required this.haloColor,
    required this.ringColor,
    required this.discBg,
    required this.discFg,
  });

  final Gradient gradient;
  final Color ink;
  final Color muted;
  final Color haloColor;
  final Color ringColor;
  final Color discBg;
  final Color discFg;
}

_Palette _paletteFor(_TileVariant v) {
  switch (v) {
    case _TileVariant.deepBlue:
      return _Palette(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF4F8FBE), Color(0xFF8AB7DA), Color(0xFFD4E3EE)],
          stops: [0, 0.55, 1],
        ),
        ink: AppColors.black,
        muted: AppColors.black.withValues(alpha: 0.55),
        haloColor: AppColors.yellow.withValues(alpha: 0.32),
        ringColor: AppColors.black.withValues(alpha: 0.08),
        discBg: AppColors.yellow,
        discFg: AppColors.black,
      );
    case _TileVariant.graphite:
      return _Palette(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1F2125), Color(0xFF0B0B0C)],
        ),
        ink: AppColors.white,
        muted: AppColors.white.withValues(alpha: 0.55),
        haloColor: AppColors.yellow.withValues(alpha: 0.22),
        ringColor: AppColors.white.withValues(alpha: 0.08),
        discBg: AppColors.yellow,
        discFg: AppColors.black,
      );
    case _TileVariant.copper:
      return _Palette(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF7C25C), Color(0xFFEFE2C9)],
        ),
        ink: AppColors.black,
        muted: AppColors.black.withValues(alpha: 0.55),
        haloColor: AppColors.yellow.withValues(alpha: 0.5),
        ringColor: AppColors.black.withValues(alpha: 0.08),
        discBg: AppColors.black,
        discFg: AppColors.yellow,
      );
    case _TileVariant.yellow:
      return _Palette(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFCEF5C), Color(0xFFEAD92F)],
        ),
        ink: AppColors.black,
        muted: AppColors.black.withValues(alpha: 0.55),
        haloColor: AppColors.black.withValues(alpha: 0.06),
        ringColor: AppColors.black.withValues(alpha: 0.08),
        discBg: AppColors.black,
        discFg: AppColors.yellow,
      );
  }
}

class _BranchTile extends StatelessWidget {
  const _BranchTile({
    required this.number,
    required this.kicker,
    required this.title,
    required this.meta,
    required this.variant,
    required this.iconAsset,
    required this.photoAsset,
    required this.onTap,
    required this.photoWidthFactor,
    this.decorativeIconAsset,
  }) : assert(
          photoAsset != null || decorativeIconAsset != null,
          'Tile needs either a photo or a decorative SVG corner stamp',
        );

  final String number;
  final String kicker;
  final String title;
  final String meta;
  final _TileVariant variant;
  final String iconAsset;
  final String? photoAsset;
  final String? decorativeIconAsset;
  final double photoWidthFactor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = _paletteFor(variant);
    return DsPressable(
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, c) {
          final tileSize = c.maxWidth;
          final photoWidth = tileSize * photoWidthFactor;
          return Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: p.gradient,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: AppColors.black.withValues(alpha: 0.10),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  right: -tileSize * 0.18,
                  bottom: -tileSize * 0.18,
                  child: IgnorePointer(
                    child: Container(
                      width: tileSize * 0.95,
                      height: tileSize * 0.95,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [p.haloColor, p.haloColor.withValues(alpha: 0)],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: -tileSize * 0.30,
                  top: -tileSize * 0.30,
                  child: IgnorePointer(
                    child: Container(
                      width: tileSize * 0.85,
                      height: tileSize * 0.85,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: p.ringColor, width: 1.4),
                      ),
                    ),
                  ),
                ),
                if (photoAsset != null)
                  Positioned(
                    right: -10,
                    bottom: -10,
                    width: photoWidth,
                    child: IgnorePointer(
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  center: Alignment.bottomRight,
                                  radius: 1,
                                  stops: const [0.75, 0.97, 1.0],
                                  colors: [
                                    Colors.transparent,
                                    AppColors.black.withValues(alpha: 0.08),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                          ShaderMask(
                            shaderCallback: (rect) => const RadialGradient(
                              center: Alignment.bottomRight,
                              radius: 1.15,
                              colors: [
                                Color(0xFFFFFFFF),
                                Color(0xFFFFFFFF),
                                Color(0x00FFFFFF),
                              ],
                              stops: [0.0, 0.92, 1.0],
                            ).createShader(rect),
                            blendMode: BlendMode.dstIn,
                            child: Image.asset(
                              photoAsset!,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Positioned(
                    right: -tileSize * 0.10,
                    bottom: -tileSize * 0.10,
                    width: tileSize * 0.62,
                    height: tileSize * 0.62,
                    child: IgnorePointer(
                      child: Transform.rotate(
                        angle: -8 * math.pi / 180,
                        child: SvgPicture.asset(
                          decorativeIconAsset!,
                          colorFilter: ColorFilter.mode(
                            p.ink.withValues(alpha: 0.78),
                            BlendMode.srcIn,
                          ),
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                if (variant == _TileVariant.deepBlue ||
                    variant == _TileVariant.graphite)
                  const Positioned.fill(
                    child: IgnorePointer(child: _DiagonalSheen()),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$number · $kicker',
                            style: AppTypography.caption.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: p.muted,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.headingMD.copyWith(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: p.ink,
                              height: 1.05,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.caption.copyWith(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: p.muted,
                            ),
                          ),
                        ],
                      ),
                      _IconDisc(
                        asset: iconAsset,
                        background: p.discBg,
                        foreground: p.discFg,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _IconDisc extends StatelessWidget {
  const _IconDisc({
    required this.asset,
    required this.background,
    required this.foreground,
  });

  final String asset;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: background,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.20),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(9),
      child: SvgPicture.asset(
        asset,
        colorFilter: ColorFilter.mode(foreground, BlendMode.srcIn),
        fit: BoxFit.contain,
      ),
    );
  }
}

class _DiagonalSheen extends StatelessWidget {
  const _DiagonalSheen();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _SheenPainter());
  }
}

class _SheenPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.05)
      ..strokeWidth = 22
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas
      ..save()
      ..translate(size.width * 0.5, size.height * 0.5)
      ..rotate(-30 * math.pi / 180)
      ..drawLine(
        Offset(-size.width, -size.height * 0.3),
        Offset(size.width, -size.height * 0.3),
        paint,
      )
      ..drawLine(
        Offset(-size.width, size.height * 0.4),
        Offset(size.width, size.height * 0.4),
        paint..color = const Color(0xFFFFFFFF).withValues(alpha: 0.03),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
