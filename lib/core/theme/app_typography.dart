import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Typography scale (Доктор Строй brandbook, Choice Studio, 2nd iteration).
///
/// Brand typeface is **GT Walsheim** — bundled locally from
/// `assets/brand/fonts/GTWalsheim/` under a commercial Grilli Type licence
/// (see `docs/STR DEVELOPMENT STANDARDS.pdf` for fair-use notes). Manrope
/// stays as a runtime fallback so older builds without the font asset still
/// render sensibly. All UI styles come from this class — never hard-code a
/// family elsewhere.
///
/// Weights reflect the brandbook hierarchy:
///   • w900 (Black)  — display/hero headlines.
///   • w700 (Bold)   — buttons, section titles, primary CTAs.
///   • w500 (Medium) — supporting copy, emphasised body, captions.
///   • w400 (Regular)— body text, default UI copy.
///
/// Sizes tuned per DESIGN_CONCEPT.md §"Typography" — bodyMD=16, buttonLG=20,
/// displayXL=48 — with small adjustments for mobile context.
class AppTypography {
  const AppTypography._();

  static const String _family = 'GTWalsheim';
  static const List<String> _fallback = ['Manrope', 'Inter', 'Roboto'];

  static TextStyle get _base => const TextStyle(
        fontFamily: _family,
        fontFamilyFallback: _fallback,
      );
  static TextStyle get _mono => GoogleFonts.jetBrainsMono();

  static const double _tightTracking = -0.4;

  // Display — splash wordmark, big hero.
  static TextStyle get displayXL => _base.copyWith(
        fontSize: 48,
        height: 1.02,
        fontWeight: FontWeight.w900,
        letterSpacing: _tightTracking,
      );

  static TextStyle get displayLG => _base.copyWith(
        fontSize: 36,
        height: 1.08,
        fontWeight: FontWeight.w900,
        letterSpacing: _tightTracking,
      );

  // Heading — page + section titles.
  static TextStyle get headingXL => _base.copyWith(
        fontSize: 32,
        height: 1.1,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
      );

  static TextStyle get headingLG => _base.copyWith(
        fontSize: 24,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      );

  static TextStyle get headingMD => _base.copyWith(
        fontSize: 18,
        height: 1.3,
        fontWeight: FontWeight.w700,
      );

  static TextStyle get headingSM => _base.copyWith(
        fontSize: 16,
        height: 1.4,
        fontWeight: FontWeight.w700,
      );

  // Body.
  static TextStyle get bodyLG => _base.copyWith(
        fontSize: 18,
        height: 1.5,
        fontWeight: FontWeight.w500,
      );

  static TextStyle get bodyMD => _base.copyWith(
        fontSize: 16,
        height: 1.5,
        fontWeight: FontWeight.w400,
      );

  static TextStyle get bodySM => _base.copyWith(
        fontSize: 14,
        height: 1.45,
        fontWeight: FontWeight.w400,
      );

  /// Small labels, tab bar, captions.
  static TextStyle get caption => _base.copyWith(
        fontSize: 12,
        height: 1.3,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.4,
      );

  /// Explicit button type scale (matches DESIGN_CONCEPT.md button-lg/button-md).
  static TextStyle get buttonLG => _base.copyWith(
        fontSize: 17,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
      );

  static TextStyle get buttonMD => _base.copyWith(
        fontSize: 15,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
      );

  /// Numeric / code — JetBrains Mono.
  static TextStyle get mono => _mono.copyWith(
        fontSize: 13,
        height: 1.4,
        fontWeight: FontWeight.w500,
      );

  /// Builds a Material [TextTheme] from the token set, tinted with [color].
  static TextTheme textTheme({Color? color}) {
    TextStyle apply(TextStyle s) =>
        color != null ? s.copyWith(color: color) : s;
    return TextTheme(
      displayLarge: apply(displayXL),
      displayMedium: apply(displayLG),
      displaySmall: apply(headingXL),
      headlineLarge: apply(headingXL),
      headlineMedium: apply(headingLG),
      headlineSmall: apply(headingMD),
      titleLarge: apply(headingMD),
      titleMedium: apply(headingSM),
      titleSmall: apply(headingSM),
      bodyLarge: apply(bodyLG),
      bodyMedium: apply(bodyMD),
      bodySmall: apply(bodySM),
      labelLarge: apply(buttonLG),
      labelMedium: apply(buttonMD),
      labelSmall: apply(caption),
    );
  }
}
