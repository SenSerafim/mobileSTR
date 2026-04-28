import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/theme/brand_assets.dart';
import 'package:str_mobile/features/home/domain/entities/home_banner.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

const double kHomeBannerHeight = 240;

/// Signature hero — first slide of the home carousel. Always present;
/// the rest of the carousel is filled by remote hero-slides.
///
/// V5 — editorial brand-plaque composition. Earlier versions read as
/// "просто желтый" because the plate had only the mascot on a flat
/// yellow background. This iteration layers in:
///
///   • a deep-yellow halftone-dot pattern behind the headline (adds
///     texture, evokes the brand's "industrial" character);
///   • four corner bolts mirroring `BrandButtonArt.plaqueBrandedYellow`
///     so the slide reads as the canonical Doctor Stroy plaque;
///   • a real photographic master portrait on the right side
///     (`BrandPhotos.masterPortrait`) instead of the cartoon mascot,
///     so the hero feels like a service offer, not a sticker;
///   • a black accent slab behind the photo for visual separation;
///   • a "live" badge with a pulsing red dot to reinforce the
///     "service is on" energy;
///   • the existing BIG black headline + black CTA pill on the left.
class SignatureMasterBannerCard extends StatelessWidget {
  const SignatureMasterBannerCard({super.key});

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: () => context.goNamed(AppRoutes.requestsName),
      child: Container(
        height: kHomeBannerHeight,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.yellow,
          borderRadius: BorderRadius.circular(AppRadii.xl),
          boxShadow: [
            BoxShadow(
              color: AppColors.yellow.withValues(alpha: 0.45),
              blurRadius: 22,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final h = constraints.maxHeight;
            // Right ~44 % holds the photo + accent slab; text column
            // owns the remaining ~56 % minus padding so the CTA pill
            // ("Вызвать мастера →") fits without ellipsis even on
            // narrow carousel slides (viewportFraction 0.88 → ~314 dp
            // wide on a 360 dp device).
            final photoZoneWidth = w * 0.44;
            final textColumnWidth = w - photoZoneWidth - AppSpacing.lg;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                // 1. Halftone dot pattern behind the text — gives the
                //    flat yellow plate a tactile, "printed billboard"
                //    feel.
                const Positioned.fill(
                  child: IgnorePointer(child: _HalftoneOverlay()),
                ),
                // 2. Black accent slab on the right — anchors the
                //    photo, separates it visually from the text and
                //    creates the brand's signature yellow/black contrast.
                Positioned(
                  right: -h * 0.18,
                  top: -h * 0.10,
                  bottom: -h * 0.10,
                  width: photoZoneWidth + h * 0.28,
                  child: IgnorePointer(
                    child: Transform.rotate(
                      angle: -8 * math.pi / 180,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.black,
                          borderRadius: BorderRadius.circular(AppRadii.xl),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.black.withValues(alpha: 0.30),
                              blurRadius: 20,
                              offset: const Offset(-6, 10),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // 3. Master portrait photo, full height, anchored to
                //    the right. Falls back to the mascot if the asset
                //    is missing for any reason.
                Positioned(
                  right: -10,
                  bottom: 0,
                  top: 0,
                  width: photoZoneWidth + 14,
                  child: IgnorePointer(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.lg),
                      child: Image.asset(
                        BrandPhotos.masterPortrait,
                        fit: BoxFit.cover,
                        alignment: Alignment.bottomCenter,
                        errorBuilder: (_, __, ___) => Transform.rotate(
                          angle: 6 * math.pi / 180,
                          child: Image.asset(
                            BrandMascots.happyOnYellow,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // 4. Yellow→transparent fade on the photo's left edge
                //    so the headline never collides with the master's
                //    silhouette. Stretches the yellow plate slightly
                //    farther to the right, which protects the body
                //    copy on narrow slides without hiding the photo.
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          stops: const [0, 0.45, 0.62, 1],
                          colors: [
                            AppColors.yellow,
                            AppColors.yellow.withValues(alpha: 0.92),
                            AppColors.yellow.withValues(alpha: 0),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // 5. Brand-plaque corner bolts — mirrors
                //    `assets/brand/buttons/plaque_branded_yellow.svg`.
                const Positioned.fill(
                  child: IgnorePointer(child: _CornerBolts()),
                ),
                // 6. Top-right "Служба 24/7" live badge — radiates
                //    a slow red pulse so the slide reads as active.
                const Positioned(
                  top: AppSpacing.md,
                  right: AppSpacing.md,
                  child: _LiveServiceBadge(),
                ),
                // 7. Content column — wordmark up top, headline +
                //    sub + CTA at the bottom.
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md + 2,
                    AppSpacing.md,
                    AppSpacing.md + 2,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Wordmark — pulled slightly larger so the slide
                      // reads as the brand's hero plate from across the
                      // screen, not just a yellow rectangle.
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.black,
                          borderRadius: AppRadii.borderFull,
                        ),
                        child: Text(
                          'ДОКТОР СТРОЙ',
                          style: AppTypography.caption.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: AppColors.yellow,
                            letterSpacing: 1.4,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: textColumnWidth,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Починим\nвсё, что\nможно.',
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.displayLG.copyWith(
                                color: AppColors.black,
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                height: 0.96,
                                letterSpacing: -0.7,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Мастер приедет за 30 минут',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodySM.copyWith(
                                color:
                                    AppColors.black.withValues(alpha: 0.78),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm + 2),
                            const _SignatureCta(label: 'Вызвать мастера'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Halftone dot pattern in deep-yellow, ~70 % opacity. Adds visual
/// texture to the otherwise-flat brand plate without competing with
/// the headline. Drawn with a simple [CustomPainter] so we don't
/// ship a 30 KB texture asset for what's effectively a grid of dots.
class _HalftoneOverlay extends StatelessWidget {
  const _HalftoneOverlay();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _HalftonePainter());
  }
}

class _HalftonePainter extends CustomPainter {
  static const _step = 14.0;
  static const _radius = 1.4;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = AppColors.yellowDeep.withValues(alpha: 0.35);
    for (var y = _step; y < size.height; y += _step) {
      for (var x = _step; x < size.width; x += _step) {
        // Constrain dots to the left ~55 % of the slide; the right
        // half holds the photo, where dots would just clutter.
        if (x > size.width * 0.55) continue;
        canvas.drawCircle(Offset(x, y), _radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Four small black bolts — one per corner — mirroring the brand's
/// signature plaque art (`plaque_branded_yellow.svg`). Adds the
/// "this is the official Doctor Stroy plate" cue.
class _CornerBolts extends StatelessWidget {
  const _CornerBolts();

  @override
  Widget build(BuildContext context) {
    const inset = 12.0;
    Widget bolt() => Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: AppColors.black.withValues(alpha: 0.18),
            shape: BoxShape.circle,
          ),
        );
    return Stack(
      children: [
        Positioned(top: inset, left: inset, child: bolt()),
        Positioned(top: inset, right: inset, child: bolt()),
        Positioned(bottom: inset, left: inset, child: bolt()),
        Positioned(bottom: inset, right: inset, child: bolt()),
      ],
    );
  }
}

/// Top-right live status pill — pulsing red dot + "СЛУЖБА 24/7"
/// label. Sits on a black plate so it pops on the yellow background.
class _LiveServiceBadge extends StatefulWidget {
  const _LiveServiceBadge();

  @override
  State<_LiveServiceBadge> createState() => _LiveServiceBadgeState();
}

class _LiveServiceBadgeState extends State<_LiveServiceBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.black,
        borderRadius: AppRadii.borderFull,
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _pulse,
            builder: (_, __) {
              final t = _pulse.value;
              return Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: const Color(0xFFFF4D4F),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF4D4F)
                          .withValues(alpha: 0.5 + 0.4 * t),
                      blurRadius: 4 + 6 * t,
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(width: 5),
          Text(
            '24/7',
            style: AppTypography.caption.copyWith(
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
              color: AppColors.yellow,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}

/// Black pill CTA with shadow. Tap is handled by the parent
/// `DsPressable` — this is purely visual.
class _SignatureCta extends StatelessWidget {
  const _SignatureCta({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.black,
        borderRadius: AppRadii.borderFull,
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.32),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.headingSM.copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                color: AppColors.yellow,
                letterSpacing: -0.2,
              ),
            ),
          ),
          const SizedBox(width: 6),
          const Icon(
            Icons.arrow_forward_rounded,
            size: 14,
            color: AppColors.yellow,
          ),
        ],
      ),
    );
  }
}

/// Remote admin- or franchise-authored banner.
///
/// Honours the backend's `theme` field (yellow / black / photo):
///   * **photo** — full-bleed image with a bottom-up scrim. Default look
///     when the admin uploads a hero photo. Falls back to **black** if
///     [HomeBanner.imageUrl] is empty or fails to load.
///   * **yellow** — brand-yellow plate, black ink. Picture (if any) sits
///     bottom-right at 50% width with a soft fade. Best for promo copy
///     where text dominates.
///   * **black** — graphite plate, white ink. Same right-side image
///     placement as `yellow`. Used for premium / new-arrival messages.
///
/// Optional `kind` tag (sale / new / hit) and `accentPrice` are rendered
/// when present; long titles soft-wrap to two lines, subtitles to one.
class AdminBannerCard extends StatelessWidget {
  const AdminBannerCard({required this.banner, super.key});

  final HomeBanner banner;

  void _handleTap(BuildContext context) {
    final link = banner.linkUrl;
    if (link != null && link.isNotEmpty && link.startsWith('/')) {
      context.go(link);
      return;
    }
    context.goNamed(AppRoutes.catalogName);
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = banner.imageUrl.isNotEmpty;
    // Honour the admin's theme; if `photo` was picked but no image was
    // uploaded, degrade gracefully to a solid plate so the slide doesn't
    // render as a black void.
    final theme = (banner.theme == HomeBannerTheme.photo && !hasImage)
        ? HomeBannerTheme.black
        : banner.theme;

    final trimmedTitle = banner.title?.trim() ?? '';
    final title = trimmedTitle.isNotEmpty ? trimmedTitle : 'Выгодное предложение';
    final subtitle = banner.subtitle?.trim();
    final trimmedCta = banner.ctaLabel?.trim() ?? '';
    final cta = trimmedCta.isNotEmpty ? trimmedCta : 'Смотреть';
    final kindTag = _kindLabel(banner.kind);

    return DsPressable(
      onTap: () => _handleTap(context),
      child: Semantics(
        button: true,
        label: '$title. $cta',
        child: Container(
          height: kHomeBannerHeight,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.xl),
            color: _bgColor(theme),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.16),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (theme == HomeBannerTheme.photo)
                _PhotoLayer(imageUrl: banner.imageUrl)
              else if (hasImage)
                _SidePhotoLayer(imageUrl: banner.imageUrl, theme: theme),
              _ContentLayer(
                theme: theme,
                title: title,
                subtitle: subtitle,
                cta: cta,
                kindTag: kindTag,
                accentPrice: banner.accentPrice,
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Color _bgColor(HomeBannerTheme t) {
    switch (t) {
      case HomeBannerTheme.yellow:
        return AppColors.yellow;
      case HomeBannerTheme.black:
        return AppColors.graphite;
      case HomeBannerTheme.photo:
        return AppColors.graphite;
    }
  }

  static String? _kindLabel(String? kind) {
    switch (kind) {
      case 'sale':
        return 'АКЦИЯ';
      case 'new':
        return 'НОВОЕ';
      case 'hit':
        return 'ХИТ';
      default:
        return null;
    }
  }
}

class _PhotoLayer extends StatelessWidget {
  const _PhotoLayer({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        CachedNetworkImage(
          imageUrl: imageUrl,
          fit: BoxFit.cover,
          fadeInDuration: const Duration(milliseconds: 180),
          placeholder: (_, __) => const ColoredBox(color: AppColors.graphite),
          errorWidget: (_, __, ___) =>
              const ColoredBox(color: AppColors.graphite),
        ),
        // Bottom-up scrim — keeps the headline + CTA legible regardless
        // of how busy the underlying photo is.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0, 0.45, 1],
              colors: [
                Colors.black.withValues(alpha: 0.05),
                Colors.black.withValues(alpha: 0.45),
                Colors.black.withValues(alpha: 0.78),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SidePhotoLayer extends StatelessWidget {
  const _SidePhotoLayer({required this.imageUrl, required this.theme});

  final String imageUrl;
  final HomeBannerTheme theme;

  @override
  Widget build(BuildContext context) {
    final fadeColor = theme == HomeBannerTheme.yellow
        ? AppColors.yellow
        : AppColors.graphite;
    return Align(
      alignment: Alignment.centerRight,
      child: FractionallySizedBox(
        widthFactor: 0.5,
        heightFactor: 1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CachedNetworkImage(
              imageUrl: imageUrl,
              fit: BoxFit.cover,
              alignment: Alignment.centerRight,
              placeholder: (_, __) => const SizedBox.shrink(),
              errorWidget: (_, __, ___) => const SizedBox.shrink(),
            ),
            // Soft fade from the plate colour into the picture so the
            // headline column reads cleanly.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  stops: const [0, 0.45, 1],
                  colors: [
                    fadeColor,
                    fadeColor.withValues(alpha: 0.05),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContentLayer extends StatelessWidget {
  const _ContentLayer({
    required this.theme,
    required this.title,
    required this.subtitle,
    required this.cta,
    required this.kindTag,
    required this.accentPrice,
  });

  final HomeBannerTheme theme;
  final String title;
  final String? subtitle;
  final String cta;
  final String? kindTag;
  final String? accentPrice;

  @override
  Widget build(BuildContext context) {
    final inkColor = theme == HomeBannerTheme.yellow
        ? AppColors.black
        : AppColors.white;
    final mutedInk = inkColor.withValues(alpha: 0.78);
    final ctaBg =
        theme == HomeBannerTheme.yellow ? AppColors.black : AppColors.yellow;
    final ctaFg =
        theme == HomeBannerTheme.yellow ? AppColors.yellow : AppColors.black;
    final tagBg =
        theme == HomeBannerTheme.yellow ? AppColors.black : AppColors.yellow;
    final tagFg =
        theme == HomeBannerTheme.yellow ? AppColors.yellow : AppColors.black;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Cap the text column so it never collides with the side image.
        // photo:  full bleed → text owns the whole padded width.
        // yellow/black with side photo: image owns the right 50% with a
        //   small fade buffer, so cap text at ~46% of the slide.
        final textMaxWidth = theme == HomeBannerTheme.photo
            ? constraints.maxWidth - AppSpacing.lg * 2
            : constraints.maxWidth * 0.46;
        return Padding(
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
              if (kindTag != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: tagBg,
                    borderRadius: AppRadii.borderFull,
                  ),
                  child: Text(
                    kindTag!,
                    style: AppTypography.caption.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: tagFg,
                      letterSpacing: 0.8,
                    ),
                  ),
                )
              else
                const SizedBox.shrink(),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: textMaxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.displayLG.copyWith(
                        color: inkColor,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        height: 1.08,
                        shadows: theme == HomeBannerTheme.photo
                            ? [
                                Shadow(
                                  blurRadius: 16,
                                  offset: const Offset(0, 2),
                                  color:
                                      Colors.black.withValues(alpha: 0.4),
                                ),
                              ]
                            : null,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs2),
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySM.copyWith(
                          color: mutedInk,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: ctaBg,
                              borderRadius: AppRadii.borderFull,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    cta,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.headingSM.copyWith(
                                      fontSize: 13,
                                      color: ctaFg,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 14,
                                  color: ctaFg,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (accentPrice != null && accentPrice!.isNotEmpty) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Flexible(
                            child: Text(
                              accentPrice!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.headingSM.copyWith(
                                color: ctaBg,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
