// ignore_for_file: public_member_api_docs, directives_ordering

import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui show TextDirection;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart' hide State;
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:str_mobile/core/config/app_endpoints.dart';
import 'package:str_mobile/core/format/formatters.dart';
import 'package:str_mobile/core/network/asset_url.dart';
import 'package:str_mobile/core/network/dio_client.dart';
import 'package:str_mobile/core/network/idempotency.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/features/auth/auth_feature.dart';
import 'package:str_mobile/features/branding/presentation/providers/branding_provider.dart';
import 'package:str_mobile/features/cart/cart_feature.dart';
import 'package:str_mobile/features/chat/chat_feature.dart';
import 'package:str_mobile/features/geo/geo_feature.dart';
import 'package:str_mobile/features/home/data/providers.dart'
    show cityContactsProvider;
import 'package:str_mobile/features/notifications/notifications_feature.dart';
import 'package:str_mobile/shared/widgets/app_error_view.dart';
import 'package:str_mobile/shared/widgets/app_input.dart';
import 'package:str_mobile/shared/widgets/app_loading_view.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

// ═══════════════════════════════════════════════════════════════════
// DOMAIN
// ═══════════════════════════════════════════════════════════════════

enum MasterVerificationStatus {
  pendingDocs,
  docsVerified,
  active,
  rejected,
  suspended,
  unknown,
}

extension MasterVerificationStatusX on MasterVerificationStatus {
  String get wireValue {
    switch (this) {
      case MasterVerificationStatus.pendingDocs:
        return 'pending_docs';
      case MasterVerificationStatus.docsVerified:
        return 'docs_verified';
      case MasterVerificationStatus.active:
        return 'active';
      case MasterVerificationStatus.rejected:
        return 'rejected';
      case MasterVerificationStatus.suspended:
        return 'suspended';
      case MasterVerificationStatus.unknown:
        return 'unknown';
    }
  }

  String get label {
    switch (this) {
      case MasterVerificationStatus.pendingDocs:
        return 'Документы на проверке';
      case MasterVerificationStatus.docsVerified:
        return 'Ожидает активации';
      case MasterVerificationStatus.active:
        return 'Активен';
      case MasterVerificationStatus.rejected:
        return 'Заявка отклонена';
      case MasterVerificationStatus.suspended:
        return 'Приостановлен';
      case MasterVerificationStatus.unknown:
        return '—';
    }
  }

  Color get accent {
    switch (this) {
      case MasterVerificationStatus.active:
        return AppColors.success;
      case MasterVerificationStatus.pendingDocs:
      case MasterVerificationStatus.docsVerified:
        return AppColors.warning;
      case MasterVerificationStatus.rejected:
      case MasterVerificationStatus.suspended:
        return AppColors.danger;
      case MasterVerificationStatus.unknown:
        return AppColors.lightGrey;
    }
  }

  bool get isActive => this == MasterVerificationStatus.active;
}

MasterVerificationStatus parseVerificationStatus(String? raw) {
  switch (raw) {
    case 'pending_docs':
      return MasterVerificationStatus.pendingDocs;
    case 'docs_verified':
      return MasterVerificationStatus.docsVerified;
    case 'active':
      return MasterVerificationStatus.active;
    case 'rejected':
      return MasterVerificationStatus.rejected;
    case 'suspended':
      return MasterVerificationStatus.suspended;
    default:
      return MasterVerificationStatus.unknown;
  }
}

@immutable
class MasterDashboard {
  const MasterDashboard({
    required this.totalRequests,
    required this.completed,
    required this.cancelled,
    required this.inProgress,
    required this.completionRate,
    required this.rating,
    required this.reviewsCount,
  });

  factory MasterDashboard.fromJson(Map<String, dynamic> json) {
    final rawRating = (json['rating'] as num?)?.toDouble() ?? 0;
    // Backend returns rating as 0-100 pct; convert to 0-5 stars.
    final stars = rawRating > 5 ? rawRating / 20 : rawRating;
    return MasterDashboard(
      totalRequests: (json['totalRequests'] as num?)?.toInt() ?? 0,
      completed: (json['completed'] as num?)?.toInt() ?? 0,
      cancelled: (json['cancelled'] as num?)?.toInt() ?? 0,
      inProgress: (json['inProgress'] as num?)?.toInt() ?? 0,
      completionRate: (json['completionRate'] as num?)?.toDouble() ?? 0,
      rating: double.parse(stars.toStringAsFixed(1)),
      reviewsCount: (json['reviewsCount'] as num?)?.toInt() ?? 0,
    );
  }

  final int totalRequests;
  final int completed;
  final int cancelled;
  final int inProgress;
  final double completionRate;
  final double rating;
  final int reviewsCount;
}

@immutable
class MasterRequest {
  const MasterRequest({
    required this.id,
    required this.status,
    required this.createdAt,
    this.requestNumber,
    this.specialization,
    this.address,
    this.phone,
    this.comment,
    this.contactDatetime,
    this.additionalServices,
    this.chatRoomId,
    this.clientName,
  });

  factory MasterRequest.fromJson(Map<String, dynamic> json) {
    final services = json['additionalServices'];
    return MasterRequest(
      id: (json['id'] ?? '') as String,
      status: (json['status'] ?? 'new') as String,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '') as String) ??
          DateTime.now(),
      requestNumber: json['requestNumber'] as String?,
      specialization: json['specialization'] as String?,
      address: json['address'] as String?,
      phone: json['phone'] as String?,
      comment: json['comment'] as String?,
      contactDatetime:
          DateTime.tryParse((json['contactDatetime'] ?? '') as String),
      additionalServices:
          services is List ? services.whereType<String>().toList() : null,
      chatRoomId: json['chatRoomId'] as String?,
      clientName: json['clientName'] as String?,
    );
  }

  final String id;
  final String status;
  final DateTime createdAt;
  final String? requestNumber;
  final String? specialization;
  final String? address;
  final String? phone;
  final String? comment;
  final DateTime? contactDatetime;
  final List<String>? additionalServices;
  final String? chatRoomId;
  final String? clientName;

  bool get isActionable =>
      status == 'master_assigned' || status == 'master_in_progress';
  bool get canAccept => status == 'master_assigned';
  bool get canComplete => status == 'master_in_progress';
  bool get canReject =>
      status == 'master_assigned' || status == 'master_in_progress';
}

const Map<String, String> kMasterRequestStatusLabels = {
  'new': 'Новая',
  'searching_master': 'Поиск мастера',
  'master_assigned': 'Назначена',
  'master_in_progress': 'В работе',
  'master_reported_done': 'Ожидает подтверждения',
  'completed': 'Завершена',
  'cancelled_by_client': 'Отменена клиентом',
  'cancelled_by_master': 'Отменена мастером',
  'cancelled_by_admin': 'Отменена админом',
};

@immutable
class MasterScheduleDay {
  const MasterScheduleDay({required this.start, required this.end});
  final String start;
  final String end;

  Map<String, String> toJson() => {'start': start, 'end': end};
}

@immutable
class MasterSchedule {
  const MasterSchedule({required this.days});

  factory MasterSchedule.empty() => const MasterSchedule(days: {});

  factory MasterSchedule.fromJson(Map<String, dynamic>? json) {
    if (json == null) return MasterSchedule.empty();
    final days = <String, MasterScheduleDay?>{};
    for (final key in kWeekDayKeys) {
      final v = json[key];
      if (v is Map<String, dynamic>) {
        days[key] = MasterScheduleDay(
          start: (v['start'] as String?) ?? '09:00',
          end: (v['end'] as String?) ?? '18:00',
        );
      } else {
        days[key] = null;
      }
    }
    return MasterSchedule(days: days);
  }

  final Map<String, MasterScheduleDay?> days;

  Map<String, dynamic> toJson() => {
        for (final e in days.entries) e.key: e.value?.toJson(),
      };

  MasterSchedule copyWith(Map<String, MasterScheduleDay?> newDays) =>
      MasterSchedule(days: {...days, ...newDays});
}

const kWeekDayKeys = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
const kWeekDayLabels = {
  'mon': 'Пн',
  'tue': 'Вт',
  'wed': 'Ср',
  'thu': 'Чт',
  'fri': 'Пт',
  'sat': 'Сб',
  'sun': 'Вс',
};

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
        id: (json['id'] ?? '') as String,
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
class MasterProfileData {
  const MasterProfileData({
    required this.id,
    required this.name,
    required this.phone,
    required this.verificationStatus,
    required this.specializations,
    this.email,
    this.about,
    this.cityName,
    this.avatarUrl,
    this.rating,
    this.reviewsCount,
    this.masterProfileId,
  });

  factory MasterProfileData.fromJson(Map<String, dynamic> json) {
    final mp = (json['masterProfile'] as Map<String, dynamic>?) ?? const {};
    final specs = mp['specializations'];
    return MasterProfileData(
      id: (json['id'] ?? '') as String,
      name: (json['name'] ?? '') as String,
      phone: (json['phone'] ?? '') as String,
      email: json['email'] as String?,
      about: mp['about'] as String?,
      cityName:
          (json['cityName'] ?? json['city_name'] ?? mp['cityName']) as String?,
      avatarUrl: (json['avatarUrl'] ?? json['avatar_url']) as String?,
      verificationStatus: parseVerificationStatus(
        (mp['verificationStatus'] ?? mp['verification_status']) as String?,
      ),
      specializations:
          specs is List ? specs.whereType<String>().toList() : const [],
      rating: (mp['rating'] as num?)?.toDouble(),
      reviewsCount:
          ((mp['reviewsCount'] ?? mp['reviews_count']) as num?)?.toInt(),
      masterProfileId: mp['id'] as String?,
    );
  }

  final String id;
  final String name;
  final String phone;
  final String? email;
  final String? about;
  final String? cityName;
  final String? avatarUrl;
  final MasterVerificationStatus verificationStatus;
  final List<String> specializations;
  final double? rating;
  final int? reviewsCount;
  final String? masterProfileId;

  MasterProfileData copyWithAvatar(String? newAvatarUrl) => MasterProfileData(
        id: id,
        name: name,
        phone: phone,
        email: email,
        about: about,
        cityName: cityName,
        avatarUrl: newAvatarUrl,
        verificationStatus: verificationStatus,
        specializations: specializations,
        rating: rating,
        reviewsCount: reviewsCount,
        masterProfileId: masterProfileId,
      );
}

@immutable
class MaterialOrderItem {
  const MaterialOrderItem({
    required this.name,
    required this.quantity,
    this.price,
  });

  factory MaterialOrderItem.fromJson(Map<String, dynamic> json) =>
      MaterialOrderItem(
        name: (json['name'] ?? json['title'] ?? '') as String,
        quantity: (json['quantity'] as num?)?.toInt() ?? 1,
        price: (json['price'] as num?)?.toDouble(),
      );

  final String name;
  final int quantity;
  final double? price;
}

@immutable
class MaterialOrder {
  const MaterialOrder({
    required this.id,
    required this.status,
    required this.createdAt,
    this.orderNumber,
    this.total,
    this.items = const [],
  });

  factory MaterialOrder.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return MaterialOrder(
      id: (json['id'] ?? '') as String,
      status: (json['status'] ?? 'new') as String,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '') as String) ??
          DateTime.now(),
      orderNumber: (json['orderNumber'] ?? json['number']) as String?,
      total: (json['total'] as num?)?.toDouble(),
      items: rawItems is List
          ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(MaterialOrderItem.fromJson)
              .toList()
          : const [],
    );
  }

  final String id;
  final String status;
  final DateTime createdAt;
  final String? orderNumber;
  final double? total;
  final List<MaterialOrderItem> items;
}

const kOrderStatusLabels = {
  'new': 'Новый',
  'confirmed': 'Подтверждён',
  'assembling': 'Сборка',
  'shipped': 'Отправлен',
  'delivered': 'Доставлен',
  'completed': 'Готово',
  'cancelled': 'Отменён',
};

const kOrderStatusFlow = [
  'new',
  'confirmed',
  'assembling',
  'shipped',
  'delivered',
  'completed',
];

class _DayBucket {
  _DayBucket({required this.date});
  final DateTime date;
  int completed = 0;
  int rejected = 0;
  int inProgress = 0;
}

@immutable
class MasterAnalyticsPoint {
  const MasterAnalyticsPoint({
    required this.date,
    required this.completed,
    required this.rejected,
    required this.inProgress,
    this.earnings = 0,
  });

  factory MasterAnalyticsPoint.fromJson(Map<String, dynamic> json) =>
      MasterAnalyticsPoint(
        date:
            DateTime.tryParse((json['date'] ?? '') as String) ?? DateTime.now(),
        completed: (json['completed'] as num?)?.toInt() ?? 0,
        rejected:
            ((json['cancelled'] ?? json['rejected']) as num?)?.toInt() ?? 0,
        inProgress:
            ((json['inProgress'] ?? json['in_progress']) as num?)?.toInt() ?? 0,
        earnings: (json['earnings'] as num?)?.toDouble() ?? 0,
      );

  final DateTime date;
  final int completed;
  final int rejected;
  final int inProgress;
  final double earnings;
}

@immutable
class MasterAnalytics {
  const MasterAnalytics({
    required this.period,
    required this.series,
    required this.totalCompleted,
    required this.totalRejected,
    required this.totalEarnings,
  });

  factory MasterAnalytics.fromJson(Map<String, dynamic> json) {
    final rawSeries = json['series'];
    final series = rawSeries is List
        ? rawSeries
            .whereType<Map<String, dynamic>>()
            .map(MasterAnalyticsPoint.fromJson)
            .toList()
        : <MasterAnalyticsPoint>[];
    final totals = (json['totals'] as Map<String, dynamic>?) ?? const {};
    return MasterAnalytics(
      period: (json['period'] as num?)?.toInt() ?? 30,
      series: series,
      totalCompleted: (totals['completed'] as num?)?.toInt() ??
          series.fold<int>(0, (a, p) => a + p.completed),
      totalRejected:
          ((totals['cancelled'] ?? totals['rejected']) as num?)?.toInt() ??
              series.fold<int>(0, (a, p) => a + p.rejected),
      totalEarnings: (totals['earnings'] as num?)?.toDouble() ??
          series.fold<double>(0, (a, p) => a + p.earnings),
    );
  }

  final int period;
  final List<MasterAnalyticsPoint> series;
  final int totalCompleted;
  final int totalRejected;
  final double totalEarnings;
}

@immutable
class MasterReviewItem {
  const MasterReviewItem({
    required this.id,
    required this.rating,
    required this.createdAt,
    this.text,
    this.clientName,
  });

  factory MasterReviewItem.fromJson(Map<String, dynamic> json) =>
      MasterReviewItem(
        id: (json['id'] ?? '') as String,
        rating: (json['rating'] as num?)?.toDouble() ?? 0,
        createdAt: DateTime.tryParse((json['createdAt'] ?? '') as String) ??
            DateTime.now(),
        text: json['text'] as String?,
        clientName: (json['clientName'] ?? json['author']) as String?,
      );

  final String id;
  final double rating;
  final DateTime createdAt;
  final String? text;
  final String? clientName;
}

// ═══════════════════════════════════════════════════════════════════
// DATA LAYER
// ═══════════════════════════════════════════════════════════════════

/// Статусы заявок мастера. Должны соответствовать backend
/// `state-machines.ts` (см. order-service/.../masters.controller.ts).
const _kCompletedStatuses = {'completed', 'master_reported_done'};
const _kInProgressStatuses = {'master_assigned', 'master_in_progress'};
const _kCancelledStatuses = {
  'cancelled_by_client',
  'cancelled_by_master',
  'cancelled_by_admin',
};

class MasterCabinetRemoteDatasource {
  MasterCabinetRemoteDatasource(this._dio, {required String apiOrigin})
      : _apiOrigin = apiOrigin;
  final Dio _dio;
  final String _apiOrigin;

  String _absolutize(String? url) => absolutizeAssetUrl(url, _apiOrigin);

  /// Дашборд агрегируется на клиенте: rating/reviewsCount берётся из
  /// `/users/me` (вложен в `masterProfile`), счётчики по статусам — из
  /// `/requests/master`. Это устойчиво даже когда `/api/v1/masters/me/*`
  /// не подключён в gateway (в текущем dev-окружении он 404 на этом
  /// маршруте).
  ///
  /// Note: only used in tests / fallbacks. The Riverpod
  /// [masterDashboardProvider] composes `myMasterProfileProvider` +
  /// `masterRequestsProvider` directly to avoid duplicating `/users/me`
  /// and `/requests/master` calls on dashboard mount.
  Future<MasterDashboard> dashboard() async {
    final results = await Future.wait([
      getMyProfile(),
      _fetchAllAssignedRequests(),
    ]);
    final profile = results[0] as MasterProfileData;
    final requests = results[1] as List<MasterRequest>;
    return aggregateDashboard(profile: profile, requests: requests);
  }

  MasterDashboard aggregateDashboard({
    required MasterProfileData profile,
    required List<MasterRequest> requests,
  }) {
    var completed = 0;
    var cancelled = 0;
    var inProgress = 0;
    for (final r in requests) {
      if (_kCompletedStatuses.contains(r.status)) {
        completed++;
      } else if (_kCancelledStatuses.contains(r.status)) {
        cancelled++;
      } else if (_kInProgressStatuses.contains(r.status)) {
        inProgress++;
      }
    }
    final finished = completed + cancelled;
    final completionRate =
        finished == 0 ? 0.0 : (completed / finished * 1000).round() / 10;
    return MasterDashboard(
      totalRequests: requests.length,
      completed: completed,
      cancelled: cancelled,
      inProgress: inProgress,
      completionRate: completionRate,
      rating: profile.rating ?? 0,
      reviewsCount: profile.reviewsCount ?? 0,
    );
  }

  /// Backend ограничивает `limit ≤ 100` (libs/common/.../pagination.dto.ts).
  /// Запросы с большим лимитом возвращают 400 «limit must not be greater
  /// than 100».
  static const int _kMaxPageLimit = 100;

  Future<List<MasterRequest>> assignedRequests({
    int page = 1,
    int limit = 50,
  }) async {
    final clamped = limit > _kMaxPageLimit ? _kMaxPageLimit : limit;
    final res = await _dio.get<dynamic>(
      RequestEndpoints.masterList,
      queryParameters: {'page': page, 'limit': clamped},
    );
    final data = res.data;
    List<dynamic>? list;
    if (data is Map<String, dynamic>) {
      list = data['data'] as List<dynamic>?;
    } else if (data is List) {
      list = data;
    }
    return (list ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(MasterRequest.fromJson)
        .toList();
  }

  /// Тянет ВСЕ заявки мастера постранично (limit=100), останавливаясь
  /// на пустой странице или достигнув [maxPages]. Используется для
  /// агрегации дашборда/аналитики, чтобы счётчики были точными.
  Future<List<MasterRequest>> _fetchAllAssignedRequests({
    int maxPages = 10,
  }) async {
    final all = <MasterRequest>[];
    for (var page = 1; page <= maxPages; page++) {
      final batch = await assignedRequests(page: page, limit: _kMaxPageLimit);
      if (batch.isEmpty) break;
      all.addAll(batch);
      if (batch.length < _kMaxPageLimit) break;
    }
    return all;
  }

  Future<MasterRequest> requestDetail(String id) async {
    final res = await _dio.get<dynamic>(RequestEndpoints.byId(id));
    return MasterRequest.fromJson(res.data as Map<String, dynamic>);
  }

  Future<MasterRequest> accept(String id) async {
    final res = await _dio.put<dynamic>(
      RequestEndpoints.accept(id),
      options: Options(
        headers: {'Idempotency-Key': newIdempotencyKey()},
      ),
    );
    return MasterRequest.fromJson(res.data as Map<String, dynamic>);
  }

  Future<MasterRequest> reject(String id, {String? reason}) async {
    final res = await _dio.put<dynamic>(
      RequestEndpoints.reject(id),
      data: reason == null ? null : {'reason': reason},
      options: Options(
        headers: {'Idempotency-Key': newIdempotencyKey()},
      ),
    );
    return MasterRequest.fromJson(res.data as Map<String, dynamic>);
  }

  Future<MasterRequest> complete(String id) async {
    final res = await _dio.put<dynamic>(
      RequestEndpoints.complete(id),
      options: Options(
        headers: {'Idempotency-Key': newIdempotencyKey()},
      ),
    );
    return MasterRequest.fromJson(res.data as Map<String, dynamic>);
  }

  Future<MasterSchedule> getSchedule() async {
    final res = await _dio.get<dynamic>(UserEndpoints.masterSchedule);
    final data = res.data;
    if (data is Map<String, dynamic>) {
      final inner = data['schedule'];
      if (inner is Map<String, dynamic>) return MasterSchedule.fromJson(inner);
      return MasterSchedule.fromJson(data);
    }
    return MasterSchedule.empty();
  }

  Future<void> putSchedule(MasterSchedule schedule) async {
    await _dio.put<dynamic>(
      UserEndpoints.masterSchedule,
      data: {'schedule': schedule.toJson()},
    );
  }

  Future<MasterProfileData> getMyProfile() async {
    final res = await _dio.get<dynamic>(UserEndpoints.me);
    final body = res.data as Map<String, dynamic>;
    final data = body['data'] as Map<String, dynamic>? ?? body;
    final parsed = MasterProfileData.fromJson(data);
    final absoluteAvatar = _absolutize(parsed.avatarUrl);
    return parsed.copyWithAvatar(
      absoluteAvatar.isEmpty ? null : absoluteAvatar,
    );
  }

  Future<MasterProfileData> updateMyProfile({
    String? name,
    String? email,
    String? about,
    String? avatarUrl,
  }) async {
    final res = await _dio.put<dynamic>(
      UserEndpoints.me,
      data: {
        if (name != null) 'name': name,
        if (email != null) 'email': email,
        if (about != null) 'about': about,
        if (avatarUrl != null) 'avatarUrl': avatarUrl,
      },
    );
    final body = res.data as Map<String, dynamic>;
    final data = body['data'] as Map<String, dynamic>? ?? body;
    final parsed = MasterProfileData.fromJson(data);
    final absoluteAvatar = _absolutize(parsed.avatarUrl);
    return parsed.copyWithAvatar(
      absoluteAvatar.isEmpty ? null : absoluteAvatar,
    );
  }

  Future<List<MasterPortfolioItem>> portfolio(String masterId) async {
    final res =
        await _dio.get<dynamic>(UserEndpoints.masterPortfolio(masterId));
    final data = res.data;
    List<Map<String, dynamic>>? rawList;
    if (data is List) {
      rawList = data.whereType<Map<String, dynamic>>().toList();
    } else if (data is Map<String, dynamic>) {
      final list = data['data'] as List<dynamic>?;
      rawList = list?.whereType<Map<String, dynamic>>().toList();
    }
    if (rawList == null) return const [];
    return rawList
        .map(MasterPortfolioItem.fromJson)
        .map(_absolutizePortfolio)
        .toList();
  }

  MasterPortfolioItem _absolutizePortfolio(MasterPortfolioItem item) {
    final before = _absolutize(item.beforePhoto);
    final after = _absolutize(item.afterPhoto);
    return MasterPortfolioItem(
      id: item.id,
      beforePhoto: before.isEmpty ? null : before,
      afterPhoto: after.isEmpty ? null : after,
      description: item.description,
    );
  }

  Future<MasterPortfolioItem> uploadPortfolioItem({
    required String masterId,
    required XFile? beforePhoto,
    required XFile? afterPhoto,
    String? description,
  }) async {
    final form = FormData.fromMap({
      if (beforePhoto != null)
        'beforePhoto': await MultipartFile.fromFile(
          beforePhoto.path,
          filename: beforePhoto.name,
        ),
      if (afterPhoto != null)
        'afterPhoto': await MultipartFile.fromFile(
          afterPhoto.path,
          filename: afterPhoto.name,
        ),
      if (description != null && description.isNotEmpty)
        'description': description,
    });
    final res = await _dio.post<dynamic>(
      UserEndpoints.masterPortfolio(masterId),
      data: form,
      options: Options(contentType: 'multipart/form-data'),
    );
    return _absolutizePortfolio(
      MasterPortfolioItem.fromJson(res.data as Map<String, dynamic>),
    );
  }

  Future<List<MasterReviewItem>> reviewsForMe({
    String status = 'published',
    int page = 1,
    int limit = 50,
  }) async {
    final res = await _dio.get<dynamic>(
      ReviewEndpoints.myAll,
      queryParameters: {'status': status, 'page': page, 'limit': limit},
    );
    final data = res.data;
    List<dynamic>? list;
    if (data is Map<String, dynamic>) {
      list = data['data'] as List<dynamic>?;
    } else if (data is List) {
      list = data;
    }
    return (list ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(MasterReviewItem.fromJson)
        .toList();
  }

  Future<List<MaterialOrder>> myOrders({int page = 1, int limit = 50}) async {
    final res = await _dio.get<dynamic>(
      OrderEndpoints.myList,
      queryParameters: {'page': page, 'limit': limit},
    );
    final data = res.data;
    List<dynamic>? list;
    if (data is Map<String, dynamic>) {
      list = data['data'] as List<dynamic>?;
    } else if (data is List) {
      list = data;
    }
    return (list ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(MaterialOrder.fromJson)
        .toList();
  }

  /// Аналитика агрегируется на клиенте — группирует заявки мастера по
  /// дням за последние [period] дней. Полностью независима от
  /// `/masters/me/analytics`, который в gateway не зарегистрирован.
  Future<MasterAnalytics> analytics({int period = 30}) async {
    final requests = await _fetchAllAssignedRequests();
    return _aggregateAnalytics(period: period, requests: requests);
  }

  MasterAnalytics _aggregateAnalytics({
    required int period,
    required List<MasterRequest> requests,
  }) {
    final today = DateTime.now();
    final startDay = DateTime(today.year, today.month, today.day)
        .subtract(Duration(days: period - 1));
    // По одному bucket на каждый день периода.
    final buckets = <String, _DayBucket>{};
    for (var i = 0; i < period; i++) {
      final d = startDay.add(Duration(days: i));
      buckets[_dayKey(d)] = _DayBucket(date: d);
    }
    for (final r in requests) {
      final key = _dayKey(r.createdAt);
      final bucket = buckets[key];
      if (bucket == null) continue;
      if (_kCompletedStatuses.contains(r.status)) {
        bucket.completed++;
      } else if (_kCancelledStatuses.contains(r.status)) {
        bucket.rejected++;
      } else if (_kInProgressStatuses.contains(r.status)) {
        bucket.inProgress++;
      }
    }
    final series = buckets.values
        .map(
          (b) => MasterAnalyticsPoint(
            date: b.date,
            completed: b.completed,
            rejected: b.rejected,
            inProgress: b.inProgress,
          ),
        )
        .toList();
    var totalCompleted = 0;
    var totalRejected = 0;
    for (final p in series) {
      totalCompleted += p.completed;
      totalRejected += p.rejected;
    }
    return MasterAnalytics(
      period: period,
      series: series,
      totalCompleted: totalCompleted,
      totalRejected: totalRejected,
      totalEarnings: 0,
    );
  }

  static String _dayKey(DateTime d) {
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '${d.year}-$mm-$dd';
  }

  Future<void> submitApplication({
    required String fullName,
    required String phone,
    required String city,
    required List<String> specializations,
    required String employmentType,
    required String passportSeries,
    required String passportNumber,
    required String innNumber,
    required XFile passport,
    required XFile inn,
    XFile? selfEmployedDoc,
    XFile? photo,
  }) async {
    // Backend expects `specializations` as a JSON-encoded string inside the
    // multipart body — matches apps/web/src/app/cooperation/become-master
    // (`formData.append('specializations', JSON.stringify(selectedSpecs))`).
    final form = FormData.fromMap({
      'fullName': fullName,
      'phone': phone,
      'city': city,
      'specializations': jsonEncode(specializations),
      'employmentType': employmentType,
      'passportSeries': passportSeries,
      'passportNumber': passportNumber,
      'innNumber': innNumber,
      'passport':
          await MultipartFile.fromFile(passport.path, filename: passport.name),
      'inn': await MultipartFile.fromFile(inn.path, filename: inn.name),
      if (selfEmployedDoc != null)
        'selfEmployedDoc': await MultipartFile.fromFile(
          selfEmployedDoc.path,
          filename: selfEmployedDoc.name,
        ),
      if (photo != null)
        'photo': await MultipartFile.fromFile(photo.path, filename: photo.name),
    });
    await _dio.post<dynamic>(
      UserEndpoints.masterApplication,
      data: form,
      options: Options(contentType: 'multipart/form-data'),
    );
  }
}

class MasterCabinetRepository {
  MasterCabinetRepository(this._remote);
  final MasterCabinetRemoteDatasource _remote;

  Future<Either<String, T>> _call<T>(Future<T> Function() fn) async {
    try {
      return Right(await fn());
    } on DioException catch (e) {
      final data = e.response?.data;
      var msg = e.message ?? 'Ошибка сети';
      if (data is Map<String, dynamic>) {
        final err = data['error'];
        if (err is Map<String, dynamic> && err['message'] is String) {
          msg = err['message'] as String;
        } else if (data['message'] is String) {
          msg = data['message'] as String;
        }
      }
      return Left(msg);
    } on Object catch (e) {
      return Left(e.toString());
    }
  }

  Future<Either<String, MasterDashboard>> dashboard() =>
      _call(_remote.dashboard);

  Future<Either<String, List<MasterRequest>>> requests() =>
      _call(_remote.assignedRequests);

  Future<Either<String, MasterRequest>> requestDetail(String id) =>
      _call(() => _remote.requestDetail(id));

  Future<Either<String, MasterRequest>> accept(String id) =>
      _call(() => _remote.accept(id));

  Future<Either<String, MasterRequest>> reject(String id, String? reason) =>
      _call(() => _remote.reject(id, reason: reason));

  Future<Either<String, MasterRequest>> complete(String id) =>
      _call(() => _remote.complete(id));

  Future<Either<String, MasterSchedule>> getSchedule() =>
      _call(_remote.getSchedule);

  Future<Either<String, Unit>> putSchedule(MasterSchedule s) => _call(() async {
        await _remote.putSchedule(s);
        return unit;
      });

  Future<Either<String, MasterProfileData>> myProfile() =>
      _call(_remote.getMyProfile);

  Future<Either<String, MasterProfileData>> updateProfile({
    String? name,
    String? email,
    String? about,
    String? avatarUrl,
  }) =>
      _call(
        () => _remote.updateMyProfile(
          name: name,
          email: email,
          about: about,
          avatarUrl: avatarUrl,
        ),
      );

  Future<Either<String, List<MasterPortfolioItem>>> portfolio(String id) =>
      _call(() => _remote.portfolio(id));

  Future<Either<String, MasterPortfolioItem>> uploadPortfolioItem({
    required String masterId,
    required XFile? beforePhoto,
    required XFile? afterPhoto,
    String? description,
  }) =>
      _call(
        () => _remote.uploadPortfolioItem(
          masterId: masterId,
          beforePhoto: beforePhoto,
          afterPhoto: afterPhoto,
          description: description,
        ),
      );

  Future<Either<String, List<MasterReviewItem>>> reviews() =>
      _call(_remote.reviewsForMe);

  Future<Either<String, List<MaterialOrder>>> myOrders() =>
      _call(_remote.myOrders);

  Future<Either<String, MasterAnalytics>> analytics({int period = 30}) =>
      _call(() => _remote.analytics(period: period));

  Future<Either<String, Unit>> submitApplication({
    required String fullName,
    required String phone,
    required String city,
    required List<String> specializations,
    required String employmentType,
    required String passportSeries,
    required String passportNumber,
    required String innNumber,
    required XFile passport,
    required XFile inn,
    XFile? selfEmployedDoc,
    XFile? photo,
  }) =>
      _call(() async {
        await _remote.submitApplication(
          fullName: fullName,
          phone: phone,
          city: city,
          specializations: specializations,
          employmentType: employmentType,
          passportSeries: passportSeries,
          passportNumber: passportNumber,
          innNumber: innNumber,
          passport: passport,
          inn: inn,
          selfEmployedDoc: selfEmployedDoc,
          photo: photo,
        );
        return unit;
      });
}

// ═══════════════════════════════════════════════════════════════════
// PROVIDERS
// ═══════════════════════════════════════════════════════════════════

final masterCabinetRemoteProvider = Provider<MasterCabinetRemoteDatasource>(
  (ref) => MasterCabinetRemoteDatasource(
    ref.watch(dioProvider),
    apiOrigin: ref.watch(apiOriginProvider),
  ),
);

final masterCabinetRepositoryProvider = Provider<MasterCabinetRepository>(
  (ref) => MasterCabinetRepository(ref.watch(masterCabinetRemoteProvider)),
);

/// Lifetime feed of assigned requests for the master. Wider page size
/// (100) so dashboard counters are accurate without a second fetch.
final masterRequestsProvider =
    FutureProvider.autoDispose<List<MasterRequest>>((ref) {
  return ref.watch(masterCabinetRemoteProvider).assignedRequests(limit: 100);
});

/// Composes profile + requests already fetched by the providers above.
/// Avoids duplicate `/users/me` and `/requests/master` round-trips that
/// MasterDashboardPage triggered when it watched all three independently.
final masterDashboardProvider =
    FutureProvider.autoDispose<MasterDashboard>((ref) async {
  final profile = await ref.watch(myMasterProfileProvider.future);
  final requests = await ref.watch(masterRequestsProvider.future);
  return ref
      .watch(masterCabinetRemoteProvider)
      .aggregateDashboard(profile: profile, requests: requests);
});

final masterRequestDetailProvider =
    FutureProvider.autoDispose.family<MasterRequest, String>((ref, id) {
  return ref.watch(masterCabinetRemoteProvider).requestDetail(id);
});

final masterScheduleProvider =
    FutureProvider.autoDispose<MasterSchedule>((ref) {
  return ref.watch(masterCabinetRemoteProvider).getSchedule();
});

final myMasterProfileProvider =
    FutureProvider.autoDispose<MasterProfileData>((ref) {
  return ref.watch(masterCabinetRemoteProvider).getMyProfile();
});

final masterPortfolioProvider =
    FutureProvider.autoDispose.family<List<MasterPortfolioItem>, String>(
  (ref, masterId) => ref.watch(masterCabinetRemoteProvider).portfolio(masterId),
);

final masterReviewsProvider =
    FutureProvider.autoDispose<List<MasterReviewItem>>((ref) {
  return ref.watch(masterCabinetRemoteProvider).reviewsForMe();
});

final masterOrdersProvider =
    FutureProvider.autoDispose<List<MaterialOrder>>((ref) {
  return ref.watch(masterCabinetRemoteProvider).myOrders();
});

final masterAnalyticsPeriodProvider = StateProvider.autoDispose<int>((_) => 30);

final masterAnalyticsProvider =
    FutureProvider.autoDispose<MasterAnalytics>((ref) {
  final period = ref.watch(masterAnalyticsPeriodProvider);
  return ref.watch(masterCabinetRemoteProvider).analytics(period: period);
});

/// Заказы материалов мастера — те же, что и у клиента (`/orders/me`).
/// Бэк отдаёт CustomerOrder, мы используем эту модель напрямую — она
/// богаче, чем `MaterialOrder`, и содержит реальные статусы доставки.
final masterShopOrdersProvider =
    FutureProvider.autoDispose<List<CustomerOrder>>((ref) async {
  final ds = ref.watch(ordersRemoteDatasourceProvider);
  final page = await ds.myOrders(page: 1, limit: 50);
  return page.data;
});

/// Суммарный счётчик непрочитанных сообщений в чатах. Использует
/// `GET /chat/unread` (см. `ChatEndpoints.unread`). Используется для
/// бейджа на кнопке «Чаты» в master notifications hub.
final masterUnreadChatCountProvider =
    FutureProvider.autoDispose<int>((ref) async {
  return ref.watch(chatRemoteDatasourceProvider).unreadTotal();
});

// ═══════════════════════════════════════════════════════════════════
// BOTTOM NAV
// ═══════════════════════════════════════════════════════════════════

class MasterBottomNav extends ConsumerWidget {
  const MasterBottomNav({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadNotifications = ref.watch(unreadCountProvider).valueOrNull ?? 0;
    final cartCount = ref.watch(cartControllerProvider).items.length;
    return DsBottomNav(
      currentIndex: shell.currentIndex,
      onTap: (index) => shell.goBranch(
        index,
        initialLocation: index == shell.currentIndex,
      ),
      items: [
        const DsBottomNavItem.brand(
          label: 'Главная',
          brandAsset: BrandIcons.home,
        ),
        const DsBottomNavItem.brand(
          label: 'Заявки',
          brandAsset: BrandIcons.document,
        ),
        DsBottomNavItem.brand(
          label: 'Магазин',
          brandAsset: BrandIcons.shop,
          badgeCount: cartCount > 0 ? cartCount : null,
        ),
        DsBottomNavItem.brand(
          label: 'Уведомления',
          brandAsset: BrandIcons.plusCircle,
          badgeCount: unreadNotifications > 0 ? unreadNotifications : null,
        ),
        const DsBottomNavItem.brand(
          label: 'Профиль',
          brandAsset: BrandIcons.person,
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// SHARED WIDGETS — v2 brand
// ═══════════════════════════════════════════════════════════════════

class _VerificationBanner extends StatelessWidget {
  const _VerificationBanner({required this.status});
  final MasterVerificationStatus status;

  @override
  Widget build(BuildContext context) {
    if (status.isActive) return const SizedBox.shrink();
    final bg = status.accent.withValues(alpha: 0.1);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(
          color: status.accent.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration:
                BoxDecoration(color: status.accent, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: const Icon(
              Icons.info_outline_rounded,
              color: AppColors.white,
              size: 18,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Статус верификации',
                  style: AppTypography.caption.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    color: AppColors.darkGrey,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  status.label,
                  style: AppTypography.headingSM.copyWith(
                    color: status.accent,
                    fontWeight: FontWeight.w900,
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

/// Maps a backend status string onto the brandbook DsStatus pill so the
/// dashboard/request list share the same 5-stage visual language as the
/// client side.
DsStatus? _dsStatusFor(String status) {
  switch (status) {
    case 'master_assigned':
      return DsStatus.accepted;
    case 'searching_master':
      return DsStatus.found;
    case 'master_in_progress':
      return DsStatus.working;
    case 'master_reported_done':
      return DsStatus.soon;
    case 'completed':
      return DsStatus.done;
    default:
      return null;
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final label = kMasterRequestStatusLabels[status] ?? status;
    final ds = _dsStatusFor(status);
    if (ds != null) {
      return DsStatusPill(status: ds, label: label, dense: true);
    }
    // Cancelled / unknown → grey pill.
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: AppColors.cloud,
        borderRadius: AppRadii.borderFull,
      ),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(
          color: AppColors.darkGrey,
          fontWeight: FontWeight.w800,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.mist),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          Text(
            value,
            style: AppTypography.displayLG.copyWith(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: AppColors.black,
              height: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label.toUpperCase(),
            style: AppTypography.caption.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
              color: AppColors.darkGrey,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.caption,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String caption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 104),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm + 2,
          AppSpacing.md,
          AppSpacing.sm + 2,
          AppSpacing.sm + 2,
        ),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.mist),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: AppColors.yellow,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: AppColors.black, size: 20),
            ),
            const SizedBox(height: AppSpacing.sm + 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.headingSM.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: AppColors.black,
                letterSpacing: -0.2,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.darkGrey,
                letterSpacing: 0.1,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// DASHBOARD
// ═══════════════════════════════════════════════════════════════════

class MasterDashboardPage extends ConsumerWidget {
  const MasterDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboardAsync = ref.watch(masterDashboardProvider);
    final profileAsync = ref.watch(myMasterProfileProvider);
    final recentAsync = ref.watch(masterRequestsProvider);
    final unreadNotifications = ref.watch(unreadCountProvider).valueOrNull ?? 0;

    return AppScaffold(
      body: RefreshIndicator(
        color: AppColors.black,
        backgroundColor: AppColors.yellow,
        onRefresh: () async {
          ref
            ..invalidate(masterDashboardProvider)
            ..invalidate(myMasterProfileProvider)
            ..invalidate(masterRequestsProvider);
        },
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // ── Top bar ─────────────────────────────────────────────
            SafeArea(
              bottom: false,
              child: profileAsync.when(
                loading: () => _DashboardTopBar(
                  name: 'Мастер',
                  onProfileTap: () =>
                      context.pushNamed(AppRoutes.masterProfileName),
                  onNotificationsTap: () =>
                      context.pushNamed(AppRoutes.notificationsName),
                  hasUnread: unreadNotifications > 0,
                ),
                error: (_, __) => _DashboardTopBar(
                  name: 'Мастер',
                  onProfileTap: () =>
                      context.pushNamed(AppRoutes.masterProfileName),
                  onNotificationsTap: () =>
                      context.pushNamed(AppRoutes.notificationsName),
                  hasUnread: unreadNotifications > 0,
                ),
                data: (p) => _DashboardTopBar(
                  name: p.name,
                  avatarUrl: p.avatarUrl,
                  cityName: p.cityName,
                  onProfileTap: () =>
                      context.pushNamed(AppRoutes.masterProfileName),
                  onNotificationsTap: () =>
                      context.pushNamed(AppRoutes.notificationsName),
                  hasUnread: unreadNotifications > 0,
                ),
              ),
            ),
            // ── Verification banner (hidden when active) ───────────
            profileAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
              data: (p) => p.verificationStatus.isActive
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.xs,
                        AppSpacing.lg,
                        0,
                      ),
                      child: _VerificationBanner(status: p.verificationStatus),
                    ),
            ),
            const SizedBox(height: AppSpacing.sm),
            // ── Dark hero ───────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: dashboardAsync.when(
                loading: () => const DsHeroDark(
                  eyebrow: 'Кабинет мастера',
                  title: 'Загружаем\nваши данные…',
                  description: 'Подождите пару секунд — мы уже тут.',
                  showLiveDot: false,
                ),
                error: (_, __) => const DsHeroDark(
                  eyebrow: 'Кабинет мастера',
                  title: 'Не удалось\nзагрузить',
                  description: 'Проверьте интернет и потяните экран вниз.',
                  mascot: DsMascotEmotion.angry,
                  showLiveDot: false,
                ),
                data: (d) => DsHeroDark(
                  eyebrow: d.inProgress > 0
                      ? 'В РАБОТЕ · ${d.inProgress}'
                      : 'МАСТЕР СВОБОДЕН',
                  title: d.inProgress > 0
                      ? 'Активно:\n${d.inProgress} ${_plural(d.inProgress, "заявка", "заявки", "заявок")}'
                      : 'Готовы\nбрать заказы',
                  description: d.inProgress > 0
                      ? 'Выполните текущие, чтобы увидеть новые предложения.'
                      : 'Следите за заявками — первый отклик выигрывает.',
                  ctaLabel: 'К заявкам',
                  onCtaTap: () => context.goNamed(AppRoutes.masterRequestsName),
                  mascot: DsMascotEmotion.happy,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            // ── Stat triad ──────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: dashboardAsync.when(
                loading: () => const SizedBox(height: 84),
                error: (_, __) => const SizedBox.shrink(),
                data: (d) => DsStatTriad(
                  cells: [
                    DsStatCell(
                      value: d.rating.toStringAsFixed(1),
                      valueSuffix: ' ★',
                      label: 'рейтинг',
                      accentColor: AppColors.yellowDeep,
                    ),
                    DsStatCell(
                      value: d.completed.toString(),
                      label: 'выполнено',
                    ),
                    DsStatCell(
                      value: d.reviewsCount.toString(),
                      label: 'отзывов',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            // ── Quick actions ───────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg + 4,
                0,
                AppSpacing.lg + 4,
                AppSpacing.xs + 2,
              ),
              child: Text(
                'БЫСТРЫЕ ДЕЙСТВИЯ',
                style: AppTypography.caption.copyWith(
                  fontSize: 11,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w800,
                  color: AppColors.darkGrey,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: _QuickActionTile(
                      icon: Icons.schedule_rounded,
                      label: 'График',
                      caption: 'часы работы',
                      onTap: () => context.pushNamed(
                        AppRoutes.masterScheduleName,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _QuickActionTile(
                      icon: Icons.bar_chart_rounded,
                      label: 'Аналитика',
                      caption: 'статистика',
                      onTap: () => context.pushNamed(
                        AppRoutes.masterAnalyticsName,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _QuickActionTile(
                      icon: Icons.support_agent_rounded,
                      label: 'Поддержка',
                      caption: 'связь с нами',
                      onTap: () => context.pushNamed(
                        AppRoutes.masterSupportName,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            // ── Recent requests ─────────────────────────────────────
            DsSectionHeader(
              title: 'Последние заявки',
              actionLabel: 'Все',
              onActionTap: () => context.goNamed(AppRoutes.masterRequestsName),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg + 4,
                0,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: recentAsync.when(
                loading: () => const AppLoadingView(),
                error: (e, _) => AppErrorView(
                  message: 'Не удалось загрузить заявки',
                  onRetry: () => ref.invalidate(masterRequestsProvider),
                ),
                data: (items) {
                  if (items.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(AppRadii.lg),
                        border: Border.all(color: AppColors.mist),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: const BoxDecoration(
                              color: AppColors.cloud,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.inbox_rounded,
                              color: AppColors.lightGrey,
                              size: 26,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Нет заявок',
                            style: AppTypography.headingSM.copyWith(
                              color: AppColors.black,
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Новые заявки появятся здесь',
                            textAlign: TextAlign.center,
                            style: AppTypography.bodySM.copyWith(
                              color: AppColors.darkGrey,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  final preview = items.take(5).toList();
                  return Column(
                    children: [
                      for (final r in preview)
                        Padding(
                          padding: const EdgeInsets.only(
                            bottom: AppSpacing.sm,
                          ),
                          child: _MasterRequestTile(request: r),
                        ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.xl3),
          ],
        ),
      ),
    );
  }

  String _plural(int n, String one, String few, String many) {
    final lastTwo = n % 100;
    if (lastTwo >= 11 && lastTwo <= 14) return many;
    final last = n % 10;
    if (last == 1) return one;
    if (last >= 2 && last <= 4) return few;
    return many;
  }
}

class _DashboardTopBar extends StatelessWidget {
  const _DashboardTopBar({
    required this.name,
    required this.onProfileTap,
    required this.onNotificationsTap,
    required this.hasUnread,
    this.avatarUrl,
    this.cityName,
  });

  final String name;
  final String? avatarUrl;
  final String? cityName;
  final VoidCallback onProfileTap;
  final VoidCallback onNotificationsTap;
  final bool hasUnread;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          DsPressable(
            onTap: onProfileTap,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.yellow,
                borderRadius: BorderRadius.circular(14),
                image: avatarUrl != null
                    ? DecorationImage(
                        image: CachedNetworkImageProvider(avatarUrl!),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              alignment: Alignment.center,
              child: avatarUrl == null
                  ? Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'М',
                      style: AppTypography.headingMD.copyWith(
                        color: AppColors.black,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(width: AppSpacing.sm + 2),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'КАБИНЕТ МАСТЕРА',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.darkGrey,
                    fontSize: 10,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  name,
                  style: AppTypography.headingMD.copyWith(
                    fontSize: 17,
                    color: AppColors.black,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.3,
                    height: 1.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (cityName != null && cityName!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(
                        Icons.place_outlined,
                        size: 12,
                        color: AppColors.lightGrey,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          cityName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.caption.copyWith(
                            fontSize: 11,
                            color: AppColors.darkGrey,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          DsPressable(
            onTap: onNotificationsTap,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.cloud,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.notifications_none_rounded,
                    size: 22,
                    color: AppColors.black,
                  ),
                ),
                if (hasUnread)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: AppColors.danger,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.white,
                          width: 2,
                        ),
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

class _MasterRequestTile extends StatelessWidget {
  const _MasterRequestTile({required this.request});
  final MasterRequest request;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: () => context.pushNamed(
        AppRoutes.masterRequestDetailName,
        pathParameters: {'id': request.id},
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.mist),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: AppColors.yellowWash,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.handyman_rounded,
                color: AppColors.yellowDeep,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          request.specialization ?? 'Заявка',
                          style: AppTypography.headingSM.copyWith(
                            color: AppColors.black,
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                            letterSpacing: -0.1,
                            height: 1.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (request.requestNumber != null) ...[
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          '#${request.requestNumber}',
                          style: AppTypography.mono.copyWith(
                            color: AppColors.darkGrey,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (request.address != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      request.address!,
                      style: AppTypography.caption.copyWith(
                        color: AppColors.darkGrey,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        height: 1.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 8),
                  _StatusChip(status: request.status),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.lightGrey,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// REQUESTS LIST
// ═══════════════════════════════════════════════════════════════════

class MasterRequestsPage extends ConsumerStatefulWidget {
  const MasterRequestsPage({super.key});

  @override
  ConsumerState<MasterRequestsPage> createState() => _MasterRequestsPageState();
}

class _MasterRequestsPageState extends ConsumerState<MasterRequestsPage> {
  String _filter = 'all';
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _pollTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) ref.invalidate(masterRequestsProvider);
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  List<MasterRequest> _apply(List<MasterRequest> items) {
    switch (_filter) {
      case 'new':
        return items.where((r) => r.status == 'master_assigned').toList();
      case 'in_progress':
        return items.where((r) => r.status == 'master_in_progress').toList();
      case 'done':
        return items
            .where(
              (r) =>
                  r.status == 'completed' || r.status == 'master_reported_done',
            )
            .toList();
      default:
        return items;
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(masterRequestsProvider);
    final all = async.valueOrNull ?? const <MasterRequest>[];
    final newCount = all.where((r) => r.status == 'master_assigned').length;
    final inProgressCount =
        all.where((r) => r.status == 'master_in_progress').length;
    final doneCount = all
        .where(
          (r) => r.status == 'completed' || r.status == 'master_reported_done',
        )
        .length;

    return AppScaffold(
      appBar: const DsAppBar(title: 'Заявки'),
      body: Column(
        children: [
          // Filter chip rail.
          // Don't constrain the rail height — a fixed SizedBox clipped the
          // 36px chip and made labels feel squashed; let the chip's
          // intrinsic height drive layout.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                _FilterChip(
                  label: 'Все',
                  count: all.length,
                  selected: _filter == 'all',
                  onTap: () => setState(() => _filter = 'all'),
                ),
                _FilterChip(
                  label: 'Новые',
                  count: newCount,
                  selected: _filter == 'new',
                  onTap: () => setState(() => _filter = 'new'),
                ),
                _FilterChip(
                  label: 'В работе',
                  count: inProgressCount,
                  selected: _filter == 'in_progress',
                  onTap: () => setState(() => _filter = 'in_progress'),
                ),
                _FilterChip(
                  label: 'Завершённые',
                  count: doneCount,
                  selected: _filter == 'done',
                  onTap: () => setState(() => _filter = 'done'),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.black,
              backgroundColor: AppColors.yellow,
              onRefresh: () async => ref.invalidate(masterRequestsProvider),
              child: async.when(
                loading: () => const AppLoadingView(),
                error: (e, _) => AppErrorView(
                  message: 'Не удалось загрузить заявки',
                  onRetry: () => ref.invalidate(masterRequestsProvider),
                ),
                data: (items) {
                  final filtered = _apply(items);
                  if (filtered.isEmpty) {
                    return ListView(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      children: [
                        const SizedBox(height: 80),
                        const Center(
                          child: DsMascot(
                            emotion: DsMascotEmotion.neutral,
                            size: 120,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Нет заявок',
                          textAlign: TextAlign.center,
                          style: AppTypography.headingMD.copyWith(
                            color: AppColors.black,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Здесь появятся назначенные заявки',
                          textAlign: TextAlign.center,
                          style: AppTypography.bodySM.copyWith(
                            color: AppColors.darkGrey,
                          ),
                        ),
                      ],
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.xl3,
                    ),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (_, i) =>
                        _MasterRequestCard(request: filtered[i]),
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

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final showCount = count != null;
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: DsPressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md - 2),
          decoration: BoxDecoration(
            color: selected ? AppColors.black : AppColors.white,
            borderRadius: AppRadii.borderFull,
            border: Border.all(
              color: selected ? AppColors.black : AppColors.mist,
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: AppTypography.bodySM.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                  color: selected ? AppColors.yellow : AppColors.black,
                ),
              ),
              if (showCount) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.yellow.withValues(alpha: 0.18)
                        : AppColors.cloud,
                    borderRadius: AppRadii.borderFull,
                  ),
                  constraints: const BoxConstraints(minWidth: 22),
                  alignment: Alignment.center,
                  child: Text(
                    '$count',
                    style: AppTypography.caption.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                      color: selected ? AppColors.yellow : AppColors.darkGrey,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MasterRequestCard extends ConsumerStatefulWidget {
  const _MasterRequestCard({required this.request});
  final MasterRequest request;

  @override
  ConsumerState<_MasterRequestCard> createState() => _MasterRequestCardState();
}

class _MasterRequestCardState extends ConsumerState<_MasterRequestCard> {
  bool _acting = false;

  Future<void> _run(
    Future<Either<String, MasterRequest>> Function() op,
    String successMessage,
  ) async {
    if (_acting) return;
    setState(() => _acting = true);
    final result = await op();
    if (!mounted) return;
    result.fold(
      (err) {
        setState(() => _acting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err)),
        );
      },
      (_) {
        setState(() => _acting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(successMessage)),
        );
        ref
          ..invalidate(masterRequestsProvider)
          ..invalidate(masterDashboardProvider);
      },
    );
  }

  Future<void> _accept() async {
    final repo = ref.read(masterCabinetRepositoryProvider);
    await _run(() => repo.accept(widget.request.id), 'Заявка принята');
  }

  Future<void> _complete() async {
    final repo = ref.read(masterCabinetRepositoryProvider);
    await _run(
      () => repo.complete(widget.request.id),
      'Отмечено как выполненное',
    );
  }

  Future<void> _reject() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final ctl = TextEditingController();
        return AlertDialog(
          title: const Text('Отказаться от заявки'),
          content: TextField(
            controller: ctl,
            decoration: const InputDecoration(hintText: 'Причина (опц.)'),
            maxLines: 3,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Отмена'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(ctl.text.trim()),
              child: const Text('Отказаться'),
            ),
          ],
        );
      },
    );
    if (reason == null) return;
    final repo = ref.read(masterCabinetRepositoryProvider);
    await _run(
      () => repo.reject(widget.request.id, reason.isEmpty ? null : reason),
      'Вы отказались от заявки',
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    return DsPressable(
      onTap: () => context.pushNamed(
        AppRoutes.masterRequestDetailName,
        pathParameters: {'id': r.id},
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.mist),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _StatusChip(status: r.status),
                const Spacer(),
                if (r.requestNumber != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.black,
                      borderRadius: AppRadii.borderFull,
                    ),
                    child: Text(
                      '#${r.requestNumber}',
                      style: AppTypography.mono.copyWith(
                        color: AppColors.yellow,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              r.specialization ?? 'Заявка',
              style: AppTypography.headingMD.copyWith(
                color: AppColors.black,
                fontWeight: FontWeight.w900,
                fontSize: 18,
              ),
            ),
            if (r.address != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  const Icon(
                    Icons.place_rounded,
                    size: 14,
                    color: AppColors.darkGrey,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      r.address!,
                      style: AppTypography.bodySM.copyWith(
                        color: AppColors.darkGrey,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
            if (r.comment != null && r.comment!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.pageBg,
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                ),
                child: Text(
                  r.comment!,
                  style: AppTypography.caption.copyWith(
                    color: AppColors.darkGrey,
                    height: 1.4,
                    fontSize: 12,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                const Icon(
                  Icons.schedule_rounded,
                  size: 13,
                  color: AppColors.lightGrey,
                ),
                const SizedBox(width: 4),
                Text(
                  DateFormat('d MMM, HH:mm', 'ru').format(r.createdAt),
                  style: AppTypography.caption.copyWith(
                    color: AppColors.lightGrey,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            if (r.isActionable) ...[
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  if (r.canAccept)
                    Expanded(
                      child: DsPrimaryButton(
                        label: 'Взять в работу',
                        onPressed: _acting ? null : _accept,
                        loading: _acting,
                      ),
                    ),
                  if (r.canComplete)
                    Expanded(
                      child: DsPrimaryButton(
                        label: 'Выполнено',
                        onPressed: _acting ? null : _complete,
                        loading: _acting,
                      ),
                    ),
                  if (r.canReject) ...[
                    const SizedBox(width: AppSpacing.xs),
                    DsPressable(
                      onTap: _acting ? null : _reject,
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.dangerBg,
                          borderRadius: BorderRadius.circular(AppRadii.md),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.close_rounded,
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
            if (r.status == 'master_reported_done')
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.yellowWash,
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                    border: Border.all(color: AppColors.yellowSoft),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.hourglass_top_rounded,
                        size: 14,
                        color: AppColors.yellowDeep,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Ожидает подтверждения администратором',
                          style: AppTypography.caption.copyWith(
                            color: AppColors.yellowDeep,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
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

// ═══════════════════════════════════════════════════════════════════
// REQUEST DETAIL
// ═══════════════════════════════════════════════════════════════════

class MasterRequestDetailPage extends ConsumerWidget {
  const MasterRequestDetailPage({required this.id, super.key});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(masterRequestDetailProvider(id));
    return AppScaffold(
      appBar: const DsAppBar(title: 'Заявка'),
      body: async.when(
        loading: () => const AppLoadingView(),
        error: (_, __) => AppErrorView(
          message: 'Не удалось загрузить заявку',
          onRetry: () => ref.invalidate(masterRequestDetailProvider(id)),
        ),
        data: (r) => ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.xl2,
          ),
          children: [
            // Hero card with status, number and specialization.
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadii.xl),
                gradient: const LinearGradient(
                  begin: Alignment(-0.9, -0.9),
                  end: Alignment(0.9, 0.9),
                  colors: [Color(0xFF0B0B0C), Color(0xFF1A1A1E)],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _StatusChip(status: r.status),
                      const Spacer(),
                      if (r.requestNumber != null)
                        Text(
                          '#${r.requestNumber}',
                          style: AppTypography.mono.copyWith(
                            color: AppColors.yellow,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    r.specialization ?? 'Заявка',
                    style: AppTypography.displayLG.copyWith(
                      color: AppColors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    DateFormat('d MMMM yyyy, HH:mm', 'ru').format(r.createdAt),
                    style: AppTypography.caption.copyWith(
                      color: AppColors.white.withValues(alpha: 0.6),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            // Detail rows in a card.
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(AppRadii.lg),
                border: Border.all(color: AppColors.mist),
              ),
              child: Column(
                children: [
                  if (r.address != null)
                    _detailRow(Icons.place_rounded, 'Адрес', r.address!),
                  if (r.clientName != null)
                    _detailRow(
                      Icons.person_rounded,
                      'Клиент',
                      r.clientName!,
                    ),
                  if (r.phone != null)
                    _detailRow(Icons.phone_rounded, 'Телефон', r.phone!),
                  if (r.contactDatetime != null)
                    _detailRow(
                      Icons.schedule_rounded,
                      'Удобное время',
                      DateFormat('d MMM yyyy, HH:mm', 'ru')
                          .format(r.contactDatetime!),
                    ),
                  if (r.comment != null && r.comment!.isNotEmpty)
                    _detailRow(
                      Icons.notes_rounded,
                      'Комментарий',
                      r.comment!,
                      last: r.additionalServices == null ||
                          r.additionalServices!.isEmpty,
                    ),
                  if (r.additionalServices != null &&
                      r.additionalServices!.isNotEmpty)
                    _detailRow(
                      Icons.list_rounded,
                      'Доп. услуги',
                      r.additionalServices!.join(', '),
                      last: true,
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (r.chatRoomId != null)
              DsPrimaryButton(
                label: 'Открыть чат',
                expanded: true,
                variant: DsButtonVariant.dark,
                icon: Icons.chat_bubble_outline_rounded,
                onPressed: () => context.pushNamed(
                  AppRoutes.masterChatRoomName,
                  pathParameters: {'roomId': r.chatRoomId!},
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(
    IconData icon,
    String label,
    String value, {
    bool last = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: AppColors.yellowWash,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 16, color: AppColors.yellowDeep),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: AppTypography.caption.copyWith(
                    color: AppColors.darkGrey,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: AppTypography.bodyMD.copyWith(
                    color: AppColors.black,
                    fontWeight: FontWeight.w700,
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

// ═══════════════════════════════════════════════════════════════════
// PROFILE
// ═══════════════════════════════════════════════════════════════════

class MasterProfilePage extends ConsumerWidget {
  const MasterProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myMasterProfileProvider);
    return AppScaffold(
      appBar: const DsAppBar(title: 'Профиль'),
      body: async.when(
        loading: () => const AppLoadingView(),
        error: (_, __) => AppErrorView(
          message: 'Не удалось загрузить профиль',
          onRetry: () => ref.invalidate(myMasterProfileProvider),
        ),
        data: (p) => ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xl3,
          ),
          children: [
            // Avatar + name + rating hero card (dark).
            _ProfileHeroCard(profile: p),
            const SizedBox(height: AppSpacing.md),
            // Stat triad — rating, reviews, specializations count.
            DsStatTriad(
              cells: [
                DsStatCell(
                  value: (p.rating ?? 0).toStringAsFixed(1),
                  valueSuffix: ' ★',
                  label: 'рейтинг',
                  accentColor: AppColors.yellowDeep,
                ),
                DsStatCell(
                  value: (p.reviewsCount ?? 0).toString(),
                  label: 'отзывов',
                ),
                DsStatCell(
                  value: p.specializations.length.toString(),
                  label: 'специализаций',
                ),
              ],
            ),
            if (!p.verificationStatus.isActive) ...[
              const SizedBox(height: AppSpacing.md),
              _VerificationBanner(status: p.verificationStatus),
            ],
            if (p.specializations.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Padding(
                padding: const EdgeInsets.only(left: 2),
                child: Text(
                  'СПЕЦИАЛИЗАЦИИ',
                  style: AppTypography.caption.copyWith(
                    fontSize: 10,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w800,
                    color: AppColors.darkGrey,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final s in p.specializations)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.black,
                        borderRadius: AppRadii.borderFull,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 18,
                            height: 18,
                            decoration: const BoxDecoration(
                              color: AppColors.yellow,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.check_rounded,
                              size: 12,
                              color: AppColors.black,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            s,
                            style: AppTypography.caption.copyWith(
                              color: AppColors.yellow,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            // ── Кабинет ───────────────────────────────────────────────
            const _ProfileSectionLabel('Кабинет'),
            _ProfileMenuTile(
              icon: Icons.edit_rounded,
              label: 'Личные данные',
              subtitle: 'Имя, контакты, о себе',
              onTap: () => context.pushNamed(AppRoutes.masterProfileEditName),
            ),
            _ProfileMenuTile(
              icon: Icons.analytics_rounded,
              label: 'Аналитика',
              subtitle: 'Заявки и заработок',
              onTap: () => context.pushNamed(AppRoutes.masterAnalyticsName),
            ),
            _ProfileMenuTile(
              icon: Icons.photo_library_rounded,
              label: 'Портфолио',
              subtitle: 'Ваши работы',
              onTap: () => context.pushNamed(AppRoutes.masterPortfolioName),
            ),
            _ProfileMenuTile(
              icon: Icons.schedule_rounded,
              label: 'Расписание',
              subtitle: 'Часы работы',
              onTap: () => context.pushNamed(AppRoutes.masterScheduleName),
            ),
            _ProfileMenuTile(
              icon: Icons.star_rate_rounded,
              label: 'Отзывы',
              subtitle:
                  '${p.reviewsCount ?? 0} ${_pluralReviews(p.reviewsCount ?? 0)}',
              onTap: () => context.pushNamed(AppRoutes.masterReviewsName),
            ),
            // ── Магазин ───────────────────────────────────────────────
            const SizedBox(height: AppSpacing.lg),
            const _ProfileSectionLabel('Магазин'),
            _ProfileMenuTile(
              icon: Icons.storefront_rounded,
              label: 'Купить материалы',
              subtitle: 'Каталог инструмента и стройматериалов',
              onTap: () => context.pushNamed(AppRoutes.catalogName),
            ),
            _ProfileMenuTile(
              icon: Icons.shopping_bag_rounded,
              label: 'Заказы материалов',
              subtitle: 'История и активные заказы',
              onTap: () => context.pushNamed(AppRoutes.masterShopName),
            ),
            // ── Связь ─────────────────────────────────────────────────
            const SizedBox(height: AppSpacing.lg),
            const _ProfileSectionLabel('Связь'),
            _ProfileMenuTile(
              icon: Icons.chat_bubble_rounded,
              label: 'Чаты',
              subtitle: 'Клиенты и поддержка',
              onTap: () => context.pushNamed(AppRoutes.masterChatName),
            ),
            _ProfileMenuTile(
              icon: Icons.support_agent_rounded,
              label: 'Поддержка',
              subtitle: 'Контакты франчайзи и FAQ',
              onTap: () => context.pushNamed(AppRoutes.masterSupportName),
            ),
            // ── Аккаунт и безопасность ────────────────────────────────
            const SizedBox(height: AppSpacing.lg),
            const _ProfileSectionLabel('Аккаунт и безопасность'),
            if (!p.verificationStatus.isActive)
              _ProfileMenuTile(
                icon: Icons.verified_rounded,
                label: 'Статус верификации',
                subtitle: p.verificationStatus.label,
                accent: p.verificationStatus.accent,
                onTap: () =>
                    context.pushNamed(AppRoutes.masterVerificationName),
              )
            else
              _ProfileMenuTile(
                icon: Icons.verified_rounded,
                label: 'Документы и верификация',
                subtitle: 'Активен',
                accent: AppColors.success,
                onTap: () =>
                    context.pushNamed(AppRoutes.masterVerificationName),
              ),
            _ProfileMenuTile(
              icon: Icons.lock_rounded,
              label: 'Сменить пароль',
              subtitle: 'Безопасность аккаунта',
              onTap: () => context.pushNamed(AppRoutes.changePasswordName),
            ),
            _ProfileMenuTile(
              icon: Icons.public_rounded,
              label: 'Публичный профиль',
              subtitle: 'Как вас видят клиенты',
              onTap: () => context.pushNamed(
                AppRoutes.masterDetailName,
                pathParameters: {'id': p.masterProfileId ?? p.id},
              ),
            ),
            _ProfileMenuTile(
              icon: Icons.settings_rounded,
              label: 'Настройки приложения',
              subtitle: 'Уведомления, язык',
              onTap: () => context.pushNamed(AppRoutes.settingsName),
            ),
            const SizedBox(height: AppSpacing.xl),
            DsPressable(
              onTap: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: AppColors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.lg),
                    ),
                    title: Text(
                      'Выйти из аккаунта?',
                      style: AppTypography.headingMD.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    content: Text(
                      'Вы вернётесь на экран входа.',
                      style: AppTypography.bodySM.copyWith(
                        color: AppColors.darkGrey,
                        height: 1.4,
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: const Text('Отмена'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        child: const Text(
                          'Выйти',
                          style: TextStyle(color: AppColors.danger),
                        ),
                      ),
                    ],
                  ),
                );
                if (confirmed != true) return;
                await ref.read(authControllerProvider.notifier).logout();
                if (context.mounted) {
                  context.goNamed(AppRoutes.authLoginName);
                }
              },
              child: Container(
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: AppRadii.borderFull,
                  border: Border.all(
                    color: AppColors.danger.withValues(alpha: 0.4),
                    width: 1.4,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.logout_rounded,
                      color: AppColors.danger,
                      size: 18,
                    ),
                    const SizedBox(width: AppSpacing.xs + 2),
                    Text(
                      'Выйти из аккаунта',
                      style: AppTypography.headingSM.copyWith(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        letterSpacing: -0.1,
                      ),
                    ),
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

class _ProfileHeroCard extends StatelessWidget {
  const _ProfileHeroCard({required this.profile});
  final MasterProfileData profile;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.xl),
        gradient: const LinearGradient(
          begin: Alignment(-0.9, -0.9),
          end: Alignment(0.9, 0.9),
          colors: [Color(0xFF0B0B0C), Color(0xFF1A1A1E)],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.yellow,
              shape: BoxShape.circle,
              image: profile.avatarUrl != null
                  ? DecorationImage(
                      image: CachedNetworkImageProvider(profile.avatarUrl!),
                      fit: BoxFit.cover,
                    )
                  : null,
              boxShadow: [
                BoxShadow(
                  color: AppColors.yellow.withValues(alpha: 0.3),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: profile.avatarUrl == null
                ? Text(
                    profile.name.isNotEmpty
                        ? profile.name[0].toUpperCase()
                        : '?',
                    style: AppTypography.displayLG.copyWith(
                      color: AppColors.black,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (profile.verificationStatus.isActive)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.2),
                      borderRadius: AppRadii.borderFull,
                      border: Border.all(
                        color: AppColors.success.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.verified_rounded,
                          size: 11,
                          color: AppColors.success,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          'АКТИВЕН',
                          style: AppTypography.caption.copyWith(
                            color: AppColors.success,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  profile.name,
                  style: AppTypography.displayLG.copyWith(
                    color: AppColors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (profile.cityName != null) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        Icons.place_rounded,
                        size: 12,
                        color: AppColors.white.withValues(alpha: 0.55),
                      ),
                      const SizedBox(width: 2),
                      Text(
                        profile.cityName!,
                        style: AppTypography.caption.copyWith(
                          color: AppColors.white.withValues(alpha: 0.55),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileSectionLabel extends StatelessWidget {
  const _ProfileSectionLabel(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        4,
        AppSpacing.xs,
        4,
        AppSpacing.sm,
      ),
      child: Text(
        label.toUpperCase(),
        style: AppTypography.caption.copyWith(
          fontSize: 11,
          letterSpacing: 1.4,
          fontWeight: FontWeight.w800,
          color: AppColors.darkGrey,
        ),
      ),
    );
  }
}

String _pluralReviews(int n) {
  final lastTwo = n % 100;
  if (lastTwo >= 11 && lastTwo <= 14) return 'отзывов';
  final last = n % 10;
  if (last == 1) return 'отзыв';
  if (last >= 2 && last <= 4) return 'отзыва';
  return 'отзывов';
}

class _ProfileMenuTile extends StatelessWidget {
  const _ProfileMenuTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.accent,
  });
  final IconData icon;
  final String label;
  final String? subtitle;
  final Color? accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = accent ?? AppColors.yellowDeep;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs + 2),
      child: DsPressable(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.sm + 2,
            AppSpacing.sm + 2,
            AppSpacing.sm + 2,
            AppSpacing.sm + 2,
          ),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(color: AppColors.mist),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: a.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: a, size: 20),
              ),
              const SizedBox(width: AppSpacing.sm + 4),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.headingSM.copyWith(
                        color: AppColors.black,
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        letterSpacing: -0.1,
                        height: 1.2,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption.copyWith(
                          color: AppColors.darkGrey,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.lightGrey,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// PROFILE EDIT
// ═══════════════════════════════════════════════════════════════════

class MasterProfileEditPage extends ConsumerStatefulWidget {
  const MasterProfileEditPage({super.key});

  @override
  ConsumerState<MasterProfileEditPage> createState() =>
      _MasterProfileEditPageState();
}

class _MasterProfileEditPageState extends ConsumerState<MasterProfileEditPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _about = TextEditingController();
  bool _loaded = false;
  bool _saving = false;

  void _hydrate(MasterProfileData p) {
    if (_loaded) return;
    _loaded = true;
    _name.text = p.name;
    _email.text = p.email ?? '';
    _about.text = p.about ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _about.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final repo = ref.read(masterCabinetRepositoryProvider);
    final result = await repo.updateProfile(
      name: _name.text.trim(),
      email: _email.text.trim(),
      about: _about.text.trim(),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (err) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err)),
      ),
      (_) {
        ref.invalidate(myMasterProfileProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Сохранено')),
        );
        context.pop();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myMasterProfileProvider);
    return AppScaffold(
      appBar: const DsAppBar(title: 'Редактировать профиль'),
      body: async.when(
        loading: () => const AppLoadingView(),
        error: (_, __) => AppErrorView(
          message: 'Не удалось загрузить профиль',
          onRetry: () => ref.invalidate(myMasterProfileProvider),
        ),
        data: (p) {
          _hydrate(p);
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xl2,
            ),
            children: [
              const _EditFieldLabel(label: 'ИМЯ'),
              const SizedBox(height: AppSpacing.xs),
              AppInput(controller: _name, hint: 'Ваше имя'),
              const SizedBox(height: AppSpacing.md),
              const _EditFieldLabel(label: 'EMAIL'),
              const SizedBox(height: AppSpacing.xs),
              AppInput(
                controller: _email,
                hint: 'name@example.com',
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: AppSpacing.md),
              const _EditFieldLabel(label: 'О СЕБЕ'),
              const SizedBox(height: AppSpacing.xs),
              AppInput(
                controller: _about,
                hint: 'Опыт работы, сильные стороны, гарантии',
                minLines: 3,
                maxLines: 6,
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.pageBg,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  border: Border.all(color: AppColors.mist),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: AppColors.yellowWash,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.phone_rounded,
                        size: 16,
                        color: AppColors.yellowDeep,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ТЕЛЕФОН',
                            style: AppTypography.caption.copyWith(
                              color: AppColors.darkGrey,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                          ),
                          Text(
                            p.phone,
                            style: AppTypography.bodyMD.copyWith(
                              color: AppColors.black,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      'НЕЛЬЗЯ ИЗМЕНИТЬ',
                      style: AppTypography.caption.copyWith(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.grey,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
              if (p.specializations.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                const _EditFieldLabel(label: 'СПЕЦИАЛИЗАЦИИ'),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final s in p.specializations)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.yellowWash,
                          borderRadius: AppRadii.borderFull,
                          border: Border.all(color: AppColors.yellowSoft),
                        ),
                        child: Text(
                          s,
                          style: AppTypography.caption.copyWith(
                            color: AppColors.black,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              DsPrimaryButton(
                label: 'Сохранить',
                expanded: true,
                loading: _saving,
                onPressed: _saving ? null : _save,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _EditFieldLabel extends StatelessWidget {
  const _EditFieldLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: AppColors.darkGrey,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// SCHEDULE
// ═══════════════════════════════════════════════════════════════════

class MasterSchedulePage extends ConsumerStatefulWidget {
  const MasterSchedulePage({super.key});

  @override
  ConsumerState<MasterSchedulePage> createState() => _MasterSchedulePageState();
}

class _MasterSchedulePageState extends ConsumerState<MasterSchedulePage> {
  MasterSchedule? _local;
  bool _saving = false;

  static const _hours = [
    '07:00',
    '08:00',
    '09:00',
    '10:00',
    '11:00',
    '12:00',
    '13:00',
    '14:00',
    '15:00',
    '16:00',
    '17:00',
    '18:00',
    '19:00',
    '20:00',
    '21:00',
    '22:00',
  ];

  Future<void> _save() async {
    if (_local == null || _saving) return;
    // Local sanity check so the user gets immediate feedback instead of a
    // 400 from the backend when end <= start (backend rejects but the error
    // surface isn't obvious, especially when many rows are wrong at once).
    for (final entry in _local!.days.entries) {
      final day = entry.value;
      if (day == null) continue;
      if (day.end.compareTo(day.start) <= 0) {
        final label = kWeekDayLabels[entry.key] ?? entry.key;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$label: время окончания должно быть позже начала',
            ),
          ),
        );
        return;
      }
    }
    setState(() => _saving = true);
    final repo = ref.read(masterCabinetRepositoryProvider);
    final result = await repo.putSchedule(_local!);
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (err) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err)),
      ),
      (_) {
        ref.invalidate(masterScheduleProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Расписание обновлено')),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(masterScheduleProvider);
    return AppScaffold(
      appBar: const DsAppBar(title: 'Расписание'),
      body: async.when(
        loading: () => const AppLoadingView(),
        error: (_, __) => AppErrorView(
          message: 'Не удалось загрузить расписание',
          onRetry: () => ref.invalidate(masterScheduleProvider),
        ),
        data: (remote) {
          _local ??= remote;
          final s = _local!;
          final activeDays = s.days.values.where((d) => d != null).length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xl2,
            ),
            children: [
              // Summary bar at top.
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.yellowWash,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  border: Border.all(color: AppColors.yellowSoft),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: AppColors.yellow,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.calendar_month_rounded,
                        size: 20,
                        color: AppColors.black,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'РАБОЧИЕ ДНИ',
                            style: AppTypography.caption.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                              color: AppColors.darkGrey,
                            ),
                          ),
                          Text(
                            '$activeDays из 7 дней в неделю',
                            style: AppTypography.headingSM.copyWith(
                              color: AppColors.black,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              for (final key in kWeekDayKeys)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      border: Border.all(
                        color: s.days[key] != null
                            ? AppColors.yellow
                            : AppColors.mist,
                        width: s.days[key] != null ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: s.days[key] != null
                                ? AppColors.black
                                : AppColors.cloud,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            kWeekDayLabels[key]!,
                            style: AppTypography.headingSM.copyWith(
                              color: s.days[key] != null
                                  ? AppColors.yellow
                                  : AppColors.darkGrey,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        if (s.days[key] != null) ...[
                          Expanded(
                            child: Row(
                              children: [
                                _HourDropdown(
                                  value: s.days[key]!.start,
                                  hours: _hours,
                                  onChanged: (v) => setState(() {
                                    _local = s.copyWith({
                                      key: MasterScheduleDay(
                                        start: v,
                                        end: s.days[key]!.end,
                                      ),
                                    });
                                  }),
                                ),
                                const SizedBox(width: 6),
                                const Text(
                                  '–',
                                  style: TextStyle(
                                    color: AppColors.darkGrey,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                _HourDropdown(
                                  value: s.days[key]!.end,
                                  hours: _hours,
                                  onChanged: (v) => setState(() {
                                    _local = s.copyWith({
                                      key: MasterScheduleDay(
                                        start: s.days[key]!.start,
                                        end: v,
                                      ),
                                    });
                                  }),
                                ),
                              ],
                            ),
                          ),
                        ] else
                          Expanded(
                            child: Text(
                              'Выходной',
                              style: AppTypography.bodySM.copyWith(
                                color: AppColors.lightGrey,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        const SizedBox(width: AppSpacing.xs),
                        Switch(
                          value: s.days[key] != null,
                          thumbColor: WidgetStateProperty.resolveWith((states) {
                            if (states.contains(WidgetState.selected)) {
                              return AppColors.black;
                            }
                            return AppColors.lightGrey;
                          }),
                          trackColor: WidgetStateProperty.resolveWith((states) {
                            if (states.contains(WidgetState.selected)) {
                              return AppColors.yellow;
                            }
                            return AppColors.cloud;
                          }),
                          onChanged: (v) => setState(() {
                            _local = s.copyWith({
                              key: v
                                  ? const MasterScheduleDay(
                                      start: '09:00',
                                      end: '18:00',
                                    )
                                  : null,
                            });
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
              DsPrimaryButton(
                label: 'Сохранить',
                expanded: true,
                loading: _saving,
                onPressed: _saving ? null : _save,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HourDropdown extends StatelessWidget {
  const _HourDropdown({
    required this.value,
    required this.hours,
    required this.onChanged,
  });
  final String value;
  final List<String> hours;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: AppColors.pageBg,
        borderRadius: BorderRadius.circular(AppRadii.sm),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isDense: true,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 16,
            color: AppColors.darkGrey,
          ),
          style: AppTypography.mono.copyWith(
            color: AppColors.black,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
          items: hours
              .map(
                (h) => DropdownMenuItem(
                  value: h,
                  child: Text(h),
                ),
              )
              .toList(),
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// PORTFOLIO
// ═══════════════════════════════════════════════════════════════════

class MasterPortfolioPage extends ConsumerStatefulWidget {
  const MasterPortfolioPage({super.key});

  @override
  ConsumerState<MasterPortfolioPage> createState() =>
      _MasterPortfolioPageState();
}

class _MasterPortfolioPageState extends ConsumerState<MasterPortfolioPage> {
  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(myMasterProfileProvider);
    return AppScaffold(
      appBar: const DsAppBar(title: 'Портфолио'),
      body: profileAsync.when(
        loading: () => const AppLoadingView(),
        error: (_, __) => AppErrorView(
          message: 'Не удалось загрузить профиль',
          onRetry: () => ref.invalidate(myMasterProfileProvider),
        ),
        data: (p) {
          final masterId = p.masterProfileId ?? p.id;
          final portfolioAsync = ref.watch(masterPortfolioProvider(masterId));
          return portfolioAsync.when(
            loading: () => const AppLoadingView(),
            error: (_, __) => AppErrorView(
              message: 'Не удалось загрузить портфолио',
              onRetry: () => ref.invalidate(masterPortfolioProvider(masterId)),
            ),
            data: (items) {
              if (items.isEmpty) {
                return ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    const SizedBox(height: 40),
                    DsHeroDark(
                      eyebrow: 'Портфолио пустое',
                      title: 'Покажите\nсвои работы',
                      description:
                          'Фото до/после помогают клиентам выбрать именно вас.',
                      ctaLabel: 'Добавить работу',
                      onCtaTap: () => _openAddSheet(masterId),
                      mascot: DsMascotEmotion.neutral,
                    ),
                  ],
                );
              }
              return GridView.builder(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.xl3 + 56,
                ),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: AppSpacing.sm + 2,
                  crossAxisSpacing: AppSpacing.sm + 2,
                  childAspectRatio: 0.78,
                ),
                itemCount: items.length,
                itemBuilder: (_, i) =>
                    _PortfolioCard(item: items[i], allItems: items),
              );
            },
          );
        },
      ),
      floatingActionButton: profileAsync.whenOrNull(
        data: (p) => DsPressable(
          onTap: () => _openAddSheet(p.masterProfileId ?? p.id),
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.yellow,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.yellow.withValues(alpha: 0.4),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.add_rounded,
              size: 28,
              color: AppColors.black,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openAddSheet(String masterId) async {
    // Бэкенд для загрузки фото портфолио сейчас в разработке
    // (`POST /api/v1/users/upload-url` отдаёт placeholder, а
    // `POST /masters/:id/portfolio` принимает только URL-строки).
    // Чтобы не плодить битые записи без файлов, показываем честный
    // info-экран. Когда хранилище подключат — `_PortfolioUploadSheet`
    // включается обратно.
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
        backgroundColor: AppColors.white,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: AppColors.yellowWash,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.cloud_upload_rounded,
                  size: 28,
                  color: AppColors.yellowDeep,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Загрузка фото — скоро',
                style: AppTypography.headingMD.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: AppColors.black,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Сейчас идёт настройка облачного хранилища на сервере. '
                'Чтобы добавить работу с фото «до» и «после», '
                'воспользуйтесь личным кабинетом на сайте или '
                'подождите следующего обновления приложения.',
                style: AppTypography.bodySM.copyWith(
                  color: AppColors.darkGrey,
                  height: 1.5,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  DsPressable(
                    onTap: () => Navigator.of(ctx).pop(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.yellow,
                        borderRadius: AppRadii.borderFull,
                      ),
                      child: Text(
                        'Понятно',
                        style: AppTypography.headingSM.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: AppColors.black,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted) ref.invalidate(masterPortfolioProvider(masterId));
  }
}

class _PortfolioUploadSheet extends ConsumerStatefulWidget {
  const _PortfolioUploadSheet({required this.masterId});
  final String masterId;

  @override
  ConsumerState<_PortfolioUploadSheet> createState() =>
      _PortfolioUploadSheetState();
}

class _PortfolioUploadSheetState extends ConsumerState<_PortfolioUploadSheet> {
  final _picker = ImagePicker();
  final _description = TextEditingController();
  XFile? _before;
  XFile? _after;
  bool _submitting = false;

  // Keep the client-side upload cap aligned with the backend guard in
  // user-service/MasterPortfolioController (10 MB before re-encoding).
  static const int _maxPortfolioBytes = 10 * 1024 * 1024;

  Future<void> _pick(bool isBefore) async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 2400,
      maxHeight: 2400,
    );
    if (file == null) return;
    final size = await file.length();
    if (!mounted) return;
    if (size > _maxPortfolioBytes) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Файл слишком большой (максимум 10 МБ). Выберите фото поменьше.',
          ),
        ),
      );
      return;
    }
    setState(() {
      if (isBefore) {
        _before = file;
      } else {
        _after = file;
      }
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_before == null && _after == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Выберите хотя бы одно фото (до или после)'),
        ),
      );
      return;
    }
    setState(() => _submitting = true);
    final repo = ref.read(masterCabinetRepositoryProvider);
    final result = await repo.uploadPortfolioItem(
      masterId: widget.masterId,
      beforePhoto: _before,
      afterPhoto: _after,
      description: _description.text.trim(),
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    result.fold(
      (err) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err)),
      ),
      (_) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Добавлено в портфолио')),
        );
        Navigator.of(context).pop();
      },
    );
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xl)),
      ),
      padding: EdgeInsets.only(
        left: AppSpacing.md,
        right: AppSpacing.md,
        top: AppSpacing.md,
        bottom: AppSpacing.md + inset,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Grab handle.
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.mist,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Добавить работу',
            style: AppTypography.headingMD.copyWith(
              color: AppColors.black,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Фото до и после делают портфолио убедительнее',
            style: AppTypography.bodySM
                .copyWith(color: AppColors.darkGrey, fontSize: 12),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _PhotoSlot(
                  label: 'ДО',
                  file: _before,
                  onTap: () => _pick(true),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _PhotoSlot(
                  label: 'ПОСЛЕ',
                  file: _after,
                  onTap: () => _pick(false),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: AppSpacing.xs),
            child: Text(
              'ОПИСАНИЕ',
              style: AppTypography.caption.copyWith(
                fontSize: 10,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w800,
                color: AppColors.darkGrey,
              ),
            ),
          ),
          AppInput(
            controller: _description,
            hint: 'Коротко — что сделано',
            minLines: 2,
            maxLines: 4,
          ),
          const SizedBox(height: AppSpacing.md),
          DsPrimaryButton(
            label: 'Сохранить',
            expanded: true,
            loading: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      ),
    );
  }
}

class _PhotoSlot extends StatelessWidget {
  const _PhotoSlot({
    required this.label,
    required this.file,
    required this.onTap,
  });
  final String label;
  final XFile? file;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final filled = file != null;
    return DsPressable(
      onTap: onTap,
      child: Container(
        height: 140,
        decoration: BoxDecoration(
          color: filled ? AppColors.yellowWash : AppColors.pageBg,
          borderRadius: AppRadii.borderMd,
          border: Border.all(
            color: filled ? AppColors.yellow : AppColors.mist,
            width: filled ? 1.5 : 1,
          ),
        ),
        alignment: Alignment.center,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: filled ? AppColors.success : AppColors.yellow,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                filled ? Icons.check_rounded : Icons.add_a_photo_rounded,
                color: filled ? AppColors.white : AppColors.black,
                size: 22,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              label,
              style: AppTypography.caption.copyWith(
                color: AppColors.black,
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
              ),
            ),
            if (filled) ...[
              const SizedBox(height: 2),
              Text(
                'Готово',
                style: AppTypography.caption.copyWith(
                  color: AppColors.success,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// REVIEWS
// ═══════════════════════════════════════════════════════════════════

class MasterReviewsPage extends ConsumerWidget {
  const MasterReviewsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(masterReviewsProvider);
    return AppScaffold(
      appBar: const DsAppBar(title: 'Отзывы'),
      body: async.when(
        loading: () => const AppLoadingView(),
        error: (_, __) => AppErrorView(
          message: 'Не удалось загрузить отзывы',
          onRetry: () => ref.invalidate(masterReviewsProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: const [
                SizedBox(height: 40),
                DsHeroDark(
                  eyebrow: 'Отзывов пока нет',
                  title: 'Первый\nотзыв ждёт\nвпереди',
                  description:
                      'Выполняйте заявки качественно — клиенты расскажут о вас.',
                  mascot: DsMascotEmotion.neutral,
                  showLiveDot: false,
                ),
              ],
            );
          }
          final avg =
              items.fold<double>(0, (a, r) => a + r.rating) / items.length;
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xl3,
            ),
            itemCount: items.length + 1,
            separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (_, i) {
              if (i == 0) {
                return _ReviewsSummary(
                  averageRating: avg,
                  totalCount: items.length,
                );
              }
              final r = items[i - 1];
              return _MasterReviewCard(review: r);
            },
          );
        },
      ),
    );
  }
}

class _ReviewsSummary extends StatelessWidget {
  const _ReviewsSummary({
    required this.averageRating,
    required this.totalCount,
  });

  final double averageRating;
  final int totalCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.xl),
        gradient: const LinearGradient(
          begin: Alignment(-0.9, -0.9),
          end: Alignment(0.9, 0.9),
          colors: [Color(0xFF0B0B0C), Color(0xFF1A1A1E)],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: AppColors.yellow,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.yellow.withValues(alpha: 0.3),
                  blurRadius: 18,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              averageRating.toStringAsFixed(1),
              style: AppTypography.displayLG.copyWith(
                color: AppColors.black,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: List.generate(5, (i) {
                    final filled = i < averageRating.round();
                    return Icon(
                      Icons.star_rounded,
                      size: 16,
                      color: filled
                          ? AppColors.yellowDeep
                          : AppColors.white.withValues(alpha: 0.2),
                    );
                  }),
                ),
                const SizedBox(height: 4),
                Text(
                  '$totalCount отзывов',
                  style: AppTypography.headingSM.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  'Только от реальных клиентов',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.white.withValues(alpha: 0.55),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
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

class _MasterReviewCard extends StatelessWidget {
  const _MasterReviewCard({required this.review});
  final MasterReviewItem review;

  @override
  Widget build(BuildContext context) {
    final initial = (review.clientName ?? '?').trim().isNotEmpty
        ? review.clientName![0].toUpperCase()
        : '?';
    return DsPlate.outlined(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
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
                      review.clientName ?? 'Клиент',
                      style: AppTypography.headingSM.copyWith(
                        color: AppColors.black,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      DateFormat('d MMM yyyy', 'ru').format(review.createdAt),
                      style: AppTypography.caption.copyWith(
                        color: AppColors.grey,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.black,
                  borderRadius: AppRadii.borderFull,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      size: 13,
                      color: AppColors.yellowDeep,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      review.rating.toStringAsFixed(1),
                      style: AppTypography.mono.copyWith(
                        color: AppColors.yellow,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (review.text != null && review.text!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              review.text!,
              style: AppTypography.bodySM.copyWith(
                color: AppColors.black,
                height: 1.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// VERIFICATION
// ═══════════════════════════════════════════════════════════════════

class MasterVerificationPage extends ConsumerWidget {
  const MasterVerificationPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myMasterProfileProvider);
    return AppScaffold(
      appBar: DsAppBar(
        title: 'Статус верификации',
        onBack: () async {
          // If the page was pushed (from profile/cabinet), just pop.
          // Only when verification is the landing page (no history) we
          // log out — that's the auth-flow case where there's nothing
          // else to return to.
          final router = GoRouter.maybeOf(context);
          if (router != null && router.canPop()) {
            router.pop();
            return;
          }
          if (Navigator.of(context).canPop()) {
            await Navigator.of(context).maybePop();
            return;
          }
          await ref.read(authControllerProvider.notifier).logout();
          if (context.mounted) {
            context.goNamed(AppRoutes.authLoginName);
          }
        },
      ),
      body: async.when(
        loading: () => const AppLoadingView(),
        error: (_, __) => AppErrorView(
          message: 'Не удалось загрузить статус',
          onRetry: () => ref.invalidate(myMasterProfileProvider),
        ),
        data: (p) {
          final status = p.verificationStatus;
          final icon = status == MasterVerificationStatus.rejected
              ? Icons.cancel_rounded
              : status == MasterVerificationStatus.active
                  ? Icons.verified_rounded
                  : Icons.hourglass_top_rounded;
          final message = switch (status) {
            MasterVerificationStatus.pendingDocs =>
              'Ваши документы на проверке. Обычно это занимает до 24 часов.',
            MasterVerificationStatus.docsVerified =>
              'Документы одобрены. Ожидаем активации в вашем городе.',
            MasterVerificationStatus.active =>
              'Ваш аккаунт активен. Вы можете принимать заявки.',
            MasterVerificationStatus.rejected =>
              'К сожалению, заявка отклонена. Вы можете отправить её заново.',
            MasterVerificationStatus.suspended =>
              'Аккаунт временно приостановлен. Свяжитесь с поддержкой.',
            MasterVerificationStatus.unknown => 'Статус неизвестен.',
          };
          final isActive = status == MasterVerificationStatus.active;
          final mascot = status == MasterVerificationStatus.rejected ||
                  status == MasterVerificationStatus.suspended
              ? DsMascotEmotion.angry
              : isActive
                  ? DsMascotEmotion.happy
                  : DsMascotEmotion.neutral;
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xl2,
            ),
            children: [
              DsHeroDark(
                eyebrow: 'Верификация',
                title: status.label,
                description: message,
                mascot: mascot,
                showLiveDot: !isActive,
              ),
              const SizedBox(height: AppSpacing.lg),
              DsPlate.outlined(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  children: [
                    Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        color: status.accent.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: status.accent.withValues(alpha: 0.35),
                          width: 2,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(icon, size: 40, color: status.accent),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      status.label,
                      style: AppTypography.headingMD.copyWith(
                        color: AppColors.black,
                        fontWeight: FontWeight.w900,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySM.copyWith(
                        color: AppColors.darkGrey,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (status == MasterVerificationStatus.rejected)
                DsPrimaryButton(
                  label: 'Подать заявку заново',
                  expanded: true,
                  onPressed: () =>
                      context.pushNamed(AppRoutes.becomeMasterName),
                ),
              if (status == MasterVerificationStatus.active)
                DsPrimaryButton(
                  label: 'В кабинет',
                  expanded: true,
                  onPressed: () =>
                      context.goNamed(AppRoutes.masterDashboardName),
                ),
              if (status == MasterVerificationStatus.suspended ||
                  status == MasterVerificationStatus.rejected) ...[
                const SizedBox(height: AppSpacing.sm),
                DsPrimaryButton(
                  label: 'Связаться с поддержкой',
                  expanded: true,
                  variant: DsButtonVariant.ghost,
                  icon: Icons.support_agent_rounded,
                  // Suspended/rejected accounts may have chat permissions
                  // revoked — try the chat first (the happy path) and fall
                  // back to the phone/email dialog only if the support-room
                  // call fails.
                  onPressed: () => openSupportChat(
                    context,
                    ref,
                    isMaster: true,
                    onError: () => _showSupportDialog(context, ref),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

Future<void> _showSupportDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final branding = await ref.read(brandingProvider.future);
  if (!context.mounted) return;
  final phone = branding.supportPhone;
  final email = branding.supportEmail;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Связаться с поддержкой'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (phone.isNotEmpty) ...[
            const Text('Телефон'),
            const SizedBox(height: 4),
            SelectableText(phone, style: AppTypography.headingSM),
            const SizedBox(height: 12),
          ],
          if (email.isNotEmpty) ...[
            const Text('Email'),
            const SizedBox(height: 4),
            SelectableText(email, style: AppTypography.headingSM),
          ],
          if (phone.isEmpty && email.isEmpty)
            const Text('Контакты поддержки временно недоступны'),
        ],
      ),
      actions: [
        if (phone.isNotEmpty)
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: phone));
              if (!ctx.mounted) return;
              ScaffoldMessenger.of(ctx).showSnackBar(
                const SnackBar(content: Text('Телефон скопирован')),
              );
            },
            child: const Text('Скопировать телефон'),
          ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Закрыть'),
        ),
      ],
    ),
  );
}

// ═══════════════════════════════════════════════════════════════════
// ORDERS (material supplies ordered by the master)
// ═══════════════════════════════════════════════════════════════════

class MasterOrdersPage extends ConsumerWidget {
  const MasterOrdersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(masterOrdersProvider);
    return AppScaffold(
      appBar: const DsAppBar(title: 'Заказы материалов'),
      body: RefreshIndicator(
        color: AppColors.black,
        backgroundColor: AppColors.yellow,
        onRefresh: () async => ref.invalidate(masterOrdersProvider),
        child: async.when(
          loading: () => const AppLoadingView(),
          error: (_, __) => AppErrorView(
            message: 'Не удалось загрузить заказы',
            onRetry: () => ref.invalidate(masterOrdersProvider),
          ),
          data: (items) {
            if (items.isEmpty) {
              return ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: const [
                  SizedBox(height: 40),
                  DsHeroDark(
                    eyebrow: 'Нет заказов',
                    title: 'Закажите\nматериалы\nв пару кликов',
                    description:
                        'Закупка материалов доступна прямо из кабинета.',
                    mascot: DsMascotEmotion.neutral,
                    showLiveDot: false,
                  ),
                ],
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.xl3,
              ),
              itemCount: items.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSpacing.sm),
              itemBuilder: (_, i) => _MaterialOrderCard(order: items[i]),
            );
          },
        ),
      ),
    );
  }
}

class _MaterialOrderCard extends StatelessWidget {
  const _MaterialOrderCard({required this.order});
  final MaterialOrder order;

  @override
  Widget build(BuildContext context) {
    final label = kOrderStatusLabels[order.status] ?? order.status;
    final color = _colorForStatus(order.status);
    final step = kOrderStatusFlow.indexOf(order.status);
    final stepCount = kOrderStatusFlow.length;
    final activeIdx = step >= 0 ? step : 0;
    return DsPressable(
      onTap: () => _showDetails(context),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.mist),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: AppRadii.borderFull,
                  ),
                  child: Text(
                    label.toUpperCase(),
                    style: AppTypography.caption.copyWith(
                      color: color,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const Spacer(),
                if (order.orderNumber != null)
                  Text(
                    '#${order.orderNumber}',
                    style: AppTypography.mono.copyWith(
                      color: AppColors.darkGrey,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (order.total != null)
                  Text(
                    formatPrice(order.total!),
                    style: AppTypography.displayLG.copyWith(
                      color: AppColors.black,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                const Spacer(),
                Text(
                  '${order.items.length} позиций',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.darkGrey,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              DateFormat('d MMM, HH:mm', 'ru').format(order.createdAt),
              style: AppTypography.caption.copyWith(
                color: AppColors.lightGrey,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            DsStepBar(
              totalSteps: stepCount,
              currentStep: activeIdx,
              height: 4,
            ),
          ],
        ),
      ),
    );
  }

  Color _colorForStatus(String s) {
    switch (s) {
      case 'new':
        return AppColors.info;
      case 'confirmed':
      case 'assembling':
        return AppColors.warning;
      case 'shipped':
        return AppColors.yellowDeep;
      case 'delivered':
      case 'completed':
        return AppColors.success;
      default:
        return AppColors.danger;
    }
  }

  void _showDetails(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (_, scrollCtrl) => Container(
          decoration: const BoxDecoration(
            color: AppColors.white,
            borderRadius:
                BorderRadius.vertical(top: Radius.circular(AppRadii.xl)),
          ),
          child: ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.xl3,
            ),
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.mist,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                'Заказ ${order.orderNumber ?? order.id}',
                style: AppTypography.headingMD.copyWith(
                  color: AppColors.black,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                kOrderStatusLabels[order.status] ?? order.status,
                style: AppTypography.caption.copyWith(
                  color: AppColors.darkGrey,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (order.total != null)
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.yellowWash,
                    borderRadius: BorderRadius.circular(AppRadii.md),
                  ),
                  child: Row(
                    children: [
                      Text(
                        'Сумма:',
                        style: AppTypography.bodySM.copyWith(
                          color: AppColors.darkGrey,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        formatPrice(order.total!),
                        style: AppTypography.headingSM.copyWith(
                          color: AppColors.black,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'СОСТАВ',
                style: AppTypography.caption.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: AppColors.darkGrey,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              for (final it in order.items)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 10,
                  ),
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: AppColors.pageBg,
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          it.name,
                          style: AppTypography.bodySM.copyWith(
                            color: AppColors.black,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '${it.quantity} шт',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.darkGrey,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (it.price != null) ...[
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          formatPrice(it.price!),
                          style: AppTypography.mono.copyWith(
                            color: AppColors.black,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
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

// ═══════════════════════════════════════════════════════════════════
// ANALYTICS
// ═══════════════════════════════════════════════════════════════════

class MasterAnalyticsPage extends ConsumerWidget {
  const MasterAnalyticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(masterAnalyticsPeriodProvider);
    final async = ref.watch(masterAnalyticsProvider);
    return AppScaffold(
      appBar: const DsAppBar(title: 'Аналитика'),
      body: RefreshIndicator(
        color: AppColors.black,
        backgroundColor: AppColors.yellow,
        onRefresh: () async => ref.invalidate(masterAnalyticsProvider),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xl3,
          ),
          children: [
            // Period picker — brand chip row.
            Row(
              children: [
                for (final p in const [7, 30, 90])
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: DsPressable(
                      onTap: () => ref
                          .read(masterAnalyticsPeriodProvider.notifier)
                          .state = p,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm + 2,
                          vertical: AppSpacing.xs + 2,
                        ),
                        decoration: BoxDecoration(
                          color:
                              period == p ? AppColors.black : AppColors.white,
                          borderRadius: AppRadii.borderFull,
                          border: Border.all(
                            color:
                                period == p ? AppColors.black : AppColors.mist,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          '$p дн.',
                          style: AppTypography.caption.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: period == p
                                ? AppColors.yellow
                                : AppColors.black,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            async.when(
              loading: () => const AppLoadingView(),
              error: (_, __) => AppErrorView(
                message: 'Не удалось загрузить аналитику',
                onRetry: () => ref.invalidate(masterAnalyticsProvider),
              ),
              data: (a) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Earnings hero if > 0.
                  if (a.totalEarnings > 0) ...[
                    _EarningsHero(
                      total: a.totalEarnings,
                      period: a.period,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: _MetricCard(
                          label: 'Выполнено',
                          value: a.totalCompleted.toString(),
                          icon: Icons.check_circle_rounded,
                          color: AppColors.success,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: _MetricCard(
                          label: 'Отказов',
                          value: a.totalRejected.toString(),
                          icon: Icons.cancel_rounded,
                          color: AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const DsSectionHeader(
                    title: 'Заявки по дням',
                    padding: EdgeInsets.fromLTRB(
                      2,
                      0,
                      2,
                      AppSpacing.sm,
                    ),
                  ),
                  if (a.series.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(AppRadii.lg),
                        border: Border.all(color: AppColors.mist),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.bar_chart_rounded,
                            size: 48,
                            color: AppColors.lightGrey,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Нет данных',
                            style: AppTypography.headingSM.copyWith(
                              color: AppColors.black,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            'За выбранный период данных нет',
                            style: AppTypography.bodySM.copyWith(
                              color: AppColors.darkGrey,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    _AnalyticsBarChart(series: a.series),
                  const SizedBox(height: AppSpacing.md),
                  // Legend.
                  const Row(
                    children: [
                      _LegendDot(color: AppColors.success, label: 'Выполнено'),
                      SizedBox(width: AppSpacing.md),
                      _LegendDot(color: AppColors.yellow, label: 'В работе'),
                      SizedBox(width: AppSpacing.md),
                      _LegendDot(color: AppColors.danger, label: 'Отказы'),
                    ],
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

class _EarningsHero extends StatelessWidget {
  const _EarningsHero({required this.total, required this.period});
  final double total;
  final int period;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.xl),
        gradient: const LinearGradient(
          begin: Alignment(-0.9, -0.9),
          end: Alignment(0.9, 0.9),
          colors: [Color(0xFF0B0B0C), Color(0xFF1A1A1E)],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ЗАРАБОТАНО · $period ДН.',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.yellow,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  formatPrice(total),
                  style: AppTypography.displayLG.copyWith(
                    color: AppColors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Все выполненные заявки за период',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.white.withValues(alpha: 0.55),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.yellow,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.yellow.withValues(alpha: 0.3),
                  blurRadius: 18,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.payments_rounded,
              color: AppColors.black,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: AppTypography.caption.copyWith(
            color: AppColors.darkGrey,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _AnalyticsBarChart extends StatelessWidget {
  const _AnalyticsBarChart({required this.series});
  final List<MasterAnalyticsPoint> series;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.mist),
      ),
      child: SizedBox(
        height: 180,
        child: CustomPaint(
          painter: _BarChartPainter(series: series),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _BarChartPainter extends CustomPainter {
  _BarChartPainter({required this.series});
  final List<MasterAnalyticsPoint> series;

  @override
  void paint(Canvas canvas, Size size) {
    if (series.isEmpty) return;
    final maxVal = series
        .map((p) => p.completed + p.rejected + p.inProgress)
        .reduce((a, b) => a > b ? a : b);
    if (maxVal == 0) return;

    const padTop = 16.0;
    const padBottom = 24.0;
    final chartH = size.height - padTop - padBottom;
    final barGap = size.width / series.length;
    final barW = barGap * 0.55;

    final axis = Paint()
      ..color = AppColors.mist
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height - padBottom),
      Offset(size.width, size.height - padBottom),
      axis,
    );

    final completedPaint = Paint()..color = AppColors.success;
    final rejectedPaint = Paint()..color = AppColors.danger;
    final inProgressPaint = Paint()..color = AppColors.yellow;

    for (var i = 0; i < series.length; i++) {
      final p = series[i];
      final x = barGap * i + (barGap - barW) / 2;
      final total = p.completed + p.rejected + p.inProgress;
      if (total == 0) continue;
      final baseY = size.height - padBottom;
      var y = baseY;
      final cH = chartH * p.completed / maxVal;
      y -= cH;
      canvas.drawRect(Rect.fromLTWH(x, y, barW, cH), completedPaint);
      final iH = chartH * p.inProgress / maxVal;
      y -= iH;
      canvas.drawRect(Rect.fromLTWH(x, y, barW, iH), inProgressPaint);
      final rH = chartH * p.rejected / maxVal;
      y -= rH;
      canvas.drawRect(Rect.fromLTWH(x, y, barW, rH), rejectedPaint);

      // Axis label: day number
      final label = DateFormat('d').format(p.date);
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            fontSize: 10,
            color: AppColors.grey,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(
          x + barW / 2 - tp.width / 2,
          size.height - padBottom + 4,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) =>
      oldDelegate.series != series;
}

// ═══════════════════════════════════════════════════════════════════
// SUPPORT
// ═══════════════════════════════════════════════════════════════════

/// Личный кабинет → Поддержка.
/// Берёт контакты локального франчайзи (`/geo/cities/:id/contacts`).
/// Если города нет либо франчайзи не настроен — `brand_fallback`,
/// показываются контакты бренда из `/config/branding`.
class MasterSupportPage extends ConsumerWidget {
  const MasterSupportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contactsAsync = ref.watch(cityContactsProvider);
    final branding = ref.watch(brandingProvider).valueOrNull;

    return AppScaffold(
      appBar: const DsAppBar(title: 'Поддержка'),
      body: RefreshIndicator(
        color: AppColors.black,
        backgroundColor: AppColors.yellow,
        onRefresh: () async {
          ref.invalidate(cityContactsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.xl3,
          ),
          children: [
            const DsHeroDark(
              eyebrow: 'МЫ НА СВЯЗИ',
              title: 'Нужна\nпомощь?',
              description:
                  'Позвоните или напишите — поможем разобраться с заявкой, '
                  'портфолио, документами или оплатой.',
              showLiveDot: false,
              mascot: DsMascotEmotion.happy,
            ),
            const SizedBox(height: AppSpacing.lg),
            contactsAsync.when(
              loading: () => const _SupportContactsSkeleton(),
              error: (_, __) => _SupportBrandFallbackCard(
                phone: branding?.supportPhone ?? branding?.phone ?? '',
                email: branding?.supportEmail ?? branding?.email ?? '',
                companyName: branding?.companyName ?? 'Доктор Строй',
              ),
              data: (c) {
                if (c == null || !c.hasPhone) {
                  return _SupportBrandFallbackCard(
                    phone: branding?.supportPhone ?? branding?.phone ?? '',
                    email: branding?.supportEmail ?? branding?.email ?? '',
                    companyName: branding?.companyName ?? 'Доктор Строй',
                  );
                }
                return _SupportContactsCard(contacts: c);
              },
            ),
            const SizedBox(height: AppSpacing.md),
            _OpenSupportChatCta(),
            const SizedBox(height: AppSpacing.xl),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                4,
                AppSpacing.xs,
                4,
                AppSpacing.sm,
              ),
              child: Text(
                'ЧАСТЫЕ ВОПРОСЫ',
                style: AppTypography.caption.copyWith(
                  fontSize: 11,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w800,
                  color: AppColors.darkGrey,
                ),
              ),
            ),
            const _SupportFaqList(),
          ],
        ),
      ),
    );
  }
}

class _SupportContactsCard extends StatelessWidget {
  const _SupportContactsCard({required this.contacts});

  final CityContacts contacts;

  String _eyebrow() =>
      contacts.isFranchise ? 'ВАШ ГОРОД ОБСЛУЖИВАЕТ' : 'ПОДДЕРЖКА БРЕНДА';

  String _displayName() {
    final raw = contacts.franchiseName?.trim() ?? '';
    return raw.isEmpty ? 'Доктор Строй' : raw;
  }

  String _prettyPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 11) return raw;
    return '+${digits[0]} (${digits.substring(1, 4)}) '
        '${digits.substring(4, 7)}-'
        '${digits.substring(7, 9)}-${digits.substring(9, 11)}';
  }

  Future<void> _callPhone(BuildContext context) async {
    unawaited(HapticFeedback.lightImpact());
    final digits = contacts.customerPhone.replaceAll(RegExp(r'[^+\d]'), '');
    final uri = Uri.parse('tel:$digits');
    if (!await launchUrl(uri)) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось открыть набор номера')),
      );
    }
  }

  Future<void> _emailContact(BuildContext context, String email) async {
    unawaited(HapticFeedback.lightImpact());
    final uri = Uri(scheme: 'mailto', path: email);
    if (!await launchUrl(uri)) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось открыть почту')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = contacts.customerEmail?.trim() ?? '';
    final address = contacts.customerAddress?.trim() ?? '';
    final hours = contacts.workHours;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md + 2,
        AppSpacing.md,
        AppSpacing.md + 2,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.cloud),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _eyebrow(),
            style: AppTypography.caption.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: AppColors.darkGrey,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _displayName(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.headingMD.copyWith(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: AppColors.black,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _SupportRow(
            iconBg: AppColors.black,
            iconColor: AppColors.yellow,
            icon: Icons.phone_rounded,
            caption: 'Позвонить',
            value: _prettyPhone(contacts.customerPhone),
            onTap: () => unawaited(_callPhone(context)),
          ),
          if (email.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            _SupportRow(
              iconBg: AppColors.yellow,
              iconColor: AppColors.black,
              icon: Icons.mail_outline_rounded,
              caption: 'Написать на почту',
              value: email,
              onTap: () => unawaited(_emailContact(context, email)),
            ),
          ],
          if (address.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            _SupportInfoRow(
              icon: Icons.place_outlined,
              text: address,
            ),
          ],
          if (hours != null && hours.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            _SupportInfoRow(
              icon: Icons.schedule_rounded,
              text: _formatWorkHours(hours),
            ),
          ],
        ],
      ),
    );
  }

  static const _weekdayLabels = {
    'mon': 'Пн',
    'tue': 'Вт',
    'wed': 'Ср',
    'thu': 'Чт',
    'fri': 'Пт',
    'sat': 'Сб',
    'sun': 'Вс',
  };

  String _formatWorkHours(Map<String, String> hours) {
    final parts = <String>[];
    for (final entry in _weekdayLabels.entries) {
      final v = hours[entry.key];
      if (v == null || v.isEmpty) continue;
      parts.add('${entry.value}: $v');
    }
    if (parts.isEmpty) return hours.values.first;
    return parts.join(' · ');
  }
}

class _SupportBrandFallbackCard extends StatelessWidget {
  const _SupportBrandFallbackCard({
    required this.phone,
    required this.email,
    required this.companyName,
  });

  final String phone;
  final String email;
  final String companyName;

  Future<void> _call(BuildContext context) async {
    final digits = phone.replaceAll(RegExp(r'[^+\d]'), '');
    if (digits.isEmpty) return;
    unawaited(HapticFeedback.lightImpact());
    final uri = Uri.parse('tel:$digits');
    if (!await launchUrl(uri)) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось открыть набор номера')),
      );
    }
  }

  Future<void> _email(BuildContext context) async {
    if (email.isEmpty) return;
    unawaited(HapticFeedback.lightImpact());
    final uri = Uri(scheme: 'mailto', path: email);
    if (!await launchUrl(uri)) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось открыть почту')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md + 2,
        AppSpacing.md,
        AppSpacing.md + 2,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.cloud),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ПОДДЕРЖКА БРЕНДА',
            style: AppTypography.caption.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: AppColors.darkGrey,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            companyName,
            style: AppTypography.headingMD.copyWith(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: AppColors.black,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (phone.isNotEmpty)
            _SupportRow(
              iconBg: AppColors.black,
              iconColor: AppColors.yellow,
              icon: Icons.phone_rounded,
              caption: 'Позвонить',
              value: phone,
              onTap: () => unawaited(_call(context)),
            ),
          if (email.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            _SupportRow(
              iconBg: AppColors.yellow,
              iconColor: AppColors.black,
              icon: Icons.mail_outline_rounded,
              caption: 'Написать на почту',
              value: email,
              onTap: () => unawaited(_email(context)),
            ),
          ],
        ],
      ),
    );
  }
}

class _SupportRow extends StatelessWidget {
  const _SupportRow({
    required this.iconBg,
    required this.iconColor,
    required this.icon,
    required this.caption,
    required this.value,
    required this.onTap,
  });

  final Color iconBg;
  final Color iconColor;
  final IconData icon;
  final String caption;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm + 2,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: AppColors.pageBg,
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconBg,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 18, color: iconColor),
            ),
            const SizedBox(width: AppSpacing.sm + 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    caption,
                    style: AppTypography.caption.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkGrey,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.headingSM.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: AppColors.black,
                      letterSpacing: -0.1,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.lightGrey,
            ),
          ],
        ),
      ),
    );
  }
}

class _SupportInfoRow extends StatelessWidget {
  const _SupportInfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: AppColors.lightGrey),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.darkGrey,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SupportContactsSkeleton extends StatelessWidget {
  const _SupportContactsSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: AppColors.pageBg,
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
    );
  }
}

class _OpenSupportChatCta extends ConsumerStatefulWidget {
  @override
  ConsumerState<_OpenSupportChatCta> createState() =>
      _OpenSupportChatCtaState();
}

class _OpenSupportChatCtaState extends ConsumerState<_OpenSupportChatCta> {
  bool _busy = false;

  Future<void> _open() async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final room =
          await ref.read(chatRemoteDatasourceProvider).openSupportRoom();
      if (!mounted) return;
      // Cross-shell: support room лежит в master chat-ветке.
      context.goNamed(
        AppRoutes.masterChatRoomName,
        pathParameters: {'roomId': room.id},
      );
    } on Object {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Не удалось открыть чат')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: _busy ? () {} : () => unawaited(_open()),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.yellow,
          borderRadius: AppRadii.borderFull,
          boxShadow: [
            BoxShadow(
              color: AppColors.yellow.withValues(alpha: 0.32),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_busy)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.black,
                ),
              )
            else
              const Icon(
                Icons.chat_bubble_rounded,
                size: 16,
                color: AppColors.black,
              ),
            const SizedBox(width: 8),
            Text(
              _busy ? 'Открываем…' : 'Написать в поддержку',
              style: AppTypography.headingSM.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: AppColors.black,
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SupportFaqList extends StatelessWidget {
  const _SupportFaqList();

  static const _items = <_FaqItem>[
    _FaqItem(
      q: 'Как принять или отклонить заявку?',
      a: 'Откройте раздел «Заявки» — у новой заявки будут кнопки '
          '«Принять» и «Отклонить». После принятия она перейдёт в раздел '
          '«В работе».',
    ),
    _FaqItem(
      q: 'Когда поступает оплата?',
      a: 'Расчёт за выполненную заявку проходит через локального '
          'франчайзи после подтверждения работы клиентом. Сроки и способ '
          'выплат можно уточнить у вашего франчайзи в этой же поддержке.',
    ),
    _FaqItem(
      q: 'Как добавить работу в портфолио?',
      a: 'Зайдите в «Профиль → Портфолио → Добавить работу». Можно '
          'загрузить фото «до» и «после», добавить короткое описание. '
          'Чем больше работ — тем выше доверие клиентов.',
    ),
    _FaqItem(
      q: 'Как изменить рабочий график?',
      a: 'В «Профиль → Расписание» отметьте часы работы для каждого '
          'дня недели или поставьте «Выходной». Изменения сразу '
          'применятся к новым заявкам.',
    ),
    _FaqItem(
      q: 'Не приходят пуши о новых заявках',
      a: 'Проверьте, что разрешения на уведомления включены в настройках '
          'телефона. Если всё ок — выйдите и снова войдите в аккаунт, это '
          'переподпишет устройство на push-уведомления.',
    ),
    _FaqItem(
      q: 'Как сменить пароль?',
      a: 'Профиль → Редактировать профиль → «Сменить пароль». Если '
          'забыли текущий — выйдите из аккаунта и нажмите «Забыли '
          'пароль?» на экране входа.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.cloud),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < _items.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, thickness: 1, color: AppColors.cloud),
            _FaqTile(item: _items[i]),
          ],
        ],
      ),
    );
  }
}

class _FaqItem {
  const _FaqItem({required this.q, required this.a});
  final String q;
  final String a;
}

class _FaqTile extends StatefulWidget {
  const _FaqTile({required this.item});
  final _FaqItem item;

  @override
  State<_FaqTile> createState() => _FaqTileState();
}

class _FaqTileState extends State<_FaqTile>
    with SingleTickerProviderStateMixin {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          unawaited(HapticFeedback.selectionClick());
          setState(() => _open = !_open);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm + 2,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.item.q,
                      style: AppTypography.headingSM.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.black,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    duration: const Duration(milliseconds: 160),
                    turns: _open ? 0.5 : 0,
                    child: const Icon(
                      Icons.expand_more_rounded,
                      color: AppColors.darkGrey,
                    ),
                  ),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                child: _open
                    ? Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          widget.item.a,
                          style: AppTypography.bodySM.copyWith(
                            color: AppColors.darkGrey,
                            height: 1.4,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// SHOPPING (cart + active orders + CTA «Купить материалы»)
// ═══════════════════════════════════════════════════════════════════

class MasterShoppingPage extends ConsumerWidget {
  const MasterShoppingPage({super.key});

  static const _activeStatuses = {
    'new',
    'confirmed',
    'assembling',
    'shipped',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartControllerProvider);
    final ordersAsync = ref.watch(masterShopOrdersProvider);

    return AppScaffold(
      body: RefreshIndicator(
        color: AppColors.black,
        backgroundColor: AppColors.yellow,
        onRefresh: () async => ref.invalidate(masterShopOrdersProvider),
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.yellow,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.storefront_rounded,
                        color: AppColors.black,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm + 2),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'СКЛАД ФРАНЧАЙЗИ',
                            style: AppTypography.caption.copyWith(
                              fontSize: 10,
                              letterSpacing: 1.4,
                              fontWeight: FontWeight.w800,
                              color: AppColors.darkGrey,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Магазин',
                            style: AppTypography.headingLG.copyWith(
                              color: AppColors.black,
                              fontWeight: FontWeight.w900,
                              fontSize: 24,
                              letterSpacing: -0.5,
                              height: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
              ),
              child: DsHeroDark(
                eyebrow: 'СТРОЙМАТЕРИАЛЫ И ИНСТРУМЕНТ',
                title: cart.items.isEmpty
                    ? 'Найдите всё\nдля работы'
                    : 'В корзине:\n${cart.count} ${_pluralItems(cart.count)}',
                description: cart.items.isEmpty
                    ? 'Каталог склада франчайзи: материалы, инструмент, аренда.'
                    : 'На сумму ${_formatPrice(cart.total)}. Перейдите к оформлению.',
                ctaLabel:
                    cart.items.isEmpty ? 'Открыть каталог' : 'Оформить заказ',
                onCtaTap: () => cart.items.isEmpty
                    ? context.pushNamed(AppRoutes.catalogName)
                    : context.pushNamed(AppRoutes.checkoutName),
                mascot: DsMascotEmotion.happy,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _QuickActionTile(
                      icon: Icons.shopping_basket_rounded,
                      label: 'Каталог',
                      caption: 'материалы',
                      onTap: () => context.pushNamed(
                        AppRoutes.catalogName,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _QuickActionTile(
                      icon: Icons.handyman_rounded,
                      label: 'Инструмент',
                      caption: 'аренда',
                      onTap: () => context.pushNamed(
                        AppRoutes.rentalToolsName,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _QuickActionTile(
                      icon: Icons.local_shipping_rounded,
                      label: 'Техника',
                      caption: 'спецтехника',
                      onTap: () => context.pushNamed(
                        AppRoutes.rentalEquipmentName,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            if (cart.items.isNotEmpty) ...[
              DsSectionHeader(
                title: 'В корзине',
                actionLabel: 'Открыть',
                onActionTap: () => context.pushNamed(AppRoutes.cartName),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg + 4,
                  0,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                ),
                child: _CartPreviewCard(
                  state: cart,
                  onCheckout: () => context.pushNamed(AppRoutes.checkoutName),
                  onClear: () =>
                      ref.read(cartControllerProvider.notifier).clear(),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
            const DsSectionHeader(
              title: 'Мои заказы',
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg + 4,
                0,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
            ),
            ordersAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: AppLoadingView(),
              ),
              error: (_, __) => Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                ),
                child: AppErrorView(
                  message: 'Не удалось загрузить заказы',
                  onRetry: () => ref.invalidate(masterShopOrdersProvider),
                ),
              ),
              data: (orders) {
                if (orders.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    child: _ShoppingEmptyState(
                      onTap: () => context.pushNamed(AppRoutes.catalogName),
                    ),
                  );
                }
                final active = orders
                    .where((o) => _activeStatuses.contains(o.status))
                    .toList();
                final history = orders
                    .where((o) => !_activeStatuses.contains(o.status))
                    .toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (active.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                        ),
                        child: Column(
                          children: [
                            for (final o in active) ...[
                              _ShopOrderCard(order: o, isActive: true),
                              const SizedBox(height: AppSpacing.sm),
                            ],
                          ],
                        ),
                      ),
                    if (history.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg + 4,
                          AppSpacing.md,
                          AppSpacing.lg,
                          AppSpacing.xs,
                        ),
                        child: Text(
                          'ИСТОРИЯ',
                          style: AppTypography.caption.copyWith(
                            fontSize: 11,
                            letterSpacing: 1.4,
                            fontWeight: FontWeight.w800,
                            color: AppColors.darkGrey,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                        ),
                        child: Column(
                          children: [
                            for (final o in history) ...[
                              _ShopOrderCard(order: o, isActive: false),
                              const SizedBox(height: AppSpacing.sm),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.xl3),
          ],
        ),
      ),
    );
  }

  static String _pluralItems(int n) {
    final lastTwo = n % 100;
    if (lastTwo >= 11 && lastTwo <= 14) return 'товаров';
    final last = n % 10;
    if (last == 1) return 'товар';
    if (last >= 2 && last <= 4) return 'товара';
    return 'товаров';
  }
}

String _formatPrice(double value) {
  final rounded = value.round();
  final s = rounded.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(' ');
    buf.write(s[i]);
  }
  return '$buf ₽';
}

class _CartPreviewCard extends StatelessWidget {
  const _CartPreviewCard({
    required this.state,
    required this.onCheckout,
    required this.onClear,
  });

  final CartState state;
  final VoidCallback onCheckout;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final preview = state.items.take(3).toList();
    final extra = state.items.length - preview.length;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.mist),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final i in preview) ...[
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: i.imageUrl != null && i.imageUrl!.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: i.imageUrl!,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) =>
                                Container(color: AppColors.cloud),
                          )
                        : Container(color: AppColors.cloud),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        i.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.headingSM.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.black,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${i.qty} ${i.unit} · ${_formatPrice(i.price * i.qty)}',
                        style: AppTypography.caption.copyWith(
                          fontSize: 11,
                          color: AppColors.darkGrey,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          if (extra > 0) ...[
            Text(
              'и ещё $extra ${MasterShoppingPage._pluralItems(extra)}',
              style: AppTypography.caption.copyWith(
                color: AppColors.darkGrey,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          Container(
            margin: const EdgeInsets.only(top: AppSpacing.xs),
            padding: const EdgeInsets.symmetric(
              vertical: AppSpacing.sm,
              horizontal: AppSpacing.sm + 2,
            ),
            decoration: BoxDecoration(
              color: AppColors.pageBg,
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Row(
              children: [
                Text(
                  'Итого',
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGrey,
                    letterSpacing: 0.4,
                  ),
                ),
                const Spacer(),
                Text(
                  _formatPrice(state.total),
                  style: AppTypography.headingMD.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: AppColors.black,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: DsPressable(
                  onTap: onClear,
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: AppRadii.borderFull,
                      border: Border.all(color: AppColors.mist, width: 1.4),
                    ),
                    child: Text(
                      'Очистить',
                      style: AppTypography.headingSM.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.darkGrey,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                flex: 2,
                child: DsPressable(
                  onTap: onCheckout,
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.yellow,
                      borderRadius: AppRadii.borderFull,
                    ),
                    child: Text(
                      'Оформить',
                      style: AppTypography.headingSM.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: AppColors.black,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ShopOrderCard extends StatelessWidget {
  const _ShopOrderCard({required this.order, required this.isActive});

  final CustomerOrder order;
  final bool isActive;

  static const _statusLabels = {
    'new': 'Новый',
    'confirmed': 'Подтверждён',
    'assembling': 'Собирается',
    'shipped': 'В пути',
    'delivered': 'Доставлен',
    'completed': 'Завершён',
    'cancelled': 'Отменён',
  };

  static const _statusFlow = [
    'new',
    'confirmed',
    'assembling',
    'shipped',
    'delivered',
    'completed',
  ];

  Color _statusColor() {
    switch (order.status) {
      case 'completed':
      case 'delivered':
        return AppColors.success;
      case 'cancelled':
        return AppColors.danger;
      case 'shipped':
      case 'assembling':
        return AppColors.info;
      case 'confirmed':
        return AppColors.yellowDeep;
      default:
        return AppColors.darkGrey;
    }
  }

  String _statusLabel() => _statusLabels[order.status] ?? order.status;

  double _progress() {
    if (order.status == 'cancelled') return 0;
    final idx = _statusFlow.indexOf(order.status);
    if (idx < 0) return 0;
    return (idx + 1) / _statusFlow.length;
  }

  @override
  Widget build(BuildContext context) {
    final color = _statusColor();
    return DsPressable(
      onTap: () => context.pushNamed(
        AppRoutes.orderDetailName,
        pathParameters: {'id': order.id},
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(
            color: isActive ? color.withValues(alpha: 0.4) : AppColors.mist,
            width: isActive ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: AppRadii.borderFull,
                  ),
                  child: Text(
                    _statusLabel().toUpperCase(),
                    style: AppTypography.caption.copyWith(
                      color: color,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  '#${order.orderNumber}',
                  style: AppTypography.mono.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGrey,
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
                        '${order.items.length} '
                        '${MasterShoppingPage._pluralItems(order.items.length)}',
                        style: AppTypography.headingSM.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: AppColors.black,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        DateFormat('d MMM, HH:mm', 'ru')
                            .format(order.createdAt.toLocal()),
                        style: AppTypography.caption.copyWith(
                          fontSize: 11,
                          color: AppColors.darkGrey,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  _formatPrice(order.total),
                  style: AppTypography.headingMD.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: AppColors.black,
                  ),
                ),
              ],
            ),
            if (isActive) ...[
              const SizedBox(height: AppSpacing.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: _progress(),
                  minHeight: 6,
                  backgroundColor: AppColors.mist,
                  valueColor: AlwaysStoppedAnimation(color),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ShoppingEmptyState extends StatelessWidget {
  const _ShoppingEmptyState({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.mist),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: AppColors.yellowWash,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.shopping_bag_outlined,
                color: AppColors.yellowDeep,
                size: 26,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Пока нет заказов',
            textAlign: TextAlign.center,
            style: AppTypography.headingSM.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Закажите материалы или инструмент — здесь будете отслеживать статус доставки.',
            textAlign: TextAlign.center,
            style: AppTypography.bodySM.copyWith(
              fontSize: 13,
              color: AppColors.darkGrey,
              height: 1.4,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          DsPressable(
            onTap: onTap,
            child: Container(
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.yellow,
                borderRadius: AppRadii.borderFull,
              ),
              child: Text(
                'Открыть каталог',
                style: AppTypography.headingSM.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: AppColors.black,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// NOTIFICATIONS HUB (master) — уведомления + кнопка чатов
// ═══════════════════════════════════════════════════════════════════

class MasterNotificationsHubPage extends ConsumerWidget {
  const MasterNotificationsHubPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadChats =
        ref.watch(masterUnreadChatCountProvider).valueOrNull ?? 0;
    return AppScaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ИНБОКС',
                          style: AppTypography.caption.copyWith(
                            fontSize: 10,
                            letterSpacing: 1.4,
                            fontWeight: FontWeight.w800,
                            color: AppColors.darkGrey,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Уведомления',
                          style: AppTypography.headingLG.copyWith(
                            color: AppColors.black,
                            fontWeight: FontWeight.w900,
                            fontSize: 24,
                            letterSpacing: -0.5,
                            height: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  DsPressable(
                    onTap: () => context.pushNamed(AppRoutes.masterChatName),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.black,
                            borderRadius: AppRadii.borderFull,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.chat_bubble_rounded,
                                size: 16,
                                color: AppColors.yellow,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Чаты',
                                style: AppTypography.caption.copyWith(
                                  color: AppColors.yellow,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (unreadChats > 0)
                          Positioned(
                            top: -6,
                            right: -6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.danger,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AppColors.white,
                                  width: 2,
                                ),
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 22,
                                minHeight: 18,
                              ),
                              child: Text(
                                unreadChats > 99 ? '99+' : '$unreadChats',
                                textAlign: TextAlign.center,
                                style: AppTypography.caption.copyWith(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.white,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Expanded(child: NotificationsFeaturePage()),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// PORTFOLIO CARD + VIEWER
// ═══════════════════════════════════════════════════════════════════

class _PortfolioCard extends StatelessWidget {
  const _PortfolioCard({required this.item, required this.allItems});

  final MasterPortfolioItem item;
  final List<MasterPortfolioItem> allItems;

  @override
  Widget build(BuildContext context) {
    final url = item.afterPhoto ?? item.beforePhoto;
    final hasBefore = (item.beforePhoto ?? '').isNotEmpty;
    final hasAfter = (item.afterPhoto ?? '').isNotEmpty;
    return DsPressable(
      onTap: () => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => _PortfolioViewerPage(
            items: allItems,
            initialIndex: allItems.indexOf(item),
          ),
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.mist),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadii.lg),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (url != null && url.isNotEmpty)
                      CachedNetworkImage(
                        imageUrl: url,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => Container(
                          color: AppColors.cloud,
                          alignment: Alignment.center,
                          child: const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.darkGrey,
                            ),
                          ),
                        ),
                        errorWidget: (_, __, ___) => Container(
                          color: AppColors.cloud,
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.image_not_supported_outlined,
                            color: AppColors.lightGrey,
                            size: 28,
                          ),
                        ),
                      )
                    else
                      Container(
                        color: AppColors.cloud,
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.photo_library_outlined,
                          color: AppColors.lightGrey,
                          size: 28,
                        ),
                      ),
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Row(
                        children: [
                          if (hasBefore)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.black.withValues(alpha: 0.78),
                                borderRadius: AppRadii.borderFull,
                              ),
                              child: Text(
                                'ДО',
                                style: AppTypography.caption.copyWith(
                                  color: AppColors.yellow,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                          if (hasBefore && hasAfter) const SizedBox(width: 4),
                          if (hasAfter)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.yellow,
                                borderRadius: AppRadii.borderFull,
                              ),
                              child: Text(
                                'ПОСЛЕ',
                                style: AppTypography.caption.copyWith(
                                  color: AppColors.black,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Positioned(
                      right: 8,
                      bottom: 8,
                      child: Icon(
                        Icons.zoom_in_rounded,
                        color: Colors.white,
                        size: 18,
                        shadows: [
                          Shadow(
                            color: Colors.black54,
                            blurRadius: 4,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Text(
                item.description ?? 'Работа мастера',
                style: AppTypography.caption.copyWith(
                  color: AppColors.black,
                  fontWeight: FontWeight.w700,
                  fontSize: 11.5,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PortfolioViewerPage extends StatefulWidget {
  const _PortfolioViewerPage({
    required this.items,
    required this.initialIndex,
  });

  final List<MasterPortfolioItem> items;
  final int initialIndex;

  @override
  State<_PortfolioViewerPage> createState() => _PortfolioViewerPageState();
}

class _PortfolioViewerPageState extends State<_PortfolioViewerPage> {
  late final PageController _controller;
  late int _index;
  bool _showAfter = true;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.items.length - 1);
    _controller = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.items[_index];
    final hasBefore = (item.beforePhoto ?? '').isNotEmpty;
    final hasAfter = (item.afterPhoto ?? '').isNotEmpty;
    final canToggle = hasBefore && hasAfter;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.items.length,
            onPageChanged: (i) => setState(() {
              _index = i;
              _showAfter = true;
            }),
            itemBuilder: (_, i) {
              final cur = widget.items[i];
              final activeUrl =
                  (_showAfter && (cur.afterPhoto?.isNotEmpty ?? false))
                      ? cur.afterPhoto!
                      : (cur.beforePhoto?.isNotEmpty ?? false)
                          ? cur.beforePhoto!
                          : (cur.afterPhoto ?? '');
              return InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: Center(
                  child: activeUrl.isEmpty
                      ? const Icon(
                          Icons.image_not_supported_outlined,
                          color: Colors.white54,
                          size: 64,
                        )
                      : CachedNetworkImage(
                          imageUrl: activeUrl,
                          fit: BoxFit.contain,
                          placeholder: (_, __) => const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.yellow,
                            ),
                          ),
                          errorWidget: (_, __, ___) => const Icon(
                            Icons.broken_image_outlined,
                            color: Colors.white54,
                            size: 64,
                          ),
                        ),
                ),
              );
            },
          ),
          // Top bar — close + counter.
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 8,
            right: 8,
            child: Row(
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${_index + 1} / ${widget.items.length}',
                    style: AppTypography.caption.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Bottom — before/after toggle + description.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                MediaQuery.of(context).padding.bottom + AppSpacing.md,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.85),
                  ],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (canToggle)
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: AppRadii.borderFull,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _ViewerSegment(
                              label: 'ДО',
                              selected: !_showAfter,
                              onTap: () => setState(() => _showAfter = false),
                            ),
                            _ViewerSegment(
                              label: 'ПОСЛЕ',
                              selected: _showAfter,
                              onTap: () => setState(() => _showAfter = true),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if ((item.description ?? '').isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      item.description!,
                      style: AppTypography.bodySM.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewerSegment extends StatelessWidget {
  const _ViewerSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.yellow : Colors.transparent,
          borderRadius: AppRadii.borderFull,
        ),
        child: Text(
          label,
          style: AppTypography.caption.copyWith(
            color: selected ? AppColors.black : Colors.white70,
            fontWeight: FontWeight.w900,
            fontSize: 11,
            letterSpacing: 0.8,
          ),
        ),
      ),
    );
  }
}
