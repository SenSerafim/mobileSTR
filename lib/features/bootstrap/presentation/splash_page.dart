import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/router/auth_state_provider.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_durations.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/features/branding/domain/entities/branding.dart';
import 'package:str_mobile/features/branding/presentation/providers/branding_provider.dart';

/// Splash — full-screen yellow with the stacked "ДОКТОР / СТРОЙ" wordmark.
class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppColors.yellow,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );
    _ctrl = AnimationController(
      vsync: this,
      duration: AppDurations.spring,
    )..forward();
    Future.microtask(_kickoff);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _kickoff() async {
    // Critical: resolve auth first so the router redirect can move off the
    // splash screen. Swallow any error — the notifier falls back to
    // `unauthenticated` on its own, but we protect against late throws
    // during Hive/secure-storage race on cold start.
    try {
      await ref.read(minimalAuthStateProvider.notifier).init();
    } on Object catch (_) {
      // Intentionally empty: init() already sets unauthenticated on errors.
    }
    // Branding is best-effort with a short timeout. If the backend is slow
    // or unreachable we fall through to the cached/default branding and
    // let the router move on — splash must never block on network.
    unawaited(
      ref
          .read(brandingProvider.future)
          .timeout(
            const Duration(seconds: 2),
            onTimeout: Branding.fallback,
          )
          .catchError((Object _) => Branding.fallback()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final branding =
        ref.watch(brandingProvider).valueOrNull ?? Branding.fallback();

    final letter = CurvedAnimation(parent: _ctrl, curve: AppCurves.spring);
    final tagline = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.4, 1, curve: AppCurves.smooth),
    );

    return Scaffold(
      backgroundColor: AppColors.yellow,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _SplashDotsPainter()),
            ),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Spacer(),
                  ScaleTransition(
                    scale: Tween<double>(begin: 0.7, end: 1).animate(letter),
                    child: FadeTransition(
                      opacity: letter,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'ДОКТОР',
                            style: AppTypography.displayXL.copyWith(
                              color: AppColors.black,
                              fontSize: 56,
                              height: 1,
                            ),
                          ),
                          Text(
                            'СТРОЙ',
                            style: AppTypography.displayXL.copyWith(
                              color: AppColors.black,
                              fontSize: 56,
                              height: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  if (branding.tagline.isNotEmpty)
                    FadeTransition(
                      opacity: tagline,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xl,
                        ),
                        child: Text(
                          branding.tagline,
                          textAlign: TextAlign.center,
                          style: AppTypography.bodyMD.copyWith(
                            color: AppColors.black,
                          ),
                        ),
                      ),
                    ),
                  const Spacer(),
                  FadeTransition(
                    opacity: tagline,
                    child: Container(
                      width: 40,
                      height: 40,
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: AppColors.black,
                        shape: BoxShape.circle,
                      ),
                      child: const CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor: AlwaysStoppedAnimation(AppColors.yellow),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl2),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SplashDotsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = AppColors.black;
    const inset = 28.0;
    const r = 5.0;
    canvas
      ..drawCircle(const Offset(inset, inset), r, paint)
      ..drawCircle(Offset(size.width - inset, inset), r, paint)
      ..drawCircle(Offset(inset, size.height - inset), r, paint)
      ..drawCircle(
        Offset(size.width - inset, size.height - inset),
        r,
        paint,
      );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
