import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:str_mobile/core/config/app_config.dart';
import 'package:str_mobile/core/config/app_constants.dart';
import 'package:str_mobile/core/config/app_endpoints.dart';
import 'package:str_mobile/core/error/failure.dart';
import 'package:str_mobile/core/error/failure_mapper.dart';
import 'package:str_mobile/core/network/dio_client.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/shared/domain/pagination.dart';
import 'package:str_mobile/shared/widgets/app_empty_state.dart';
import 'package:str_mobile/shared/widgets/app_error_view.dart';
import 'package:str_mobile/shared/widgets/app_input.dart';
import 'package:str_mobile/shared/widgets/app_loading_view.dart';
import 'package:str_mobile/shared/widgets/app_star_rating.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

// ═══════════════════════════════════════════════════════════════════
// DOMAIN
// ═══════════════════════════════════════════════════════════════════

@immutable
class Review {
  const Review({
    required this.id,
    required this.rating,
    required this.createdAt,
    this.text,
    this.author,
    this.masterId,
    this.masterName,
  });

  factory Review.fromJson(Map<String, dynamic> json) => Review(
        id: json['id'] as String,
        rating: (json['rating'] as num?)?.toDouble() ?? 0,
        createdAt: DateTime.tryParse((json['createdAt'] ?? '') as String) ??
            DateTime.now(),
        text: json['text'] as String?,
        author: json['author'] as String?,
        masterId: json['masterId'] as String?,
        masterName: json['masterName'] as String?,
      );

  final String id;
  final double rating;
  final DateTime createdAt;
  final String? text;
  final String? author;
  final String? masterId;
  final String? masterName;

  /// Edit window on backend — 24h from `createdAt` (reviews.controller.ts:34).
  bool get isEditable =>
      DateTime.now().difference(createdAt).inHours < 24;

  Review copyWith({double? rating, String? text}) => Review(
        id: id,
        rating: rating ?? this.rating,
        createdAt: createdAt,
        text: text ?? this.text,
        author: author,
        masterId: masterId,
        masterName: masterName,
      );
}

// ═══════════════════════════════════════════════════════════════════
// DATA LAYER
// ═══════════════════════════════════════════════════════════════════

class ReviewsRemoteDatasource {
  ReviewsRemoteDatasource(this._dio);
  final Dio _dio;

  Future<Review> submit({
    required String requestId,
    required double rating,
    String? text,
  }) async {
    final res = await _dio.post<dynamic>(
      ReviewEndpoints.submitForRequest(requestId),
      data: {
        'rating': rating,
        if (text != null && text.isNotEmpty) 'text': text,
      },
    );
    return Review.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Review?> myForRequest(String requestId) async {
    try {
      final res = await _dio
          .get<dynamic>(ReviewEndpoints.myForRequest(requestId));
      final data = res.data;
      if (data is Map<String, dynamic>) return Review.fromJson(data);
      return null;
    } on Object catch (_) {
      return null;
    }
  }

  Future<Pagination<Review>> publicFeed({
    required int page,
    required int limit,
  }) async {
    final res = await _dio.get<dynamic>(
      ReviewEndpoints.publicFeed,
      queryParameters: {'page': page, 'limit': limit},
    );
    final data = res.data;
    if (data is Map<String, dynamic>) {
      return Pagination.fromJson(
        data,
        (item) => Review.fromJson(item! as Map<String, dynamic>),
      );
    }
    return Pagination(
      data: const [],
      meta: PageMeta(page: 1, limit: limit, total: 0, totalPages: 0),
    );
  }

  Future<Review> update({
    required String id,
    double? rating,
    String? text,
  }) async {
    final res = await _dio.put<dynamic>(
      ReviewEndpoints.updateById(id),
      data: {
        if (rating != null) 'rating': rating,
        if (text != null) 'text': text,
      },
    );
    return Review.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> delete(String id) async {
    await _dio.delete<dynamic>(ReviewEndpoints.deleteById(id));
  }
}

final reviewsRemoteDatasourceProvider = Provider<ReviewsRemoteDatasource>(
  (ref) => ReviewsRemoteDatasource(ref.watch(dioProvider)),
);

class ReviewsRepository {
  ReviewsRepository(this._remote);
  final ReviewsRemoteDatasource _remote;

  Future<Either<Failure, Review>> submit({
    required String requestId,
    required double rating,
    String? text,
  }) async {
    try {
      return Right(
        await _remote.submit(
          requestId: requestId,
          rating: rating,
          text: text,
        ),
      );
    } on Object catch (e) {
      return Left(mapException(e));
    }
  }

  Future<Either<Failure, Review>> update({
    required String id,
    double? rating,
    String? text,
  }) async {
    try {
      return Right(
        await _remote.update(id: id, rating: rating, text: text),
      );
    } on Object catch (e) {
      return Left(mapException(e));
    }
  }

  Future<Either<Failure, Unit>> delete(String id) async {
    try {
      await _remote.delete(id);
      return const Right(unit);
    } on Object catch (e) {
      return Left(mapException(e));
    }
  }
}

final reviewsRepositoryProvider = Provider<ReviewsRepository>(
  (ref) => ReviewsRepository(ref.watch(reviewsRemoteDatasourceProvider)),
);

final myReviewForRequestProvider =
    FutureProvider.family<Review?, String>((ref, requestId) {
  return ref.watch(reviewsRemoteDatasourceProvider).myForRequest(requestId);
});

// ═══════════════════════════════════════════════════════════════════
// ERROR MAPPING
// ═══════════════════════════════════════════════════════════════════

String _errorMessageFor(Failure f) {
  if (f is NetworkFailure) return 'Нет подключения';
  if (f is TimeoutFailure) return 'Превышено время ожидания';
  if (f is ServerFailure) {
    switch (f.code) {
      case 'rating_step_invalid':
        return 'Оценка должна быть с шагом 0.5';
      case 'comment_required':
        return 'При оценке ниже 2.5 комментарий обязателен';
      case 'request_not_reviewable':
        return 'Оценка доступна после завершения работ';
      case 'no_master_on_request':
        return 'На заявке нет назначенного мастера';
      case 'review_already_exists':
        return 'Отзыв на эту заявку уже оставлен';
      case 'edit_window_expired':
        return 'Редактировать отзыв можно только в течение 24 часов';
      default:
        return f.message;
    }
  }
  if (f is ForbiddenFailure && f.code == 'edit_window_expired') {
    return 'Окно редактирования истекло (24 часа)';
  }
  if (f is NotFoundFailure) return 'Отзыв не найден';
  return 'Не удалось выполнить действие с отзывом';
}

// ═══════════════════════════════════════════════════════════════════
// SUBMIT REVIEW PAGE — v2 brand design
// ═══════════════════════════════════════════════════════════════════

class SubmitReviewFeaturePage extends ConsumerStatefulWidget {
  const SubmitReviewFeaturePage({required this.requestId, super.key});
  final String requestId;

  @override
  ConsumerState<SubmitReviewFeaturePage> createState() =>
      _SubmitReviewFeaturePageState();
}

class _SubmitReviewFeaturePageState
    extends ConsumerState<SubmitReviewFeaturePage> {
  double _rating = 5;
  final _text = TextEditingController();
  bool _submitting = false;
  bool _deleting = false;
  bool _hydrated = false;
  String? _existingId;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _hydrate(Review review) {
    if (_hydrated) return;
    _hydrated = true;
    _existingId = review.id;
    _rating = review.rating;
    _text.text = review.text ?? '';
  }

  String? _clientValidate() {
    if ((_rating * 2) != (_rating * 2).round()) {
      return 'Оценка должна быть с шагом 0.5';
    }
    if (_rating < AppConstants.reviewMinTextRating &&
        _text.text.trim().length < AppConstants.reviewMinTextLength) {
      return 'При оценке ниже ${AppConstants.reviewMinTextRating} '
          'комментарий обязателен';
    }
    return null;
  }

  Future<void> _submit() async {
    final validationError = _clientValidate();
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final trimmed = _text.text.trim();
    final repo = ref.read(reviewsRepositoryProvider);
    final result = _existingId == null
        ? await repo.submit(
            requestId: widget.requestId,
            rating: _rating,
            text: trimmed.isEmpty ? null : trimmed,
          )
        : await repo.update(
            id: _existingId!,
            rating: _rating,
            text: trimmed,
          );
    if (!mounted) return;
    result.fold(
      (f) => setState(() {
        _submitting = false;
        _error = _errorMessageFor(f);
      }),
      (_) {
        ref.invalidate(myReviewForRequestProvider(widget.requestId));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _existingId == null ? 'Спасибо за отзыв!' : 'Отзыв обновлён',
            ),
          ),
        );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(AppRoutes.requestDetail(widget.requestId));
        }
      },
    );
  }

  Future<void> _delete() async {
    final id = _existingId;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить отзыв?'),
        content: const Text(
          'Отзыв будет удалён без возможности восстановления.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _deleting = true;
      _error = null;
    });
    final result = await ref.read(reviewsRepositoryProvider).delete(id);
    if (!mounted) return;
    result.fold(
      (f) => setState(() {
        _deleting = false;
        _error = _errorMessageFor(f);
      }),
      (_) {
        ref.invalidate(myReviewForRequestProvider(widget.requestId));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Отзыв удалён')),
        );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(AppRoutes.requestDetail(widget.requestId));
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final existing = ref.watch(myReviewForRequestProvider(widget.requestId));

    return existing.when(
      loading: () => const AppScaffold(
        appBar: DsAppBar(title: 'Отзыв'),
        body: AppLoadingView(),
      ),
      error: (_, __) => AppScaffold(
        appBar: const DsAppBar(title: 'Оставить отзыв'),
        body: _buildForm(context),
      ),
      data: (review) {
        if (review == null) {
          return AppScaffold(
            appBar: const DsAppBar(title: 'Оставить отзыв'),
            body: _buildForm(context),
          );
        }
        if (!review.isEditable) {
          return AppScaffold(
            appBar: const DsAppBar(title: 'Мой отзыв'),
            body: _buildFrozen(review),
          );
        }
        _hydrate(review);
        return AppScaffold(
          appBar: const DsAppBar(title: 'Редактировать отзыв'),
          body: _buildForm(context),
        );
      },
    );
  }

  Widget _buildFrozen(Review review) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xl2,
      ),
      children: [
        const DsHeroDark(
          eyebrow: 'Отзыв сохранён',
          title: 'Спасибо за\nвашу оценку!',
          description: 'Окно редактирования (24 часа) уже истекло.',
          showLiveDot: false,
          mascot: DsMascotEmotion.happy,
        ),
        const SizedBox(height: AppSpacing.lg),
        DsPlate.outlined(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: _StarBig(value: review.rating),
              ),
              const SizedBox(height: AppSpacing.md),
              Center(
                child: Text(
                  review.rating.toStringAsFixed(1),
                  style: AppTypography.displayLG.copyWith(
                    fontSize: 48,
                    fontWeight: FontWeight.w900,
                    color: AppColors.black,
                  ),
                ),
              ),
              if (review.text != null && review.text!.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.yellowWash,
                    borderRadius: BorderRadius.circular(AppRadii.md),
                  ),
                  child: Text(
                    review.text!,
                    style: AppTypography.bodyMD.copyWith(
                      color: AppColors.black,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        DsPrimaryButton(
          label: 'Назад',
          expanded: true,
          onPressed: () => context.pop(),
          variant: DsButtonVariant.ghost,
        ),
      ],
    );
  }

  Widget _buildForm(BuildContext context) {
    final isEditing = _existingId != null;
    final needsComment = _rating < AppConstants.reviewMinTextRating;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xl2,
      ),
      children: [
        DsHeroDark(
          eyebrow: isEditing ? 'Редактирование' : 'Оцените работу',
          title: isEditing ? 'Изменить\nваш отзыв' : 'Оцените\nмастера',
          description: isEditing
              ? 'Изменения доступны в течение 24 часов после публикации.'
              : 'Поделитесь впечатлениями — это поможет другим клиентам.',
          showLiveDot: false,
          mascot: DsMascotEmotion.happy,
        ),
        const SizedBox(height: AppSpacing.lg),
        DsPlate.outlined(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: AppStarRating(
                  value: _rating,
                  size: 44,
                  onChanged: (v) => setState(() => _rating = v),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Center(
                child: Text(
                  _rating.toStringAsFixed(1),
                  style: AppTypography.displayLG.copyWith(
                    fontSize: 44,
                    fontWeight: FontWeight.w900,
                    color: AppColors.black,
                  ),
                ),
              ),
              Center(
                child: Text(
                  _ratingLabel(_rating),
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    color: AppColors.darkGrey,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: AppSpacing.xs),
          child: Text(
            needsComment
                ? 'КОММЕНТАРИЙ (ОБЯЗАТЕЛЬНО)'
                : 'КОММЕНТАРИЙ (НЕОБЯЗАТЕЛЬНО)',
            style: AppTypography.caption.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: needsComment ? AppColors.danger : AppColors.darkGrey,
              letterSpacing: 1.2,
            ),
          ),
        ),
        AppInput(
          controller: _text,
          label: null,
          hint: 'Что понравилось и что можно улучшить?',
          maxLines: 5,
          minLines: 3,
        ),
        const SizedBox(height: AppSpacing.md),
        if (_error != null)
          Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.dangerBg,
              borderRadius: BorderRadius.circular(AppRadii.sm),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.danger,
                  size: 18,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    _error!,
                    style: AppTypography.bodySM
                        .copyWith(color: AppColors.danger),
                  ),
                ),
              ],
            ),
          ),
        DsPrimaryButton(
          label: isEditing ? 'Сохранить' : 'Отправить отзыв',
          expanded: true,
          loading: _submitting,
          onPressed: (_submitting || _deleting) ? null : _submit,
        ),
        if (isEditing) ...[
          const SizedBox(height: AppSpacing.sm),
          DsPressable(
            onTap: (_submitting || _deleting) ? null : _delete,
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
              decoration: BoxDecoration(
                borderRadius: AppRadii.borderFull,
                border: Border.all(color: AppColors.danger, width: 1.5),
              ),
              child: Text(
                _deleting ? 'Удаляем…' : 'Удалить отзыв',
                style: AppTypography.headingSM.copyWith(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Center(
            child: Text(
              'Редактирование доступно 24 часа после публикации',
              style: AppTypography.caption
                  .copyWith(color: AppColors.grey, fontSize: 11),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ],
    );
  }

  String _ratingLabel(double r) {
    if (r >= 4.5) return 'ОТЛИЧНО';
    if (r >= 3.5) return 'ХОРОШО';
    if (r >= 2.5) return 'НОРМАЛЬНО';
    if (r >= 1.5) return 'ПЛОХО';
    return 'ОЧЕНЬ ПЛОХО';
  }
}

class _StarBig extends StatelessWidget {
  const _StarBig({required this.value});
  final double value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final filled = i < value.round();
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Icon(
            Icons.star_rounded,
            size: 38,
            color: filled ? AppColors.yellowDeep : AppColors.mist,
          ),
        );
      }),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// PUBLIC REVIEWS FEED — v2 brand design
// ═══════════════════════════════════════════════════════════════════

class PublicReviewsFeedPage extends ConsumerStatefulWidget {
  const PublicReviewsFeedPage({super.key});

  @override
  ConsumerState<PublicReviewsFeedPage> createState() =>
      _PublicReviewsFeedPageState();
}

class _PublicReviewsFeedPageState
    extends ConsumerState<PublicReviewsFeedPage> {
  final _scroll = ScrollController();
  final List<Review> _items = [];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels >=
          _scroll.position.maxScrollExtent - 200) {
        _loadMore();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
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
      final result =
          await ref.read(reviewsRemoteDatasourceProvider).publicFeed(
                page: _page + 1,
                limit: config.defaultPageSize,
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
    return AppScaffold(
      appBar: const DsAppBar(title: 'Отзывы клиентов'),
      body: _error != null && _items.isEmpty
          ? AppErrorView(
              message: 'Не удалось загрузить отзывы',
              onRetry: _reload,
            )
          : _items.isEmpty && _loading
              ? const AppLoadingView()
              : _items.isEmpty
                  ? const AppEmptyState(
                      title: 'Отзывов пока нет',
                      message: 'Будьте первым, кто оставит отзыв о мастере',
                      icon: Icons.rate_review_outlined,
                    )
                  : RefreshIndicator(
                      onRefresh: _reload,
                      child: ListView.separated(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.md,
                          AppSpacing.md,
                          AppSpacing.xl2,
                        ),
                        itemCount: _items.length + 1 + (_hasMore ? 1 : 0),
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (_, i) {
                          if (i == 0) {
                            return Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.sm,
                              ),
                              child: _ReviewsHero(count: _items.length),
                            );
                          }
                          final index = i - 1;
                          if (index >= _items.length) {
                            return const Padding(
                              padding: EdgeInsets.all(AppSpacing.md),
                              child: AppLoadingView(),
                            );
                          }
                          return _PublicReviewCard(review: _items[index]);
                        },
                      ),
                    ),
    );
  }
}

class _ReviewsHero extends StatelessWidget {
  const _ReviewsHero({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    final desc = count == 0
        ? 'Только настоящие мнения — проверенные заказы.'
        : 'Более $count ${_pluralize(count)} от проверенных клиентов.';
    return DsHeroDark(
      eyebrow: 'Живые отзывы',
      title: 'Что говорят\nнаши клиенты',
      description: desc,
      mascot: DsMascotEmotion.happy,
    );
  }

  String _pluralize(int n) {
    final lastTwo = n % 100;
    if (lastTwo >= 11 && lastTwo <= 14) return 'отзывов';
    final last = n % 10;
    if (last == 1) return 'отзыв';
    if (last >= 2 && last <= 4) return 'отзыва';
    return 'отзывов';
  }
}

class _PublicReviewCard extends StatelessWidget {
  const _PublicReviewCard({required this.review});
  final Review review;

  @override
  Widget build(BuildContext context) {
    final dateLabel =
        DateFormat('dd MMMM yyyy', 'ru').format(review.createdAt.toLocal());
    final hasMaster = review.masterId != null;
    final initial = (review.author ?? 'К').trim().isNotEmpty
        ? review.author!.trim()[0].toUpperCase()
        : '?';
    return DsPressable(
      onTap: hasMaster
          ? () => context.pushNamed(
                AppRoutes.masterDetailName,
                pathParameters: {'id': review.masterId!},
              )
          : null,
      child: DsPlate.outlined(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: AppColors.yellow,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initial,
                    style: AppTypography.headingSM.copyWith(
                      color: AppColors.black,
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
                        review.author ?? 'Аноним',
                        style: AppTypography.headingSM.copyWith(
                          color: AppColors.black,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        dateLabel,
                        style: AppTypography.caption.copyWith(
                          color: AppColors.grey,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                _RatingBadge(rating: review.rating),
              ],
            ),
            if (review.masterName != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.yellowWash,
                  borderRadius: AppRadii.borderFull,
                  border: Border.all(color: AppColors.yellowSoft),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.handyman_rounded,
                      size: 12,
                      color: AppColors.yellowDeep,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      review.masterName!,
                      style: AppTypography.caption.copyWith(
                        color: AppColors.black,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (review.text != null && review.text!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                review.text!,
                style: AppTypography.bodyMD.copyWith(
                  color: AppColors.black,
                  height: 1.5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RatingBadge extends StatelessWidget {
  const _RatingBadge({required this.rating});
  final double rating;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.black,
        borderRadius: AppRadii.borderFull,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.star_rounded,
            size: 14,
            color: AppColors.yellowDeep,
          ),
          const SizedBox(width: 3),
          Text(
            rating.toStringAsFixed(1),
            style: AppTypography.mono.copyWith(
              color: AppColors.yellow,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}
