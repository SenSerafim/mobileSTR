import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_durations.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_shadows.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';

/// Signature CTA button (brandbook "Фирменная кнопка").
///
/// Yellow pill, black Bold label, subtle yellow glow, slight skew on press
/// that echoes the slanted bar in the "Й" glyph from the wordmark.
class DsPrimaryButton extends StatefulWidget {
  const DsPrimaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.size = DsButtonSize.lg,
    this.variant = DsButtonVariant.filled,
    this.expanded = false,
    this.loading = false,
    this.enabled = true,
    super.key,
  });

  const DsPrimaryButton.dark({
    required String label,
    required VoidCallback? onPressed,
    IconData? icon,
    IconData? trailingIcon,
    DsButtonSize size = DsButtonSize.lg,
    bool expanded = false,
    bool loading = false,
    bool enabled = true,
    Key? key,
  }) : this(
          label: label,
          onPressed: onPressed,
          icon: icon,
          trailingIcon: trailingIcon,
          size: size,
          variant: DsButtonVariant.dark,
          expanded: expanded,
          loading: loading,
          enabled: enabled,
          key: key,
        );

  const DsPrimaryButton.ghost({
    required String label,
    required VoidCallback? onPressed,
    IconData? icon,
    IconData? trailingIcon,
    DsButtonSize size = DsButtonSize.lg,
    bool expanded = false,
    bool loading = false,
    bool enabled = true,
    Key? key,
  }) : this(
          label: label,
          onPressed: onPressed,
          icon: icon,
          trailingIcon: trailingIcon,
          size: size,
          variant: DsButtonVariant.ghost,
          expanded: expanded,
          loading: loading,
          enabled: enabled,
          key: key,
        );

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final DsButtonSize size;
  final DsButtonVariant variant;
  final bool expanded;
  final bool loading;
  final bool enabled;

  @override
  State<DsPrimaryButton> createState() => _DsPrimaryButtonState();
}

enum DsButtonSize { sm, md, lg, xl }

enum DsButtonVariant { filled, dark, ghost }

class _DsPrimaryButtonState extends State<DsPrimaryButton> {
  bool _down = false;

  bool get _isActive =>
      widget.enabled && !widget.loading && widget.onPressed != null;

  double get _height {
    switch (widget.size) {
      case DsButtonSize.sm:
        return 40;
      case DsButtonSize.md:
        return 48;
      case DsButtonSize.lg:
        return 56;
      case DsButtonSize.xl:
        return 64;
    }
  }

  EdgeInsets get _padding {
    switch (widget.size) {
      case DsButtonSize.sm:
        return const EdgeInsets.symmetric(horizontal: AppSpacing.md);
      case DsButtonSize.md:
        return const EdgeInsets.symmetric(horizontal: AppSpacing.lg);
      case DsButtonSize.lg:
        return const EdgeInsets.symmetric(horizontal: AppSpacing.xl);
      case DsButtonSize.xl:
        return const EdgeInsets.symmetric(horizontal: AppSpacing.xl2);
    }
  }

  TextStyle get _textStyle {
    switch (widget.size) {
      case DsButtonSize.sm:
        return AppTypography.headingSM.copyWith(fontSize: 14);
      case DsButtonSize.md:
        return AppTypography.headingSM;
      case DsButtonSize.lg:
        return AppTypography.headingMD;
      case DsButtonSize.xl:
        return AppTypography.headingLG;
    }
  }

  ({Color bg, Color fg, Color? border}) get _colors {
    if (!_isActive) {
      return (bg: AppColors.mist, fg: AppColors.darkGrey, border: null);
    }
    switch (widget.variant) {
      case DsButtonVariant.filled:
        return (
          bg: _down ? AppColors.yellowDark : AppColors.yellow,
          fg: AppColors.black,
          border: null,
        );
      case DsButtonVariant.dark:
        return (
          bg: _down ? AppColors.graphite : AppColors.black,
          fg: AppColors.yellow,
          border: null,
        );
      case DsButtonVariant.ghost:
        return (
          bg: _down ? AppColors.cloud : Colors.transparent,
          fg: AppColors.black,
          border: AppColors.black,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _colors;
    final iconSize = widget.size == DsButtonSize.sm ? 18.0 : 20.0;

    final content = Row(
      mainAxisSize: widget.expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading)
          SizedBox(
            width: iconSize,
            height: iconSize,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation(c.fg),
            ),
          )
        else if (widget.icon != null) ...[
          Icon(widget.icon, size: iconSize, color: c.fg),
          const SizedBox(width: AppSpacing.sm),
        ],
        Flexible(
          child: Text(
            widget.label,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: _textStyle.copyWith(color: c.fg),
          ),
        ),
        if (widget.trailingIcon != null && !widget.loading) ...[
          const SizedBox(width: AppSpacing.sm),
          Icon(widget.trailingIcon, size: iconSize, color: c.fg),
        ],
      ],
    );

    final decoration = BoxDecoration(
      color: c.bg,
      borderRadius: AppRadii.borderFull,
      border: c.border == null
          ? null
          : Border.all(color: c.border!, width: 1.5),
      boxShadow: (widget.variant == DsButtonVariant.filled && _isActive)
          ? AppShadows.yellowGlow
          : null,
    );

    // Subtle tilt on press — a mobile-friendly echo of the -6° "dynamic click"
    // pose shown on printed collateral (buttons/button_primary_yellow_tilted.svg).
    // The full -6° is jarring on touch; -3° + 0.98× scale reads as tactile
    // without feeling wobbly.
    final rotation = _down && _isActive ? -3 * math.pi / 180 : 0.0;
    final scale = _down && _isActive ? 0.98 : 1.0;

    final body = AnimatedScale(
      scale: scale,
      duration: dsDuration(context, AppDurations.fast),
      curve: AppCurves.smooth,
      child: AnimatedRotation(
        turns: rotation / (2 * math.pi),
        duration: dsDuration(context, AppDurations.fast),
        curve: AppCurves.smooth,
        child: AnimatedContainer(
          duration: dsDuration(context, AppDurations.fast),
          curve: AppCurves.smooth,
          height: _height,
          padding: _padding,
          decoration: decoration,
          alignment: Alignment.center,
          child: content,
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: _isActive,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _isActive
            ? (_) {
                HapticFeedback.lightImpact();
                if (mounted) setState(() => _down = true);
              }
            : null,
        onTapUp: _isActive
            ? (_) {
                if (mounted) setState(() => _down = false);
              }
            : null,
        onTapCancel: _isActive
            ? () {
                if (mounted) setState(() => _down = false);
              }
            : null,
        onTap: _isActive ? widget.onPressed : null,
        child: widget.expanded
            ? SizedBox(width: double.infinity, child: body)
            : body,
      ),
    );
  }
}
