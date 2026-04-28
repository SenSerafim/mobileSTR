import 'package:flutter/widgets.dart';

/// Border-radius scale (Доктор Строй brandbook).
///
/// The brand leans on large pills and rounded plates, so the scale tops out
/// at `xl2=36` and `full` for CTA buttons and chips.
class AppRadii {
  const AppRadii._();

  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 28;
  static const double xl2 = 36;
  static const double full = 9999;

  static BorderRadius get borderXs => BorderRadius.circular(xs);
  static BorderRadius get borderSm => BorderRadius.circular(sm);
  static BorderRadius get borderMd => BorderRadius.circular(md);
  static BorderRadius get borderLg => BorderRadius.circular(lg);
  static BorderRadius get borderXl => BorderRadius.circular(xl);
  static BorderRadius get borderXl2 => BorderRadius.circular(xl2);
  static BorderRadius get borderFull => BorderRadius.circular(full);
}
