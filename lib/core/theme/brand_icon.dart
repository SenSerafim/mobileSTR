import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:str_mobile/core/theme/brand_assets.dart';

/// Semantic wrapper around the «Доктор Строй» 18-icon UI set + 4 service
/// icons. Renders the brand SVG tinted with [color] at [size].
///
/// Prefer this over `Icons.*` in brand-visible surfaces (bottom nav, category
/// cards, service tiles, empty states). Material icons remain acceptable for
/// pure utility affordances (overflow menu, back arrow, clear-input «×»).
class BrandIcon extends StatelessWidget {
  const BrandIcon({
    required this.asset,
    super.key,
    this.size = 24,
    this.color,
    this.semanticLabel,
  });

  // ─── UI set ────────────────────────────────────────────────────────
  factory BrandIcon.heart({Key? key, double size = 24, Color? color}) =>
      BrandIcon(key: key, asset: BrandIcons.heart, size: size, color: color);
  factory BrandIcon.star({Key? key, double size = 24, Color? color}) =>
      BrandIcon(key: key, asset: BrandIcons.star, size: size, color: color);
  factory BrandIcon.basketDelete({Key? key, double size = 24, Color? color}) =>
      BrandIcon(
        key: key,
        asset: BrandIcons.basketDelete,
        size: size,
        color: color,
      );
  factory BrandIcon.document({Key? key, double size = 24, Color? color}) =>
      BrandIcon(key: key, asset: BrandIcons.document, size: size, color: color);
  factory BrandIcon.person({Key? key, double size = 24, Color? color}) =>
      BrandIcon(key: key, asset: BrandIcons.person, size: size, color: color);
  factory BrandIcon.chat({Key? key, double size = 24, Color? color}) =>
      BrandIcon(key: key, asset: BrandIcons.chat, size: size, color: color);
  factory BrandIcon.home({Key? key, double size = 24, Color? color}) =>
      BrandIcon(key: key, asset: BrandIcons.home, size: size, color: color);
  factory BrandIcon.shop({Key? key, double size = 24, Color? color}) =>
      BrandIcon(key: key, asset: BrandIcons.shop, size: size, color: color);
  factory BrandIcon.search({Key? key, double size = 24, Color? color}) =>
      BrandIcon(key: key, asset: BrandIcons.search, size: size, color: color);
  factory BrandIcon.truck({Key? key, double size = 24, Color? color}) =>
      BrandIcon(key: key, asset: BrandIcons.truck, size: size, color: color);
  factory BrandIcon.lightning({Key? key, double size = 24, Color? color}) =>
      BrandIcon(
        key: key,
        asset: BrandIcons.lightning,
        size: size,
        color: color,
      );
  factory BrandIcon.plusCircle({Key? key, double size = 24, Color? color}) =>
      BrandIcon(
        key: key,
        asset: BrandIcons.plusCircle,
        size: size,
        color: color,
      );
  factory BrandIcon.pipeSnake({Key? key, double size = 24, Color? color}) =>
      BrandIcon(
        key: key,
        asset: BrandIcons.pipeSnake,
        size: size,
        color: color,
      );
  factory BrandIcon.cleaningBrush({Key? key, double size = 24, Color? color}) =>
      BrandIcon(
        key: key,
        asset: BrandIcons.cleaningBrush,
        size: size,
        color: color,
      );
  factory BrandIcon.bucket({Key? key, double size = 24, Color? color}) =>
      BrandIcon(key: key, asset: BrandIcons.bucket, size: size, color: color);
  factory BrandIcon.drill({Key? key, double size = 24, Color? color}) =>
      BrandIcon(key: key, asset: BrandIcons.drill, size: size, color: color);
  factory BrandIcon.paintRoller({Key? key, double size = 24, Color? color}) =>
      BrandIcon(
        key: key,
        asset: BrandIcons.paintRoller,
        size: size,
        color: color,
      );
  factory BrandIcon.screwdriver({Key? key, double size = 24, Color? color}) =>
      BrandIcon(
        key: key,
        asset: BrandIcons.screwdriver,
        size: size,
        color: color,
      );

  // ─── Service icons (thicker strokes, designed for service tiles) ───
  factory BrandIcon.serviceElectrician({Key? key, double size = 24, Color? color}) =>
      BrandIcon(
        key: key,
        asset: BrandServiceIcons.electrician,
        size: size,
        color: color,
      );
  factory BrandIcon.serviceHandyman({Key? key, double size = 24, Color? color}) =>
      BrandIcon(
        key: key,
        asset: BrandServiceIcons.handyman,
        size: size,
        color: color,
      );
  factory BrandIcon.servicePlumber({Key? key, double size = 24, Color? color}) =>
      BrandIcon(
        key: key,
        asset: BrandServiceIcons.plumber,
        size: size,
        color: color,
      );
  factory BrandIcon.serviceCleaning({Key? key, double size = 24, Color? color}) =>
      BrandIcon(
        key: key,
        asset: BrandServiceIcons.cleaning,
        size: size,
        color: color,
      );

  final String asset;
  final double size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      semanticsLabel: semanticLabel,
      colorFilter:
          color != null ? ColorFilter.mode(color!, BlendMode.srcIn) : null,
    );
  }
}
