import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_durations.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/theme/brand_icon.dart';

/// A black pill with a yellow brand icon + service label — the signature
/// composition of page 18 of the brandbook:
///
///   ┌────────────────────────┐
///   │  ⚡  Электрик           │
///   └────────────────────────┘
///
/// Use a column of 4 of these on the home screen «Не знаете какого мастера
/// вызвать?» block, or as a stand-alone CTA anywhere a service needs to be
/// picked.
enum DsServiceKind { electrician, handyman, plumber, cleaning }

extension _ServiceLabel on DsServiceKind {
  String get label {
    switch (this) {
      case DsServiceKind.electrician:
        return 'Электрик';
      case DsServiceKind.handyman:
        return 'Мастер на час';
      case DsServiceKind.plumber:
        return 'Сантехник';
      case DsServiceKind.cleaning:
        return 'Клининг';
    }
  }

  Widget icon(double size, Color color) {
    switch (this) {
      case DsServiceKind.electrician:
        return BrandIcon.lightning(size: size, color: color);
      case DsServiceKind.handyman:
        return BrandIcon.drill(size: size, color: color);
      case DsServiceKind.plumber:
        return BrandIcon.pipeSnake(size: size, color: color);
      case DsServiceKind.cleaning:
        return BrandIcon.cleaningBrush(size: size, color: color);
    }
  }
}

class DsServiceTile extends StatefulWidget {
  const DsServiceTile({
    required this.kind,
    super.key,
    this.onTap,
    this.label,
  });

  final DsServiceKind kind;
  final VoidCallback? onTap;

  /// Override of default Russian label (for A/B copy or l10n).
  final String? label;

  @override
  State<DsServiceTile> createState() => _DsServiceTileState();
}

class _DsServiceTileState extends State<DsServiceTile> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (_pressed != v) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.label ?? widget.kind.label;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTapDown: (_) {
          _setPressed(true);
          HapticFeedback.selectionClick();
        },
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1,
          duration: AppDurations.fast,
          curve: AppCurves.easeOut,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: AppColors.black,
              borderRadius: BorderRadius.circular(AppRadii.full),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                widget.kind.icon(24, AppColors.yellow),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Text(
                    label,
                    style: AppTypography.headingSM.copyWith(
                      color: AppColors.white,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
