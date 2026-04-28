import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';

/// Signature "плашка" from the Доктор Строй brandbook — a rounded plate with
/// four corner dots and four mid-edge tick marks (the "screw-head" motif).
///
/// Two variants:
/// * [DsPlate.yellow] — yellow fill, black accents
/// * [DsPlate.outlined] — transparent fill, yellow border + accents, black text
class DsPlate extends StatelessWidget {
  const DsPlate({
    required this.child,
    this.variant = DsPlateVariant.yellow,
    this.padding,
    this.radius = AppRadii.xl,
    this.showTicks = true,
    this.showDots = true,
    super.key,
  });

  const DsPlate.yellow({
    required Widget child,
    EdgeInsets? padding,
    double radius = AppRadii.xl,
    bool showTicks = true,
    bool showDots = true,
    Key? key,
  }) : this(
          variant: DsPlateVariant.yellow,
          padding: padding,
          radius: radius,
          showTicks: showTicks,
          showDots: showDots,
          child: child,
          key: key,
        );

  const DsPlate.outlined({
    required Widget child,
    EdgeInsets? padding,
    double radius = AppRadii.xl,
    bool showTicks = true,
    bool showDots = true,
    Key? key,
  }) : this(
          variant: DsPlateVariant.outlined,
          padding: padding,
          radius: radius,
          showTicks: showTicks,
          showDots: showDots,
          child: child,
          key: key,
        );

  final Widget child;
  final DsPlateVariant variant;
  final EdgeInsets? padding;
  final double radius;
  final bool showTicks;
  final bool showDots;

  @override
  Widget build(BuildContext context) {
    final bg = variant == DsPlateVariant.yellow
        ? AppColors.yellow
        : Colors.transparent;
    final border = variant == DsPlateVariant.yellow
        ? Colors.transparent
        : AppColors.yellow;

    return CustomPaint(
      painter: _DsPlatePainter(
        radius: radius,
        showDots: showDots,
        showTicks: showTicks,
      ),
      child: Container(
        padding: padding ?? const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: border, width: 2),
        ),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: AppColors.black),
          child: child,
        ),
      ),
    );
  }
}

enum DsPlateVariant { yellow, outlined }

class _DsPlatePainter extends CustomPainter {
  _DsPlatePainter({
    required this.radius,
    required this.showDots,
    required this.showTicks,
  });

  final double radius;
  final bool showDots;
  final bool showTicks;

  static const double _dotRadius = 4;
  static const double _dotInset = 14;
  static const double _tickLength = 10;
  static const double _tickThickness = 2.5;

  @override
  void paint(Canvas canvas, Size size) {
    final dotPaint = Paint()..color = AppColors.black;
    final tickPaint = Paint()
      ..color = AppColors.black
      ..strokeWidth = _tickThickness
      ..strokeCap = StrokeCap.round;

    if (showDots) {
      final positions = [
        const Offset(_dotInset, _dotInset),
        Offset(size.width - _dotInset, _dotInset),
        Offset(_dotInset, size.height - _dotInset),
        Offset(size.width - _dotInset, size.height - _dotInset),
      ];
      for (final p in positions) {
        canvas.drawCircle(p, _dotRadius, dotPaint);
      }
    }

    if (showTicks) {
      final halfW = size.width / 2;
      final halfH = size.height / 2;
      canvas
        ..drawLine(
          Offset(halfW - _tickLength / 2, 0),
          Offset(halfW + _tickLength / 2, 0),
          tickPaint,
        )
        ..drawLine(
          Offset(halfW - _tickLength / 2, size.height),
          Offset(halfW + _tickLength / 2, size.height),
          tickPaint,
        )
        ..drawLine(
          Offset(0, halfH - _tickLength / 2),
          Offset(0, halfH + _tickLength / 2),
          tickPaint,
        )
        ..drawLine(
          Offset(size.width, halfH - _tickLength / 2),
          Offset(size.width, halfH + _tickLength / 2),
          tickPaint,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _DsPlatePainter old) =>
      old.radius != radius ||
      old.showDots != showDots ||
      old.showTicks != showTicks;
}
