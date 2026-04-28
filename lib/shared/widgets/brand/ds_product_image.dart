import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import 'package:str_mobile/core/theme/app_colors.dart';

/// Контекст использования. Влияет на отступы вокруг товара, силу тени,
/// плотность пол-эллипса и размер ошибки. Один виджет покрывает все
/// карточки каталога — карточки 2-в-ряд, рельс «похожих», hero на
/// детальной странице и thumbnail-полоску.
enum DsProductImageVariant { grid, rail, hero, thumb }

/// Премиальный рендер фотографии товара поверх брендового градиента.
///
/// Что делает виджет, чего не даёт «голая» `CachedNetworkImage`:
///
/// 1. **Брендовый фон.** Лёгкий вертикальный градиент `#65ACE0 → #ECE4DC`
///    (см. `apps/web/design-system/MASTER.md` и брендбук стр. 23) —
///    «небо + бежевый» партнёр, на котором товар читается одинаково
///    хорошо при любом цвете.
/// 2. **Радиальная подсветка** сверху-по-центру даёт ощущение «студии»,
///    скрывает плохое качество фото и убирает плоскость.
/// 3. **Эллиптическая floor-shadow** под товаром — товар «приземляется»
///    на поверхность, а не висит в пустоте.
/// 4. **Точная декодировка.** Через `LayoutBuilder` мы знаем физический
///    размер контейнера и просим `CachedNetworkImage` декодировать
///    картинку именно под него (`memCacheWidth/memCacheHeight`). Это
///    решает две проблемы сразу: исходник не сидит в памяти в полном
///    разрешении (быстрее листание), а downscale делается один раз
///    в декодере с высоким качеством — а не на каждом кадре через
///    билинейный фильтр GPU.
/// 5. **Shimmer-skeleton** на время загрузки и аккуратный fallback при
///    ошибке (иконка нейтрального серого, без агрессивных красных
///    «not_supported»-знаков).
/// 6. **Безопасные отступы.** В `grid`-варианте картинка получает
///    16/14/16/24 px — товар не упирается в края даже при квадратных
///    фото и не «подплывает» к нижней рамке как раньше.
class DsProductImage extends StatelessWidget {
  const DsProductImage({
    required this.imageUrl,
    this.variant = DsProductImageVariant.grid,
    this.heroTag,
    super.key,
  });

  final String? imageUrl;
  final DsProductImageVariant variant;
  final Object? heroTag;

  EdgeInsets get _padding {
    switch (variant) {
      case DsProductImageVariant.grid:
        return const EdgeInsets.fromLTRB(14, 12, 14, 22);
      case DsProductImageVariant.rail:
        return const EdgeInsets.fromLTRB(10, 8, 10, 18);
      case DsProductImageVariant.hero:
        return const EdgeInsets.fromLTRB(26, 24, 26, 40);
      case DsProductImageVariant.thumb:
        return const EdgeInsets.all(4);
    }
  }

  double get _floorOpacity {
    switch (variant) {
      case DsProductImageVariant.grid:
        return 0.18;
      case DsProductImageVariant.rail:
        return 0.14;
      case DsProductImageVariant.hero:
        return 0.24;
      case DsProductImageVariant.thumb:
        return 0;
    }
  }

  double _fallbackIconSize() {
    switch (variant) {
      case DsProductImageVariant.hero:
        return 56;
      case DsProductImageVariant.grid:
        return 32;
      case DsProductImageVariant.rail:
        return 28;
      case DsProductImageVariant.thumb:
        return 22;
    }
  }

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    return Stack(
      fit: StackFit.expand,
      children: [
        const _BrandBackdrop(),
        if (variant != DsProductImageVariant.thumb) const _StageHighlight(),
        if (_floorOpacity > 0)
          Positioned(
            left: 0,
            right: 0,
            bottom: 6,
            child: _FloorShadow(
              opacity: _floorOpacity,
              tall: variant == DsProductImageVariant.hero,
            ),
          ),
        if (url != null && url.isNotEmpty)
          Padding(
            padding: _padding,
            child: _ProductPhoto(
              url: url,
              heroTag: heroTag,
              fallbackIconSize: _fallbackIconSize(),
            ),
          )
        else
          Center(
            child: Icon(
              Icons.image_outlined,
              size: _fallbackIconSize(),
              color: AppColors.darkGrey.withValues(alpha: 0.45),
            ),
          ),
      ],
    );
  }
}

class _BrandBackdrop extends StatelessWidget {
  const _BrandBackdrop();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFB7D7EE), Color(0xFFF1ECE5)],
        ),
      ),
    );
  }
}

class _StageHighlight extends StatelessWidget {
  const _StageHighlight();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.25),
          radius: 0.95,
          colors: [Color(0x66FFFFFF), Color(0x00FFFFFF)],
          stops: [0.0, 0.8],
        ),
      ),
    );
  }
}

class _FloorShadow extends StatelessWidget {
  const _FloorShadow({required this.opacity, required this.tall});
  final double opacity;
  final bool tall;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FractionallySizedBox(
        widthFactor: 0.55,
        child: Container(
          height: tall ? 14 : 10,
          decoration: BoxDecoration(
            gradient: RadialGradient(
              colors: [
                AppColors.black.withValues(alpha: opacity),
                AppColors.black.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductPhoto extends StatelessWidget {
  const _ProductPhoto({
    required this.url,
    required this.fallbackIconSize,
    this.heroTag,
  });

  final String url;
  final double fallbackIconSize;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Decode the source image straight into the size we will paint at.
        // Without this hint Flutter keeps the full-resolution bitmap around
        // and downscales each frame on the GPU with a low-quality bilinear
        // filter — the visible "blurry" look on small grid tiles. Picking
        // the larger of the two dimensions keeps non-square sources crisp.
        final dpr = MediaQuery.of(context).devicePixelRatio;
        final maxLogical = constraints.biggest.longestSide;
        final cachePx = (maxLogical * dpr).ceil().clamp(64, 1600);

        Widget image = CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          memCacheWidth: cachePx,
          memCacheHeight: cachePx,
          fadeInDuration: const Duration(milliseconds: 160),
          placeholder: (_, __) => Shimmer.fromColors(
            baseColor: AppColors.white.withValues(alpha: 0.35),
            highlightColor: AppColors.white.withValues(alpha: 0.8),
            period: const Duration(milliseconds: 1100),
            child: Container(color: AppColors.white.withValues(alpha: 0.4)),
          ),
          errorWidget: (_, __, ___) => Center(
            child: Icon(
              Icons.image_outlined,
              size: fallbackIconSize,
              color: AppColors.darkGrey.withValues(alpha: 0.45),
            ),
          ),
        );

        if (heroTag != null) {
          image = Hero(tag: heroTag!, child: image);
        }
        return image;
      },
    );
  }
}
