import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/config/app_config.dart';
import 'package:str_mobile/core/config/app_constants.dart';
import 'package:str_mobile/core/error/failure_mapper.dart';
import 'package:str_mobile/core/error/failure_messages.dart';
import 'package:str_mobile/core/format/formatters.dart';
import 'package:str_mobile/core/motion/ds_motion.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/features/catalog/data/providers.dart';
import 'package:str_mobile/features/catalog/data/search_providers.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_offer.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_suggest.dart';
import 'package:str_mobile/features/catalog/presentation/utils/plural.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/catalog_top_bar.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/helper_cta.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/master_card_compact.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/section_head.dart';
import 'package:str_mobile/shared/widgets/app_empty_state.dart';
import 'package:str_mobile/shared/widgets/app_error_view.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Search page: focused search bar, tabs, product/master/service result rows,
/// popular searches placeholder. Currently searches products only via
/// `/catalog/search` (masters/services tabs are placeholders).
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  Timer? _debounce;
  List<CatalogOffer> _results = const [];
  bool _loading = false;
  String? _error;
  String _lastQuery = '';
  int _tab = 0; // 0 = Всё, 1 = Товары, 2 = Мастера, 3 = Услуги

  static const List<String> _popularTerms = [
    'Смеситель',
    'Розетка',
    'Электрик',
    'Лестница',
    'Цемент М500',
    'Обои',
    'Перфоратор',
    'Плитка',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    setState(() {});
    if (value.trim().length < 2) {
      setState(() {
        _results = const [];
        _error = null;
        _lastQuery = '';
      });
      return;
    }
    _debounce = Timer(AppConstants.searchDebounce, () => _run(value.trim()));
  }

  void _pickPopular(String term) {
    _controller.text = term;
    _controller.selection = TextSelection.fromPosition(
      TextPosition(offset: term.length),
    );
    _onQueryChanged(term);
    _focusNode.requestFocus();
  }

  Future<void> _run(String query) async {
    setState(() {
      _loading = true;
      _error = null;
      _lastQuery = query;
    });
    try {
      final config = ref.read(appConfigProvider);
      final result = await ref
          .read(catalogRemoteDatasourceProvider)
          .search(q: query, page: 1, limit: config.defaultPageSize);
      if (!mounted) return;
      setState(() {
        _results = result.data;
        _loading = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _error = failureMessage(mapException(e));
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasText = _controller.text.trim().isNotEmpty;
    final hasQuery = _controller.text.trim().length >= 2;
    // Live suggestions are shown while we wait for the full search debounce —
    // they're cheap on the backend (Redis-cached, indexed prefix match).
    final pendingQuery = _controller.text.trim();
    final showSuggest =
        hasQuery && pendingQuery != _lastQuery && !_loading && _error == null;

    return AppScaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _SearchTopBar(
              controller: _controller,
              focusNode: _focusNode,
              onChanged: _onQueryChanged,
              onClear: hasText
                  ? () {
                      _controller.clear();
                      _onQueryChanged('');
                    }
                  : null,
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.goNamed(AppRoutes.catalogName),
            ),
            if (hasQuery && _lastQuery == pendingQuery)
              _SearchFilterRow(
                activeTab: _tab,
                productCount: _results.length,
                masterCount:
                    ref.watch(searchMastersProvider(_lastQuery)).valueOrNull?.length ?? 0,
                onTap: (i) => setState(() => _tab = i),
              ),
            Expanded(
              child: _loading
                  ? const DsSkeletonList()
                  : _error != null
                      ? AppErrorView(
                          message: _error!,
                          onRetry: () => _run(_lastQuery),
                        )
                      : showSuggest
                          ? _SuggestPanel(
                              query: pendingQuery,
                              onPickProduct: (offerId) =>
                                  context.push(AppRoutes.offerDetail(offerId)),
                              onPickCategory: (slug) => context
                                  .push(AppRoutes.catalogCategory(slug)),
                              onApply: (term) => _pickPopular(term),
                            )
                          : !hasQuery
                              ? _buildPopular()
                              : _buildResults(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPopular() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: CatalogSectionHead(title: 'Популярные запросы'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final term in _popularTerms)
                  _PopularChip(
                    label: term,
                    onTap: () => _pickPopular(term),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: CatalogSectionHead(title: 'Подсказка'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: HelperCta(
              title: 'Введите от двух букв',
              subtitle:
                  'Поиск по товарам, артикулам и мастерам. Доктор Строй выдаст лучшие совпадения.',
              onTap: () => _focusNode.requestFocus(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResults() {
    final mastersAsync = ref.watch(searchMastersProvider(_lastQuery));
    final masters = mastersAsync.valueOrNull ?? const [];
    final showProducts = _tab == 0 || _tab == 1;
    final showMasters = _tab == 0 || _tab == 2;
    final productsEmpty = _results.isEmpty;
    final mastersEmpty = masters.isEmpty;

    if (_tab == 3) {
      return const AppEmptyState(
        title: 'Услуги пока недоступны',
        message:
            'Выберите вкладку «Мастера» — сейчас мы ищем только специалистов, а не типовые услуги.',
      );
    }

    if (showProducts && !showMasters && productsEmpty) {
      return AppEmptyState(
        title: 'Товаров не нашли',
        message:
            'По запросу «${_controller.text.trim()}» в каталоге ничего нет.',
      );
    }
    if (showMasters && !showProducts && mastersEmpty) {
      return AppEmptyState(
        title: 'Мастера не найдены',
        message:
            'По запросу «${_controller.text.trim()}» нет свободных специалистов.',
      );
    }
    if (showProducts && showMasters && productsEmpty && mastersEmpty) {
      return AppEmptyState(
        title: 'Ничего не найдено',
        message:
            'По запросу «${_controller.text.trim()}» ничего нет. Попробуйте переформулировать.',
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      physics: const BouncingScrollPhysics(),
      children: [
        if (showProducts && !productsEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: CatalogSectionHead(
              title: 'Товары',
              count: _results.length.toString(),
            ),
          ),
          for (var i = 0; i < _results.length; i++)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: DsMotion.fadeUp(
                delay: DsMotion.stagger(i, ms: 40),
                child: _SearchRow(
                  offer: _results[i],
                  query: _lastQuery,
                  onTap: () =>
                      context.push(AppRoutes.offerDetail(_results[i].id)),
                ),
              ),
            ),
        ],
        if (showMasters && !mastersEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: CatalogSectionHead(
              title: 'Мастера',
              count: masters.length.toString(),
            ),
          ),
          SizedBox(
            height: 160,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              itemCount: masters.length,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
              itemBuilder: (_, i) => DsMotion.fadeUp(
                delay: DsMotion.stagger(i, ms: 40),
                child: MasterCardCompact(
                  master: masters[i],
                  onTap: () => context.pushNamed(
                    AppRoutes.masterDetailName,
                    pathParameters: {'id': masters[i].id},
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SearchTopBar extends StatelessWidget {
  const _SearchTopBar({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onBack,
    this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onBack;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          CatalogIconBtn(icon: Icons.chevron_left_rounded, onTap: onBack),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.cloud,
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: AppColors.darkGrey,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      onChanged: onChanged,
                      cursorColor: AppColors.black,
                      style: AppTypography.bodyMD.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        isCollapsed: true,
                        border: InputBorder.none,
                        hintText: 'Найти товар или мастера',
                        hintStyle: AppTypography.bodyMD.copyWith(
                          color: AppColors.darkGrey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  if (onClear != null)
                    DsPressable(
                      onTap: onClear,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: const BoxDecoration(
                          color: AppColors.mist,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: AppColors.darkGrey,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchFilterRow extends StatelessWidget {
  const _SearchFilterRow({
    required this.activeTab,
    required this.productCount,
    required this.masterCount,
    required this.onTap,
  });

  final int activeTab;
  final int productCount;
  final int masterCount;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final total = productCount + masterCount;
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        children: [
          _FilterChip(
            label: 'Всё',
            count: total.toString(),
            active: activeTab == 0,
            onTap: () => onTap(0),
          ),
          const SizedBox(width: AppSpacing.xs),
          _FilterChip(
            label: 'Товары',
            count: productCount.toString(),
            active: activeTab == 1,
            onTap: () => onTap(1),
          ),
          const SizedBox(width: AppSpacing.xs),
          _FilterChip(
            label: 'Мастера',
            count: masterCount.toString(),
            active: activeTab == 2,
            onTap: () => onTap(2),
          ),
          const SizedBox(width: AppSpacing.xs),
          _FilterChip(
            label: 'Услуги',
            count: '0',
            active: activeTab == 3,
            onTap: () => onTap(3),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.count,
    required this.active,
    this.onTap,
  });

  final String label;
  final String count;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = active ? AppColors.black : AppColors.cloud;
    final fg = active ? AppColors.yellow : AppColors.black;
    final countBg =
        active ? AppColors.yellow : AppColors.black.withValues(alpha: 0.08);
    const countFg = AppColors.black;
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: AppRadii.borderFull,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppTypography.caption.copyWith(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: countBg,
                borderRadius: AppRadii.borderFull,
              ),
              child: Text(
                count,
                style: AppTypography.caption.copyWith(
                  color: countFg,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PopularChip extends StatelessWidget {
  const _PopularChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.cloud,
          borderRadius: AppRadii.borderFull,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.history_rounded,
              size: 14,
              color: AppColors.darkGrey,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: AppTypography.caption.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({
    required this.offer,
    required this.query,
    required this.onTap,
  });

  final CatalogOffer offer;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final stockOk = offer.inStock;
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(color: AppColors.mist),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment(-0.7, -1),
                  end: Alignment(0.7, 1),
                  colors: [Color(0xFFBCD5EA), Color(0xFFE7EEF5)],
                ),
                borderRadius: BorderRadius.circular(AppRadii.sm),
              ),
              padding: const EdgeInsets.all(8),
              child: offer.images.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: offer.images.first,
                      fit: BoxFit.contain,
                      placeholder: (_, __) => const SizedBox.shrink(),
                      errorWidget: (_, __, ___) => const Icon(
                        Icons.image_outlined,
                        color: AppColors.darkGrey,
                        size: 22,
                      ),
                    )
                  : const Center(
                      child: Icon(
                        Icons.image_outlined,
                        color: AppColors.darkGrey,
                        size: 22,
                      ),
                    ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _HighlightText(
                    text: offer.name,
                    query: query,
                    style: AppTypography.bodySM.copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Артикул ${offer.sku}',
                    style: AppTypography.caption.copyWith(
                      color: AppColors.darkGrey,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: stockOk
                              ? AppColors.successBg
                              : AppColors.dangerBg,
                          borderRadius: AppRadii.borderFull,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: stockOk
                                    ? AppColors.success
                                    : AppColors.danger,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              stockOk
                                  ? '${offer.stock} ${offer.unit}'
                                  : 'нет',
                              style: AppTypography.caption.copyWith(
                                color: stockOk
                                    ? AppColors.success
                                    : AppColors.danger,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (offer.hasDiscount) ...[
                        const SizedBox(width: 4),
                        CatalogBadge(
                          label:
                              '−${discountPercent(offer.price, offer.priceOld!)}%',
                          bg: AppColors.danger,
                          fg: AppColors.white,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatPrice(offer.price),
                  style: AppTypography.headingSM.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  '/ ${offer.unit}',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.darkGrey,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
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

/// Live suggest panel — shown while the full search is still debounced. Lists
/// up to 3 matching categories and 5 matching products from `/catalog/suggest`.
class _SuggestPanel extends ConsumerWidget {
  const _SuggestPanel({
    required this.query,
    required this.onPickProduct,
    required this.onPickCategory,
    required this.onApply,
  });

  final String query;
  final ValueChanged<String> onPickProduct;
  final ValueChanged<String> onPickCategory;
  final ValueChanged<String> onApply;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(catalogSuggestProvider(query));
    return async.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.lg),
          child: CircularProgressIndicator(color: AppColors.yellow),
        ),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (suggest) {
        if (suggest.isEmpty) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              0,
            ),
            child: _SuggestHint(query: query, onApply: onApply),
          );
        }
        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          children: [
            if (suggest.categories.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: CatalogSectionHead(title: 'Категории'),
              ),
              for (final cat in suggest.categories)
                _SuggestCategoryRow(
                  category: cat,
                  query: query,
                  onTap: () => onPickCategory(cat.slug),
                ),
            ],
            if (suggest.products.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: CatalogSectionHead(title: 'Товары'),
              ),
              for (final p in suggest.products)
                _SuggestProductRow(
                  product: p,
                  query: query,
                  onTap: () => onPickProduct(p.offerId),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _SuggestHint extends StatelessWidget {
  const _SuggestHint({required this.query, required this.onApply});
  final String query;
  final ValueChanged<String> onApply;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: () => onApply(query),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.cloud,
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.search_rounded,
              size: 18,
              color: AppColors.darkGrey,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                'Искать «$query» по всему каталогу',
                style: AppTypography.bodySM.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(
              Icons.arrow_forward_rounded,
              size: 16,
              color: AppColors.black,
            ),
          ],
        ),
      ),
    );
  }
}

class _SuggestCategoryRow extends StatelessWidget {
  const _SuggestCategoryRow({
    required this.category,
    required this.query,
    required this.onTap,
  });

  final SuggestCategory category;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 4,
        ),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(color: AppColors.mist),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.yellow,
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.folder_outlined,
                  size: 18,
                  color: AppColors.black,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _HighlightText(
                  text: category.name,
                  query: query,
                  style: AppTypography.bodySM.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                  maxLines: 1,
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.darkGrey,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuggestProductRow extends StatelessWidget {
  const _SuggestProductRow({
    required this.product,
    required this.query,
    required this.onTap,
  });

  final SuggestProduct product;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 4,
        ),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(color: AppColors.mist),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  color: AppColors.cloud,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.search_rounded,
                  size: 16,
                  color: AppColors.darkGrey,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _HighlightText(
                      text: product.name,
                      query: query,
                      style: AppTypography.bodySM.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 1,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Артикул ${product.sku}',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.darkGrey,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                formatPrice(product.price),
                style: AppTypography.headingSM.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HighlightText extends StatelessWidget {
  const _HighlightText({
    required this.text,
    required this.query,
    required this.style,
    this.maxLines = 2,
  });

  final String text;
  final String query;
  final TextStyle style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    if (query.trim().isEmpty) {
      return Text(
        text,
        style: style,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
      );
    }
    final lower = text.toLowerCase();
    final needle = query.toLowerCase().trim();
    if (needle.isEmpty || !lower.contains(needle)) {
      return Text(
        text,
        style: style,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
      );
    }
    final spans = <TextSpan>[];
    var idx = 0;
    while (idx < text.length) {
      final hit = lower.indexOf(needle, idx);
      if (hit < 0) {
        spans.add(TextSpan(text: text.substring(idx)));
        break;
      }
      if (hit > idx) {
        spans.add(TextSpan(text: text.substring(idx, hit)));
      }
      spans.add(
        TextSpan(
          text: text.substring(hit, hit + needle.length),
          style: style.copyWith(
            backgroundColor: AppColors.yellow,
            color: AppColors.black,
            fontWeight: FontWeight.w900,
          ),
        ),
      );
      idx = hit + needle.length;
    }
    return RichText(
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(style: style, children: spans),
    );
  }
}
