import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:str_mobile/core/config/app_config.dart';
import 'package:str_mobile/core/config/app_endpoints.dart';
import 'package:str_mobile/core/motion/ds_motion.dart';
import 'package:str_mobile/core/network/dio_client.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/storage/prefs.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/features/chat/chat_feature.dart';
import 'package:str_mobile/features/geo/geo_feature.dart';
import 'package:str_mobile/features/master_cabinet/master_cabinet_feature.dart';
import 'package:str_mobile/features/masters/presentation/widgets/masters_filters_sheet.dart';
import 'package:str_mobile/shared/domain/pagination.dart';
import 'package:str_mobile/shared/widgets/app_button.dart';
import 'package:str_mobile/shared/widgets/app_empty_state.dart';
import 'package:str_mobile/shared/widgets/app_error_view.dart';
import 'package:str_mobile/shared/widgets/app_input.dart';
import 'package:str_mobile/shared/widgets/app_loading_view.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';
import 'package:str_mobile/shared/widgets/phone_field.dart';

// ═══════════════════════════════════════════════════════════════════
// DOMAIN
// ═══════════════════════════════════════════════════════════════════

@immutable
class MasterSummary {
  const MasterSummary({
    required this.id,
    required this.userId,
    required this.name,
    required this.specializations,
    required this.rating,
    required this.reviewsCount,
    this.photoUrl,
    this.about,
    this.phone,
  });

  factory MasterSummary.fromJson(Map<String, dynamic> json) {
    final specsRaw = json['specializations'];
    // Backend returns master_profile row spread + enriched:
    // `id` = master_profile.id, `userId` = users.id.
    // Fallback to the other if one is missing (older/partial payloads).
    final rawId = (json['id'] ?? json['userId'] ?? '') as String;
    final rawUserId = (json['userId'] ?? json['id'] ?? '') as String;
    return MasterSummary(
      id: rawId,
      userId: rawUserId,
      name: (json['name'] ?? '—') as String,
      specializations:
          specsRaw is List ? specsRaw.whereType<String>().toList() : const [],
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      reviewsCount: (json['reviewsCount'] as num?)?.toInt() ?? 0,
      photoUrl: (json['photoUrl'] ?? json['avatarUrl']) as String?,
      about: json['about'] as String?,
      phone: json['phone'] as String?,
    );
  }

  final String id;
  final String userId;
  final String name;
  final List<String> specializations;
  final double rating;
  final int reviewsCount;
  final String? photoUrl;
  final String? about;
  final String? phone;
}

@immutable
class MasterPortfolioItem {
  const MasterPortfolioItem({
    required this.id,
    this.beforePhoto,
    this.afterPhoto,
    this.description,
  });

  factory MasterPortfolioItem.fromJson(Map<String, dynamic> json) =>
      MasterPortfolioItem(
        id: json['id'] as String,
        beforePhoto: json['beforePhoto'] as String?,
        afterPhoto: json['afterPhoto'] as String?,
        description: json['description'] as String?,
      );

  final String id;
  final String? beforePhoto;
  final String? afterPhoto;
  final String? description;
}

@immutable
class PublicReview {
  const PublicReview({
    required this.id,
    required this.rating,
    required this.createdAt,
    this.text,
    this.author,
    this.masterName,
  });

  factory PublicReview.fromJson(Map<String, dynamic> json) => PublicReview(
        id: json['id'] as String,
        rating: (json['rating'] as num?)?.toDouble() ?? 0,
        createdAt: DateTime.tryParse((json['createdAt'] ?? '') as String) ??
            DateTime.now(),
        text: json['text'] as String?,
        author: json['author'] as String?,
        masterName: json['masterName'] as String?,
      );

  final String id;
  final double rating;
  final DateTime createdAt;
  final String? text;
  final String? author;
  final String? masterName;
}

// ═══════════════════════════════════════════════════════════════════
// DATA LAYER
// ═══════════════════════════════════════════════════════════════════

Pagination<T> _parseFlatPagination<T>(
  Map<String, dynamic> json,
  T Function(Map<String, dynamic>) fromJson,
  int fallbackLimit,
) {
  final list = (json['data'] as List?) ?? const [];
  final items = list.whereType<Map<String, dynamic>>().map(fromJson).toList();
  // Backend returns `{data, meta:{page,limit,total,totalPages}}` (see
  // libs/common/src/dto/pagination.dto.ts). Fall back to flat keys for
  // endpoints that haven't adopted the envelope yet.
  final meta = json['meta'] is Map<String, dynamic>
      ? json['meta'] as Map<String, dynamic>
      : json;
  return Pagination(
    data: items,
    meta: PageMeta(
      page: (meta['page'] as num?)?.toInt() ?? 1,
      limit: (meta['limit'] as num?)?.toInt() ?? fallbackLimit,
      total: (meta['total'] as num?)?.toInt() ?? items.length,
      totalPages: (meta['totalPages'] as num?)?.toInt() ?? 1,
    ),
  );
}

class MastersRemoteDatasource {
  MastersRemoteDatasource(this._dio);
  final Dio _dio;

  Future<Pagination<MasterSummary>> list({
    required int page,
    required int limit,
    String? cityId,
    String? specialization,
  }) async {
    final res = await _dio.get<dynamic>(
      UserEndpoints.masters,
      queryParameters: {
        'page': page,
        'limit': limit,
        if (cityId != null) 'cityId': cityId,
        if (specialization != null) 'specialization': specialization,
      },
    );
    final data = res.data;
    if (data is Map<String, dynamic>) {
      return _parseFlatPagination(data, MasterSummary.fromJson, limit);
    }
    return Pagination(
      data: const [],
      meta: PageMeta(page: 1, limit: limit, total: 0, totalPages: 0),
    );
  }

  Future<MasterSummary?> byId(String id) async {
    final res = await _dio.get<dynamic>(UserEndpoints.masterById(id));
    final data = res.data;
    if (data is Map<String, dynamic>) return MasterSummary.fromJson(data);
    return null;
  }

  Future<List<MasterPortfolioItem>> portfolio(String id) async {
    final res = await _dio.get<dynamic>(UserEndpoints.masterPortfolio(id));
    final data = res.data;
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map(MasterPortfolioItem.fromJson)
          .toList();
    }
    return const [];
  }

  Future<Pagination<PublicReview>> publicReviewsForMaster({
    required String masterId,
    required int page,
    required int limit,
  }) async {
    final res = await _dio.get<dynamic>(
      ReviewEndpoints.publicByMaster(masterId),
      queryParameters: {'page': page, 'limit': limit},
    );
    final data = res.data;
    if (data is Map<String, dynamic>) {
      return _parseFlatPagination(data, PublicReview.fromJson, limit);
    }
    return Pagination(
      data: const [],
      meta: PageMeta(page: 1, limit: limit, total: 0, totalPages: 0),
    );
  }

  Future<void> submitMasterApplication({
    required String fullName,
    required String phone,
    required String city,
    required List<String> specializations,
  }) async {
    await _dio.post<dynamic>(
      UserEndpoints.masterApplication,
      data: {
        'fullName': fullName,
        'phone': phone,
        'city': city,
        'specializations': specializations,
      },
    );
  }
}

final mastersRemoteDatasourceProvider = Provider<MastersRemoteDatasource>(
  (ref) => MastersRemoteDatasource(ref.watch(dioProvider)),
);

final masterByIdProvider =
    FutureProvider.family<MasterSummary?, String>((ref, id) {
  return ref.watch(mastersRemoteDatasourceProvider).byId(id);
});

final masterPortfolioProvider =
    FutureProvider.family<List<MasterPortfolioItem>, String>((ref, id) {
  return ref.watch(mastersRemoteDatasourceProvider).portfolio(id);
});

final masterPublicReviewsProvider =
    FutureProvider.family<Pagination<PublicReview>, String>((ref, masterId) {
  return ref
      .watch(mastersRemoteDatasourceProvider)
      .publicReviewsForMaster(masterId: masterId, page: 1, limit: 20);
});

// ═══════════════════════════════════════════════════════════════════
// MASTERS LIST PAGE
// ═══════════════════════════════════════════════════════════════════

class MastersFeaturePage extends ConsumerStatefulWidget {
  const MastersFeaturePage({super.key});

  @override
  ConsumerState<MastersFeaturePage> createState() => _MastersFeaturePageState();
}

class _MastersFeaturePageState extends ConsumerState<MastersFeaturePage> {
  final _scrollController = ScrollController();
  final List<MasterSummary> _items = [];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;
  MastersFiltersValue _filters = const MastersFiltersValue();

  List<MasterSummary> get _filteredItems {
    if (_filters.minRating <= 0) return _items;
    return _items.where((m) => m.rating >= _filters.minRating).toList();
  }

  Future<void> _openFilters() async {
    final res = await showMastersFiltersSheet(context, initial: _filters);
    if (res == null || !mounted) return;
    final reloadNeeded = res.specialization != _filters.specialization;
    setState(() => _filters = res);
    if (reloadNeeded) await _loadFirst();
  }

  /// Toggle one of the 4 quick service tiles (Электрик / Сантехник / Мастер
  /// на час / Клининг). Tapping an already active tile clears the filter.
  Future<void> _pickServiceTile(String? spec) async {
    if (_filters.specialization == spec) {
      setState(() => _filters = _filters.copyWith(specialization: null));
    } else {
      setState(() => _filters = _filters.copyWith(specialization: spec));
    }
    await _loadFirst();
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 200) {
        _loadMore();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadFirst());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadFirst() async {
    setState(() {
      _items.clear();
      _page = 0;
      _hasMore = true;
      _error = null;
    });
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() => _loading = true);
    try {
      final config = ref.read(appConfigProvider);
      final result = await ref.read(mastersRemoteDatasourceProvider).list(
            page: _page + 1,
            limit: config.defaultPageSize,
            specialization: _filters.specialization,
          );
      if (!mounted) return;
      setState(() {
        _items.addAll(result.data);
        _page = result.meta.page;
        _hasMore = result.meta.hasMore;
        _loading = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
        _hasMore = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // The masters list is held in local state (not Riverpod), so the
    // global `cityChangeInvalidatorProvider` can't reset it for us.
    // Wipe and reload whenever the active city changes — keeps the list
    // in sync with the new `X-City-Id` header without a manual refresh.
    ref.listen<String?>(selectedCityIdProvider, (prev, next) {
      if (prev == next || !mounted) return;
      _loadFirst();
    });

    final becomeMasterAction = DsPressable(
      onTap: () => context.pushNamed(AppRoutes.becomeMasterName),
      child: Container(
        width: 44,
        height: 44,
        decoration: const BoxDecoration(
          color: AppColors.black,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: const Icon(
          Icons.person_add_alt_rounded,
          size: 22,
          color: AppColors.yellow,
        ),
      ),
    );

    final filterAction = DsPressable(
      onTap: _openFilters,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.white,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.mist),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.tune_rounded,
              size: 20,
              color: AppColors.black,
            ),
          ),
          if (_filters.activeCount > 0)
            Positioned(
              top: -2,
              right: -2,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: AppColors.yellow,
                  borderRadius: AppRadii.borderFull,
                  border: Border.all(color: AppColors.white, width: 2),
                ),
                child: Text(
                  '${_filters.activeCount}',
                  style: AppTypography.caption.copyWith(
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    color: AppColors.black,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    final visible = _filteredItems;

    return AppScaffold(
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: DsPageHero(
              title: 'Специалисты',
              subtitle: 'Мастера на час, электрики, сантехники, клининг',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  filterAction,
                  const SizedBox(width: AppSpacing.xs),
                  becomeMasterAction,
                ],
              ),
              showBack: true,
            ),
          ),
          _ServiceTilesRow(
            active: _filters.specialization,
            onTap: _pickServiceTile,
          ),
          Expanded(
            child: _error != null && _items.isEmpty
                ? AppErrorView(
                    message: 'Не удалось загрузить мастеров',
                    onRetry: _loadFirst,
                  )
                : _items.isEmpty && _loading
                    ? const DsSkeletonList()
                    : visible.isEmpty
                        ? AppEmptyState(
                            title: _filters.isEmpty
                                ? 'Нет мастеров'
                                : 'По фильтру ничего не найдено',
                            message: _filters.isEmpty
                                ? 'В выбранном городе пока нет мастеров'
                                : 'Попробуйте изменить фильтр или сбросить его',
                          )
                        : RefreshIndicator(
                            onRefresh: _loadFirst,
                            child: ListView.separated(
                              controller: _scrollController,
                              padding: const EdgeInsets.all(AppSpacing.md),
                              itemCount: visible.length + (_hasMore ? 1 : 0),
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: AppSpacing.sm),
                              itemBuilder: (_, i) {
                                if (i >= visible.length) {
                                  return const Padding(
                                    padding: EdgeInsets.all(AppSpacing.md),
                                    child: AppLoadingView(),
                                  );
                                }
                                return DsMotion.fadeUp(
                                  delay: DsMotion.stagger(i, ms: 40),
                                  child: _MasterCard(master: visible[i]),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

/// Quick service picker shown above the masters list (mirrors the 4 service
/// tiles on the `cat-masters.html` mockup). Tapping a tile toggles the
/// `specialization` filter — backend accepts it via `/users/masters?specialization=`.
/// Labels map to Russian spec names the backend actually uses.
class _ServiceTilesRow extends StatelessWidget {
  const _ServiceTilesRow({required this.active, required this.onTap});

  final String? active;
  final ValueChanged<String?> onTap;

  static const _options =
      <({String label, String spec, IconData icon, Color bg, Color fg})>[
    (
      label: 'Электрик',
      spec: 'Электрик',
      icon: Icons.bolt_rounded,
      bg: Color(0xFFFBCBCD),
      fg: AppColors.black,
    ),
    (
      label: 'Мастер на час',
      spec: 'Разнорабочий',
      icon: Icons.handyman_rounded,
      bg: Color(0xFF17181A),
      fg: AppColors.white,
    ),
    (
      label: 'Сантехник',
      spec: 'Сантехник',
      icon: Icons.water_drop_rounded,
      bg: Color(0xFFBCD5EA),
      fg: AppColors.black,
    ),
    (
      label: 'Отделочник',
      spec: 'Отделочник',
      icon: Icons.format_paint_rounded,
      bg: Color(0xFFFDFAAC),
      fg: AppColors.black,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          for (var i = 0; i < _options.length; i++) ...[
            Expanded(
              child: _ServiceTile(
                label: _options[i].label,
                icon: _options[i].icon,
                bg: _options[i].bg,
                fg: _options[i].fg,
                selected: active == _options[i].spec,
                onTap: () => onTap(_options[i].spec),
              ),
            ),
            if (i != _options.length - 1) const SizedBox(width: AppSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({
    required this.label,
    required this.icon,
    required this.bg,
    required this.fg,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color bg;
  final Color fg;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(
            color: selected ? AppColors.black : Colors.transparent,
            width: 2,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.black.withValues(alpha: 0.12),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: fg, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(
                color: fg,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MasterCard extends StatelessWidget {
  const _MasterCard({required this.master});
  final MasterSummary master;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: () => context.push(AppRoutes.masterDetail(master.id)),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.mist),
        ),
        child: Row(
          children: [
            // Avatar with gradient ring
            Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: SweepGradient(
                  colors: [AppColors.blue, AppColors.yellow, AppColors.blue],
                ),
              ),
              child: Container(
                width: 54,
                height: 54,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.fromBorderSide(
                    BorderSide(color: AppColors.white, width: 2),
                  ),
                ),
                child: ClipOval(
                  child: master.photoUrl != null
                      ? CachedNetworkImage(
                          imageUrl: master.photoUrl!,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) =>
                              Container(color: AppColors.cloud),
                        )
                      : const ColoredBox(
                          color: AppColors.cloud,
                          child: Icon(Icons.person_rounded),
                        ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          master.name,
                          style: AppTypography.headingSM.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Icon(
                        Icons.verified_rounded,
                        size: 16,
                        color: AppColors.success,
                      ),
                    ],
                  ),
                  if (master.specializations.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        master.specializations.join(' · '),
                        style: AppTypography.caption.copyWith(
                          color: AppColors.darkGrey,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.yellowWash,
                          borderRadius: AppRadii.borderFull,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 12,
                              color: AppColors.yellowDeep,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              master.rating.toStringAsFixed(1),
                              style: AppTypography.caption.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: AppColors.black,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        '${master.reviewsCount} отзывов',
                        style: AppTypography.caption.copyWith(
                          fontSize: 11,
                          color: AppColors.darkGrey,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.lightGrey,
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// MASTER DETAIL PAGE
// ═══════════════════════════════════════════════════════════════════

class MasterDetailFeaturePage extends ConsumerWidget {
  const MasterDetailFeaturePage({required this.id, super.key});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(masterByIdProvider(id));
    final portfolioAsync = ref.watch(masterPortfolioProvider(id));

    return AppScaffold(
      backgroundColor: AppColors.pageBg,
      body: async.when(
        loading: () => const AppLoadingView(),
        error: (_, __) => AppErrorView(
          message: 'Не удалось загрузить',
          onRetry: () => ref.invalidate(masterByIdProvider(id)),
        ),
        data: (master) {
          if (master == null) {
            return const AppEmptyState(title: 'Мастер не найден');
          }
          return Stack(
            children: [
              ListView(
                padding: const EdgeInsets.only(bottom: 180),
                children: [
                  _MasterDarkHero(master: master),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: Transform.translate(
                      offset: const Offset(0, -22),
                      child: _MasterStats(master: master),
                    ),
                  ),
                  if (master.specializations.isNotEmpty) ...[
                    const _MasterSectionHeader(title: 'Специализации'),
                    _MasterSpecsRow(specs: master.specializations),
                  ],
                  if (master.about != null && master.about!.isNotEmpty) ...[
                    const _MasterSectionHeader(title: 'О мастере'),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      child: Text(
                        master.about!,
                        style: AppTypography.bodySM.copyWith(
                          color: AppColors.darkGrey,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                  const _MasterSectionHeader(
                    title: 'Портфолио',
                    eyebrow: 'Работы',
                  ),
                  _MasterPortfolio(async: portfolioAsync),
                  const _MasterSectionHeader(
                    title: 'Отзывы',
                    eyebrow: 'Оценки клиентов',
                  ),
                  _MasterReviewsSection(masterId: master.id),
                  const SizedBox(height: AppSpacing.lg),
                ],
              ),
              _MasterTopActions(master: master),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _MasterStickyCta(master: master),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MasterDarkHero extends StatelessWidget {
  const _MasterDarkHero({required this.master});
  final MasterSummary master;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF17181A), Color(0xFF0B0B0C)],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xl2,
            AppSpacing.md,
            AppSpacing.lg + AppSpacing.xs,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 104,
                height: 104,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: SweepGradient(
                          colors: [
                            AppColors.blue,
                            AppColors.yellow,
                            AppColors.blue,
                          ],
                        ),
                      ),
                      child: Container(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.fromBorderSide(
                            BorderSide(color: Color(0xFF0B0B0C), width: 3),
                          ),
                        ),
                        child: ClipOval(
                          child: master.photoUrl != null
                              ? CachedNetworkImage(
                                  imageUrl: master.photoUrl!,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) => const ColoredBox(
                                    color: AppColors.cloud,
                                    child: Icon(Icons.person_rounded, size: 46),
                                  ),
                                )
                              : const ColoredBox(
                                  color: AppColors.cloud,
                                  child: Icon(Icons.person_rounded, size: 46),
                                ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: AppColors.success,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFF0B0B0C),
                            width: 3,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: AppColors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      master.name,
                      style: AppTypography.headingLG.copyWith(
                        color: AppColors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        height: 1.05,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 5),
                    Text(
                      master.specializations.isNotEmpty
                          ? '${master.specializations.first} · верифицирован'
                          : 'Верифицирован документами',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.white.withValues(alpha: 0.6),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.yellow,
                            borderRadius: AppRadii.borderFull,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                size: 11,
                                color: AppColors.black,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                master.rating.toStringAsFixed(1),
                                style: AppTypography.caption.copyWith(
                                  color: AppColors.black,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MasterTopActions extends StatelessWidget {
  const _MasterTopActions({required this.master});
  final MasterSummary master;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.xs,
          AppSpacing.sm,
          0,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            DsPressable(
              onTap: () => dsDefaultBack(context),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.white.withValues(alpha: 0.15),
                  ),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.chevron_left_rounded,
                  size: 20,
                  color: AppColors.white,
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.white.withValues(alpha: 0.15),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.share_outlined,
                    size: 18,
                    color: AppColors.white,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.white.withValues(alpha: 0.15),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.favorite_border_rounded,
                    size: 18,
                    color: AppColors.white,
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

class _MasterStats extends StatelessWidget {
  const _MasterStats({required this.master});
  final MasterSummary master;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.mist),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _StatMini(
              value: '${master.reviewsCount}+',
              label: 'заказов',
            ),
          ),
          Container(width: 1, height: 30, color: AppColors.mist),
          const Expanded(
            child: _StatMini(
              value: '97%',
              label: 'выполнено',
              color: AppColors.success,
            ),
          ),
          Container(width: 1, height: 30, color: AppColors.mist),
          const Expanded(
            child: _StatMini(value: '~2ч', label: 'отклик'),
          ),
        ],
      ),
    );
  }
}

class _StatMini extends StatelessWidget {
  const _StatMini({required this.value, required this.label, this.color});
  final String value;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: AppTypography.headingMD.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: color ?? AppColors.black,
            height: 1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label.toUpperCase(),
          style: AppTypography.caption.copyWith(
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            color: AppColors.darkGrey,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }
}

class _MasterSectionHeader extends StatelessWidget {
  const _MasterSectionHeader({required this.title, this.eyebrow});
  final String title;
  final String? eyebrow;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (eyebrow != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                eyebrow!.toUpperCase(),
                style: AppTypography.caption.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppColors.darkGrey,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          Text(
            title,
            style: AppTypography.headingMD.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _MasterSpecsRow extends StatelessWidget {
  const _MasterSpecsRow({required this.specs});
  final List<String> specs;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: specs.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final primary = i == 0;
          return Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md - 2,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: primary ? AppColors.black : AppColors.cloud,
              borderRadius: AppRadii.borderFull,
            ),
            alignment: Alignment.center,
            child: Text(
              specs[i],
              style: AppTypography.caption.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: primary ? AppColors.yellow : AppColors.black,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MasterPortfolio extends StatelessWidget {
  const _MasterPortfolio({required this.async});
  final AsyncValue<List<MasterPortfolioItem>> async;

  @override
  Widget build(BuildContext context) {
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpacing.md),
        child: AppLoadingView(),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (items) {
        if (items.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Text(
              'Портфолио пока пусто',
              style: AppTypography.caption.copyWith(color: AppColors.grey),
            ),
          );
        }
        return SizedBox(
          height: 170,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final p = items[i];
              final url = p.afterPhoto ?? p.beforePhoto;
              return SizedBox(
                width: 170,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment(-0.7, -1),
                            end: Alignment(0.7, 1),
                            colors: [Color(0xFFBCD5EA), Color(0xFFE7EEF5)],
                          ),
                          borderRadius: BorderRadius.circular(AppRadii.lg),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: url != null
                            ? CachedNetworkImage(
                                imageUrl: url,
                                fit: BoxFit.cover,
                                errorWidget: (_, __, ___) =>
                                    const SizedBox.shrink(),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                    if (p.description != null && p.description!.isNotEmpty)
                      Positioned(
                        left: 10,
                        bottom: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.7),
                            borderRadius: AppRadii.borderFull,
                          ),
                          child: Text(
                            p.description!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.caption.copyWith(
                              color: AppColors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _MasterReviewsSection extends ConsumerWidget {
  const _MasterReviewsSection({required this.masterId});
  final String masterId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(masterPublicReviewsProvider(masterId));
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpacing.md),
        child: AppLoadingView(),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (page) {
        if (page.data.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Text(
              'Отзывов пока нет',
              style: AppTypography.caption.copyWith(color: AppColors.grey),
            ),
          );
        }
        final total = page.meta.total;
        final avg = page.data.isEmpty
            ? 0.0
            : page.data.map((r) => r.rating).reduce((a, b) => a + b) /
                page.data.length;
        return Column(
          children: [
            Container(
              margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.cloud,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  Column(
                    children: [
                      Text(
                        avg.toStringAsFixed(1),
                        style: AppTypography.displayLG.copyWith(
                          fontSize: 40,
                          fontWeight: FontWeight.w900,
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Icon(
                        Icons.star_rounded,
                        size: 16,
                        color: AppColors.yellowDeep,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$total оценок',
                        style: AppTypography.caption.copyWith(
                          fontSize: 11,
                          color: AppColors.darkGrey,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      children: [
                        for (var n = 5; n >= 1; n--) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2.5),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 10,
                                  child: Text(
                                    '$n',
                                    style: AppTypography.caption.copyWith(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(3),
                                    child: LinearProgressIndicator(
                                      value: _ratioFor(n, page.data),
                                      minHeight: 5,
                                      backgroundColor: AppColors.mist,
                                      valueColor: const AlwaysStoppedAnimation(
                                        AppColors.yellow,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                SizedBox(
                                  width: 22,
                                  child: Text(
                                    _countFor(n, page.data).toString(),
                                    textAlign: TextAlign.right,
                                    style: AppTypography.caption.copyWith(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.darkGrey,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final r in page.data.take(4))
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.xs,
                ),
                child: _ReviewTile(review: r),
              ),
          ],
        );
      },
    );
  }

  int _countFor(int star, List<PublicReview> list) =>
      list.where((r) => r.rating.round() == star).length;

  double _ratioFor(int star, List<PublicReview> list) {
    if (list.isEmpty) return 0;
    return _countFor(star, list) / list.length;
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review});
  final PublicReview review;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.mist),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppColors.brandGradient,
                ),
                alignment: Alignment.center,
                child: Text(
                  (review.author ?? 'К').characters.first.toUpperCase(),
                  style: AppTypography.headingSM.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      review.author ?? 'Клиент',
                      style: AppTypography.caption.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      DateFormat('dd MMM', 'ru').format(review.createdAt),
                      style: AppTypography.caption.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppColors.darkGrey,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(5, (i) {
                  final filled = i < review.rating.round();
                  return Icon(
                    filled ? Icons.star_rounded : Icons.star_outline_rounded,
                    size: 13,
                    color: filled ? AppColors.yellowDeep : AppColors.mist,
                  );
                }),
              ),
            ],
          ),
          if (review.text != null && review.text!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              review.text!,
              style: AppTypography.bodySM.copyWith(
                fontSize: 13,
                height: 1.45,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MasterStickyCta extends ConsumerStatefulWidget {
  const _MasterStickyCta({required this.master});
  final MasterSummary master;

  @override
  ConsumerState<_MasterStickyCta> createState() => _MasterStickyCtaState();
}

class _MasterStickyCtaState extends ConsumerState<_MasterStickyCta> {
  bool _busy = false;

  Future<void> _openChat() async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    try {
      final room = await ref
          .read(chatRemoteDatasourceProvider)
          .openDirect(widget.master.userId);
      if (!mounted) return;
      router.goNamed(
        AppRoutes.chatRoomName,
        pathParameters: {'roomId': room.id},
      );
    } on Object catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Не удалось открыть чат')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _orderMaster() {
    // Pass master id + name through GoRouter query params so the create page
    // wires `assignedBy='client_preselected'` on the backend. Pre-fix the
    // call dropped both args and silently fell through to the general flow.
    final firstSpec = widget.master.specializations.isNotEmpty
        ? widget.master.specializations.first
        : null;
    context.pushNamed(
      AppRoutes.requestCreateName,
      queryParameters: {
        'master': widget.master.userId,
        'masterName': widget.master.name,
        if (firstSpec != null) 'specialization': firstSpec,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(prefsProvider).userRole ?? 'client';
    final isClient = role == 'client' || role == 'user';

    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 30,
            offset: const Offset(0, -12),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        MediaQuery.of(context).padding.bottom + AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ОТ',
                      style: AppTypography.caption.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.darkGrey,
                        letterSpacing: 0.5,
                      ),
                    ),
                    RichText(
                      text: TextSpan(
                        style: AppTypography.displayLG.copyWith(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: AppColors.black,
                        ),
                        children: [
                          const TextSpan(text: '1 500 ₽ '),
                          TextSpan(
                            text: '/ визит',
                            style: AppTypography.caption.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkGrey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.successBg,
                  borderRadius: AppRadii.borderFull,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const DsLiveDot(color: AppColors.success, size: 6),
                    const SizedBox(width: 5),
                    Text(
                      'Свободен сейчас',
                      style: AppTypography.caption.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.success,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              DsPressable(
                onTap: _busy ? null : _openChat,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: const BoxDecoration(
                    color: AppColors.cloud,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 20,
                          color: AppColors.black,
                        ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: DsPrimaryButton(
                  label: isClient
                      ? 'Вызвать ${widget.master.name.split(' ').first}'
                      : 'Написать',
                  onPressed: isClient ? _orderMaster : _openChat,
                  trailingIcon: Icons.arrow_forward_rounded,
                  expanded: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// BECOME MASTER PAGE
// ═══════════════════════════════════════════════════════════════════

class BecomeMasterFeaturePage extends ConsumerStatefulWidget {
  const BecomeMasterFeaturePage({super.key});

  @override
  ConsumerState<BecomeMasterFeaturePage> createState() =>
      _BecomeMasterFeaturePageState();
}

/// Full list of 33 specializations — mirrors `apps/web/src/app/cooperation/
/// become-master/page.tsx` so both clients offer the exact same options.
const List<String> kAvailableSpecializations = [
  'Сантехник',
  'Электрик',
  'Плиточник',
  'Маляр',
  'Штукатур',
  'Плотник',
  'Каменщик',
  'Кровельщик',
  'Сварщик',
  'Монтажник',
  'Разнорабочий',
  'Грузчик',
  'Отделочник',
  'Гипсокартонщик',
  'Стекольщик',
  'Паркетчик',
  'Бетонщик',
  'Фасадчик',
  'Демонтажник',
  'Кондиционерщик',
  'Печник',
  'Газовщик',
  'Слесарь',
  'Мебельщик',
  'Дизайнер интерьера',
  'Архитектор',
  'Геодезист',
  'Ландшафтный дизайнер',
  'Инженер-сметчик',
  'Прораб',
  'Замерщик',
  'Установщик окон',
  'Установщик дверей',
];

class _BecomeMasterFeaturePageState
    extends ConsumerState<BecomeMasterFeaturePage> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _passportSeries = TextEditingController();
  final _passportNumber = TextEditingController();
  final _innNumber = TextEditingController();
  City? _selectedCity;
  final Set<String> _specs = {};
  final _picker = ImagePicker();

  int _step = 0;
  String _employmentType = 'self_employed';
  XFile? _passport;
  XFile? _inn;
  XFile? _selfEmployedDoc;
  XFile? _photo;

  bool _submitting = false;
  bool _submitted = false;
  String? _error;

  /// Юрлицо (legal entity) uses a 10-digit ИНН; self-employed / ИП use 12.
  int get _innDigitsExpected => _employmentType == 'legal_entity' ? 10 : 12;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _passportSeries.dispose();
    _passportNumber.dispose();
    _innNumber.dispose();
    super.dispose();
  }

  bool get _step1Valid {
    return _name.text.trim().isNotEmpty &&
        PhoneField.normalize(_phone.text).isNotEmpty &&
        _selectedCity != null &&
        _specs.isNotEmpty;
  }

  Future<void> _pickCity() async {
    final picked = await showCityPickerSheet(context);
    if (picked == null || !mounted) return;
    setState(() => _selectedCity = picked);
  }

  Future<void> _pick(String slot) async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (file == null) return;
    setState(() {
      switch (slot) {
        case 'passport':
          _passport = file;
        case 'inn':
          _inn = file;
        case 'selfEmployed':
          _selfEmployedDoc = file;
        case 'photo':
          _photo = file;
      }
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_passport == null || _inn == null) {
      setState(() => _error = 'Загрузите паспорт и ИНН');
      return;
    }
    if (!RegExp(r'^\d{4}$').hasMatch(_passportSeries.text)) {
      setState(() => _error = 'Серия паспорта — 4 цифры');
      return;
    }
    if (!RegExp(r'^\d{6}$').hasMatch(_passportNumber.text)) {
      setState(() => _error = 'Номер паспорта — 6 цифр');
      return;
    }
    if (!RegExp('^\\d{$_innDigitsExpected}\$').hasMatch(_innNumber.text)) {
      setState(() => _error = 'ИНН — $_innDigitsExpected цифр');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final repo = ref.read(masterCabinetRepositoryProvider);
    final result = await repo.submitApplication(
      fullName: _name.text.trim(),
      phone: PhoneField.normalize(_phone.text),
      city: _selectedCity!.name,
      specializations: _specs.toList(),
      employmentType: _employmentType,
      passportSeries: _passportSeries.text.trim(),
      passportNumber: _passportNumber.text.trim(),
      innNumber: _innNumber.text.trim(),
      passport: _passport!,
      inn: _inn!,
      selfEmployedDoc: _selfEmployedDoc,
      photo: _photo,
    );
    if (!mounted) return;
    result.fold(
      (err) => setState(() {
        _submitting = false;
        _error = err;
      }),
      (_) => setState(() {
        _submitting = false;
        _submitted = true;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_submitted) {
      return AppScaffold(
        appBar: const DsAppBar(title: 'Стать мастером'),
        body: AppEmptyState(
          title: 'Заявка принята',
          message: 'Мы проверим ваши документы в течение 24 часов',
          icon: Icons.check_circle_outline_rounded,
          action: AppButton(
            label: 'На главную',
            onPressed: () => context.goNamed(AppRoutes.homeName),
          ),
        ),
      );
    }

    return AppScaffold(
      appBar: DsAppBar(
        title: _step == 0 ? 'Данные' : 'Документы',
        onBack: () {
          if (_step == 1) {
            setState(() => _step = 0);
            return;
          }
          if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          } else {
            context.goNamed(AppRoutes.authLoginName);
          }
        },
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StepIndicator(currentStep: _step),
            const SizedBox(height: AppSpacing.lg),
            if (_step == 0) ..._buildStep1() else ..._buildStep2(),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                _error!,
                style: AppTypography.bodySM.copyWith(color: AppColors.danger),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                if (_step == 1)
                  Expanded(
                    child: AppButton(
                      label: 'Назад',
                      variant: AppButtonVariant.secondary,
                      onPressed: () => setState(() => _step = 0),
                    ),
                  ),
                if (_step == 1) const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppButton(
                    label: _step == 0 ? 'Далее' : 'Отправить заявку',
                    onPressed: _submitting
                        ? null
                        : () {
                            if (_step == 0) {
                              if (!_step1Valid) {
                                setState(
                                  () => _error =
                                      'Заполните все поля и выберите специализации',
                                );
                                return;
                              }
                              setState(() {
                                _error = null;
                                _step = 1;
                              });
                            } else {
                              _submit();
                            }
                          },
                    isLoading: _submitting,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildStep1() {
    return [
      Text(
        'Расскажите о себе',
        style: AppTypography.bodyMD.copyWith(color: AppColors.darkGrey),
      ),
      const SizedBox(height: AppSpacing.md),
      AppInput(controller: _name, label: 'ФИО'),
      const SizedBox(height: AppSpacing.md),
      PhoneField(controller: _phone),
      const SizedBox(height: AppSpacing.md),
      InkWell(
        onTap: _pickCity,
        borderRadius: BorderRadius.circular(8),
        child: IgnorePointer(
          child: AppInput(
            label: 'Город',
            hint: 'Выберите из списка',
            controller: TextEditingController(
              text: _selectedCity?.name ?? '',
            ),
            trailing: const Icon(Icons.keyboard_arrow_down_rounded),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      Text('Специализации', style: AppTypography.bodySM),
      const SizedBox(height: AppSpacing.xs),
      Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: kAvailableSpecializations
            .map(
              (s) => FilterChip(
                label: Text(s),
                selected: _specs.contains(s),
                onSelected: (sel) => setState(() {
                  if (sel) {
                    _specs.add(s);
                  } else {
                    _specs.remove(s);
                  }
                }),
              ),
            )
            .toList(),
      ),
    ];
  }

  List<Widget> _buildStep2() {
    return [
      Text(
        'Тип занятости',
        style: AppTypography.bodyMD.copyWith(color: AppColors.darkGrey),
      ),
      const SizedBox(height: AppSpacing.sm),
      RadioGroup<String>(
        groupValue: _employmentType,
        onChanged: (v) =>
            setState(() => _employmentType = v ?? _employmentType),
        child: const Column(
          children: [
            RadioListTile<String>(
              value: 'self_employed',
              title: Text('Самозанятый'),
            ),
            RadioListTile<String>(
              value: 'ip',
              title: Text('ИП'),
            ),
            RadioListTile<String>(
              value: 'legal_entity',
              title: Text('Юрлицо'),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      _DocPicker(
        label: 'Паспорт',
        file: _passport,
        required: true,
        onTap: () => _pick('passport'),
      ),
      const SizedBox(height: AppSpacing.sm),
      Row(
        children: [
          Expanded(
            child: AppInput(
              controller: _passportSeries,
              label: 'Серия паспорта',
              hint: '4321',
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: AppInput(
              controller: _passportNumber,
              label: 'Номер паспорта',
              hint: '654321',
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              onChanged: (_) => setState(() {}),
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      _DocPicker(
        label: 'ИНН',
        file: _inn,
        required: true,
        onTap: () => _pick('inn'),
      ),
      const SizedBox(height: AppSpacing.sm),
      AppInput(
        controller: _innNumber,
        label: 'ИНН (номер)',
        hint: _innDigitsExpected == 10 ? '1234567890' : '123456789012',
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(_innDigitsExpected),
        ],
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: AppSpacing.xs),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Text(
          _innDigitsExpected == 10
              ? '10 цифр для юрлица'
              : '12 цифр для самозанятого / ИП',
          style: AppTypography.caption.copyWith(color: AppColors.darkGrey),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      _DocPicker(
        label: _selfEmployedDocLabel,
        file: _selfEmployedDoc,
        required: false,
        onTap: () => _pick('selfEmployed'),
      ),
      const SizedBox(height: AppSpacing.sm),
      _DocPicker(
        label: 'Фото профиля (опционально)',
        file: _photo,
        required: false,
        onTap: () => _pick('photo'),
      ),
    ];
  }

  String get _selfEmployedDocLabel {
    switch (_employmentType) {
      case 'ip':
        return 'Свидетельство ИП';
      case 'legal_entity':
        return 'Выписка из ЕГРЮЛ';
      case 'self_employed':
      default:
        return 'Справка о самозанятости';
    }
  }
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.currentStep});
  final int currentStep;

  @override
  Widget build(BuildContext context) {
    Widget dot(int idx) {
      final active = idx <= currentStep;
      return Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: active ? AppColors.yellow : AppColors.mist,
        ),
        alignment: Alignment.center,
        child: Text(
          '${idx + 1}',
          style: AppTypography.bodySM.copyWith(
            color: active ? AppColors.white : AppColors.grey,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        dot(0),
        const SizedBox(width: AppSpacing.sm),
        Container(width: 40, height: 2, color: AppColors.mist),
        const SizedBox(width: AppSpacing.sm),
        dot(1),
      ],
    );
  }
}

class _DocPicker extends StatelessWidget {
  const _DocPicker({
    required this.label,
    required this.file,
    required this.required,
    required this.onTap,
  });
  final String label;
  final XFile? file;
  final bool required;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final has = file != null;
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.borderMd,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          border: Border.all(
            color: has ? AppColors.success : AppColors.mist,
          ),
          borderRadius: AppRadii.borderMd,
        ),
        child: Row(
          children: [
            Icon(
              has ? Icons.check_circle_rounded : Icons.upload_file_rounded,
              color: has ? AppColors.success : AppColors.lightGrey,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    required ? '$label *' : label,
                    style: AppTypography.bodyMD,
                  ),
                  if (has)
                    Text(
                      file!.name,
                      style:
                          AppTypography.caption.copyWith(color: AppColors.grey),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )
                  else
                    Text(
                      'Нажмите, чтобы выбрать',
                      style: AppTypography.caption
                          .copyWith(color: AppColors.lightGrey),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// _MasterActionButtons was replaced by the sticky bottom CTA
// (_MasterStickyCta) which mirrors the v2 mockup design.
// ═══════════════════════════════════════════════════════════════════
