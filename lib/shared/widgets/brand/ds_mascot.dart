import 'package:flutter/material.dart';
import 'package:str_mobile/core/theme/brand_assets.dart';

/// Three emotions of the hammer-shaped «Й» mascot (see page 19 of the
/// brandbook). Use to soften empty/error/success states.
///
/// * [DsMascotEmotion.neutral] — default / idle (onboarding, empty lists).
/// * [DsMascotEmotion.happy]   — success (order complete, payment OK).
/// * [DsMascotEmotion.angry]   — errors, SMS-code mismatch, network fail.
enum DsMascotEmotion { neutral, happy, angry }

class DsMascot extends StatelessWidget {
  const DsMascot({
    super.key,
    this.emotion = DsMascotEmotion.neutral,
    this.onYellow = false,
    this.size = 96,
    this.semanticLabel,
  });

  final DsMascotEmotion emotion;

  /// If `true`, uses the pre-rendered variant with brand-yellow background
  /// (for placement directly on neutral / dark surfaces). If `false`,
  /// transparent background — caller controls backdrop.
  final bool onYellow;
  final double size;
  final String? semanticLabel;

  String get _asset {
    switch (emotion) {
      case DsMascotEmotion.happy:
        return onYellow ? BrandMascots.happyOnYellow : BrandMascots.happy;
      case DsMascotEmotion.angry:
        return onYellow ? BrandMascots.angryOnYellow : BrandMascots.angry;
      case DsMascotEmotion.neutral:
        return onYellow ? BrandMascots.neutralOnYellow : BrandMascots.neutral;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      _asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      semanticLabel: semanticLabel ?? 'Маскот Доктор Строй',
    );
  }
}
