import 'package:flutter/material.dart';

/// Shadow tokens (Доктор Строй brandbook).
///
/// Neutral black-tinted drop shadows + yellow glow for CTA highlights.
class AppShadows {
  const AppShadows._();

  static const List<BoxShadow> xs = [
    BoxShadow(
      color: Color(0x0A000000), // rgba(0,0,0,0.04)
      offset: Offset(0, 1),
      blurRadius: 2,
    ),
  ];

  static const List<BoxShadow> sm = [
    BoxShadow(
      color: Color(0x0D000000), // rgba(0,0,0,0.05)
      offset: Offset(0, 2),
      blurRadius: 8,
    ),
  ];

  static const List<BoxShadow> md = [
    BoxShadow(
      color: Color(0x14000000), // rgba(0,0,0,0.08)
      offset: Offset(0, 6),
      blurRadius: 20,
    ),
  ];

  static const List<BoxShadow> lg = [
    BoxShadow(
      color: Color(0x1A000000), // rgba(0,0,0,0.10)
      offset: Offset(0, 12),
      blurRadius: 32,
    ),
  ];

  static const List<BoxShadow> xl = [
    BoxShadow(
      color: Color(0x24000000), // rgba(0,0,0,0.14)
      offset: Offset(0, 20),
      blurRadius: 48,
    ),
  ];

  /// CTA yellow glow — #EDE939 at ~35% alpha.
  static const List<BoxShadow> yellowGlow = [
    BoxShadow(
      color: Color(0x59EDE939),
      offset: Offset(0, 8),
      blurRadius: 24,
    ),
  ];

  @Deprecated('Renamed to yellowGlow')
  static const List<BoxShadow> copperGlow = yellowGlow;
}
