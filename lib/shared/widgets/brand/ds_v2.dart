import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_shadows.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/theme/brand_assets.dart';
import 'package:str_mobile/shared/widgets/brand/ds_mascot.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

// ═══════════════════════════════════════════════════════════════════════
// PULSE DOT — a small yellow/red circle that pulses ("live" indicator).
// ═══════════════════════════════════════════════════════════════════════

class DsLiveDot extends StatefulWidget {
  const DsLiveDot({
    super.key,
    this.color = AppColors.yellow,
    this.size = 8,
  });

  final Color color;
  final double size;

  @override
  State<DsLiveDot> createState() => _DsLiveDotState();
}

class _DsLiveDotState extends State<DsLiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduce) {
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
        ),
      );
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_c.value);
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: 0.3 + 0.5 * t),
                blurRadius: 6 + 6 * t,
                spreadRadius: 1 + t,
              ),
            ],
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// DS HOME TOP BAR — logo + delivery-to city + search + notifications
// ═══════════════════════════════════════════════════════════════════════

class DsHomeTopBar extends StatelessWidget {
  const DsHomeTopBar({
    required this.cityName,
    super.key,
    this.eyebrow = 'Доставка в',
    this.onLogoTap,
    this.onCityTap,
    this.onSearchTap,
    this.onNotificationsTap,
    this.hasUnread = false,
  });

  final String cityName;
  final String eyebrow;
  final VoidCallback? onLogoTap;
  final VoidCallback? onCityTap;
  final VoidCallback? onSearchTap;
  final VoidCallback? onNotificationsTap;
  final bool hasUnread;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          DsPressable(
            onTap: onLogoTap,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.yellow,
                borderRadius: BorderRadius.circular(AppRadii.sm),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x5AEDE939),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(4),
              child: Image.asset(
                BrandLogos.appIconYellow,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.medical_services_rounded,
                  size: 22,
                  color: AppColors.black,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: DsPressable(
              onTap: onCityTap,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.place_rounded,
                        size: 11,
                        color: AppColors.darkGrey,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        eyebrow.toUpperCase(),
                        style: AppTypography.caption.copyWith(
                          color: AppColors.darkGrey,
                          fontSize: 10,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          cityName,
                          style: AppTypography.headingSM.copyWith(
                            fontSize: 14,
                            color: AppColors.black,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 3),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 14,
                        color: AppColors.black,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          _TopIconButton(
            icon: Icons.search_rounded,
            onTap: onSearchTap,
          ),
          const SizedBox(width: AppSpacing.xs2),
          _TopIconButton(
            icon: Icons.notifications_none_rounded,
            onTap: onNotificationsTap,
            hasDot: hasUnread,
          ),
        ],
      ),
    );
  }
}

class _TopIconButton extends StatelessWidget {
  const _TopIconButton({
    required this.icon,
    this.onTap,
    this.hasDot = false,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final bool hasDot;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.cloud,
              borderRadius: BorderRadius.circular(AppRadii.sm),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 20, color: AppColors.black),
          ),
          if (hasDot)
            const Positioned(
              top: 6,
              right: 6,
              child: _NotifPulse(),
            ),
        ],
      ),
    );
  }
}

class _NotifPulse extends StatelessWidget {
  const _NotifPulse();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: AppColors.danger,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.white, width: 2),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// DS HERO DARK — signature dark gradient hero with yellow glow + mascot.
// ═══════════════════════════════════════════════════════════════════════

class DsHeroDark extends StatelessWidget {
  const DsHeroDark({
    required this.title,
    super.key,
    this.eyebrow,
    this.description,
    this.ctaLabel,
    this.onCtaTap,
    this.mascot = DsMascotEmotion.happy,
    this.showMascot = true,
    this.showLiveDot = true,
  });

  final String title;
  final String? eyebrow;
  final String? description;
  final String? ctaLabel;
  final VoidCallback? onCtaTap;
  final DsMascotEmotion mascot;
  final bool showMascot;
  final bool showLiveDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.xl),
        gradient: const LinearGradient(
          begin: Alignment(-0.9, -0.9),
          end: Alignment(0.9, 0.9),
          colors: [Color(0xFF0B0B0C), Color(0xFF1A1A1E)],
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.xl),
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            // Yellow glow blob
            Positioned(
              top: -120,
              right: -80,
              child: IgnorePointer(
                child: Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.yellow.withValues(alpha: 0.28),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.yellow.withValues(alpha: 0.18),
                        blurRadius: 90,
                        spreadRadius: 40,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (showMascot)
              Positioned(
                right: -24,
                bottom: -14,
                child: IgnorePointer(
                  child: Transform.rotate(
                    angle: 6 * math.pi / 180,
                    child: DsMascot(emotion: mascot, size: 130),
                  ),
                ),
              ),
            // Content
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (eyebrow != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.yellow.withValues(alpha: 0.14),
                      borderRadius: AppRadii.borderFull,
                      border: Border.all(
                        color: AppColors.yellow.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (showLiveDot) ...[
                          const DsLiveDot(color: AppColors.yellow, size: 6),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          eyebrow!.toUpperCase(),
                          style: AppTypography.caption.copyWith(
                            color: AppColors.yellow,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w800,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (eyebrow != null) const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: MediaQuery.of(context).size.width * 0.55,
                  child: Text(
                    title,
                    style: AppTypography.displayLG.copyWith(
                      color: AppColors.white,
                      fontSize: 30,
                      height: 1,
                    ),
                  ),
                ),
                if (description != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  SizedBox(
                    width: MediaQuery.of(context).size.width * 0.55,
                    child: Text(
                      description!,
                      style: AppTypography.bodySM.copyWith(
                        color: AppColors.white.withValues(alpha: 0.7),
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
                if (ctaLabel != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  DsPressable(
                    onTap: onCtaTap,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.sm + 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.yellow,
                        borderRadius: AppRadii.borderFull,
                        boxShadow: AppShadows.yellowGlow,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            ctaLabel!,
                            style: AppTypography.headingSM.copyWith(
                              color: AppColors.black,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 18,
                            color: AppColors.black,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// DS STAT TRIAD — 3 equal cells with value + label, 1px separators.
// ═══════════════════════════════════════════════════════════════════════

class DsStatCell {
  const DsStatCell({
    required this.value,
    required this.label,
    this.valueSuffix,
    this.accentColor,
  });

  final String value;
  final String label;

  /// Small grey suffix next to the value (e.g. " ★" or " мин").
  final String? valueSuffix;
  final Color? accentColor;
}

class DsStatTriad extends StatelessWidget {
  const DsStatTriad({
    required this.cells,
    super.key,
  });

  final List<DsStatCell> cells;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.mist,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      padding: const EdgeInsets.all(1),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.md - 1),
        child: Row(
          children: [
            for (var i = 0; i < cells.length; i++) ...[
              Expanded(
                child: Container(
                  color: AppColors.white,
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.sm,
                    horizontal: AppSpacing.xs,
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            cells[i].value,
                            style: AppTypography.headingSM.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: AppColors.black,
                            ),
                          ),
                          if (cells[i].valueSuffix != null)
                            Text(
                              cells[i].valueSuffix!,
                              style: AppTypography.caption.copyWith(
                                color: cells[i].accentColor ??
                                    AppColors.darkGrey,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        cells[i].label.toUpperCase(),
                        style: AppTypography.caption.copyWith(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkGrey,
                          letterSpacing: 0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              if (i != cells.length - 1)
                Container(width: 1, color: AppColors.mist),
            ],
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// DS ACTIVE ORDER CARD — active request / order with 5-step progress.
// ═══════════════════════════════════════════════════════════════════════

class DsActiveOrderCard extends StatelessWidget {
  const DsActiveOrderCard({
    required this.title,
    required this.subtitle,
    required this.eta,
    required this.status,
    super.key,
    this.orderNumber,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final String eta;
  final DsStatus status;
  final String? orderNumber;
  final VoidCallback? onTap;

  static const _stepLabels = ['Принят', 'Найден', 'Прибыл', 'Работа', 'Готово'];

  int get _activeStep {
    switch (status) {
      case DsStatus.accepted:
        return 0;
      case DsStatus.found:
        return 1;
      case DsStatus.soon:
        return 2;
      case DsStatus.working:
        return 3;
      case DsStatus.done:
        return 4;
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _activeStep;
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          boxShadow: AppShadows.sm,
          border: Border.all(color: AppColors.mist),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const DsLiveDot(color: AppColors.danger, size: 6),
                    const SizedBox(width: 6),
                    Text(
                      'В РАБОТЕ · ЗАКАЗ',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.darkGrey,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
                if (orderNumber != null)
                  Text(
                    orderNumber!,
                    style: AppTypography.mono.copyWith(
                      color: AppColors.darkGrey,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTypography.headingMD.copyWith(
                          fontWeight: FontWeight.w900,
                          color: AppColors.black,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppTypography.bodySM.copyWith(
                          color: AppColors.darkGrey,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.black,
                    borderRadius: AppRadii.borderFull,
                  ),
                  child: Text(
                    eta,
                    style: AppTypography.mono.copyWith(
                      color: AppColors.yellow,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                for (var i = 0; i < _stepLabels.length; i++) ...[
                  Expanded(
                    child: Container(
                      height: 5,
                      decoration: BoxDecoration(
                        color: i < active
                            ? AppColors.success
                            : i == active
                                ? AppColors.yellow
                                : AppColors.cloud,
                        borderRadius: BorderRadius.circular(3),
                        boxShadow: i == active
                            ? [
                                BoxShadow(
                                  color:
                                      AppColors.yellow.withValues(alpha: 0.55),
                                  blurRadius: 8,
                                ),
                              ]
                            : null,
                      ),
                    ),
                  ),
                  if (i != _stepLabels.length - 1) const SizedBox(width: 3),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                for (var i = 0; i < _stepLabels.length; i++) ...[
                  Expanded(
                    child: Text(
                      _stepLabels[i],
                      textAlign: TextAlign.center,
                      style: AppTypography.caption.copyWith(
                        color: i == active
                            ? AppColors.black
                            : AppColors.darkGrey,
                        fontWeight:
                            i == active ? FontWeight.w900 : FontWeight.w700,
                        fontSize: 9.5,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// DS SERVICE ICON TILE — small square card with circular yellow icon.
// ═══════════════════════════════════════════════════════════════════════

class DsServiceIconTile extends StatelessWidget {
  const DsServiceIconTile({
    required this.name,
    super.key,
    this.priceFrom,
    this.icon,
    this.svgAsset,
    this.onTap,
  });

  final String name;
  final String? priceFrom;
  final IconData? icon;
  final String? svgAsset;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.md - 2,
          horizontal: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.mist),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.yellow,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.yellow.withValues(alpha: 0.32),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: svgAsset != null
                  ? SvgPicture.asset(
                      svgAsset!,
                      width: 22,
                      height: 22,
                      colorFilter: const ColorFilter.mode(
                        AppColors.black,
                        BlendMode.srcIn,
                      ),
                    )
                  : Icon(icon, size: 22, color: AppColors.black),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              name,
              textAlign: TextAlign.center,
              style: AppTypography.caption.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppColors.black,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (priceFrom != null) ...[
              const SizedBox(height: 2),
              Text(
                priceFrom!,
                style: AppTypography.caption.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkGrey,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// DS CAT TILE V2 — big square tile with corner number + circular icon.
// ═══════════════════════════════════════════════════════════════════════

enum DsCatVariant { coolBlue, dark, warm, yellow }

class DsCatTileV2 extends StatelessWidget {
  const DsCatTileV2({
    required this.number,
    required this.kicker,
    required this.title,
    super.key,
    this.meta,
    this.variant = DsCatVariant.coolBlue,
    this.icon,
    this.svgAsset,
    this.photoAsset,
    this.onTap,
  });

  final String number;
  final String kicker;
  final String title;
  final String? meta;
  final DsCatVariant variant;
  final IconData? icon;
  final String? svgAsset;
  final String? photoAsset;
  final VoidCallback? onTap;

  ({Gradient bg, Color fg, Color iconBg, Color iconFg}) get _colors {
    switch (variant) {
      case DsCatVariant.coolBlue:
        return (
          bg: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFFBCD5EA), Color(0xFFE7EEF5)],
          ),
          fg: AppColors.black,
          iconBg: AppColors.yellow,
          iconFg: AppColors.black,
        );
      case DsCatVariant.dark:
        return (
          bg: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFF17181A), Color(0xFF0B0B0C)],
          ),
          fg: AppColors.white,
          iconBg: AppColors.yellow,
          iconFg: AppColors.black,
        );
      case DsCatVariant.warm:
        return (
          bg: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFFFFE39B), Color(0xFFECE4DC)],
          ),
          fg: AppColors.black,
          iconBg: AppColors.yellow,
          iconFg: AppColors.black,
        );
      case DsCatVariant.yellow:
        return (
          bg: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFFF9F56B), Color(0xFFEDE939)],
          ),
          fg: AppColors.black,
          iconBg: AppColors.black,
          iconFg: AppColors.yellow,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _colors;
    return DsPressable(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            gradient: c.bg,
            borderRadius: BorderRadius.circular(AppRadii.lg),
          ),
          child: Stack(
            children: [
              if (photoAsset != null)
                Positioned(
                  right: -10,
                  bottom: -10,
                  width: 96,
                  height: 96,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: 0.88,
                      child: Image.asset(
                        photoAsset!,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$number · $kicker'.toUpperCase(),
                    style: AppTypography.caption.copyWith(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: c.fg.withValues(alpha: 0.55),
                      letterSpacing: 0.8,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    title,
                    style: AppTypography.headingMD.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      height: 1.05,
                      color: c.fg,
                    ),
                  ),
                  if (meta != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      meta!,
                      style: AppTypography.caption.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: c.fg.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ],
              ),
              Align(
                alignment: Alignment.bottomRight,
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: c.iconBg,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: svgAsset != null
                      ? SvgPicture.asset(
                          svgAsset!,
                          width: 22,
                          height: 22,
                          colorFilter: ColorFilter.mode(
                            c.iconFg,
                            BlendMode.srcIn,
                          ),
                        )
                      : Icon(icon, size: 22, color: c.iconFg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// DS PROMO TILE — horizontal scroll promo card with optional dark/blue variant.
// ═══════════════════════════════════════════════════════════════════════

enum DsPromoVariant { yellow, dark, blue }

class DsPromoTile extends StatelessWidget {
  const DsPromoTile({
    required this.tag,
    required this.title,
    required this.ctaLabel,
    super.key,
    this.variant = DsPromoVariant.yellow,
    this.imageAsset,
    this.onTap,
  });

  final String tag;
  final String title;
  final String ctaLabel;
  final DsPromoVariant variant;
  final String? imageAsset;
  final VoidCallback? onTap;

  ({Color bg, Color fg, Color ctaBg, Color ctaFg, Gradient? gradient}) get _c {
    switch (variant) {
      case DsPromoVariant.yellow:
        return (
          bg: AppColors.yellow,
          fg: AppColors.black,
          ctaBg: AppColors.black,
          ctaFg: AppColors.yellow,
          gradient: null,
        );
      case DsPromoVariant.dark:
        return (
          bg: AppColors.black,
          fg: AppColors.white,
          ctaBg: AppColors.yellow,
          ctaFg: AppColors.black,
          gradient: null,
        );
      case DsPromoVariant.blue:
        return (
          bg: AppColors.blue,
          fg: AppColors.black,
          ctaBg: AppColors.black,
          ctaFg: AppColors.yellow,
          gradient: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFFCADFEF), Color(0xFFECE4DC)],
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return DsPressable(
      onTap: onTap,
      child: Container(
        width: 232,
        height: 112,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        decoration: BoxDecoration(
          color: c.gradient == null ? c.bg : null,
          gradient: c.gradient,
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            if (imageAsset != null)
              Positioned(
                right: -6,
                bottom: -10,
                width: 100,
                height: 100,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: 0.9,
                    child: Image.asset(
                      imageAsset!,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tag.toUpperCase(),
                      style: AppTypography.caption.copyWith(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: c.fg.withValues(alpha: 0.7),
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      width: 130,
                      child: Text(
                        title,
                        style: AppTypography.headingSM.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          height: 1.1,
                          color: c.fg,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: c.ctaBg,
                    borderRadius: AppRadii.borderFull,
                  ),
                  child: Text(
                    ctaLabel,
                    style: AppTypography.caption.copyWith(
                      color: c.ctaFg,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// DS STEP BAR — N equal-width horizontal bars with an active index.
// ═══════════════════════════════════════════════════════════════════════

class DsStepBar extends StatelessWidget {
  const DsStepBar({
    required this.totalSteps,
    required this.currentStep,
    super.key,
    this.height = 5,
  });

  final int totalSteps;
  final int currentStep;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < totalSteps; i++) ...[
          Expanded(
            child: Container(
              height: height,
              decoration: BoxDecoration(
                color: i < currentStep
                    ? AppColors.success
                    : i == currentStep
                        ? AppColors.yellow
                        : AppColors.cloud,
                borderRadius: BorderRadius.circular(3),
                boxShadow: i == currentStep
                    ? [
                        BoxShadow(
                          color: AppColors.yellow.withValues(alpha: 0.5),
                          blurRadius: 8,
                        ),
                      ]
                    : null,
              ),
            ),
          ),
          if (i != totalSteps - 1) const SizedBox(width: 3),
        ],
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// DS OTP ROW — 4/6-digit one-time-password input.
// ═══════════════════════════════════════════════════════════════════════

class DsOtpRow extends StatefulWidget {
  const DsOtpRow({
    super.key,
    this.length = 4,
    this.onChanged,
    this.onCompleted,
    this.autofocus = true,
    this.hasError = false,
  });

  final int length;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onCompleted;
  final bool autofocus;
  final bool hasError;

  @override
  State<DsOtpRow> createState() => _DsOtpRowState();
}

class _DsOtpRowState extends State<DsOtpRow> {
  late final List<TextEditingController> _ctrls;
  late final List<FocusNode> _nodes;

  @override
  void initState() {
    super.initState();
    _ctrls = List.generate(widget.length, (_) => TextEditingController());
    _nodes = List.generate(widget.length, (_) => FocusNode());
  }

  @override
  void dispose() {
    for (final c in _ctrls) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  String get _value => _ctrls.map((c) => c.text).join();

  void _emit() {
    final v = _value;
    widget.onChanged?.call(v);
    if (v.length == widget.length) widget.onCompleted?.call(v);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < widget.length; i++) ...[
          SizedBox(
            width: 58,
            height: 70,
            child: TextField(
              controller: _ctrls[i],
              focusNode: _nodes[i],
              autofocus: widget.autofocus && i == 0,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              maxLength: 1,
              style: AppTypography.displayLG.copyWith(
                fontSize: 32,
                fontWeight: FontWeight.w900,
                color: AppColors.black,
              ),
              cursorColor: AppColors.black,
              decoration: InputDecoration(
                counterText: '',
                filled: true,
                fillColor: _ctrls[i].text.isNotEmpty
                    ? AppColors.yellowWash
                    : AppColors.pageBg,
                contentPadding: EdgeInsets.zero,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  borderSide: BorderSide(
                    color: widget.hasError
                        ? AppColors.danger
                        : _ctrls[i].text.isNotEmpty
                            ? AppColors.black
                            : AppColors.mist,
                    width: 1.5,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  borderSide: BorderSide(
                    color: widget.hasError
                        ? AppColors.danger
                        : AppColors.black,
                    width: 2,
                  ),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  borderSide: const BorderSide(
                    color: AppColors.danger,
                    width: 2,
                  ),
                ),
              ),
              onChanged: (v) {
                if (v.isNotEmpty && i < widget.length - 1) {
                  _nodes[i + 1].requestFocus();
                } else if (v.isEmpty && i > 0) {
                  _nodes[i - 1].requestFocus();
                }
                setState(() {});
                _emit();
              },
            ),
          ),
          if (i != widget.length - 1) const SizedBox(width: AppSpacing.sm),
        ],
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// DS GLASS APP BAR — translucent top-bar with blur.
// ═══════════════════════════════════════════════════════════════════════

class DsGlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  const DsGlassAppBar({
    super.key,
    this.title,
    this.leading,
    this.trailing,
  });

  final String? title;
  final Widget? leading;
  final Widget? trailing;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ColorFilter.mode(
          AppColors.white.withValues(alpha: 0.5),
          BlendMode.srcOver,
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: kToolbarHeight,
            child: NavigationToolbar(
              leading: leading,
              middle: title == null
                  ? null
                  : Text(
                      title!,
                      style: AppTypography.headingSM,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
              trailing: trailing,
              centerMiddle: true,
            ),
          ),
        ),
      ),
    );
  }
}
