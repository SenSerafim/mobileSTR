import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:str_mobile/core/config/app_config.dart';
import 'package:str_mobile/core/config/app_constants.dart';
import 'package:str_mobile/core/config/app_endpoints.dart';
import 'package:str_mobile/core/motion/ds_motion.dart';
import 'package:str_mobile/core/network/dio_client.dart';
import 'package:str_mobile/core/router/auth_state_provider.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/shared/domain/pagination.dart';
import 'package:str_mobile/shared/widgets/app_empty_state.dart';
import 'package:str_mobile/shared/widgets/app_error_view.dart';
import 'package:str_mobile/shared/widgets/app_loading_view.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

// ═══════════════════════════════════════════════════════════════════
// DOMAIN
// ═══════════════════════════════════════════════════════════════════

@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.createdAt,
    this.title,
    this.body,
    this.readAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final payload = json['payload'];
    String? title;
    String? body;
    if (payload is Map<String, dynamic>) {
      title = payload['title'] as String?;
      body = payload['body'] as String?;
    }
    return AppNotification(
      id: json['id'] as String,
      type: (json['type'] ?? '') as String,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '') as String) ??
          DateTime.now(),
      title: title,
      body: body,
      readAt: json['readAt'] is String
          ? DateTime.tryParse(json['readAt'] as String)
          : null,
    );
  }

  final String id;
  final String type;
  final DateTime createdAt;
  final String? title;
  final String? body;
  final DateTime? readAt;

  bool get isRead => readAt != null;

  AppNotification copyWithRead() => AppNotification(
        id: id,
        type: type,
        createdAt: createdAt,
        title: title,
        body: body,
        readAt: DateTime.now(),
      );
}

// ═══════════════════════════════════════════════════════════════════
// DATA LAYER
// ═══════════════════════════════════════════════════════════════════

class NotificationsRemoteDatasource {
  NotificationsRemoteDatasource(this._dio);
  final Dio _dio;

  Future<Pagination<AppNotification>> myList({
    required int page,
    required int limit,
  }) async {
    final res = await _dio.get<dynamic>(
      NotificationEndpoints.myList,
      queryParameters: {'page': page, 'limit': limit},
    );
    final data = res.data;
    if (data is Map<String, dynamic>) {
      return Pagination.fromJson(
        data,
        (raw) => AppNotification.fromJson(raw! as Map<String, dynamic>),
      );
    }
    return Pagination(
      data: const [],
      meta: PageMeta(page: 1, limit: limit, total: 0, totalPages: 0),
    );
  }

  Future<int> unreadCount() async {
    try {
      final res = await _dio.get<dynamic>(NotificationEndpoints.unreadCount);
      final data = res.data;
      if (data is Map<String, dynamic>) {
        return (data['count'] as num?)?.toInt() ?? 0;
      }
    } on Object catch (_) {
      // ignore
    }
    return 0;
  }

  Future<void> markRead(String id) async {
    await _dio.put<dynamic>(NotificationEndpoints.markRead(id));
  }

  Future<void> readAll() async {
    await _dio.put<dynamic>(NotificationEndpoints.readAll);
  }
}

final notificationsRemoteDatasourceProvider =
    Provider<NotificationsRemoteDatasource>(
  (ref) => NotificationsRemoteDatasource(ref.watch(dioProvider)),
);

/// Polling-based unread count (60 seconds in foreground, authenticated only).
final unreadCountProvider = StreamProvider<int>((ref) async* {
  final auth = ref.watch(minimalAuthStateProvider);
  if (auth != MinimalAuthState.authenticated) {
    yield 0;
    return;
  }
  final ds = ref.watch(notificationsRemoteDatasourceProvider);
  yield await ds.unreadCount();
  await for (final _
      in Stream<void>.periodic(AppConstants.notificationsPollInterval)) {
    yield await ds.unreadCount();
  }
});

// ═══════════════════════════════════════════════════════════════════
// NOTIFICATIONS PAGE
// ═══════════════════════════════════════════════════════════════════

class NotificationsFeaturePage extends ConsumerStatefulWidget {
  const NotificationsFeaturePage({super.key});

  @override
  ConsumerState<NotificationsFeaturePage> createState() =>
      _NotificationsFeaturePageState();
}

class _NotificationsFeaturePageState
    extends ConsumerState<NotificationsFeaturePage>
    with WidgetsBindingObserver {
  final _scrollController = ScrollController();
  final List<AppNotification> _items = [];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref.invalidate(unreadCountProvider);
    }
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
      final result = await ref
          .read(notificationsRemoteDatasourceProvider)
          .myList(page: _page + 1, limit: config.defaultPageSize);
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

  Future<void> _markRead(AppNotification notification) async {
    if (notification.isRead) return;
    try {
      await ref
          .read(notificationsRemoteDatasourceProvider)
          .markRead(notification.id);
      if (!mounted) return;
      setState(() {
        final idx = _items.indexWhere((n) => n.id == notification.id);
        if (idx != -1) _items[idx] = _items[idx].copyWithRead();
      });
      ref.invalidate(unreadCountProvider);
    } on Object catch (_) {
      // ignore
    }
  }

  Future<void> _readAll() async {
    try {
      await ref.read(notificationsRemoteDatasourceProvider).readAll();
      if (!mounted) return;
      setState(() {
        for (var i = 0; i < _items.length; i++) {
          if (!_items[i].isRead) {
            _items[i] = _items[i].copyWithRead();
          }
        }
      });
      ref.invalidate(unreadCountProvider);
    } on Object catch (_) {
      // ignore
    }
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _items.where((n) => !n.isRead).length;
    final total = _items.length;

    return AppScaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _NotificationsTopBar(
              unreadCount: unreadCount,
              total: total,
              onReadAll: unreadCount > 0 ? _readAll : null,
            ),
            Expanded(
              child: _error != null && _items.isEmpty
                  ? AppErrorView(
                      message: 'Не удалось загрузить',
                      onRetry: _loadFirst,
                    )
                  : _items.isEmpty && _loading
                      ? const DsSkeletonList()
                      : _items.isEmpty
                          ? const AppEmptyState(
                              title: 'Нет уведомлений',
                              mascot: DsMascotEmotion.happy,
                            )
                          : RefreshIndicator(
                              onRefresh: _loadFirst,
                              child: _buildGroupedList(),
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupedList() {
    // Group notifications into Сегодня / Вчера / Ранее buckets while
    // preserving original load order. We still emit the page-more loader
    // as the last synthetic entry so pagination keeps working.
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    final buckets = <String, List<AppNotification>>{
      'Сегодня': [],
      'Вчера': [],
      'Ранее': [],
    };
    for (final n in _items) {
      final created = n.createdAt.toLocal();
      final key = DateTime(created.year, created.month, created.day);
      if (key == today) {
        buckets['Сегодня']!.add(n);
      } else if (key == yesterday) {
        buckets['Вчера']!.add(n);
      } else {
        buckets['Ранее']!.add(n);
      }
    }

    final children = <Widget>[];
    var flatIndex = 0;
    for (final entry in buckets.entries) {
      if (entry.value.isEmpty) continue;
      children.add(_SectionHead(title: entry.key));
      for (final n in entry.value) {
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: DsMotion.fadeUp(
              delay: DsMotion.stagger(flatIndex, ms: 35),
              child: _NotificationCard(
                notification: n,
                onTap: () => _markRead(n),
              ),
            ),
          ),
        );
        flatIndex++;
      }
    }
    if (_hasMore) {
      children.add(
        const Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: AppLoadingView(),
        ),
      );
    } else if (_items.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.xl,
            horizontal: AppSpacing.lg,
          ),
          child: Center(
            child: Text(
              'Это все уведомления',
              style: AppTypography.caption.copyWith(color: AppColors.darkGrey),
            ),
          ),
        ),
      );
    }

    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: children,
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// TOP BAR
// ═══════════════════════════════════════════════════════════════════

class _NotificationsTopBar extends StatelessWidget {
  const _NotificationsTopBar({
    required this.unreadCount,
    required this.total,
    required this.onReadAll,
  });

  final int unreadCount;
  final int total;
  final VoidCallback? onReadAll;

  @override
  Widget build(BuildContext context) {
    final subtitle = unreadCount > 0
        ? '$unreadCount непрочитанных · $total всего'
        : '$total уведомлений';

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          _RoundIcon(
            icon: Icons.chevron_left_rounded,
            onTap: () => dsDefaultBack(context),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Уведомления',
                  style: AppTypography.headingLG.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: AppColors.black,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.caption.copyWith(
                    color: AppColors.darkGrey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (onReadAll != null)
            DsPressable(
              onTap: onReadAll,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: AppColors.black,
                  borderRadius: AppRadii.borderFull,
                ),
                child: Text(
                  'Прочитать',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.yellow,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.cloud,
          borderRadius: BorderRadius.circular(AppRadii.sm),
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: 18, color: AppColors.black),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// SECTION HEAD
// ═══════════════════════════════════════════════════════════════════

class _SectionHead extends StatelessWidget {
  const _SectionHead({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Text(
        title.toUpperCase(),
        style: AppTypography.caption.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: AppColors.darkGrey,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// NOTIFICATION CARD
// ═══════════════════════════════════════════════════════════════════

/// Picks an (icon, bg, fg) triple for the colored square based on the
/// backend notification `type`. Keeps parity with the web mockup palette.
({IconData icon, Color bg, Color fg}) _notifPalette(String type) {
  final t = type.toLowerCase();
  if (t.contains('master_assigned') || t.contains('found')) {
    return (
      icon: Icons.person_search_rounded,
      bg: AppColors.statusFoundBg,
      fg: AppColors.statusFoundFg,
    );
  }
  if (t.contains('arrived') || t.contains('soon') || t.contains('on_way')) {
    return (
      icon: Icons.local_shipping_outlined,
      bg: AppColors.statusSoonBg,
      fg: AppColors.statusSoonFg,
    );
  }
  if (t.contains('accepted') || t.contains('created') || t.contains('new')) {
    return (
      icon: Icons.task_alt_rounded,
      bg: AppColors.statusAcceptedBg,
      fg: AppColors.statusAcceptedFg,
    );
  }
  if (t.contains('done') ||
      t.contains('completed') ||
      t.contains('review')) {
    return (
      icon: Icons.check_rounded,
      bg: AppColors.statusDoneBg,
      fg: AppColors.statusDoneFg,
    );
  }
  if (t.contains('promo') || t.contains('discount')) {
    return (
      icon: Icons.local_offer_rounded,
      bg: AppColors.yellow,
      fg: AppColors.black,
    );
  }
  if (t.contains('system') || t.contains('update')) {
    return (
      icon: Icons.info_outline_rounded,
      bg: AppColors.cloud,
      fg: AppColors.black,
    );
  }
  if (t.contains('order') || t.contains('delivery')) {
    return (
      icon: Icons.shopping_bag_outlined,
      bg: AppColors.black,
      fg: AppColors.yellow,
    );
  }
  return (
    icon: Icons.notifications_none_rounded,
    bg: AppColors.cloud,
    fg: AppColors.black,
  );
}

String _notifTime(DateTime createdAt) {
  final local = createdAt.toLocal();
  final now = DateTime.now();
  final diff = now.difference(local);
  if (diff.inMinutes < 1) return 'только что';
  if (diff.inMinutes < 60) return '${diff.inMinutes} мин назад';
  final sameDay = now.year == local.year &&
      now.month == local.month &&
      now.day == local.day;
  if (sameDay) return DateFormat('HH:mm').format(local);
  final yesterday = now.subtract(const Duration(days: 1));
  final sameYesterday = yesterday.year == local.year &&
      yesterday.month == local.month &&
      yesterday.day == local.day;
  if (sameYesterday) {
    return 'Вчера · ${DateFormat('HH:mm').format(local)}';
  }
  return DateFormat('d MMM · HH:mm', 'ru').format(local);
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.notification,
    required this.onTap,
  });

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = _notifPalette(notification.type);
    final isUnread = !notification.isRead;

    return DsPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          gradient: isUnread
              ? const LinearGradient(
                  begin: Alignment(-0.7, -1),
                  end: Alignment(0.7, 1),
                  colors: [Color(0xFFFDFAAC), Color(0xFFFEF6C7)],
                )
              : null,
          color: isUnread ? null : AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(
            color: isUnread ? AppColors.yellow : AppColors.mist,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: palette.bg,
                borderRadius: BorderRadius.circular(AppRadii.sm),
              ),
              alignment: Alignment.center,
              child: Icon(palette.icon, size: 20, color: palette.fg),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (notification.title != null)
                    Text(
                      notification.title!,
                      style: AppTypography.bodyMD.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.black,
                        height: 1.3,
                      ),
                    ),
                  if (notification.body != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      notification.body!,
                      style: AppTypography.bodySM.copyWith(
                        color: AppColors.darkGrey,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 5),
                  Text(
                    _notifTime(notification.createdAt),
                    style: AppTypography.caption.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkGrey,
                    ),
                  ),
                ],
              ),
            ),
            if (isUnread) ...[
              const SizedBox(width: AppSpacing.xs),
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(top: 6),
                decoration: BoxDecoration(
                  color: AppColors.yellow,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.yellow.withValues(alpha: 0.6),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
