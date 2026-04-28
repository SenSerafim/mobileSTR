import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/storage/prefs.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_shadows.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

// ───────── Onboarding / Geo / Legal / Callback ─────────

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final PageController _controller = PageController();
  int _page = 0;

  static const _slides = <_OnboardingSlide>[
    _OnboardingSlide(
      eyebrow: 'МАСТЕР НА ДОМ',
      title: 'Сантехник, электрик,\nмуж на час.',
      description:
          'Вызывайте проверенных специалистов — приедут, починят и покажут результат до оплаты.',
      photo: BrandPhotos.scenePipeBurst,
      photoAlign: Alignment(-0.1, 0),
      plaqueTilt: -3,
      pills: [
        _OnboardingPill(icon: BrandIcons.pipeSnake, label: 'Оплата после работ'),
        _OnboardingPill(icon: BrandIcons.star, label: 'Проверенные мастера'),
      ],
    ),
    _OnboardingSlide(
      eyebrow: 'КАТАЛОГ И АРЕНДА',
      title: 'Инструмент и материалы\nпод рукой.',
      description:
          'Нужен перфоратор на вечер или плитка к выходным — всё в одном приложении.',
      photo: BrandCategoryCovers.tools,
      photoAlign: Alignment.center,
      plaqueTilt: 2,
      pills: [
        _OnboardingPill(icon: BrandIcons.shop, label: 'Каталог товаров'),
        _OnboardingPill(icon: BrandIcons.drill, label: 'Аренда техники'),
      ],
    ),
    _OnboardingSlide(
      eyebrow: 'ПРОСТО И ЧЕСТНО',
      title: 'Одна стройка —\nодно приложение.',
      description:
          'Заявка, мастер, чек и отзыв — в одном месте. Без звонков по десяти номерам.',
      photo: BrandPhotos.sceneMessyKids,
      photoAlign: Alignment(0, 0.1),
      plaqueTilt: -2,
      pills: [
        _OnboardingPill(icon: BrandIcons.chat, label: 'Все шаги в чате'),
        _OnboardingPill(icon: BrandIcons.document, label: 'Прозрачная цена'),
      ],
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() {
    ref.read(prefsProvider).firstRunDone = true;
    // After onboarding, go straight to login. The city is resolved during
    // registration (auto-detect or full-page picker), not forced up-front.
    context.goNamed(AppRoutes.authLoginName);
  }

  void _next() {
    if (_page >= _slides.length - 1) {
      _finish();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = _slides.length;
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(
          children: [
            // Top: step counter + skip.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm + 2,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Text(
                    '${(_page + 1).toString().padLeft(2, '0')} / '
                    '${total.toString().padLeft(2, '0')}',
                    style: AppTypography.mono.copyWith(
                      color: AppColors.darkGrey,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const Spacer(),
                  DsPressable(
                    onTap: _finish,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm + 2,
                        vertical: AppSpacing.xs,
                      ),
                      child: Text(
                        'Пропустить',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.darkGrey,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Slides.
            Expanded(
              child: PageView.builder(
                controller: _controller,
                onPageChanged: (i) => setState(() => _page = i),
                itemCount: total,
                itemBuilder: (_, i) => _OnboardingSlideView(slide: _slides[i]),
              ),
            ),
            // Dots.
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(0, AppSpacing.md, 0, AppSpacing.md),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < total; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _page ? 28 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color:
                            i == _page ? AppColors.black : AppColors.cloud,
                        borderRadius: BorderRadius.circular(
                          i == _page ? 4 : 8,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Main CTA.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              child: _OnboardingCta(
                label: _page == total - 1 ? 'Начать' : 'Далее',
                onTap: _next,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

@immutable
class _OnboardingPill {
  const _OnboardingPill({required this.icon, required this.label});

  /// SVG asset path (from [BrandIcons]).
  final String icon;
  final String label;
}

@immutable
class _OnboardingSlide {
  const _OnboardingSlide({
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.photo,
    required this.pills,
    this.photoAlign = Alignment.center,
    this.plaqueTilt = -3,
  });
  final String eyebrow;
  final String title;
  final String description;

  /// PNG asset path (from [BrandPhotos]).
  final String photo;

  /// Photo alignment inside the plaque (-1..1 per axis).
  final Alignment photoAlign;

  /// Degrees of rotation applied to the hero plaque (negative = counter-clockwise).
  final double plaqueTilt;
  final List<_OnboardingPill> pills;
}

/// One story view. Layout: hero photo inside a tilted yellow plaque on top,
/// then eyebrow/title/description/pills in the white region below.
class _OnboardingSlideView extends StatelessWidget {
  const _OnboardingSlideView({required this.slide});
  final _OnboardingSlide slide;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Hero plaque.
          Expanded(
            flex: 5,
            child: Center(
              child: _HeroPlaque(
                photo: slide.photo,
                photoAlign: slide.photoAlign,
                tiltDeg: slide.plaqueTilt,
                eyebrow: slide.eyebrow,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          // Text block.
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  slide.title,
                  style: AppTypography.displayLG.copyWith(
                    fontSize: 32,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                    color: AppColors.black,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm + 2),
                Text(
                  slide.description,
                  style: AppTypography.bodyMD.copyWith(
                    fontSize: 15,
                    height: 1.5,
                    color: AppColors.darkGrey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in slide.pills) _OnboardingPillView(pill: p),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroPlaque extends StatelessWidget {
  const _HeroPlaque({
    required this.photo,
    required this.photoAlign,
    required this.tiltDeg,
    required this.eyebrow,
  });
  final String photo;
  final Alignment photoAlign;
  final double tiltDeg;
  final String eyebrow;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: tiltDeg * math.pi / 180,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.yellow,
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(
              color: AppColors.yellow.withValues(alpha: 0.28),
              blurRadius: 40,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        padding: const EdgeInsets.all(10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                photo,
                fit: BoxFit.cover,
                alignment: photoAlign,
                errorBuilder: (_, __, ___) => Container(
                  color: AppColors.yellowDeep.withValues(alpha: 0.3),
                ),
              ),
              // Eyebrow chip, top-left, inside the plaque.
              Positioned(
                top: 14,
                left: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.black,
                    borderRadius: AppRadii.borderFull,
                  ),
                  child: Text(
                    eyebrow,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.yellow,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingPillView extends StatelessWidget {
  const _OnboardingPillView({required this.pill});
  final _OnboardingPill pill;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 2,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: AppColors.cloud,
        borderRadius: AppRadii.borderFull,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SvgPicture.asset(
            pill.icon,
            width: 14,
            height: 14,
            colorFilter: const ColorFilter.mode(
              AppColors.black,
              BlendMode.srcIn,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            pill.label,
            style: AppTypography.caption.copyWith(
              color: AppColors.black,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-width yellow pill CTA with a subtle tilt-press animation, echoing
/// the `button_primary_yellow_tilted.svg` -6° state from the brandbook.
class _OnboardingCta extends StatefulWidget {
  const _OnboardingCta({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  State<_OnboardingCta> createState() => _OnboardingCtaState();
}

class _OnboardingCtaState extends State<_OnboardingCta> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedRotation(
        turns: _pressed ? -0.004 : 0, // ~-1.4°
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: AnimatedScale(
          scale: _pressed ? 0.98 : 1,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          child: Container(
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.yellow,
              borderRadius: AppRadii.borderFull,
              boxShadow: AppShadows.yellowGlow,
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  widget.label,
                  style: AppTypography.buttonLG.copyWith(
                    color: AppColors.black,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                const Icon(
                  Icons.arrow_forward_rounded,
                  color: AppColors.black,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LegalOfferPage extends StatelessWidget {
  const LegalOfferPage({super.key});
  @override
  Widget build(BuildContext context) => const _LegalContentPage(
        title: 'Оферта',
        eyebrow: 'Договор-оферта',
        sections: [
          _LegalSection(
            heading: '1. Общие положения',
            body:
                'Настоящий документ является публичной офертой ООО «Доктор Строй» '
                'и регулирует правила использования сервиса.',
          ),
          _LegalSection(
            heading: '2. Предмет оферты',
            body:
                'Сервис предоставляет платформу для поиска и заказа услуг '
                'строительных мастеров, покупки материалов и аренды инструментов.',
          ),
          _LegalSection(
            heading: '3. Права и обязанности сторон',
            body:
                'Исполнитель обязуется оказать услуги надлежащего качества, '
                'Заказчик — произвести оплату и обеспечить доступ к объекту работ.',
          ),
          _LegalSection(
            heading: '4. Контакты',
            body:
                'По всем вопросам обращайтесь в службу поддержки через раздел '
                '«Настройки» или по номеру горячей линии.',
          ),
        ],
      );
}

class LegalPrivacyPage extends StatelessWidget {
  const LegalPrivacyPage({super.key});
  @override
  Widget build(BuildContext context) => const _LegalContentPage(
        title: 'Политика конфиденциальности',
        eyebrow: 'Конфиденциальность',
        sections: [
          _LegalSection(
            heading: '1. Собираемые данные',
            body:
                'Мы собираем имя, телефон, адрес и сведения о заказах, '
                'необходимые для выполнения наших обязательств.',
          ),
          _LegalSection(
            heading: '2. Использование данных',
            body:
                'Данные используются для оказания услуг, связи с пользователем '
                'и улучшения работы сервиса. Мы не передаём их третьим лицам '
                'без вашего согласия.',
          ),
          _LegalSection(
            heading: '3. Защита данных',
            body:
                'Данные хранятся на защищённых серверах и передаются по '
                'шифрованным каналам связи.',
          ),
          _LegalSection(
            heading: '4. Ваши права',
            body:
                'Вы можете запросить копию, изменение или удаление ваших данных '
                'в любое время через службу поддержки.',
          ),
        ],
      );
}

class _LegalSection {
  const _LegalSection({required this.heading, required this.body});
  final String heading;
  final String body;
}

class _LegalContentPage extends StatelessWidget {
  const _LegalContentPage({
    required this.title,
    required this.eyebrow,
    required this.sections,
  });

  final String title;
  final String eyebrow;
  final List<_LegalSection> sections;

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      appBar: DsAppBar(title: title),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.xl2,
        ),
        children: [
          DsHeroDark(
            eyebrow: eyebrow,
            title: title,
            description:
                'Пожалуйста, ознакомьтесь перед использованием сервиса.',
            showLiveDot: false,
            mascot: DsMascotEmotion.neutral,
          ),
          const SizedBox(height: AppSpacing.lg),
          for (final s in sections) ...[
            DsCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.heading,
                    style: AppTypography.headingSM.copyWith(
                      color: AppColors.black,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    s.body,
                    style: AppTypography.bodyMD.copyWith(
                      color: AppColors.darkGrey,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          const SizedBox(height: AppSpacing.xs),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.yellowWash,
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(color: AppColors.yellowSoft),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: AppColors.yellowDeep,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Полная версия документа доступна на сайте компании.',
                    style: AppTypography.bodySM.copyWith(
                      color: AppColors.darkGrey,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
