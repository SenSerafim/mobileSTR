import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:shimmer/shimmer.dart';

import 'package:str_mobile/core/storage/prefs.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/features/home/data/providers.dart';
import 'package:str_mobile/features/home/domain/entities/home_banner.dart';
import 'package:str_mobile/features/home/presentation/widgets/home_banner_card.dart';

const double _kCarouselHeight = kHomeBannerHeight + 44; // banner + indicators

class HomeBannerCarousel extends ConsumerStatefulWidget {
  const HomeBannerCarousel({super.key});

  @override
  ConsumerState<HomeBannerCarousel> createState() => _HomeBannerCarouselState();
}

class _HomeBannerCarouselState extends ConsumerState<HomeBannerCarousel>
    with SingleTickerProviderStateMixin {
  // Fraction <1 leaves a visible "peek" of the next slide on the right
  // edge — the universal carousel affordance that says "swipe me".
  // 0.88 reads stronger than the previous 0.90 without sacrificing the
  // visible centre card area.
  static const double _viewportFraction = 0.88;
  static const Duration _autoScrollInterval = Duration(seconds: 5);
  static const Duration _resumeDelay = Duration(seconds: 8);

  late final PageController _pageController =
      PageController(viewportFraction: _viewportFraction, initialPage: 0);

  /// Drives the active-indicator fill bar from 0→1 over [_autoScrollInterval];
  /// pauses on touch and resets each time the active slide changes.
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: _autoScrollInterval,
  );

  Timer? _autoTimer;
  Timer? _resumeTimer;
  int _current = 0;
  int _total = 1;

  @override
  void initState() {
    super.initState();
    _pageController.addListener(_handlePageScroll);
    _startAutoScroll();
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _resumeTimer?.cancel();
    _progress.dispose();
    _pageController
      ..removeListener(_handlePageScroll)
      ..dispose();
    super.dispose();
  }

  void _handlePageScroll() {
    final page = _pageController.page;
    if (page == null) return;
    final idx = page.round();
    if (idx != _current) {
      setState(() => _current = idx);
      // Active indicator follows the slide — restart its fill animation
      // so the user sees a fresh "time-until-next-slide" countdown.
      if (_autoTimer?.isActive ?? false) {
        _progress.forward(from: 0);
      } else {
        _progress.value = 0;
      }
    }
  }

  void _startAutoScroll() {
    _autoTimer?.cancel();
    _progress.forward(from: 0);
    _autoTimer = Timer.periodic(_autoScrollInterval, (_) {
      if (!mounted || !_pageController.hasClients || _total < 2) return;
      final next = (_current + 1) % _total;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _pauseAutoScroll() {
    _autoTimer?.cancel();
    _resumeTimer?.cancel();
    _progress.stop();
    _resumeTimer = Timer(_resumeDelay, () {
      if (mounted) _startAutoScroll();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Reset to slide 0 whenever the user picks a different city — the
    // franchise's first banner is the most context-relevant slide.
    ref.listen<String?>(selectedCityIdProvider, (prev, next) {
      if (prev == next) return;
      if (!_pageController.hasClients) return;
      _pageController.jumpToPage(0);
    });

    final bannersAsync = ref.watch(bannersProvider);
    final banners = bannersAsync.maybeWhen<List<HomeBanner>>(
      data: (list) => list,
      orElse: () => const [],
    );
    // While the first fetch is in flight (no cached data yet), show a
    // single shimmer slide after the signature so the user sees that
    // more banners are on their way. Once data arrives the placeholder
    // is replaced with real cards (or removed entirely if the list is
    // empty).
    final isLoadingFirstFetch = bannersAsync.isLoading && banners.isEmpty;
    const signatureCount = 1;
    final adminCount = banners.length;
    final placeholderCount = isLoadingFirstFetch ? 1 : 0;
    final total = signatureCount + adminCount + placeholderCount;
    if (total != _total) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        // If the new banner list is shorter than the page we were on,
        // snap back into range before rebuilding the indicators.
        if (_current >= total && _pageController.hasClients) {
          _pageController.jumpToPage(0);
          _current = 0;
        }
        setState(() => _total = total);
      });
    }

    return SizedBox(
      height: _kCarouselHeight,
      child: Listener(
        onPointerDown: (_) => _pauseAutoScroll(),
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: total,
                padEnds: true,
                itemBuilder: (_, i) {
                  Widget child;
                  if (i == 0) {
                    child = const SignatureMasterBannerCard();
                  } else if (i - signatureCount < adminCount) {
                    child = AdminBannerCard(
                      banner: banners[i - signatureCount],
                    );
                  } else {
                    child = const _BannerSkeletonCard();
                  }
                  return _CarouselSlide(
                    pageController: _pageController,
                    index: i,
                    child: child,
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Semantics(
              label: 'Слайд ${_current + 1} из $total',
              child: _Indicators(
                total: total,
                current: _current,
                progress: _progress,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Adds a subtle scale + opacity fall-off to inactive slides so the peek on
/// either side reads as "there's more" without competing visually.
class _CarouselSlide extends StatelessWidget {
  const _CarouselSlide({
    required this.pageController,
    required this.index,
    required this.child,
  });

  final PageController pageController;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pageController,
      builder: (_, __) {
        double delta = 0;
        if (pageController.position.hasContentDimensions) {
          delta = (pageController.page ?? pageController.initialPage.toDouble()) -
              index;
        }
        final distance = delta.abs().clamp(0.0, 1.0);
        final scale = 1 - (distance * 0.06);
        final opacity = 1 - (distance * 0.2);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Transform.scale(
            scale: scale,
            child: Opacity(opacity: opacity, child: child),
          ),
        );
      },
    );
  }
}

/// Shimmer-only placeholder used while the first banners fetch is in
/// flight. Mimics the rough proportions of an admin banner so the layout
/// doesn't jump when real cards land.
class _BannerSkeletonCard extends StatelessWidget {
  const _BannerSkeletonCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: kHomeBannerHeight,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.xl),
        color: AppColors.cloud,
      ),
      child: Shimmer.fromColors(
        baseColor: AppColors.cloud,
        highlightColor: AppColors.pageBg,
        period: const Duration(milliseconds: 1400),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 76,
                height: 22,
                decoration: BoxDecoration(
                  color: AppColors.mist,
                  borderRadius: AppRadii.borderFull,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 220,
                    height: 22,
                    decoration: BoxDecoration(
                      color: AppColors.mist,
                      borderRadius: AppRadii.borderSm,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: 160,
                    height: 14,
                    decoration: BoxDecoration(
                      color: AppColors.mist,
                      borderRadius: AppRadii.borderSm,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    width: 130,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.mist,
                      borderRadius: AppRadii.borderFull,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Indicators extends StatelessWidget {
  const _Indicators({
    required this.total,
    required this.current,
    required this.progress,
  });

  final int total;
  final int current;
  final Animation<double> progress;

  static const double _activeWidth = 28;
  static const double _dotWidth = 6;
  static const double _height = 6;

  @override
  Widget build(BuildContext context) {
    if (total <= 1) return const SizedBox.shrink();
    final trackColor = AppColors.black.withValues(alpha: 0.18);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (int i = 0; i < total; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            height: _height,
            width: i == current ? _activeWidth : _dotWidth,
            decoration: BoxDecoration(
              color: trackColor,
              borderRadius: BorderRadius.circular(_height / 2),
            ),
            // Active pill shows a foreground bar that fills over
            // ~5 seconds — matches the auto-scroll cadence so users
            // intuit "next slide is coming".
            child: i == current
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(_height / 2),
                    child: AnimatedBuilder(
                      animation: progress,
                      builder: (_, __) => Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: progress.value.clamp(0.0, 1.0),
                          heightFactor: 1,
                          child: const ColoredBox(color: AppColors.black),
                        ),
                      ),
                    ),
                  )
                : null,
          ),
      ],
    );
  }
}
