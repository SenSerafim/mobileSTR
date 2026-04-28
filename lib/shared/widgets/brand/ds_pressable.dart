import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:str_mobile/core/theme/app_durations.dart';

/// Signature press interaction used by every tappable brand widget.
///
/// Scales to 0.97 on press, 120 ms, `AppCurves.smooth`. Optional haptic.
/// Respects reduced-motion via [dsDuration].
class DsPressable extends StatefulWidget {
  const DsPressable({
    required this.child,
    this.onTap,
    this.onLongPress,
    this.enabled = true,
    this.haptic = true,
    this.scale = 0.97,
    this.behavior = HitTestBehavior.opaque,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool enabled;
  final bool haptic;
  final double scale;
  final HitTestBehavior behavior;

  @override
  State<DsPressable> createState() => _DsPressableState();
}

class _DsPressableState extends State<DsPressable> {
  bool _down = false;

  bool get _active => widget.enabled && widget.onTap != null;

  void _setDown(bool v) {
    if (!_active) return;
    if (_down == v) return;
    setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: widget.behavior,
      onTapDown: (_) => _setDown(true),
      onTapUp: (_) => _setDown(false),
      onTapCancel: () => _setDown(false),
      onTap: _active
          ? () {
              if (widget.haptic) HapticFeedback.selectionClick();
              widget.onTap!();
            }
          : null,
      onLongPress: widget.enabled ? widget.onLongPress : null,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: dsDuration(context, AppDurations.fast),
        curve: AppCurves.smooth,
        child: widget.child,
      ),
    );
  }
}
