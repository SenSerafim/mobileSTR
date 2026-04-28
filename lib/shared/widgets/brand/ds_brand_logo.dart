import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:str_mobile/core/theme/brand_assets.dart';

/// Variants of the «Доктор Строй» brand mark rendered in-app.
///
/// Use:
///   • appIcon — square mark «ДС» (for auth header, avatar, loading core).
///   • wordmark1Line — text-logo one line, tight headers.
///   • wordmark2Line — text-logo two lines, hero blocks.
///   • hero — oversized splash / launch screen.
enum DsBrandLogoVariant {
  appIconYellow,
  appIconBlack,
  wordmark1LineWhite,
  wordmark1LineBlack,
  wordmark2LineWhite,
  wordmark2LineBlack,
  hero,
}

class DsBrandLogo extends StatelessWidget {
  const DsBrandLogo({
    super.key,
    this.variant = DsBrandLogoVariant.appIconYellow,
    this.size = 96,
    this.semanticLabel,
  });

  const DsBrandLogo.appIcon({Key? key, double size = 96})
      : this(
          key: key,
          variant: DsBrandLogoVariant.appIconYellow,
          size: size,
        );

  const DsBrandLogo.hero({Key? key, double size = 160})
      : this(key: key, variant: DsBrandLogoVariant.hero, size: size);

  final DsBrandLogoVariant variant;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final semantics = semanticLabel ?? 'Доктор Строй';
    switch (variant) {
      case DsBrandLogoVariant.appIconYellow:
        return SvgPicture.asset(
          BrandLogos.appIconYellowSvg,
          width: size,
          height: size,
          semanticsLabel: semantics,
        );
      case DsBrandLogoVariant.appIconBlack:
        return SvgPicture.asset(
          BrandLogos.appIconBlackSvg,
          width: size,
          height: size,
          semanticsLabel: semantics,
        );
      case DsBrandLogoVariant.wordmark1LineWhite:
        return Image.asset(
          BrandLogos.wordmark1LineWhite,
          height: size,
          semanticLabel: semantics,
          fit: BoxFit.contain,
        );
      case DsBrandLogoVariant.wordmark1LineBlack:
        return Image.asset(
          BrandLogos.wordmark1LineBlack,
          height: size,
          semanticLabel: semantics,
          fit: BoxFit.contain,
        );
      case DsBrandLogoVariant.wordmark2LineWhite:
        return Image.asset(
          BrandLogos.wordmark2LineWhite,
          height: size,
          semanticLabel: semantics,
          fit: BoxFit.contain,
        );
      case DsBrandLogoVariant.wordmark2LineBlack:
        return Image.asset(
          BrandLogos.wordmark2LineBlack,
          height: size,
          semanticLabel: semantics,
          fit: BoxFit.contain,
        );
      case DsBrandLogoVariant.hero:
        return Image.asset(
          BrandLogos.heroWhiteTransparent,
          height: size,
          semanticLabel: semantics,
          fit: BoxFit.contain,
        );
    }
  }
}
