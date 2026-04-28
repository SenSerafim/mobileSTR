import 'package:flutter/widgets.dart';

/// Animation timing tokens (Доктор Строй brandbook).
class AppDurations {
  const AppDurations._();

  /// Press / hover response.
  static const Duration fast = Duration(milliseconds: 120);

  /// Default transition for most widget state changes.
  static const Duration normal = Duration(milliseconds: 220);

  /// Page enter/exit, reveal animations.
  static const Duration slow = Duration(milliseconds: 360);

  /// Bouncy highlights (splash, confetti, success).
  static const Duration spring = Duration(milliseconds: 520);

  /// Per-child delay used by staggered list animations.
  static const Duration stagger = Duration(milliseconds: 60);
}

/// Named easing curves used throughout the app.
class AppCurves {
  const AppCurves._();

  static const Curve easeOut = Curves.easeOut;

  /// Smooth ease-out — `cubic-bezier(0.16,1,0.3,1)`.
  static const Curve smooth = Cubic(0.16, 1, 0.3, 1);

  /// Over-shoot spring — `cubic-bezier(0.34,1.56,0.64,1)`.
  static const Curve spring = Cubic(0.34, 1.56, 0.64, 1);

  @Deprecated('Renamed to spring')
  static const Curve springBouncy = spring;
}

/// Returns [d] or [Duration.zero] when the user has asked the OS for reduced
/// motion. All custom animations should route their duration through this.
Duration dsDuration(BuildContext context, Duration d) {
  final disable = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  return disable ? Duration.zero : d;
}
