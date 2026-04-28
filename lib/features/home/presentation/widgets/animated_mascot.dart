import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/brand_assets.dart';

/// Living mascot for the signature hero and footer CTAs.
///
/// Three layered motions — all CPU-cheap (no Lottie dependency):
/// * vertical bob (2.4s) — the mascot "breathes"
/// * head-tilt oscillation (3.6s, phase-shifted) — reads as "looking around"
/// * emotion cycle (~2.2s) — swaps between happy → neutral → happy → angry,
///   giving the illusion of eye/eyebrow movement through asset crossfade
class AnimatedMascot extends StatefulWidget {
  const AnimatedMascot({
    super.key,
    this.size = 140,
    this.onYellow = false,
  });

  final double size;
  final bool onYellow;

  @override
  State<AnimatedMascot> createState() => _AnimatedMascotState();
}

class _AnimatedMascotState extends State<AnimatedMascot>
    with TickerProviderStateMixin {
  late final AnimationController _bob;
  late final AnimationController _tilt;
  late final Animation<double> _bobTween;
  late final Animation<double> _tiltTween;
  Timer? _emotionTimer;

  // Emotion cycle — loops through three states to create "live eyes" feel.
  static const _emotions = <String, String>{
    'happy': BrandMascots.happy,
    'neutral': BrandMascots.neutral,
    'angry': BrandMascots.angry,
  };
  static const _emotionsYellow = <String, String>{
    'happy': BrandMascots.happyOnYellow,
    'neutral': BrandMascots.neutralOnYellow,
    'angry': BrandMascots.angryOnYellow,
  };
  static const _emotionOrder = ['happy', 'neutral', 'happy', 'angry', 'happy'];
  int _emotionIndex = 0;

  @override
  void initState() {
    super.initState();
    _bob = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);
    _bobTween = Tween<double>(begin: 0, end: 7).animate(
      CurvedAnimation(parent: _bob, curve: Curves.easeInOut),
    );

    _tilt = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat(reverse: true);
    _tiltTween = Tween<double>(begin: -3, end: 3).animate(
      CurvedAnimation(parent: _tilt, curve: Curves.easeInOut),
    );

    _emotionTimer = Timer.periodic(const Duration(milliseconds: 2200), (_) {
      if (!mounted) return;
      setState(() => _emotionIndex = (_emotionIndex + 1) % _emotionOrder.length);
    });
  }

  @override
  void dispose() {
    _emotionTimer?.cancel();
    _bob.dispose();
    _tilt.dispose();
    super.dispose();
  }

  String get _asset {
    final key = _emotionOrder[_emotionIndex];
    final map = widget.onYellow ? _emotionsYellow : _emotions;
    return map[key] ?? BrandMascots.happy;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_bobTween, _tiltTween]),
      builder: (_, __) => Transform.translate(
        offset: Offset(0, -_bobTween.value),
        child: Transform.rotate(
          angle: _tiltTween.value * math.pi / 180,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.96, end: 1).animate(animation),
                child: child,
              ),
            ),
            child: Image.asset(
              _asset,
              key: ValueKey(_asset),
              width: widget.size,
              height: widget.size,
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    );
  }
}
