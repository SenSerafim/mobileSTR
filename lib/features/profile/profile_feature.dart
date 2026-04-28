import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:str_mobile/core/config/app_endpoints.dart';
import 'package:str_mobile/core/error/failure_mapper.dart';
import 'package:str_mobile/core/error/failure_messages.dart';
import 'package:str_mobile/core/network/dio_client.dart';
import 'package:str_mobile/core/notifications/fcm_providers.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/router/auth_state_provider.dart';
import 'package:str_mobile/core/storage/prefs.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_durations.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/features/auth/auth_feature.dart';
import 'package:str_mobile/features/chat/chat_feature.dart';
import 'package:str_mobile/features/notifications/notifications_feature.dart';
import 'package:str_mobile/features/profile/data/profile_stats_provider.dart';
import 'package:str_mobile/features/profile/widgets/active_order_card.dart';
import 'package:str_mobile/features/profile/widgets/live_stat_strip.dart';
import 'package:str_mobile/features/profile/widgets/profile_hero_dark.dart';
import 'package:str_mobile/shared/widgets/app_button.dart';
import 'package:str_mobile/shared/widgets/app_empty_state.dart';
import 'package:str_mobile/shared/widgets/app_error_view.dart';
import 'package:str_mobile/shared/widgets/app_input.dart';
import 'package:str_mobile/shared/widgets/app_loading_view.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

// ═══════════════════════════════════════════════════════════════════
// DOMAIN
// ═══════════════════════════════════════════════════════════════════

@immutable
class UserProfile {
  const UserProfile({
    required this.id,
    required this.phone,
    required this.role,
    this.name,
    this.email,
    this.birthday,
    this.cityId,
    this.avatarUrl,
    this.phoneVerified = false,
    this.emailVerified = false,
    this.agreementAcceptedAt,
    this.lastLogin,
    this.createdAt,
    this.isBlocked = false,
    this.franchiseId,
    this.masterProfile,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Profile response missing id');
    }
    return UserProfile(
      id: id,
      phone: (json['phone'] ?? '') as String,
      role: (json['role'] ?? 'client') as String,
      name: json['name'] as String?,
      email: json['email'] as String?,
      birthday: json['birthday'] as String?,
      cityId: json['cityId'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      phoneVerified: _bool(json['phoneVerified']) ?? false,
      emailVerified: _bool(json['emailVerified']) ?? false,
      agreementAcceptedAt: _date(json['agreementAcceptedAt']),
      lastLogin: _date(json['lastLogin']),
      createdAt: _date(json['createdAt']),
      isBlocked: _bool(json['isBlocked']) ?? false,
      franchiseId: json['franchiseId'] as String?,
      masterProfile: json['masterProfile'] is Map<String, dynamic>
          ? MasterProfileBrief.fromJson(
              json['masterProfile'] as Map<String, dynamic>,
            )
          : null,
    );
  }

  final String id;
  final String phone;
  final String role;
  final String? name;
  final String? email;
  final String? birthday;
  final String? cityId;
  final String? avatarUrl;
  final bool phoneVerified;
  final bool emailVerified;
  final DateTime? agreementAcceptedAt;
  final DateTime? lastLogin;
  final DateTime? createdAt;
  final bool isBlocked;
  final String? franchiseId;
  final MasterProfileBrief? masterProfile;

  bool get isMaster => role == 'master' || masterProfile != null;
  bool get hasAcceptedTerms => agreementAcceptedAt != null;
}

// Helpers tolerate both ISO strings and millisecond timestamps that the
// backend can emit depending on the serializer (TypeORM column vs JSON).
DateTime? _date(dynamic v) {
  if (v == null) return null;
  if (v is String) return DateTime.tryParse(v);
  if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
  return null;
}

bool? _bool(dynamic v) {
  if (v == null) return null;
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v == 'true' || v == '1';
  return null;
}

@immutable
class MasterProfileBrief {
  const MasterProfileBrief({
    required this.id,
    required this.specializations,
    required this.verificationStatus,
    required this.rating,
    required this.reviewsCount,
    this.about,
    this.documents = const [],
  });

  factory MasterProfileBrief.fromJson(Map<String, dynamic> json) {
    final docsJson = json['documents'];
    return MasterProfileBrief(
      id: (json['id'] ?? '') as String,
      specializations:
          (json['specializations'] as List?)?.cast<String>() ?? const [],
      verificationStatus: (json['verificationStatus'] ?? 'pending') as String,
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      reviewsCount: (json['reviewsCount'] as num?)?.toInt() ?? 0,
      about: json['about'] as String?,
      documents: docsJson is List
          ? docsJson
              .whereType<Map<String, dynamic>>()
              .map(VerificationDocument.fromJson)
              .toList(growable: false)
          : const [],
    );
  }

  final String id;
  final List<String> specializations;

  /// One of: pending | pending_docs | docs_verified | active | rejected.
  /// See `services/user-service/src/entities/master-profile.entity.ts`.
  final String verificationStatus;
  final double rating;
  final int reviewsCount;
  final String? about;
  final List<VerificationDocument> documents;

  bool get isActive => verificationStatus == 'active';
  bool get isPending =>
      verificationStatus == 'pending' || verificationStatus == 'pending_docs';
}

@immutable
class VerificationDocument {
  const VerificationDocument({
    required this.id,
    required this.type,
    required this.fileUrl,
    required this.status,
    this.reviewComment,
  });

  factory VerificationDocument.fromJson(Map<String, dynamic> json) {
    return VerificationDocument(
      id: (json['id'] ?? '') as String,
      type: (json['type'] ?? '') as String, // 'passport' | 'inn'
      fileUrl: (json['fileUrl'] ?? '') as String,
      status: (json['status'] ?? 'pending') as String,
      reviewComment: json['reviewComment'] as String?,
    );
  }

  final String id;
  final String type;
  final String fileUrl;

  /// One of: pending | approved | rejected.
  final String status;
  final String? reviewComment;
}

// ═══════════════════════════════════════════════════════════════════
// DATA LAYER
// ═══════════════════════════════════════════════════════════════════

class ProfileRemoteDatasource {
  ProfileRemoteDatasource(this._dio);
  final Dio _dio;

  /// Backend profile responses come wrapped in a `{ data: {...} }` envelope
  /// (see `services/user-service/src/modules/profile/profile.controller.ts`).
  /// Tolerate both shapes so a future refactor on either side doesn't break.
  Map<String, dynamic> _unwrap(dynamic body) {
    final map = body as Map<String, dynamic>;
    final data = map['data'];
    if (data is Map<String, dynamic>) return data;
    return map;
  }

  Future<UserProfile> me() async {
    final res = await _dio.get<dynamic>(UserEndpoints.me);
    return UserProfile.fromJson(_unwrap(res.data));
  }

  Future<UserProfile> updateMe({
    String? name,
    String? email,
    String? birthday,
    String? avatarUrl,
    String? about,
  }) async {
    // Backend validates `email` with @IsEmail() and `birthday` with
    // @IsDateString() — passing an empty string causes HTTP 400. Trim and
    // drop empty values so the user can clear the form field without hitting
    // validation errors.
    String? clean(String? v) {
      if (v == null) return null;
      final trimmed = v.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    final payload = <String, dynamic>{
      if (clean(name) != null) 'name': clean(name),
      if (clean(email) != null) 'email': clean(email),
      if (clean(birthday) != null) 'birthday': clean(birthday),
      if (clean(avatarUrl) != null) 'avatarUrl': clean(avatarUrl),
      if (clean(about) != null) 'about': clean(about),
    };

    final res = await _dio.put<dynamic>(UserEndpoints.me, data: payload);
    return UserProfile.fromJson(_unwrap(res.data));
  }

  // NOTE: avatar upload is intentionally not exposed from the UI today.
  // The backend stub returns a placeholder presigned URL
  // (`https://storage.example.com/...?presigned=placeholder`, see
  // `services/user-service/src/modules/upload/upload.controller.ts:36`,
  // marked `// TODO: implement S3 presigned URL generation`). PUTting
  // the chosen image at that fake host fails silently and leaves the
  // user with no feedback.
  //
  // Once Yandex Object Storage ships server-side, restore the
  // `requestUploadUrl` + `uploadAvatar` helpers and re-attach the
  // tap-to-upload bottom sheet in `ProfileHeroDark`.
}

final profileRemoteDatasourceProvider = Provider<ProfileRemoteDatasource>(
  (ref) => ProfileRemoteDatasource(ref.watch(dioProvider)),
);

/// Profile is accessed from several tabs, so we keep it alive while the user
/// interacts with the app. Automatic refresh happens on pull-to-refresh or
/// after `updateMe`. Cancellation after 5 min of inactivity releases memory.
final profileProvider = FutureProvider<UserProfile>((ref) async {
  final link = ref.keepAlive();
  var releaseTimer = Timer(const Duration(minutes: 5), link.close);
  ref
    ..onDispose(releaseTimer.cancel)
    ..onCancel(() {
      releaseTimer.cancel();
      releaseTimer = Timer(const Duration(minutes: 5), link.close);
    })
    ..onResume(releaseTimer.cancel);
  return ref.watch(profileRemoteDatasourceProvider).me();
});

// ═══════════════════════════════════════════════════════════════════
// PROFILE PAGE
// ═══════════════════════════════════════════════════════════════════

class ProfileFeaturePage extends ConsumerWidget {
  const ProfileFeaturePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(profileProvider);
    final authState = ref.watch(minimalAuthStateProvider);

    return AppScaffold(
      backgroundColor: AppColors.pageBg,
      body: authState != MinimalAuthState.authenticated
          ? Column(
              children: [
                const SafeArea(
                  bottom: false,
                  child: DsPageHero(
                    title: 'Профиль',
                    subtitle: 'Войдите, чтобы управлять заказами и адресами',
                  ),
                ),
                Expanded(
                  child: AppEmptyState(
                    title: 'Войдите в аккаунт',
                    message: 'Чтобы управлять профилем, войдите',
                    action: DsPrimaryButton(
                      label: 'Войти',
                      onPressed: () =>
                          context.goNamed(AppRoutes.authLoginName),
                    ),
                  ),
                ),
              ],
            )
          : async.when(
              loading: () => const AppLoadingView(),
              error: (_, __) => AppErrorView(
                message: 'Не удалось загрузить профиль',
                onRetry: () => ref.invalidate(profileProvider),
              ),
              data: (user) => _ProfileBody(user: user),
            ),
    );
  }
}

/// Authenticated profile screen body. Extracted so we can use a Consumer
/// for the unread-count badge without rebuilding the hero on every poll.
class _ProfileBody extends ConsumerWidget {
  const _ProfileBody({required this.user});
  final UserProfile user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadAsync = ref.watch(unreadCountProvider);
    final unread = unreadAsync.valueOrNull ?? 0;
    final activeAsync = ref.watch(activeRequestProvider);
    final hasActive = activeAsync.valueOrNull != null;

    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(profileProvider)
          ..invalidate(myProfileStatsProvider)
          ..invalidate(activeRequestProvider)
          ..invalidate(unreadCountProvider);
        await Future<void>.delayed(dsDuration(context, AppDurations.slow));
      },
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          ProfileHeroDark(user: user),
          const SizedBox(height: AppSpacing.md),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: LiveStatStrip(),
          ),
          if (hasActive) ...[
            const _ProfileSectionCaption(title: 'Сейчас в работе'),
            const ActiveOrderCard(),
          ],
          const _ProfileSectionCaption(title: 'Активность'),
          _ProfileMenu(
            items: [
              _ProfileMenuItem(
                icon: Icons.assignment_outlined,
                label: 'Мои заявки',
                tone: _MenuIconTone.yellow,
                onTap: () => context.goNamed(AppRoutes.requestsName),
              ),
              _ProfileMenuItem(
                icon: Icons.receipt_long_outlined,
                label: 'Мои заказы',
                tone: _MenuIconTone.yellow,
                onTap: () => context.pushNamed(AppRoutes.ordersName),
              ),
              _ProfileMenuItem(
                icon: Icons.favorite_border_rounded,
                label: 'Избранное',
                tone: _MenuIconTone.red,
                onTap: () => context.pushNamed(AppRoutes.favoritesName),
              ),
              _ProfileMenuItem(
                icon: Icons.star_outline_rounded,
                label: 'Отзывы клиентов',
                tone: _MenuIconTone.yellow,
                onTap: () =>
                    context.pushNamed(AppRoutes.publicReviewsName),
              ),
            ],
          ),
          const _ProfileSectionCaption(title: 'Город и доставка'),
          _ProfileMenu(
            items: [
              _ProfileMenuItem(
                icon: Icons.place_outlined,
                label: 'Мой город',
                onTap: () => context.pushNamed(AppRoutes.cityPickerName),
              ),
              _ProfileMenuItem(
                icon: Icons.location_on_outlined,
                label: 'Мои адреса',
                onTap: () => context.pushNamed(AppRoutes.addressesName),
              ),
            ],
          ),
          const _ProfileSectionCaption(title: 'Связь'),
          _ProfileMenu(
            items: [
              _ProfileMenuItem(
                icon: Icons.notifications_none_rounded,
                label: 'Уведомления',
                badge: unread > 0 ? unread.toString() : null,
                onTap: () =>
                    context.pushNamed(AppRoutes.notificationsName),
              ),
              _ProfileMenuItem(
                icon: Icons.support_agent_rounded,
                label: 'Поддержка',
                tone: _MenuIconTone.yellow,
                onTap: () => _openSupportChat(context, ref),
              ),
              _ProfileMenuItem(
                icon: Icons.chat_bubble_outline_rounded,
                label: 'Все чаты',
                onTap: () => context.goNamed(AppRoutes.chatName),
              ),
            ],
          ),
          const _ProfileSectionCaption(title: 'Аккаунт и безопасность'),
          _ProfileMenu(
            items: [
              _ProfileMenuItem(
                icon: Icons.person_outline_rounded,
                label: 'Личные данные',
                onTap: () => context.pushNamed(AppRoutes.editProfileName),
              ),
              _ProfileMenuItem(
                icon: Icons.lock_outline_rounded,
                label: 'Сменить пароль',
                onTap: () =>
                    context.pushNamed(AppRoutes.changePasswordName),
              ),
              _ProfileMenuItem(
                icon: Icons.engineering_outlined,
                label: user.masterProfile == null
                    ? 'Стать мастером'
                    : 'Мой кабинет мастера',
                tone: _MenuIconTone.dark,
                onTap: () => context.pushNamed(
                  user.masterProfile == null
                      ? AppRoutes.becomeMasterName
                      : AppRoutes.masterDashboardName,
                ),
              ),
              _ProfileMenuItem(
                icon: Icons.delete_outline_rounded,
                label: 'Удалить аккаунт',
                tone: _MenuIconTone.red,
                onTap: () => _confirmDeleteAccount(context, ref),
              ),
            ],
          ),
          const _ProfileSectionCaption(title: 'Настройки'),
          _ProfileMenu(
            items: [
              _ProfileMenuItem(
                icon: Icons.settings_outlined,
                label: 'Настройки приложения',
                onTap: () => context.pushNamed(AppRoutes.settingsName),
              ),
              _ProfileMenuItem(
                icon: Icons.gavel_rounded,
                label: 'Договор оферты',
                onTap: () => context.pushNamed(AppRoutes.legalOfferName),
              ),
              _ProfileMenuItem(
                icon: Icons.privacy_tip_outlined,
                label: 'Политика конфиденциальности',
                onTap: () => context.pushNamed(AppRoutes.legalPrivacyName),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: _LogoutButton(
              onTap: () => _confirmLogout(context, ref),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const _ProfileFooter(),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}

/// Opens (or finds) the support chat room and pushes the chat-room screen.
/// The backend resolves the recipient (city franchisee or super-admin)
/// itself — see `services/chat-service/.../chat.controller.ts:55`.
Future<void> _openSupportChat(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final room =
        await ref.read(chatRemoteDatasourceProvider).openSupportRoom();
    if (!context.mounted) return;
    // chatRoomName lives in the chat shell branch — `pushNamed` from the
    // profile branch would collide with the cross-branch navigator stack.
    // `goNamed` switches the active StatefulShellBranch, which is exactly
    // what the user expects when they tap "Поддержка".
    context.goNamed(
      AppRoutes.chatRoomName,
      pathParameters: {'roomId': room.id},
    );
  } on Object {
    messenger.showSnackBar(
      const SnackBar(content: Text('Не удалось открыть поддержку')),
    );
  }
}

Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Выйти из аккаунта?'),
      content: const Text(
        'Вы сможете снова войти по номеру или паролю.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Отмена'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Выйти'),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  await ref.read(authControllerProvider.notifier).logout();
  if (!context.mounted) return;
  context.goNamed(AppRoutes.authLoginName);
}

/// "Delete account" is a stub today — backend has no `DELETE /users/me`.
/// The dialog redirects the user to support chat so we don't drop the
/// thread; replace this with a real call once the endpoint lands.
Future<void> _confirmDeleteAccount(
  BuildContext context,
  WidgetRef ref,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Удалить аккаунт'),
      content: const Text(
        'Функция в разработке. Чтобы удалить аккаунт прямо сейчас, '
        'напишите нам в поддержку — мы решим вопрос за один день.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Отмена'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('В поддержку'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  await _openSupportChat(context, ref);
}

class _ProfileSectionCaption extends StatelessWidget {
  const _ProfileSectionCaption({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 14,
            decoration: BoxDecoration(
              color: AppColors.yellow,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title.toUpperCase(),
            style: AppTypography.caption.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: AppColors.black,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

enum _MenuIconTone { neutral, yellow, red, dark }

class _ProfileMenuItem {
  const _ProfileMenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.tone = _MenuIconTone.neutral,
    this.badge,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final _MenuIconTone tone;

  /// Optional pill rendered before the chevron — e.g. unread-count
  /// counter on the «Уведомления» row. Empty string = no badge.
  final String? badge;
}

class _ProfileMenu extends StatelessWidget {
  const _ProfileMenu({required this.items});
  final List<_ProfileMenuItem> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.mist),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.cloud),
            _ProfileMenuRow(item: items[i]),
          ],
        ],
      ),
    );
  }
}

class _ProfileMenuRow extends StatelessWidget {
  const _ProfileMenuRow({required this.item});
  final _ProfileMenuItem item;

  ({Color bg, Color fg}) get _iconColors {
    switch (item.tone) {
      case _MenuIconTone.yellow:
        return (bg: AppColors.yellow, fg: AppColors.black);
      case _MenuIconTone.red:
        return (bg: AppColors.dangerBg, fg: AppColors.danger);
      case _MenuIconTone.dark:
        return (bg: AppColors.black, fg: AppColors.yellow);
      case _MenuIconTone.neutral:
        return (bg: AppColors.cloud, fg: AppColors.black);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _iconColors;
    return InkWell(
      onTap: item.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: c.bg,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Icon(item.icon, size: 18, color: c.fg),
            ),
            const SizedBox(width: AppSpacing.sm + 2),
            Expanded(
              child: Text(
                item.label,
                style: AppTypography.bodyMD.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (item.badge != null && item.badge!.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: AppColors.danger,
                  borderRadius: AppRadii.borderFull,
                ),
                child: Text(
                  item.badge!,
                  style: AppTypography.caption.copyWith(
                    color: AppColors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
            ],
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: AppColors.lightGrey,
            ),
          ],
        ),
      ),
    );
  }
}

class _LogoutButton extends StatelessWidget {
  const _LogoutButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.dangerBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.logout_rounded,
                size: 16,
                color: AppColors.danger,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Выйти из аккаунта',
                style: AppTypography.headingSM.copyWith(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Footer with the real app version (read once at build time via
/// `package_info_plus`) plus a quiet brand byline. Falls back to "—"
/// while the version future resolves so layout never jumps.
class _ProfileFooter extends ConsumerWidget {
  const _ProfileFooter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(_appVersionProvider).valueOrNull ?? '—';
    return Center(
      child: Text(
        'STR Mobile v$version  ·  Choice Studio 2026',
        style: const TextStyle(
          fontSize: 11,
          color: AppColors.lightGrey,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// One-time fetch of `version+build` so the footer never blocks the UI.
final _appVersionProvider = FutureProvider<String>((ref) async {
  // package_info_plus is already a transitive dep via firebase_*; no need
  // to add anything new. If the lookup fails (rare), the footer hides
  // the version silently — see fallback in [_ProfileFooter].
  try {
    final info = await _PackageInfoCompat.read();
    return info;
  } on Object {
    return '—';
  }
});

/// Tiny indirection so we don't pull `package_info_plus` symbols into the
/// rest of the file. Single call site = single import to manage.
class _PackageInfoCompat {
  static Future<String> read() async {
    final info = await PackageInfo.fromPlatform();
    return '${info.version}+${info.buildNumber}';
  }
}

// ═══════════════════════════════════════════════════════════════════
// EDIT PROFILE PAGE
// ═══════════════════════════════════════════════════════════════════

class EditProfileFeaturePage extends ConsumerStatefulWidget {
  const EditProfileFeaturePage({super.key});

  @override
  ConsumerState<EditProfileFeaturePage> createState() =>
      _EditProfileFeaturePageState();
}

class _EditProfileFeaturePageState
    extends ConsumerState<EditProfileFeaturePage> {
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _birthday;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = ref.read(profileProvider).valueOrNull;
    _name = TextEditingController(text: user?.name ?? '');
    _email = TextEditingController(text: user?.email ?? '');
    _birthday = TextEditingController(text: user?.birthday ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _birthday.dispose();
    super.dispose();
  }

  Future<void> _pickBirthday() async {
    DateTime? initial;
    if (_birthday.text.isNotEmpty) {
      initial = DateTime.tryParse(_birthday.text);
    }
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
      initialDate: initial ?? DateTime(2000, 1, 1),
    );
    if (picked == null) return;
    final iso =
        '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    setState(() => _birthday.text = iso);
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final emailError = validateOptionalEmail(email);
    if (emailError != null) {
      setState(() => _error = emailError);
      return;
    }
    final name = _name.text.trim();
    if (name.isNotEmpty) {
      final nameError = validateName(name);
      if (nameError != null) {
        setState(() => _error = nameError);
        return;
      }
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(profileRemoteDatasourceProvider).updateMe(
            name: _name.text,
            email: _email.text,
            birthday: _birthday.text,
          );
      if (!mounted) return;
      ref.invalidate(profileProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Профиль обновлён')),
      );
      context.pop();
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _error = failureMessage(
          mapException(e),
          fallback: 'Не удалось сохранить',
        );
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      appBar: const DsAppBar(title: 'Личные данные'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppInput(controller: _name, label: 'Имя'),
            const SizedBox(height: AppSpacing.md),
            AppInput(
              controller: _email,
              label: 'Email',
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: AppSpacing.md),
            InkWell(
              onTap: _pickBirthday,
              borderRadius: BorderRadius.circular(8),
              child: IgnorePointer(
                child: AppInput(
                  controller: _birthday,
                  label: 'Дата рождения',
                  hint: 'ГГГГ-ММ-ДД',
                  trailing:
                      const Icon(Icons.calendar_today_outlined, size: 20),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Text(
                  _error!,
                  style: AppTypography.bodySM
                      .copyWith(color: AppColors.danger),
                ),
              ),
            AppButton(
              label: 'Сохранить',
              onPressed: _submitting ? null : _submit,
              isLoading: _submitting,
              size: AppButtonSize.lg,
              fullWidth: true,
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// SETTINGS PAGE
// ═══════════════════════════════════════════════════════════════════

class SettingsFeaturePage extends ConsumerStatefulWidget {
  const SettingsFeaturePage({super.key});

  @override
  ConsumerState<SettingsFeaturePage> createState() =>
      _SettingsFeaturePageState();
}

class _SettingsFeaturePageState extends ConsumerState<SettingsFeaturePage> {
  late bool _push;
  late bool _email;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(prefsProvider);
    _push = prefs.pushEnabled;
    _email = prefs.emailDigestEnabled;
  }

  /// Toggle persistence + FCM token lifecycle in lock-step. Disabling means
  /// "stop pushes immediately, including from this device" — so we must
  /// unregister the FCM token on the backend, otherwise the user keeps
  /// receiving notifications until the token rotates. Enabling re-runs
  /// `init()` which re-fetches the token and registers it.
  Future<void> _setPushEnabled(bool v) async {
    setState(() => _push = v);
    ref.read(prefsProvider).pushEnabled = v;
    final fcm = ref.read(fcmServiceProvider);
    try {
      if (v) {
        await fcm.init();
      } else {
        await fcm.onLogout();
      }
    } on Object {
      // Failure is non-fatal — preference stays, FCM will reconcile on
      // next app launch.
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final version = ref.watch(_appVersionProvider).valueOrNull ?? '—';

    return AppScaffold(
      appBar: const DsAppBar(title: 'Настройки'),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          _SettingsSection(
            title: 'Внешний вид',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Тема', style: AppTypography.bodySM),
                const SizedBox(height: AppSpacing.xs),
                SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('Система'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text('Светлая'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text('Тёмная'),
                    ),
                  ],
                  selected: {themeMode},
                  onSelectionChanged: (s) =>
                      ref.read(themeModeProvider.notifier).set(s.first),
                ),
              ],
            ),
          ),
          _SettingsSection(
            title: 'Уведомления',
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Push-уведомления'),
                  subtitle: const Text(
                    'Статусы заявок, сообщения от мастера',
                  ),
                  value: _push,
                  onChanged: _setPushEnabled,
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Email-дайджест'),
                  subtitle: const Text('Раз в неделю, можно отписаться'),
                  value: _email,
                  onChanged: (v) {
                    setState(() => _email = v);
                    ref.read(prefsProvider).emailDigestEnabled = v;
                  },
                ),
              ],
            ),
          ),
          _SettingsSection(
            title: 'Язык',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Русский'),
                  ),
                  Text(
                    'Скоро: en',
                    style: AppTypography.caption
                        .copyWith(color: AppColors.lightGrey),
                  ),
                ],
              ),
            ),
          ),
          _SettingsSection(
            title: 'О приложении',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.gavel_rounded),
                  title: const Text('Договор оферты'),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.lightGrey,
                  ),
                  onTap: () =>
                      context.pushNamed(AppRoutes.legalOfferName),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Политика конфиденциальности'),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.lightGrey,
                  ),
                  onTap: () =>
                      context.pushNamed(AppRoutes.legalPrivacyName),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'STR Mobile v$version',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.lightGrey,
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

/// Visual grouping for setting blocks. Title in muted caps, white card,
/// no shadow — keeps the screen calm and dense.
class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xs,
              0,
              AppSpacing.xs,
              AppSpacing.xs,
            ),
            child: Text(
              title.toUpperCase(),
              style: AppTypography.caption.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: AppColors.darkGrey,
                letterSpacing: 1.2,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(color: AppColors.mist),
            ),
            child: child,
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// ADDRESSES / FAVORITES
// ═══════════════════════════════════════════════════════════════════

class AddressesFeaturePage extends StatelessWidget {
  const AddressesFeaturePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppScaffold(
      appBar: DsAppBar(title: 'Мои адреса'),
      body: AppEmptyState(
        title: 'Нет сохранённых адресов',
        message: 'Адрес будет предложен при оформлении заказа',
        icon: Icons.place_outlined,
      ),
    );
  }
}

class FavoritesFeaturePage extends StatefulWidget {
  const FavoritesFeaturePage({super.key});

  @override
  State<FavoritesFeaturePage> createState() => _FavoritesFeaturePageState();
}

class _FavoritesFeaturePageState extends State<FavoritesFeaturePage> {
  int _tab = 0; // 0=товары, 1=мастера
  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: AppColors.pageBg,
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  DsPressable(
                    onTap: () => dsDefaultBack(context),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.cloud,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.chevron_left_rounded,
                        size: 18,
                        color: AppColors.black,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Избранное',
                          style: AppTypography.headingLG.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          '24 товара · 4 мастера',
                          style: AppTypography.caption.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.darkGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.cloud,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.tune_rounded,
                      size: 18,
                      color: AppColors.black,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Seg
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.cloud,
                borderRadius: AppRadii.borderFull,
              ),
              child: Row(
                children: [
                  _FavSegBtn(
                    label: 'Товары',
                    count: '24',
                    active: _tab == 0,
                    onTap: () => setState(() => _tab = 0),
                  ),
                  _FavSegBtn(
                    label: 'Мастера',
                    count: '4',
                    active: _tab == 1,
                    onTap: () => setState(() => _tab = 1),
                  ),
                ],
              ),
            ),
          ),
          // Filters
          SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm + 2,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              children: [
                _FavFilterChip(
                  label: 'Всё',
                  active: _filter == 0,
                  onTap: () => setState(() => _filter = 0),
                ),
                const SizedBox(width: AppSpacing.xs),
                _FavFilterChip(
                  label: 'В наличии · 18',
                  active: _filter == 1,
                  onTap: () => setState(() => _filter = 1),
                ),
                const SizedBox(width: AppSpacing.xs),
                _FavFilterChip(
                  label: 'Со скидкой · 6',
                  active: _filter == 2,
                  onTap: () => setState(() => _filter = 2),
                ),
                const SizedBox(width: AppSpacing.xs),
                _FavFilterChip(
                  label: 'Подешевели',
                  active: _filter == 3,
                  onTap: () => setState(() => _filter = 3),
                ),
              ],
            ),
          ),
          Expanded(
            child: AppEmptyState(
              title: _tab == 0 ? 'Пока без избранного' : 'Нет избранных мастеров',
              message: _tab == 0
                  ? 'Отмечайте товары, чтобы вернуться к ним позже'
                  : 'Добавьте мастера в избранное, чтобы быстрее вызвать',
              icon: _tab == 0
                  ? Icons.favorite_border_rounded
                  : Icons.person_search_rounded,
            ),
          ),
        ],
      ),
    );
  }
}

class _FavSegBtn extends StatelessWidget {
  const _FavSegBtn({
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
  });
  final String label;
  final String count;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: DsPressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? AppColors.black : Colors.transparent,
            borderRadius: AppRadii.borderFull,
            boxShadow: active
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: AppTypography.caption.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: active ? AppColors.white : AppColors.darkGrey,
                ),
              ),
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 1,
                ),
                decoration: BoxDecoration(
                  color: active
                      ? AppColors.yellow
                      : AppColors.black.withValues(alpha: 0.08),
                  borderRadius: AppRadii.borderFull,
                ),
                child: Text(
                  count,
                  style: AppTypography.caption.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: active ? AppColors.black : AppColors.darkGrey,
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

class _FavFilterChip extends StatelessWidget {
  const _FavFilterChip({
    required this.label,
    required this.active,
    required this.onTap,
  });
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: active ? AppColors.yellow : AppColors.cloud,
          borderRadius: AppRadii.borderFull,
          boxShadow: active
              ? [
                  BoxShadow(
                    color: AppColors.yellow.withValues(alpha: 0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: AppTypography.caption.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.black,
          ),
        ),
      ),
    );
  }
}
