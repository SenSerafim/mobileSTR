import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_durations.dart';

/// Declarative entry animations used across feature pages.
///
/// All helpers route their duration through [dsDuration] so they no-op when
/// the user has asked the OS for reduced motion.
class DsMotion {
  const DsMotion._();

  /// Per-child delay when staggering a list.
  ///
  /// Caps total delay at `(cap - 1) * ms` via modulo so paginated lists
  /// don't accumulate growing delays as new pages append.
  static Duration stagger(int index, {int ms = 60, int cap = 10}) =>
      Duration(milliseconds: (index % cap) * ms);

  /// Wraps [child] in a one-shot fade + translate-up animation.
  static Widget fadeUp({
    required Widget child,
    Duration? duration,
    Duration delay = Duration.zero,
    double offset = 16,
    Curve curve = AppCurves.smooth,
    Key? key,
  }) {
    return _DsEntry(
      key: key,
      duration: duration ?? AppDurations.slow,
      delay: delay,
      curve: curve,
      builder: (ctx, t) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, offset * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }

  /// Scale-in from 0.96.
  static Widget scaleIn({
    required Widget child,
    Duration? duration,
    Duration delay = Duration.zero,
    double from = 0.96,
    Curve curve = AppCurves.smooth,
    Key? key,
  }) {
    return _DsEntry(
      key: key,
      duration: duration ?? AppDurations.slow,
      delay: delay,
      curve: curve,
      builder: (ctx, t) {
        final s = from + (1 - from) * t;
        return Opacity(
          opacity: t,
          child: Transform.scale(scale: s, child: child),
        );
      },
    );
  }

  /// Slide from the right, fade in.
  static Widget slideIn({
    required Widget child,
    Duration? duration,
    Duration delay = Duration.zero,
    double dx = 24,
    Curve curve = AppCurves.smooth,
    Key? key,
  }) {
    return _DsEntry(
      key: key,
      duration: duration ?? AppDurations.slow,
      delay: delay,
      curve: curve,
      builder: (ctx, t) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(dx * (1 - t), 0),
            child: child,
          ),
        );
      },
    );
  }
}

/// Entry animation primitive. Plays once on first build and stays at the end
/// state. Honours reduced-motion via [dsDuration].
class _DsEntry extends StatefulWidget {
  const _DsEntry({
    required this.duration,
    required this.delay,
    required this.curve,
    required this.builder,
    super.key,
  });

  final Duration duration;
  final Duration delay;
  final Curve curve;
  final Widget Function(BuildContext, double t) builder;

  @override
  State<_DsEntry> createState() => _DsEntryState();
}

class _DsEntryState extends State<_DsEntry>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration);
    _anim = CurvedAnimation(parent: _ctrl, curve: widget.curve);
    Future<void>.delayed(widget.delay, () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ctrl.duration = dsDuration(context, widget.duration);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (ctx, _) => widget.builder(ctx, _anim.value),
    );
  }
}

/// Wrap a column/list of children to apply a staggered [DsMotion.fadeUp]
/// to each one on first render.
class DsStaggeredColumn extends StatelessWidget {
  const DsStaggeredColumn({
    required this.children,
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
    this.mainAxisSize = MainAxisSize.min,
    this.spacing = 0,
    this.staggerMs = 60,
    super.key,
  });

  final List<Widget> children;
  final CrossAxisAlignment crossAxisAlignment;
  final MainAxisSize mainAxisSize;
  final double spacing;
  final int staggerMs;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0 && spacing > 0) items.add(SizedBox(height: spacing));
      items.add(
        DsMotion.fadeUp(
          delay: DsMotion.stagger(i, ms: staggerMs),
          child: children[i],
        ),
      );
    }
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: mainAxisSize,
      children: items,
    );
  }
}
