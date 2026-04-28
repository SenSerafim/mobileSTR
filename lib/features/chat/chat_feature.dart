import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:str_mobile/core/config/app_constants.dart';
import 'package:str_mobile/core/config/app_endpoints.dart';
import 'package:str_mobile/core/motion/ds_motion.dart';
import 'package:str_mobile/core/network/dio_client.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_durations.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/features/profile/profile_feature.dart';
import 'package:str_mobile/shared/widgets/app_empty_state.dart';
import 'package:str_mobile/shared/widgets/app_error_view.dart';
import 'package:str_mobile/shared/widgets/app_loading_view.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

// ═══════════════════════════════════════════════════════════════════
// DOMAIN
// ═══════════════════════════════════════════════════════════════════

@immutable
class ChatParticipant {
  const ChatParticipant({
    required this.id,
    required this.name,
    this.phone,
    this.role,
  });

  factory ChatParticipant.fromJson(Map<String, dynamic> json) =>
      ChatParticipant(
        id: json['id'] as String,
        name: (json['name'] ?? '—') as String,
        phone: json['phone'] as String?,
        role: json['role'] as String?,
      );

  final String id;
  final String name;
  final String? phone;
  final String? role;
}

@immutable
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.roomId,
    required this.senderId,
    required this.createdAt,
    this.content,
    this.type = 'text',
    this.fileUrl,
    this.readAt,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as String,
        roomId: (json['roomId'] ?? '') as String,
        senderId: (json['senderId'] ?? '') as String,
        createdAt: DateTime.tryParse((json['createdAt'] ?? '') as String) ??
            DateTime.now(),
        content: json['content'] as String?,
        type: (json['type'] ?? 'text') as String,
        fileUrl: json['fileUrl'] as String?,
        readAt: json['readAt'] is String
            ? DateTime.tryParse(json['readAt'] as String)
            : null,
      );

  final String id;
  final String roomId;
  final String senderId;
  final DateTime createdAt;
  final String? content;
  final String type;
  final String? fileUrl;
  final DateTime? readAt;
}

@immutable
class ChatRoom {
  const ChatRoom({
    required this.id,
    required this.type,
    required this.participants,
    required this.unreadCount,
    this.requestId,
    this.lastMessage,
  });

  factory ChatRoom.fromJson(Map<String, dynamic> json) {
    final participantsRaw = json['participants'];
    final msgRaw = json['lastMessage'];
    return ChatRoom(
      id: json['id'] as String,
      type: (json['type'] ?? '') as String,
      participants: participantsRaw is List
          ? participantsRaw
              .whereType<Map<String, dynamic>>()
              .map(ChatParticipant.fromJson)
              .toList()
          : const [],
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      requestId: json['requestId'] as String?,
      lastMessage:
          msgRaw is Map<String, dynamic> ? ChatMessage.fromJson(msgRaw) : null,
    );
  }

  final String id;
  final String type;
  final List<ChatParticipant> participants;
  final int unreadCount;
  final String? requestId;
  final ChatMessage? lastMessage;
}

// ═══════════════════════════════════════════════════════════════════
// DATA LAYER
// ═══════════════════════════════════════════════════════════════════

class ChatRemoteDatasource {
  ChatRemoteDatasource(this._dio);
  final Dio _dio;

  Future<List<ChatRoom>> listRooms() async {
    final res = await _dio.get<dynamic>(ChatEndpoints.rooms);
    final data = res.data;
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map(ChatRoom.fromJson)
          .toList();
    }
    return const [];
  }

  Future<int> unreadTotal() async {
    try {
      final res = await _dio.get<dynamic>(ChatEndpoints.unread);
      final data = res.data;
      if (data is Map<String, dynamic>) {
        return (data['total'] as num?)?.toInt() ?? 0;
      }
    } on Object catch (_) {
      // ignore
    }
    return 0;
  }

  Future<ChatRoom> openDirect(String userId) async {
    final res = await _dio.post<dynamic>(
      ChatEndpoints.openDirect,
      data: {'userId': userId},
    );
    return ChatRoom.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<ChatMessage>> messages({
    required String roomId,
    DateTime? before,
    int limit = 50,
  }) async {
    final res = await _dio.get<dynamic>(
      ChatEndpoints.messages(roomId),
      queryParameters: {
        'limit': limit,
        if (before != null) 'before': before.toUtc().toIso8601String(),
      },
    );
    final data = res.data;
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map(ChatMessage.fromJson)
          .toList();
    }
    return const [];
  }

  Future<ChatMessage> send({
    required String roomId,
    required String content,
  }) async {
    final res = await _dio.post<dynamic>(
      ChatEndpoints.sendMessage(roomId),
      data: {'content': content},
    );
    return ChatMessage.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> markRead(String roomId) async {
    await _dio.patch<dynamic>(ChatEndpoints.markRead(roomId));
  }

  /// Open (or find) the support chat room. The backend resolves the
  /// recipient itself (city franchisee → super-admin fallback). Returns
  /// the existing room if the user already has one, so it's safe to call
  /// every time the user taps "Поддержка".
  ///
  /// Backend: `POST /api/v1/chat/support`
  /// (`services/chat-service/.../chat.controller.ts:55`).
  Future<ChatRoom> openSupportRoom() async {
    final res = await _dio.post<dynamic>(ChatEndpoints.support);
    return ChatRoom.fromJson(res.data as Map<String, dynamic>);
  }

  /// Public-facing support contacts (name + phone + email). Used by the
  /// settings/about screen to show "позвоните или напишите". Returns
  /// `null` on failure — caller should hide the block silently.
  Future<SupportContacts?> getSupportContacts() async {
    try {
      final res = await _dio.get<dynamic>(ChatEndpoints.supportContacts);
      final data = res.data;
      if (data is Map<String, dynamic>) return SupportContacts.fromJson(data);
    } on Object {
      // Network/permission errors — no contacts to show.
    }
    return null;
  }
}

@immutable
class SupportContacts {
  const SupportContacts({required this.name, this.phone, this.email});

  factory SupportContacts.fromJson(Map<String, dynamic> json) {
    return SupportContacts(
      name: (json['name'] ?? 'Поддержка') as String,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
    );
  }

  final String name;
  final String? phone;
  final String? email;
}

final chatRemoteDatasourceProvider = Provider<ChatRemoteDatasource>(
  (ref) => ChatRemoteDatasource(ref.watch(dioProvider)),
);

final chatRoomsProvider = FutureProvider<List<ChatRoom>>(
  (ref) => ref.watch(chatRemoteDatasourceProvider).listRooms(),
);

/// Opens (or finds) the support chat room and navigates to the chat room
/// page. Reusable across all «Поддержка» / «Связаться с поддержкой»
/// entry-points (profile menu, cart order tile, request detail, master
/// cabinet, suspended-account banner).
///
/// Pass [isMaster] from inside the master shell so we cross-switch into
/// `masterChatRoomName` (master shell branch) instead of `chatRoomName`
/// (client shell branch). `goNamed` performs the cross-branch switch
/// cleanly — `pushNamed` would stack the chat on top of the wrong shell.
///
/// On network/permission errors shows a snackbar and invokes [onError]
/// so the caller can fall back to a phone/email dialog when needed.
Future<void> openSupportChat(
  BuildContext context,
  WidgetRef ref, {
  bool isMaster = false,
  VoidCallback? onError,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final room = await ref.read(chatRemoteDatasourceProvider).openSupportRoom();
    if (!context.mounted) return;
    context.goNamed(
      isMaster ? AppRoutes.masterChatRoomName : AppRoutes.chatRoomName,
      pathParameters: {'roomId': room.id},
    );
  } on Object {
    if (!context.mounted) return;
    if (onError != null) {
      onError();
    } else {
      messenger.showSnackBar(
        const SnackBar(content: Text('Не удалось открыть поддержку')),
      );
    }
  }
}

// ─── FAQ ──────────────────────────────────────────────────────────
//
// Backend exposes `GET /franchises-public/:franchiseId/faq` (public,
// `services/franchise-service/.../faq.controller.ts:151`). Returns only
// rows with `is_published=true`, ordered by `sort_order, created_at`.
// Mobile shows them under the «FAQ» segment of the chat tab. If the
// user has no resolved franchise yet (e.g. picked no city), the
// provider yields an empty list and the UI falls back to a small
// onboarding mascot — never hard-coded copy that can drift from the
// franchisee's actual answers.

@immutable
class FaqEntry {
  const FaqEntry({
    required this.id,
    required this.question,
    required this.answer,
    this.category,
  });

  factory FaqEntry.fromJson(Map<String, dynamic> json) => FaqEntry(
        id: (json['id'] ?? '') as String,
        question: (json['question'] ?? '') as String,
        answer: (json['answer'] ?? '') as String,
        category: json['category'] as String?,
      );

  final String id;
  final String question;
  final String answer;
  final String? category;
}

class FaqRemoteDatasource {
  FaqRemoteDatasource(this._dio);
  final Dio _dio;

  Future<List<FaqEntry>> listForFranchise(String franchiseId) async {
    final res =
        await _dio.get<dynamic>(FaqEndpoints.publicForFranchise(franchiseId));
    final data = res.data;
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map(FaqEntry.fromJson)
          .where((e) => e.question.isNotEmpty && e.answer.isNotEmpty)
          .toList();
    }
    return const [];
  }
}

final faqRemoteDatasourceProvider = Provider<FaqRemoteDatasource>(
  (ref) => FaqRemoteDatasource(ref.watch(dioProvider)),
);

/// FAQ list scoped to the current user's franchise. Empty list if the
/// user hasn't picked a city yet — UI shows an explanatory empty state
/// rather than fake hard-coded items.
final faqEntriesProvider = FutureProvider<List<FaqEntry>>((ref) async {
  final fid = ref.watch(profileProvider).valueOrNull?.franchiseId;
  if (fid == null || fid.isEmpty) return const [];
  return ref.watch(faqRemoteDatasourceProvider).listForFranchise(fid);
});

// ═══════════════════════════════════════════════════════════════════
// CHAT ROOMS LIST PAGE — segmented Диалоги / FAQ
// ═══════════════════════════════════════════════════════════════════

class ChatRoomsFeaturePage extends ConsumerStatefulWidget {
  const ChatRoomsFeaturePage({super.key});

  @override
  ConsumerState<ChatRoomsFeaturePage> createState() =>
      _ChatRoomsFeaturePageState();
}

class _ChatRoomsFeaturePageState extends ConsumerState<ChatRoomsFeaturePage> {
  int _segment = 0; // 0 = dialogs, 1 = faq

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(chatRoomsProvider);

    return AppScaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _ChatTopBar(
              unreadCount: async.valueOrNull
                      ?.fold<int>(0, (acc, r) => acc + r.unreadCount) ??
                  0,
              activeCount: async.valueOrNull?.length ?? 0,
            ),
            _Segmented(
              current: _segment,
              left: 'Диалоги · ${async.valueOrNull?.length ?? 0}',
              right: 'FAQ',
              onChanged: (i) => setState(() => _segment = i),
            ),
            Expanded(
              child:
                  _segment == 0 ? _buildDialogsTab(async) : const _FaqSection(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDialogsTab(AsyncValue<List<ChatRoom>> async) {
    return async.when(
      loading: () => const DsSkeletonList(),
      error: (_, __) => AppErrorView(
        message: 'Не удалось загрузить чаты',
        onRetry: () => ref.invalidate(chatRoomsProvider),
      ),
      data: (rooms) {
        if (rooms.isEmpty) {
          return const AppEmptyState(
            title: 'Нет чатов',
            message: 'Откройте диалог со страницы мастера',
            icon: Icons.chat_bubble_outline_rounded,
          );
        }

        // Pick the most-recent room with unread count > 0 for the hero.
        ChatRoom? active;
        for (final r in rooms) {
          if (r.unreadCount > 0) {
            active = r;
            break;
          }
        }
        active ??= rooms.first;

        final myId = ref.watch(profileProvider).valueOrNull?.id;

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(chatRoomsProvider);
            await Future<void>.delayed(
              dsDuration(context, AppDurations.slow),
            );
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.xl),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  0,
                ),
                child: _ActiveChatCallout(
                  room: active,
                  myId: myId,
                  onOpen: () => context.push(AppRoutes.chatRoom(active!.id)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Диалоги',
                        style: AppTypography.headingMD.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: AppColors.black,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              for (var i = 0; i < rooms.length; i++)
                DsMotion.fadeUp(
                  delay: DsMotion.stagger(i, ms: 40),
                  child: _ChatRow(
                    room: rooms[i],
                    myId: myId,
                    onTap: () => context.push(AppRoutes.chatRoom(rooms[i].id)),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// ─── list-page helpers ────────────────────────────────────────────

class _ChatTopBar extends StatelessWidget {
  const _ChatTopBar({required this.unreadCount, required this.activeCount});
  final int unreadCount;
  final int activeCount;

  @override
  Widget build(BuildContext context) {
    final subtitle = unreadCount > 0
        ? '$unreadCount непрочитанных · $activeCount активных'
        : '$activeCount активных';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          _SquareIconButton(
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
                  'Сообщения',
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
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkGrey,
                  ),
                ),
              ],
            ),
          ),
          const _SquareIconButton(icon: Icons.search_rounded),
        ],
      ),
    );
  }
}

class _SquareIconButton extends StatelessWidget {
  const _SquareIconButton({required this.icon, this.onTap});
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

class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.current,
    required this.left,
    required this.right,
    required this.onChanged,
  });

  final int current;
  final String left;
  final String right;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        0,
      ),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.cloud,
          borderRadius: AppRadii.borderFull,
        ),
        child: Row(
          children: [
            Expanded(child: _segBtn(left, 0)),
            Expanded(child: _segBtn(right, 1)),
          ],
        ),
      ),
    );
  }

  Widget _segBtn(String label, int idx) {
    final active = current == idx;
    return DsPressable(
      onTap: () => onChanged(idx),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs + 2,
        ),
        decoration: BoxDecoration(
          color: active ? AppColors.black : Colors.transparent,
          borderRadius: AppRadii.borderFull,
          boxShadow: active
              ? [
                  BoxShadow(
                    color: AppColors.black.withValues(alpha: 0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: AppTypography.bodySM.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: active ? AppColors.white : AppColors.darkGrey,
          ),
        ),
      ),
    );
  }
}

class _ActiveChatCallout extends StatelessWidget {
  const _ActiveChatCallout({
    required this.room,
    required this.myId,
    required this.onOpen,
  });

  final ChatRoom room;
  final String? myId;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final other = room.participants.firstWhere(
      (p) => myId == null || p.id != myId,
      orElse: () => room.participants.isNotEmpty
          ? room.participants.first
          : const ChatParticipant(id: '', name: 'Диалог'),
    );
    final lastMsg = room.lastMessage?.content ?? '';
    final role = other.role == 'master' ? 'Мастер' : null;
    final nameLine = role != null ? '${other.name} · $role' : other.name;

    return DsPressable(
      onTap: onOpen,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment(-0.8, -1),
            end: Alignment(0.8, 1),
            colors: [Color(0xFF0B0B0C), Color(0xFF1A1A1E)],
          ),
          borderRadius: BorderRadius.circular(AppRadii.lg),
          boxShadow: [
            BoxShadow(
              color: AppColors.black.withValues(alpha: 0.25),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                _AvatarWithRing(size: 52, name: other.name, online: true),
                const SizedBox(width: AppSpacing.sm + 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        nameLine,
                        style: AppTypography.bodyMD.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.white,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        lastMsg.isNotEmpty ? '«$lastMsg»' : 'Открыть диалог',
                        style: AppTypography.caption.copyWith(
                          fontSize: 12,
                          color: AppColors.white.withValues(alpha: 0.65),
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (room.requestId != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs + 2,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.yellow.withValues(alpha: 0.15),
                      borderRadius: AppRadii.borderFull,
                      border: Border.all(
                        color: AppColors.yellow.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      '#${_shortId(room.requestId!)}',
                      style: AppTypography.caption.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.yellow,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm + 2),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.xs + 2,
              ),
              decoration: BoxDecoration(
                color: AppColors.yellow,
                borderRadius: AppRadii.borderFull,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.yellow.withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Открыть диалог',
                    style: AppTypography.bodySM.copyWith(
                      fontWeight: FontWeight.w900,
                      color: AppColors.black,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 15,
                    color: AppColors.black,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _shortId(String id) {
    if (id.length <= 6) return id.toUpperCase();
    return id.substring(0, 6).toUpperCase();
  }
}

class _AvatarWithRing extends StatelessWidget {
  const _AvatarWithRing({
    required this.size,
    required this.name,
    this.online = false,
  });

  final double size;
  final String name;
  final bool online;

  @override
  Widget build(BuildContext context) {
    final initial = name.isNotEmpty ? name.characters.first : '?';
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(2),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.blue, AppColors.yellow],
            ),
            shape: BoxShape.circle,
          ),
          child: Container(
            decoration: const BoxDecoration(
              color: AppColors.white,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              initial.toUpperCase(),
              style: AppTypography.headingMD.copyWith(
                color: AppColors.black,
                fontWeight: FontWeight.w900,
                fontSize: size * 0.38,
              ),
            ),
          ),
        ),
        if (online)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: AppColors.statusDoneFg,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.white, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

class _ChatRow extends StatelessWidget {
  const _ChatRow({required this.room, required this.myId, required this.onTap});

  final ChatRoom room;
  final String? myId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final other = room.participants.firstWhere(
      (p) => myId == null || p.id != myId,
      orElse: () => room.participants.isNotEmpty
          ? room.participants.first
          : const ChatParticipant(id: '', name: 'Диалог'),
    );
    final lastMsg = room.lastMessage?.content ?? '';
    final lastTime = room.lastMessage?.createdAt;
    final roleLabel = _roleLabel(other.role);

    return DsPressable(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          2,
          AppSpacing.sm,
          2,
        ),
        padding: const EdgeInsets.all(AppSpacing.sm + 2),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AvatarWithRing(
              size: 46,
              name: other.name,
              online: room.unreadCount > 0,
            ),
            const SizedBox(width: AppSpacing.sm + 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          roleLabel != null
                              ? '${other.name} · $roleLabel'
                              : other.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySM.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.black,
                          ),
                        ),
                      ),
                      if (lastTime != null)
                        Text(
                          _formatChatTime(lastTime.toLocal()),
                          style: AppTypography.caption.copyWith(
                            fontSize: 10,
                            color: AppColors.darkGrey,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  if (lastMsg.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      lastMsg,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        fontSize: 12,
                        color: AppColors.darkGrey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  if (room.requestId != null) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: room.unreadCount > 0
                            ? AppColors.yellow
                            : AppColors.cloud,
                        borderRadius: AppRadii.borderFull,
                      ),
                      child: Text(
                        '#${_shortId(room.requestId!)}',
                        style: AppTypography.caption.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.black,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (room.unreadCount > 0) ...[
              const SizedBox(width: AppSpacing.xs),
              Container(
                constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: AppColors.yellow,
                  borderRadius: AppRadii.borderFull,
                ),
                alignment: Alignment.center,
                child: Text(
                  room.unreadCount.toString(),
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: AppColors.black,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _shortId(String id) {
    if (id.length <= 6) return id.toUpperCase();
    return id.substring(0, 6).toUpperCase();
  }

  String? _roleLabel(String? role) {
    if (role == null) return null;
    switch (role) {
      case 'master':
        return 'Мастер';
      case 'operator':
        return 'Поддержка';
      case 'admin':
        return 'Администратор';
      default:
        return null;
    }
  }
}

class _FaqSection extends ConsumerStatefulWidget {
  const _FaqSection();

  @override
  ConsumerState<_FaqSection> createState() => _FaqSectionState();
}

class _FaqSectionState extends ConsumerState<_FaqSection> {
  String? _openId;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(faqEntriesProvider);
    return async.when(
      loading: () => const DsSkeletonList(),
      error: (_, __) => AppErrorView(
        message: 'Не удалось загрузить FAQ',
        onRetry: () => ref.invalidate(faqEntriesProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(faqEntriesProvider);
              await ref.read(faqEntriesProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.xl,
              ),
              children: const [
                Center(
                  child: DsMascot(
                    emotion: DsMascotEmotion.neutral,
                    size: 120,
                    onYellow: true,
                  ),
                ),
                SizedBox(height: AppSpacing.md),
                _FaqEmptyCopy(),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(faqEntriesProvider);
            await ref.read(faqEntriesProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.xl,
            ),
            children: [
              Text(
                'Частые вопросы',
                style: AppTypography.headingMD.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: AppColors.black,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  border: Border.all(color: AppColors.mist),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      _FaqTile(
                        question: items[i].question,
                        answer: items[i].answer,
                        open: _openId == items[i].id,
                        onToggle: () => setState(
                          () => _openId =
                              _openId == items[i].id ? null : items[i].id,
                        ),
                      ),
                      if (i != items.length - 1)
                        Container(
                          height: 1,
                          color: AppColors.mist.withValues(alpha: 0.6),
                        ),
                    ],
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

class _FaqEmptyCopy extends StatelessWidget {
  const _FaqEmptyCopy();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          'Здесь скоро появятся ответы',
          textAlign: TextAlign.center,
          style: AppTypography.headingMD.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: AppColors.black,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Франчайзи вашего города пока не опубликовал FAQ.\nЗадайте вопрос напрямую в чате — ответят живые люди.',
          textAlign: TextAlign.center,
          style: AppTypography.caption.copyWith(
            fontSize: 12,
            height: 1.5,
            color: AppColors.darkGrey,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _FaqTile extends StatelessWidget {
  const _FaqTile({
    required this.question,
    required this.answer,
    required this.open,
    required this.onToggle,
  });

  final String question;
  final String answer;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    question,
                    style: AppTypography.bodySM.copyWith(
                      fontSize: 14,
                      height: 1.35,
                      fontWeight: FontWeight.w800,
                      color: AppColors.black,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                AnimatedRotation(
                  turns: open ? 0.5 : 0,
                  duration: const Duration(milliseconds: 250),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: open ? AppColors.yellow : AppColors.cloud,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 17,
                      color: AppColors.black,
                    ),
                  ),
                ),
              ],
            ),
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 250),
              crossFadeState:
                  open ? CrossFadeState.showFirst : CrossFadeState.showSecond,
              firstChild: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  answer,
                  style: AppTypography.bodySM.copyWith(
                    fontSize: 13,
                    height: 1.55,
                    color: AppColors.darkGrey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              secondChild: const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatChatTime(DateTime local) {
  final now = DateTime.now();
  final sameDay = now.year == local.year &&
      now.month == local.month &&
      now.day == local.day;
  if (sameDay) return DateFormat('HH:mm').format(local);
  final yesterday = now.subtract(const Duration(days: 1));
  final sameYesterday = yesterday.year == local.year &&
      yesterday.month == local.month &&
      yesterday.day == local.day;
  if (sameYesterday) return 'вчера';
  return DateFormat('dd.MM').format(local);
}

// ═══════════════════════════════════════════════════════════════════
// CHAT ROOM PAGE (polling) — bubbles + rounded composer
// ═══════════════════════════════════════════════════════════════════

class ChatRoomFeaturePage extends ConsumerStatefulWidget {
  const ChatRoomFeaturePage({required this.roomId, super.key});
  final String roomId;

  @override
  ConsumerState<ChatRoomFeaturePage> createState() =>
      _ChatRoomFeaturePageState();
}

/// Outbound message that hasn't reached the server yet. Kept separate from
/// the authoritative [ChatMessage] list so the UI can render an inline retry
/// control without pretending the draft was delivered.
@immutable
class _PendingMessage {
  const _PendingMessage({
    required this.localId,
    required this.content,
    required this.createdAt,
    this.failed = false,
  });

  final String localId;
  final String content;
  final DateTime createdAt;
  final bool failed;

  _PendingMessage copyWith({bool? failed}) => _PendingMessage(
        localId: localId,
        content: content,
        createdAt: createdAt,
        failed: failed ?? this.failed,
      );
}

class _ChatRoomFeaturePageState extends ConsumerState<ChatRoomFeaturePage>
    with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final FocusNode _inputFocus = FocusNode();
  List<ChatMessage> _messages = const [];
  final List<_PendingMessage> _pending = [];
  bool _loading = true;
  Timer? _poll;
  bool _sending = false;
  int _localCounter = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadInitial();
      _poll = Timer.periodic(
        AppConstants.chatPollInterval,
        (_) => _refresh(),
      );
    });
    _input.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _input.dispose();
    _scroll.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Polling stops tracking reliably while backgrounded — resync when the
    // user returns so they don't see a stale thread from minutes ago.
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _scrollToBottom({bool animated = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final max = _scroll.position.maxScrollExtent;
      if (animated && mounted) {
        _scroll.animateTo(
          max,
          duration: dsDuration(context, AppDurations.normal),
          curve: AppCurves.smooth,
        );
      } else {
        _scroll.jumpTo(max);
      }
    });
  }

  Future<void> _loadInitial() async {
    try {
      final list = await ref
          .read(chatRemoteDatasourceProvider)
          .messages(roomId: widget.roomId);
      if (!mounted) return;
      setState(() {
        _messages = list;
        _loading = false;
      });
      _scrollToBottom(animated: false);
      await _markRead();
    } on Object catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    try {
      final list = await ref
          .read(chatRemoteDatasourceProvider)
          .messages(roomId: widget.roomId);
      if (!mounted) return;
      final byId = <String, ChatMessage>{
        for (final m in _messages) m.id: m,
      };
      var changed = false;
      for (final m in list) {
        final prior = byId[m.id];
        if (prior == null || prior.readAt != m.readAt) {
          byId[m.id] = m;
          changed = true;
        }
      }
      if (!changed) return;
      final merged = byId.values.toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      setState(() => _messages = merged);
      await _markRead();
    } on Object catch (_) {
      // ignore
    }
  }

  Future<void> _markRead() async {
    try {
      await ref.read(chatRemoteDatasourceProvider).markRead(widget.roomId);
    } on Object catch (_) {
      // ignore
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    if (text.length > 4000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Сообщение слишком длинное (макс. 4000)'),
        ),
      );
      return;
    }
    final localId =
        'local-${++_localCounter}-${DateTime.now().microsecondsSinceEpoch}';
    final draft = _PendingMessage(
      localId: localId,
      content: text,
      createdAt: DateTime.now(),
    );
    setState(() {
      _sending = true;
      _pending.add(draft);
    });
    _input.clear();
    _scrollToBottom();
    await _dispatchPending(draft);
  }

  Future<void> _dispatchPending(_PendingMessage draft) async {
    try {
      final msg = await ref
          .read(chatRemoteDatasourceProvider)
          .send(roomId: widget.roomId, content: draft.content);
      if (!mounted) return;
      setState(() {
        _messages = [..._messages, msg];
        _pending.removeWhere((p) => p.localId == draft.localId);
        _sending = _pending.any((p) => !p.failed);
      });
      _scrollToBottom();
    } on Object catch (_) {
      if (!mounted) return;
      setState(() {
        final idx = _pending.indexWhere((p) => p.localId == draft.localId);
        if (idx >= 0) _pending[idx] = _pending[idx].copyWith(failed: true);
        _sending = _pending.any((p) => !p.failed);
      });
    }
  }

  Future<void> _retryPending(String localId) async {
    final idx = _pending.indexWhere((p) => p.localId == localId);
    if (idx < 0) return;
    setState(() {
      _pending[idx] = _pending[idx].copyWith(failed: false);
      _sending = true;
    });
    await _dispatchPending(_pending[idx]);
  }

  void _discardPending(String localId) {
    setState(() {
      _pending.removeWhere((p) => p.localId == localId);
      _sending = _pending.any((p) => !p.failed);
    });
  }

  @override
  Widget build(BuildContext context) {
    final myUserId = ref.watch(profileProvider).valueOrNull?.id;
    final rooms = ref.watch(chatRoomsProvider).valueOrNull;
    ChatRoom? room;
    if (rooms != null) {
      for (final r in rooms) {
        if (r.id == widget.roomId) {
          room = r;
          break;
        }
      }
    }
    ChatParticipant? other;
    if (room != null && room.participants.isNotEmpty) {
      for (final p in room.participants) {
        if (myUserId == null || p.id != myUserId) {
          other = p;
          break;
        }
      }
      other ??= room.participants.first;
    }
    final totalItems = _messages.length + _pending.length;
    final hasText = _input.text.trim().isNotEmpty;

    return AppScaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _RoomTopBar(
              other: other,
              subtitle: _sending ? 'Отправка…' : 'В сети',
            ),
            Expanded(
              child: _loading
                  ? const AppLoadingView()
                  : totalItems == 0
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const DsMascot(
                                  emotion: DsMascotEmotion.neutral,
                                  size: 120,
                                  onYellow: true,
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  'Начните разговор',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.headingMD.copyWith(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.black,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Опишите задачу — мастер уточнит детали и приступит',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.caption.copyWith(
                                    fontSize: 12,
                                    height: 1.5,
                                    color: AppColors.darkGrey,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.sm,
                            AppSpacing.md,
                            AppSpacing.sm,
                          ),
                          itemCount: totalItems,
                          itemBuilder: (_, i) {
                            if (i < _messages.length) {
                              final m = _messages[i];
                              final prev = i > 0 ? _messages[i - 1] : null;
                              final showAuthor = m.type != 'system' &&
                                  (prev == null ||
                                      prev.senderId != m.senderId ||
                                      prev.type == 'system');
                              return _MessageBubble(
                                message: m,
                                myUserId: myUserId,
                                participants: room?.participants ?? const [],
                                showAuthor: showAuthor,
                              );
                            }
                            final pending = _pending[i - _messages.length];
                            return _PendingBubble(
                              message: pending,
                              onRetry: () => _retryPending(pending.localId),
                              onDiscard: () => _discardPending(pending.localId),
                            );
                          },
                        ),
            ),
            _Composer(
              controller: _input,
              focusNode: _inputFocus,
              onSend: _sending || !hasText ? null : _send,
              sending: _sending,
            ),
          ],
        ),
      ),
    );
  }
}

class _RoomTopBar extends StatelessWidget {
  const _RoomTopBar({required this.other, required this.subtitle});
  final ChatParticipant? other;
  final String subtitle;

  String get _title => other?.name ?? 'Диалог';
  String? get _roleLabel {
    switch (other?.role) {
      case 'master':
        return 'Мастер';
      case 'operator':
        return 'Поддержка';
      case 'admin':
      case 'superadmin':
        return 'Администратор';
      case 'franchisee':
        return 'Франчайзи';
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          _SquareIconButton(
            icon: Icons.chevron_left_rounded,
            onTap: () => dsDefaultBack(context),
          ),
          const SizedBox(width: AppSpacing.sm),
          if (other != null)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs + 2),
              child: _AvatarWithRing(size: 36, name: other!.name, online: true),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _roleLabel != null ? '$_title · $_roleLabel' : _title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.headingMD.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: AppColors.black,
                  ),
                ),
                const SizedBox(height: 1),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: AppColors.statusDoneFg,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      subtitle,
                      style: AppTypography.caption.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.darkGrey,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const _SquareIconButton(icon: Icons.more_horiz_rounded),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.onSend,
    required this.sending,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback? onSend;
  final bool sending;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md - 2,
          AppSpacing.xs,
          AppSpacing.md - 2,
          AppSpacing.xs,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            4,
            4,
            4,
          ),
          decoration: BoxDecoration(
            color: AppColors.cloud,
            borderRadius: AppRadii.borderFull,
            boxShadow: [
              BoxShadow(
                color: AppColors.black.withValues(alpha: 0.06),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  maxLines: 4,
                  minLines: 1,
                  maxLength: 4000,
                  cursorColor: AppColors.black,
                  style: AppTypography.bodyMD.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: AppColors.black,
                  ),
                  decoration: InputDecoration(
                    counterText: '',
                    border: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    isCollapsed: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    hintText: 'Сообщение',
                    hintStyle: AppTypography.bodyMD.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AppColors.darkGrey,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs2),
              DsPressable(
                onTap: onSend,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: onSend == null ? AppColors.mist : AppColors.yellow,
                    shape: BoxShape.circle,
                    boxShadow: onSend == null
                        ? null
                        : [
                            BoxShadow(
                              color: AppColors.yellow.withValues(alpha: 0.45),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                  ),
                  alignment: Alignment.center,
                  child: sending
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.8,
                            valueColor: AlwaysStoppedAnimation(AppColors.black),
                          ),
                        )
                      : Transform.translate(
                          offset: const Offset(1.5, 0),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            size: 22,
                            color: AppColors.black,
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

class _PendingBubble extends StatelessWidget {
  const _PendingBubble({
    required this.message,
    required this.onRetry,
    required this.onDiscard,
  });

  final _PendingMessage message;
  final VoidCallback onRetry;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final failed = message.failed;
    // Outgoing pending bubbles inherit the brand-yellow palette (right side
    // of the mockup). Failed drafts switch to a danger-tint pill so the user
    // notices the retry / discard affordances at a glance.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md - 2,
              AppSpacing.sm,
              AppSpacing.md - 2,
              AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: failed
                  ? AppColors.statusWorkingBg
                  : AppColors.yellow.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(20),
              border:
                  failed ? Border.all(color: AppColors.statusWorkingFg) : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message.content,
                  style: AppTypography.bodySM.copyWith(
                    fontSize: 14,
                    color: AppColors.black,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                if (failed)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 13,
                        color: AppColors.statusWorkingFg,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Не отправлено',
                        style: AppTypography.caption.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.statusWorkingFg,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      GestureDetector(
                        onTap: onRetry,
                        child: Text(
                          'Повторить',
                          style: AppTypography.caption.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.black,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      GestureDetector(
                        onTap: onDiscard,
                        child: Text(
                          'Удалить',
                          style: AppTypography.caption.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGrey,
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 10,
                        height: 10,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.5,
                          valueColor: AlwaysStoppedAnimation(AppColors.black),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Отправка…',
                        style: AppTypography.caption.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.black.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.participants,
    required this.showAuthor,
    this.myUserId,
  });
  final ChatMessage message;
  final String? myUserId;
  final List<ChatParticipant> participants;

  /// Render the author label above this bubble. The room page sets it to
  /// `true` only when the previous bubble was from a different sender, so
  /// consecutive messages from the same person collapse visually (matches
  /// brandbook page 29 where "Мария" / "Доктор строй" appear once per turn).
  final bool showAuthor;

  String? _authorName(bool isMine) {
    if (isMine) return null;
    for (final p in participants) {
      if (p.id == message.senderId) return p.name;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isMine = myUserId != null && message.senderId == myUserId;

    // System-type broadcast messages (e.g. "Нашли мастера") render as a dark
    // full-width bubble with yellow icon per the mockup.
    final isSystem = message.type == 'system';
    if (isSystem) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.sm + 2),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment(-0.7, -1),
              end: Alignment(0.7, 1),
              colors: [Color(0xFF17181A), Color(0xFF0B0B0C)],
            ),
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: const BoxDecoration(
                  color: AppColors.yellow,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.bolt_rounded,
                  size: 14,
                  color: AppColors.black,
                ),
              ),
              const SizedBox(width: AppSpacing.xs + 2),
              Expanded(
                child: Text(
                  message.content ?? '',
                  style: AppTypography.bodySM.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.yellow,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Brandbook palette (page 29): the *active* user (right side) writes
    // in brand-yellow; the counterpart (left side) writes in cloud-white.
    // Equal-radius rounded rectangles — no asymmetric "tail" — keep the
    // bubble feeling tactile but anonymous, matching the mockup exactly.
    final bubbleColor = isMine ? AppColors.yellow : AppColors.white;
    final author = _authorName(isMine);

    return Padding(
      padding: EdgeInsets.only(top: showAuthor ? 10 : 3, bottom: 3),
      child: Column(
        crossAxisAlignment:
            isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (showAuthor && author != null)
            Padding(
              padding: const EdgeInsets.only(left: 10, bottom: 4),
              child: Text(
                author,
                style: AppTypography.caption.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkGrey,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          if (showAuthor && author == null && isMine)
            Padding(
              padding: const EdgeInsets.only(right: 10, bottom: 4),
              child: Text(
                'Вы',
                style: AppTypography.caption.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkGrey,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.78,
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md - 2,
                AppSpacing.sm,
                AppSpacing.md - 2,
                AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.circular(20),
                boxShadow: isMine
                    ? null
                    : [
                        BoxShadow(
                          color: AppColors.black.withValues(alpha: 0.04),
                          blurRadius: 12,
                          offset: const Offset(0, 3),
                        ),
                      ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (message.content != null)
                    Text(
                      message.content!,
                      style: AppTypography.bodySM.copyWith(
                        fontSize: 14,
                        color: AppColors.black,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        DateFormat('HH:mm').format(message.createdAt.toLocal()),
                        style: AppTypography.caption.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.black.withValues(alpha: 0.45),
                        ),
                      ),
                      if (isMine) ...[
                        const SizedBox(width: 4),
                        Icon(
                          message.readAt != null
                              ? Icons.done_all_rounded
                              : Icons.done_rounded,
                          size: 13,
                          color: message.readAt != null
                              ? AppColors.statusAcceptedFg
                              : AppColors.black.withValues(alpha: 0.45),
                        ),
                      ],
                    ],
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
