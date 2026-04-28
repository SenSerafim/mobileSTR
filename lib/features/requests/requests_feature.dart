import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:str_mobile/core/config/app_config.dart';
import 'package:str_mobile/core/config/app_endpoints.dart';
import 'package:str_mobile/core/error/failure.dart';
import 'package:str_mobile/core/error/failure_mapper.dart';
import 'package:str_mobile/core/error/failure_messages.dart';
import 'package:str_mobile/core/motion/ds_motion.dart';
import 'package:str_mobile/core/network/api_exception.dart';
import 'package:str_mobile/core/network/dio_client.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/storage/prefs.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_shadows.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/validation/validators.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/features/cart/cart_feature.dart';
import 'package:str_mobile/features/catalog/data/branch_providers.dart';
import 'package:str_mobile/features/chat/chat_feature.dart';
import 'package:str_mobile/features/rental/rental_feature.dart';
import 'package:str_mobile/shared/domain/pagination.dart';
import 'package:str_mobile/shared/widgets/app_empty_state.dart';
import 'package:str_mobile/shared/widgets/app_error_view.dart';
import 'package:str_mobile/shared/widgets/app_loading_view.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';
import 'package:str_mobile/shared/widgets/phone_field.dart';

// ═══════════════════════════════════════════════════════════════════
// DOMAIN
// ═══════════════════════════════════════════════════════════════════

@immutable
class RequestMasterInfo {
  const RequestMasterInfo({
    required this.id,
    required this.userId,
    required this.name,
    this.phone,
    this.rating,
    this.reviewsCount,
    this.specializations = const [],
    this.photoUrl,
  });

  factory RequestMasterInfo.fromJson(Map<String, dynamic> json) {
    final specsRaw = json['specializations'];
    // Backend includes both `id` (master_profile.id) and `userId` (users.id).
    // We need userId for chat/request targeting; `id` drives master detail
    // navigation. Fall back to the other field if one is missing.
    final rawId = (json['id'] ?? json['userId'] ?? '') as String;
    final rawUserId = (json['userId'] ?? json['id'] ?? '') as String;
    return RequestMasterInfo(
      id: rawId,
      userId: rawUserId,
      name: (json['name'] ?? '—') as String,
      phone: json['phone'] as String?,
      rating: (json['rating'] as num?)?.toDouble(),
      reviewsCount: (json['reviewsCount'] as num?)?.toInt(),
      specializations:
          specsRaw is List ? specsRaw.whereType<String>().toList() : const [],
      photoUrl: json['photoUrl'] as String?,
    );
  }

  final String id;
  final String userId;
  final String name;
  final String? phone;
  final double? rating;
  final int? reviewsCount;
  final List<String> specializations;
  final String? photoUrl;
}

@immutable
class ServiceRequest {
  const ServiceRequest({
    required this.id,
    required this.requestNumber,
    required this.type,
    required this.status,
    required this.createdAt,
    this.specialization,
    this.address,
    this.contactDatetime,
    this.phone,
    this.comment,
    this.masterId,
    this.master,
  });

  factory ServiceRequest.fromJson(Map<String, dynamic> json) {
    DateTime? tryDate(Object? v) => v is String ? DateTime.tryParse(v) : null;

    final masterRaw = json['master'] ?? json['masterInfo'];
    return ServiceRequest(
      id: json['id'] as String,
      requestNumber: (json['requestNumber'] ?? '') as String,
      type: (json['type'] ?? '') as String,
      status: (json['status'] ?? 'new') as String,
      createdAt: tryDate(json['createdAt']) ?? DateTime.now(),
      specialization: json['specialization'] as String?,
      address: json['address'] as String?,
      contactDatetime: tryDate(json['contactDatetime']),
      phone: json['phone'] as String?,
      comment: json['comment'] as String?,
      masterId: json['masterId'] as String?,
      master: masterRaw is Map<String, dynamic>
          ? RequestMasterInfo.fromJson(masterRaw)
          : null,
    );
  }

  final String id;
  final String requestNumber;
  final String type;
  final String status;
  final DateTime createdAt;
  final String? specialization;
  final String? address;
  final DateTime? contactDatetime;
  final String? phone;
  final String? comment;
  final String? masterId;
  final RequestMasterInfo? master;

  bool get isCompleted =>
      status == 'completed' || status == 'master_reported_done';
  bool get isCancelled => status.startsWith('cancelled_');
  bool get canCancel =>
      status == 'new' ||
      status == 'searching_master' ||
      status == 'master_assigned';
  bool get canReview => status == 'completed' && masterId != null;
  bool get isActive => !isCompleted && !isCancelled;
}

const Map<String, String> _requestStatusLabels = {
  'new': 'Новая',
  'searching_master': 'Ищем мастера',
  'master_assigned': 'Мастер назначен',
  'master_in_progress': 'В работе',
  'master_reported_done': 'Завершается',
  'completed': 'Завершена',
  'cancelled_by_client': 'Отменена вами',
  'cancelled_by_master': 'Отменена мастером',
  'cancelled_by_admin': 'Отменена',
};

/// Maps backend state → brandbook `DsStatus` (5 stages). Used for progress
/// bars, timeline dots, and status pills in request detail.
DsStatus _requestDsStatus(String status) {
  switch (status) {
    case 'new':
      return DsStatus.accepted;
    case 'searching_master':
      return DsStatus.accepted;
    case 'master_assigned':
      return DsStatus.found;
    case 'master_in_progress':
      return DsStatus.working;
    case 'master_reported_done':
      return DsStatus.working;
    case 'completed':
      return DsStatus.done;
    default:
      return DsStatus.accepted;
  }
}

/// Pre-check result for "general" requests — tells the UI how many masters
/// are reachable in the current city for the requested specialization. Drives
/// the «нет мастеров → подписка» bottom-sheet.
@immutable
class AvailabilityCheck {
  const AvailabilityCheck({
    required this.available,
    required this.count,
    this.cityName,
  });

  factory AvailabilityCheck.fromJson(Map<String, dynamic> json) =>
      AvailabilityCheck(
        available: json['available'] == true,
        count: (json['count'] as num?)?.toInt() ?? 0,
        cityName: json['cityName'] as String?,
      );

  final bool available;
  final int count;
  final String? cityName;
}

// ═══════════════════════════════════════════════════════════════════
// DATA LAYER
// ═══════════════════════════════════════════════════════════════════

class RequestsRemoteDatasource {
  RequestsRemoteDatasource(this._dio);
  final Dio _dio;

  Future<ServiceRequest> create({
    required String type,
    String? specialization,
    String? address,
    DateTime? contactDatetime,
    String? phone,
    String? comment,
    String? cityId,
    String? masterId,
    String? masterPreference,
  }) async {
    final res = await _dio.post<dynamic>(
      RequestEndpoints.create,
      data: {
        'type': type,
        if (specialization != null) 'specialization': specialization,
        if (address != null && address.isNotEmpty) 'address': address,
        if (contactDatetime != null)
          'contactDatetime': contactDatetime.toUtc().toIso8601String(),
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        if (comment != null && comment.isNotEmpty) 'comment': comment,
        if (cityId != null) 'cityId': cityId,
        if (masterId != null) 'masterId': masterId,
        if (masterPreference != null) 'masterPreference': masterPreference,
      },
    );
    return ServiceRequest.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Pagination<ServiceRequest>> myRequests({
    required int page,
    required int limit,
  }) async {
    final res = await _dio.get<dynamic>(
      RequestEndpoints.myList,
      queryParameters: {'page': page, 'limit': limit},
    );
    final data = res.data;
    if (data is Map<String, dynamic>) {
      return Pagination.fromJson(
        data,
        (raw) => ServiceRequest.fromJson(raw! as Map<String, dynamic>),
      );
    }
    return Pagination(
      data: const [],
      meta: PageMeta(page: 1, limit: limit, total: 0, totalPages: 0),
    );
  }

  Future<ServiceRequest?> requestById(String id) async {
    final res = await _dio.get<dynamic>(RequestEndpoints.byId(id));
    final data = res.data;
    if (data is Map<String, dynamic>) return ServiceRequest.fromJson(data);
    return null;
  }

  Future<ServiceRequest> cancel(String id) async {
    final res = await _dio.put<dynamic>(RequestEndpoints.cancel(id));
    return ServiceRequest.fromJson(res.data as Map<String, dynamic>);
  }

  Future<AvailabilityCheck> checkAvailability({
    required String cityId,
    required String specialization,
  }) async {
    final res = await _dio.get<dynamic>(
      RequestEndpoints.checkAvailability,
      queryParameters: {
        'cityId': cityId,
        'specialization': specialization,
      },
    );
    final data = res.data;
    if (data is Map<String, dynamic>) return AvailabilityCheck.fromJson(data);
    return const AvailabilityCheck(available: false, count: 0);
  }

  Future<void> subscribeAvailability({
    required String cityId,
    required String specialization,
    String? phone,
    String? email,
  }) async {
    await _dio.post<dynamic>(
      RequestEndpoints.subscribeAvailability,
      data: {
        'cityId': cityId,
        'specialization': specialization,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        if (email != null && email.isNotEmpty) 'email': email,
      },
    );
  }
}

final requestsRemoteDatasourceProvider = Provider<RequestsRemoteDatasource>(
  (ref) => RequestsRemoteDatasource(ref.watch(dioProvider)),
);

class RequestsRepository {
  RequestsRepository(this._remote);
  final RequestsRemoteDatasource _remote;

  Future<Either<Failure, ServiceRequest>> create({
    required String type,
    String? specialization,
    String? address,
    DateTime? contactDatetime,
    String? phone,
    String? comment,
    String? cityId,
    String? masterId,
    String? masterPreference,
  }) async {
    try {
      return Right(
        await _remote.create(
          type: type,
          specialization: specialization,
          address: address,
          contactDatetime: contactDatetime,
          phone: phone,
          comment: comment,
          cityId: cityId,
          masterId: masterId,
          masterPreference: masterPreference,
        ),
      );
    } on Object catch (e) {
      return Left(mapException(e));
    }
  }

  Future<Either<Failure, ServiceRequest>> cancel(String id) async {
    try {
      return Right(await _remote.cancel(id));
    } on Object catch (e) {
      return Left(mapException(e));
    }
  }

  Future<Either<Failure, AvailabilityCheck>> checkAvailability({
    required String cityId,
    required String specialization,
  }) async {
    try {
      return Right(
        await _remote.checkAvailability(
          cityId: cityId,
          specialization: specialization,
        ),
      );
    } on Object catch (e) {
      return Left(mapException(e));
    }
  }

  Future<Either<Failure, void>> subscribeAvailability({
    required String cityId,
    required String specialization,
    String? phone,
    String? email,
  }) async {
    try {
      await _remote.subscribeAvailability(
        cityId: cityId,
        specialization: specialization,
        phone: phone,
        email: email,
      );
      return const Right(null);
    } on Object catch (e) {
      return Left(mapException(e));
    }
  }
}

final requestsRepositoryProvider = Provider<RequestsRepository>(
  (ref) => RequestsRepository(ref.watch(requestsRemoteDatasourceProvider)),
);

final requestByIdProvider =
    FutureProvider.family<ServiceRequest?, String>((ref, id) {
  return ref.watch(requestsRemoteDatasourceProvider).requestById(id);
});

/// True when the error is a 403 — a retry button on these only re-fires the
/// same forbidden request, so callers should swap in a quiet «Нет доступа»
/// empty state.
bool _isForbidden(Object error) {
  if (error is ApiException) return error.httpStatus == 403;
  if (error is DioException) {
    final inner = error.error;
    if (inner is ApiException) return inner.httpStatus == 403;
    return error.response?.statusCode == 403;
  }
  return false;
}

// ═══════════════════════════════════════════════════════════════════
// CREATE REQUEST PAGE — 4-step progress (услуга → детали → время → готово)
// ═══════════════════════════════════════════════════════════════════

/// Specs offered when the city has no active masters yet — keeps the picker
/// usable instead of degrading to an empty grid. Real specs come from
/// [mastersSpecializationsProvider] (aggregated from active masters).
const _kFallbackSpecializations = [
  'Сантехник',
  'Электрик',
  'Плотник',
  'Плиточник',
  'Маляр',
  'Универсальный мастер',
];

/// Heuristic icon + indicative starting price for a specialization tile.
/// Falls through to a generic «handyman» metadata for any spec the
/// switch doesn't know — backend specs are free-form strings, so we can't
/// hardcode the full list.
({IconData icon, String priceFrom}) _specMeta(String spec) {
  switch (spec) {
    case 'Сантехник':
      return (icon: Icons.water_drop_rounded, priceFrom: 'от 1 500 ₽');
    case 'Электрик':
      return (icon: Icons.bolt_rounded, priceFrom: 'от 1 200 ₽');
    case 'Плотник':
      return (icon: Icons.handyman_rounded, priceFrom: 'от 900 ₽');
    case 'Плиточник':
      return (icon: Icons.grid_view_rounded, priceFrom: 'от 1 800 ₽');
    case 'Маляр':
      return (icon: Icons.format_paint_rounded, priceFrom: 'от 1 400 ₽');
    case 'Универсальный мастер':
    case 'Разнорабочий':
      return (icon: Icons.build_rounded, priceFrom: 'от 900 ₽');
    default:
      return (icon: Icons.handyman_rounded, priceFrom: 'от 900 ₽');
  }
}

class CreateRequestPage extends ConsumerStatefulWidget {
  const CreateRequestPage({
    this.preselectedMasterId,
    this.preselectedMasterName,
    this.preselectedSpecialization,
    this.lockSpecialization = false,
    super.key,
  });

  /// When the user opens this screen from a specific master's profile we
  /// pre-fill the `masterId` so the backend creates a "client_preselected"
  /// assignment instead of broadcasting to free masters.
  final String? preselectedMasterId;
  final String? preselectedMasterName;
  final String? preselectedSpecialization;

  /// If true, the spec picker is hidden and replaced with a read-only strip
  /// — used when entering from `/specializations/:name` so the user can't
  /// accidentally re-pick. Implies general (non-direct) flow.
  final bool lockSpecialization;

  /// True iff this page is in «general request» mode — i.e. no preselected
  /// master, the backend dispatcher will pick one. Drives copy and the
  /// availability pre-check before submit.
  bool get generalMode => preselectedMasterId == null;

  @override
  ConsumerState<CreateRequestPage> createState() => _CreateRequestPageState();
}

class _CreateRequestPageState extends ConsumerState<CreateRequestPage> {
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _comment = TextEditingController();
  late String _specialization;
  DateTime? _contactDatetime;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // We seed the spec from the preselected value (passed via query / nav).
    // The dynamic list of available specs comes from
    // `mastersSpecializationsProvider` and is read inside `build` — no need
    // to gate the seed on it here, even unknown specs are valid spec strings
    // for the backend.
    _specialization =
        widget.preselectedSpecialization ?? _kFallbackSpecializations.first;
  }

  /// Resolves the live list of specializations used by [_ServiceGrid]. Falls
  /// back to the static list when the dynamic one is loading / empty / errored
  /// so the picker is never blank. Always includes the seeded spec so a
  /// preselected (e.g. uncommon) spec doesn't disappear.
  List<String> _resolveSpecs() {
    final dyn = ref.watch(mastersSpecializationsProvider).valueOrNull;
    final names = (dyn != null && dyn.isNotEmpty)
        ? dyn.map((e) => e.name).toList()
        : List<String>.from(_kFallbackSpecializations);
    if (!names.contains(_specialization)) {
      names.insert(0, _specialization);
    }
    return names;
  }

  @override
  void dispose() {
    _address.dispose();
    _phone.dispose();
    _comment.dispose();
    super.dispose();
  }

  /// Computes the currently-active stepper index (0..3).
  ///   0 = услуга (always set)
  ///   1 = детали (address + comment filled)
  ///   2 = время (contactDatetime picked)
  ///   3 = готово
  int get _currentStep {
    final hasDetails =
        _address.text.trim().isNotEmpty || _comment.text.trim().isNotEmpty;
    final hasTime = _contactDatetime != null;
    if (hasTime && hasDetails) return 3;
    if (hasDetails) return 2;
    return 1;
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 60)),
      initialDate: DateTime.now().add(const Duration(hours: 2)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        DateTime.now().add(const Duration(hours: 2)),
      ),
    );
    if (time == null || !mounted) return;
    setState(() {
      _contactDatetime = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  void _pickQuickTime(String preset) {
    final now = DateTime.now();
    setState(() {
      switch (preset) {
        case 'asap':
          _contactDatetime = now.add(const Duration(minutes: 30));
        case 'evening':
          _contactDatetime = DateTime(now.year, now.month, now.day, 19);
        case 'tomorrow':
          _contactDatetime = DateTime(now.year, now.month, now.day, 10)
              .add(const Duration(days: 1));
      }
    });
  }

  Future<void> _submit() async {
    final phoneError = validateOptionalPhone(_phone.text);
    if (phoneError != null) {
      setState(() => _error = phoneError);
      return;
    }
    final addressError = validateMaxLength(_address.text, maxLength: 500);
    if (addressError != null) {
      setState(() => _error = addressError);
      return;
    }
    final commentError = validateMaxLength(_comment.text, maxLength: 2000);
    if (commentError != null) {
      setState(() => _error = commentError);
      return;
    }
    final phone = PhoneField.normalize(_phone.text);
    final cityId = ref.read(prefsProvider).cityId;

    setState(() {
      _submitting = true;
      _error = null;
    });

    final repo = ref.read(requestsRepositoryProvider);

    // For general (no-master) requests run a city/specialization pre-check
    // first so we can surface a friendly «no masters yet» bottom-sheet
    // instead of letting the backend create a request that nobody will pick
    // up. Direct-master requests skip this — the backend wires them straight
    // to the chosen master.
    if (widget.generalMode && cityId != null && cityId.isNotEmpty) {
      final pre = await repo.checkAvailability(
        cityId: cityId,
        specialization: _specialization,
      );
      if (!mounted) return;
      final shouldStop = pre.fold<bool>(
        (_) => false, // pre-check failed → continue with the create call
        (a) => !a.available,
      );
      if (shouldStop) {
        setState(() => _submitting = false);
        await _showNoMastersSheet(
          cityId: cityId,
          phone: phone.isEmpty ? null : phone,
          cityName: pre.fold((_) => null, (a) => a.cityName),
        );
        return;
      }
    }

    final result = await repo.create(
      type: 'master',
      specialization: _specialization,
      address: _address.text.trim(),
      contactDatetime: _contactDatetime,
      phone: phone.isEmpty ? null : phone,
      comment: _comment.text.trim(),
      cityId: cityId,
      masterId: widget.preselectedMasterId,
      masterPreference: widget.preselectedMasterId != null ? 'specific' : null,
    );

    if (!mounted) return;
    result.fold(
      (f) => setState(() {
        _submitting = false;
        _error = failureMessage(f, fallback: 'Не удалось создать заявку');
      }),
      (request) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Заявка ${request.requestNumber} создана'),
          ),
        );
        context.go(AppRoutes.requestDetail(request.id));
      },
    );
  }

  Future<void> _showNoMastersSheet({
    required String cityId,
    String? phone,
    String? cityName,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _NoMastersDialog(
        cityId: cityId,
        specialization: _specialization,
        cityName: cityName,
        initialPhone: phone,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final quickLabel = _contactDatetime == null
        ? 'Выбрать дату и время'
        : DateFormat('dd MMMM, HH:mm', 'ru').format(_contactDatetime!);

    return AppScaffold(
      body: SafeArea(
        child: Column(
          children: [
            _CreateTopBar(
              onBack: () => dsDefaultBack(context),
            ),
            // 4-step progress — услуга → детали → время → готово
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xs,
              ),
              child: Column(
                children: [
                  DsStepBar(totalSteps: 4, currentStep: _currentStep),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      _StepLabel(
                        label: 'Услуга',
                        active: _currentStep >= 0,
                        current: _currentStep == 0,
                      ),
                      _StepLabel(
                        label: 'Детали',
                        active: _currentStep >= 1,
                        current: _currentStep == 1,
                      ),
                      _StepLabel(
                        label: 'Время',
                        active: _currentStep >= 2,
                        current: _currentStep == 2,
                      ),
                      _StepLabel(
                        label: 'Готово',
                        active: _currentStep >= 3,
                        current: _currentStep == 3,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(
                  bottom: AppSpacing.xl * 2,
                ),
                children: [
                  if (widget.preselectedMasterName != null)
                    _PreselectedMasterStrip(
                      name: widget.preselectedMasterName!,
                    )
                  else if (widget.lockSpecialization &&
                      _specialization.isNotEmpty)
                    _PreselectedSpecializationStrip(
                      specialization: _specialization,
                    )
                  else ...[
                    const _SectHead(title: 'Какая нужна услуга?'),
                    _ServiceGrid(
                      items: _resolveSpecs(),
                      selected: _specialization,
                      onSelected: (s) => setState(() => _specialization = s),
                    ),
                  ],
                  const _SectHead(title: 'Адрес работ'),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: DsInput(
                      controller: _address,
                      hint: 'Улица, дом, квартира',
                      prefixIcon: Icons.place_rounded,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const _SectHead(title: 'Телефон для связи'),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: PhoneField(controller: _phone),
                  ),
                  const _SectHead(title: 'Что нужно сделать?'),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: DsInput(
                      controller: _comment,
                      hint: 'Например: протекает смеситель на кухне…',
                      maxLines: 4,
                      minLines: 3,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const _SectHead(title: 'Когда удобно?'),
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      children: [
                        _TimeChip(
                          label: 'Как можно скорее',
                          selected: _contactDatetime != null &&
                              _contactDatetime!
                                      .difference(DateTime.now())
                                      .inHours <
                                  2,
                          onTap: () => _pickQuickTime('asap'),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        _TimeChip(
                          label: 'Сегодня вечер',
                          selected: false,
                          onTap: () => _pickQuickTime('evening'),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        _TimeChip(
                          label: 'Завтра утром',
                          selected: false,
                          onTap: () => _pickQuickTime('tomorrow'),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        _TimeChip(
                          label: _contactDatetime != null
                              ? quickLabel
                              : 'Выбрать дату',
                          selected: _contactDatetime != null,
                          dark: true,
                          onTap: _pickDateTime,
                        ),
                      ],
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: AppColors.statusWorkingBg,
                          borderRadius: BorderRadius.circular(AppRadii.sm),
                        ),
                        child: Text(
                          _error!,
                          style: AppTypography.bodySM
                              .copyWith(color: AppColors.statusWorkingFg),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            _CreateStickyCta(
              onSubmit: _submitting ? null : _submit,
              loading: _submitting,
              label: widget.preselectedMasterName != null
                  ? 'Вызвать ${widget.preselectedMasterName}'
                  : (widget.generalMode
                      ? 'Подобрать мастера'
                      : 'Найти мастера'),
              etaLabel: _contactDatetime != null
                  ? 'к ${DateFormat('dd.MM HH:mm').format(_contactDatetime!)}'
                  : (widget.generalMode
                      ? 'подберём за 5 мин'
                      : 'мастер за 30 мин'),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── create-page helpers ────────────────────────────────────────────

class _CreateTopBar extends StatelessWidget {
  const _CreateTopBar({required this.onBack});
  final VoidCallback onBack;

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
          _SquareIconButton(
            icon: Icons.chevron_left_rounded,
            onTap: onBack,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'НОВАЯ ЗАЯВКА',
                  style: AppTypography.caption.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppColors.darkGrey,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Опишите задачу',
                  style: AppTypography.headingSM.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: AppColors.black,
                    height: 1.05,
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

/// Round 40×40 utility button used in headers (back arrow, more, etc.).
/// Shape mirrors the brand pill language — never square, never rounded-sm.
class _SquareIconButton extends StatelessWidget {
  const _SquareIconButton({required this.icon, this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          color: AppColors.cloud,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: 20, color: AppColors.black),
      ),
    );
  }
}

class _StepLabel extends StatelessWidget {
  const _StepLabel({
    required this.label,
    required this.active,
    required this.current,
  });

  final String label;
  final bool active;
  final bool current;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Text(
        label.toUpperCase(),
        textAlign: TextAlign.center,
        style: AppTypography.caption.copyWith(
          fontSize: 9.5,
          fontWeight: current ? FontWeight.w900 : FontWeight.w800,
          letterSpacing: 0.5,
          color: active ? AppColors.black : AppColors.darkGrey,
        ),
      ),
    );
  }
}

/// Read-only strip rendered at the top of [CreateRequestPage] when the user
/// arrived from a specialization page (e.g. `/specializations/Электрик`)
/// — it confirms which spec the auto-match will run against and hides the
/// service grid so the user doesn't accidentally re-pick.
class _PreselectedSpecializationStrip extends StatelessWidget {
  const _PreselectedSpecializationStrip({required this.specialization});
  final String specialization;

  @override
  Widget build(BuildContext context) {
    final meta = _specMeta(specialization);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        0,
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.yellowWash,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(color: AppColors.yellow),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: AppColors.yellow,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                meta.icon,
                size: 18,
                color: AppColors.black,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const DsLiveDot(color: AppColors.yellow, size: 5),
                      const SizedBox(width: 4),
                      Text(
                        'АВТОПОДБОР',
                        style: AppTypography.caption.copyWith(
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          color: AppColors.yellowDeep,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Найдём мастера: $specialization',
                    style: AppTypography.bodySM.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.black,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

class _PreselectedMasterStrip extends StatelessWidget {
  const _PreselectedMasterStrip({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        0,
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.yellowWash,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(color: AppColors.yellow),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: AppColors.yellow,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.engineering_rounded,
                size: 18,
                color: AppColors.black,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Персональный вызов',
                    style: AppTypography.caption.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppColors.darkGrey,
                      letterSpacing: 0.6,
                    ),
                  ),
                  Text(
                    name,
                    style: AppTypography.bodySM.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.black,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

class _SectHead extends StatelessWidget {
  const _SectHead({required this.title});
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

class _ServiceGrid extends StatelessWidget {
  const _ServiceGrid({
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final List<String> items;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: GridView.count(
        crossAxisCount: 3,
        mainAxisSpacing: AppSpacing.xs,
        crossAxisSpacing: AppSpacing.xs,
        childAspectRatio: 0.9,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: items.map((s) {
          final meta = _specMeta(s);
          final isSelected = selected == s;
          return DsPressable(
            onTap: () => onSelected(s),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.xs),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.yellow : AppColors.white,
                borderRadius: BorderRadius.circular(AppRadii.md),
                border: Border.all(
                  color: isSelected ? AppColors.yellow : AppColors.mist,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppColors.yellow.withValues(alpha: 0.4),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ]
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.black : AppColors.cloud,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      meta.icon,
                      size: 20,
                      color: isSelected ? AppColors.yellow : AppColors.black,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.black,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    meta.priceFrom,
                    style: AppTypography.caption.copyWith(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? AppColors.black.withValues(alpha: 0.65)
                          : AppColors.darkGrey,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _TimeChip extends StatelessWidget {
  const _TimeChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.dark = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final bg =
        selected ? AppColors.black : (dark ? AppColors.cloud : AppColors.cloud);
    final fg = selected ? AppColors.yellow : AppColors.black;
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs + 2,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: AppRadii.borderFull,
          boxShadow: selected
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
            fontWeight: FontWeight.w800,
            color: fg,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

class _CreateStickyCta extends StatelessWidget {
  const _CreateStickyCta({
    required this.onSubmit,
    required this.loading,
    required this.etaLabel,
    this.label = 'Найти мастера',
  });

  final VoidCallback? onSubmit;
  final bool loading;
  final String etaLabel;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md + MediaQuery.of(context).padding.bottom,
      ),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.xl),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, -8),
          ),
        ],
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
                      'ПРИМЕРНО'.toUpperCase(),
                      style: AppTypography.caption.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.darkGrey,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'от 2 000 ₽',
                      style: AppTypography.displayLG.copyWith(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: AppColors.black,
                        height: 1,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.yellow,
                  borderRadius: AppRadii.borderFull,
                ),
                child: Text(
                  etaLabel,
                  style: AppTypography.caption.copyWith(
                    color: AppColors.black,
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          DsPrimaryButton(
            label: label,
            onPressed: onSubmit,
            loading: loading,
            expanded: true,
            trailingIcon: Icons.arrow_forward_rounded,
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// REQUESTS LIST PAGE — активные + история
// ═══════════════════════════════════════════════════════════════════

class RequestsFeaturePage extends ConsumerStatefulWidget {
  const RequestsFeaturePage({super.key});

  @override
  ConsumerState<RequestsFeaturePage> createState() =>
      _RequestsFeaturePageState();
}

/// The three data streams shown on the "Мои заявки" screen, each backed by
/// a different backend endpoint.
enum RequestKind { masters, orders, rental }

class _RequestsFeaturePageState extends ConsumerState<RequestsFeaturePage>
    with WidgetsBindingObserver {
  final _scrollController = ScrollController();
  final List<ServiceRequest> _items = [];
  final List<CustomerOrder> _orderItems = [];
  final List<RentalRequest> _rentalItems = [];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;
  int _tab = 0; // 0 = active, 1 = history, 2 = cancelled
  RequestKind _kind = RequestKind.masters;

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
    // Backend status transitions (admin approves master, master accepts
    // request) aren't pushed — users expect them visible on return. Keep
    // this cheap: only auto-refresh if the list is shallow (first page,
    // not scrolled). Otherwise we'd snap the user back to the top of a
    // list they were reading. Pull-to-refresh covers the deep-scroll case.
    if (state != AppLifecycleState.resumed || !mounted) return;
    if (_page <= 1 && _items.length <= 20) _loadFirst();
  }

  Future<void> _loadFirst() async {
    setState(() {
      _items.clear();
      _orderItems.clear();
      _rentalItems.clear();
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
      final nextPage = _page + 1;
      switch (_kind) {
        case RequestKind.masters:
          final result = await ref
              .read(requestsRemoteDatasourceProvider)
              .myRequests(page: nextPage, limit: config.defaultPageSize);
          if (!mounted) return;
          setState(() {
            _items.addAll(result.data);
            _page = result.meta.page;
            _hasMore = result.meta.hasMore;
            _loading = false;
          });
        case RequestKind.orders:
          final result = await ref
              .read(ordersRemoteDatasourceProvider)
              .myOrders(page: nextPage, limit: config.defaultPageSize);
          if (!mounted) return;
          setState(() {
            _orderItems.addAll(result.data);
            _page = result.meta.page;
            _hasMore = result.meta.hasMore;
            _loading = false;
          });
        case RequestKind.rental:
          final result = await ref
              .read(rentalRemoteDatasourceProvider)
              .myRequests(page: nextPage, limit: config.defaultPageSize);
          if (!mounted) return;
          setState(() {
            _rentalItems.addAll(result.data);
            _page = result.meta.page;
            _hasMore = result.meta.hasMore;
            _loading = false;
          });
      }
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
        _hasMore = false;
      });
    }
  }

  Future<void> _switchKind(RequestKind kind) async {
    if (_kind == kind) return;
    setState(() {
      _kind = kind;
      _tab = 0; // reset sub-tabs when switching kinds
    });
    await _loadFirst();
  }

  List<ServiceRequest> get _activeList =>
      _items.where((r) => r.isActive).toList();
  List<ServiceRequest> get _historyList =>
      _items.where((r) => r.isCompleted).toList();
  List<ServiceRequest> get _cancelledList =>
      _items.where((r) => r.isCancelled).toList();

  @override
  Widget build(BuildContext context) {
    final active = _activeList;
    final history = _historyList;
    final cancelled = _cancelledList;

    final visible = switch (_tab) {
      1 => history,
      2 => cancelled,
      _ => active,
    };

    final currentEmpty = switch (_kind) {
      RequestKind.masters => _items.isEmpty,
      RequestKind.orders => _orderItems.isEmpty,
      RequestKind.rental => _rentalItems.isEmpty,
    };

    return AppScaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _RequestsTopBar(
              activeCount: active.length,
              historyCount: history.length,
              onAdd: () => _openCreate(context),
            ),
            _KindToggle(kind: _kind, onChanged: _switchKind),
            if (_kind == RequestKind.masters)
              _RequestsTabs(
                current: _tab,
                activeCount: active.length,
                historyCount: history.length,
                cancelledCount: cancelled.length,
                onChanged: (i) => setState(() => _tab = i),
              ),
            Expanded(
              child: _error != null && currentEmpty
                  ? AppErrorView(
                      message: 'Не удалось загрузить заявки',
                      onRetry: _loadFirst,
                    )
                  : currentEmpty && _loading
                      ? const DsSkeletonList()
                      : RefreshIndicator(
                          onRefresh: _loadFirst,
                          child: switch (_kind) {
                            RequestKind.masters => _buildBody(visible),
                            RequestKind.orders => _buildOrdersBody(),
                            RequestKind.rental => _buildRentalBody(),
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrdersBody() {
    if (_orderItems.isEmpty) {
      return const AppEmptyState(
        title: 'Заказов нет',
        message: 'Оформите заказ в каталоге — он появится здесь',
        mascot: DsMascotEmotion.neutral,
      );
    }
    return ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: _orderItems.length + (_hasMore ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.xs),
      itemBuilder: (_, i) {
        if (i >= _orderItems.length) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: AppLoadingView(),
          );
        }
        final o = _orderItems[i];
        return DsMotion.fadeUp(
          delay: DsMotion.stagger(i, ms: 40),
          child: _OrderRow(
            order: o,
            onTap: () => context.push(AppRoutes.orderDetail(o.id)),
          ),
        );
      },
    );
  }

  Widget _buildRentalBody() {
    if (_rentalItems.isEmpty) {
      return const AppEmptyState(
        title: 'Нет заявок на аренду',
        message: 'Оформите аренду инструмента или техники',
        mascot: DsMascotEmotion.neutral,
      );
    }
    return ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: _rentalItems.length + (_hasMore ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.xs),
      itemBuilder: (_, i) {
        if (i >= _rentalItems.length) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: AppLoadingView(),
          );
        }
        final r = _rentalItems[i];
        return DsMotion.fadeUp(
          delay: DsMotion.stagger(i, ms: 40),
          child: _RentalRow(rental: r),
        );
      },
    );
  }

  void _openCreate(BuildContext context) {
    // Default «+ заявка» button on RequestsFeaturePage opens the auto-match
    // flow (no preselected master, no preselected spec). Direct entry-point
    // is from a master profile via `_orderMaster`.
    context.pushNamed(AppRoutes.requestCreateGeneralName);
  }

  Widget _buildBody(List<ServiceRequest> visible) {
    if (_tab == 0) {
      // Active tab — hero CTA + active cards.
      return ListView(
        controller: _scrollController,
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: _NewRequestPlaque(onTap: () => _openCreate(context)),
          ),
          if (visible.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: AppSpacing.xl2),
              child: AppEmptyState(
                title: 'Нет активных заявок',
                message: 'Вызовите мастера — подберём за 5 минут',
                mascot: DsMascotEmotion.happy,
              ),
            )
          else ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xs,
              ),
              child: Row(
                children: [
                  DsLiveDot(color: AppColors.statusWorkingFg, size: 6),
                  SizedBox(width: 6),
                  _SectEyebrow(text: 'В работе сейчас'),
                ],
              ),
            ),
            for (var i = 0; i < visible.length; i++)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: DsMotion.fadeUp(
                  delay: DsMotion.stagger(i, ms: 40),
                  child: _ActiveRequestCard(
                    request: visible[i],
                    onTap: () =>
                        context.go(AppRoutes.requestDetail(visible[i].id)),
                  ),
                ),
              ),
          ],
          if (_hasMore)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: AppLoadingView(),
            ),
        ],
      );
    }
    // History / cancelled tabs — compact rows.
    if (visible.isEmpty) {
      return const AppEmptyState(
        title: 'Пока пусто',
        message: 'Здесь появятся ваши заявки',
      );
    }
    return ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      itemCount: visible.length + (_hasMore ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.xs),
      itemBuilder: (_, i) {
        if (i >= visible.length) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: AppLoadingView(),
          );
        }
        final r = visible[i];
        return DsMotion.fadeUp(
          delay: DsMotion.stagger(i, ms: 40),
          child: _HistoryRow(
            request: r,
            onTap: () => context.go(AppRoutes.requestDetail(r.id)),
          ),
        );
      },
    );
  }
}

// ─── list-page helpers ─────────────────────────────────────────────

class _RequestsTopBar extends StatelessWidget {
  const _RequestsTopBar({
    required this.activeCount,
    required this.historyCount,
    required this.onAdd,
  });

  final int activeCount;
  final int historyCount;
  final VoidCallback onAdd;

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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Мои заявки',
                  style: AppTypography.headingLG.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AppColors.black,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$activeCount активная · $historyCount завершённых',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.darkGrey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          DsPressable(
            onTap: onAdd,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.yellow,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.yellow.withValues(alpha: 0.4),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.add_rounded,
                size: 22,
                color: AppColors.black,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RequestsTabs extends StatelessWidget {
  const _RequestsTabs({
    required this.current,
    required this.activeCount,
    required this.historyCount,
    required this.cancelledCount,
    required this.onChanged,
  });

  final int current;
  final int activeCount;
  final int historyCount;
  final int cancelledCount;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    // Scroll horizontally so "Отменённые" + count never gets clipped on
    // narrow phones. Each chip stays at its intrinsic width.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          _TabChip(
            label: 'Активные',
            count: activeCount,
            selected: current == 0,
            onTap: () => onChanged(0),
          ),
          const SizedBox(width: 6),
          _TabChip(
            label: 'История',
            count: historyCount,
            selected: current == 1,
            onTap: () => onChanged(1),
          ),
          const SizedBox(width: 6),
          _TabChip(
            label: 'Отменённые',
            count: cancelledCount,
            selected: current == 2,
            onTap: () => onChanged(2),
          ),
        ],
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md - 2),
        decoration: BoxDecoration(
          color: selected ? AppColors.black : AppColors.cloud,
          borderRadius: AppRadii.borderFull,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySM.copyWith(
                fontSize: 13,
                height: 1.1,
                fontWeight: FontWeight.w800,
                color: selected ? AppColors.yellow : AppColors.darkGrey,
                letterSpacing: 0.1,
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 8),
              Container(
                constraints: const BoxConstraints(minWidth: 22),
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.yellow
                      : AppColors.black.withValues(alpha: 0.08),
                  borderRadius: AppRadii.borderFull,
                ),
                alignment: Alignment.center,
                child: Text(
                  '$count',
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    height: 1.1,
                    fontWeight: FontWeight.w900,
                    color: selected ? AppColors.black : AppColors.darkGrey,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectEyebrow extends StatelessWidget {
  const _SectEyebrow({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: AppTypography.caption.copyWith(
        fontSize: 10,
        fontWeight: FontWeight.w800,
        color: AppColors.darkGrey,
        letterSpacing: 0.8,
      ),
    );
  }
}

class _NewRequestPlaque extends StatelessWidget {
  const _NewRequestPlaque({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment(-0.8, -1),
            end: Alignment(0.8, 1),
            colors: [AppColors.yellow, Color(0xFFFFF44F)],
          ),
          borderRadius: BorderRadius.circular(AppRadii.lg),
          boxShadow: [
            BoxShadow(
              color: AppColors.yellow.withValues(alpha: 0.4),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 56,
              height: 56,
              child: DsMascot(
                emotion: DsMascotEmotion.happy,
                size: 56,
                onYellow: true,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '+ НОВАЯ ЗАЯВКА',
                    style: AppTypography.caption.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppColors.black.withValues(alpha: 0.65),
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Нужен мастер?',
                    style: AppTypography.headingMD.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: AppColors.black,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Опишите задачу — подберём за 5 минут.',
                    style: AppTypography.caption.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.black.withValues(alpha: 0.6),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: AppColors.black,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.arrow_forward_rounded,
                size: 18,
                color: AppColors.yellow,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActiveRequestCard extends StatelessWidget {
  const _ActiveRequestCard({
    required this.request,
    required this.onTap,
  });

  final ServiceRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = _requestDsStatus(request.status);
    final title =
        request.specialization != null && request.specialization!.isNotEmpty
            ? request.specialization!
            : 'Заявка';
    final subtitle = request.comment != null && request.comment!.isNotEmpty
        ? request.comment!
        : (request.address ?? _requestStatusLabels[request.status] ?? '');

    return DsActiveOrderCard(
      title: title,
      subtitle: subtitle,
      eta: _etaLabel(request),
      status: status,
      orderNumber:
          request.requestNumber.isEmpty ? null : '#${request.requestNumber}',
      onTap: onTap,
    );
  }

  String _etaLabel(ServiceRequest r) {
    if (r.contactDatetime != null) {
      final local = r.contactDatetime!.toLocal();
      return DateFormat('dd.MM HH:mm').format(local);
    }
    final created = r.createdAt.toLocal();
    return DateFormat('HH:mm').format(created);
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.request, required this.onTap});
  final ServiceRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = request.isCompleted;
    final tagColor = done ? AppColors.statusDoneBg : AppColors.statusWorkingBg;
    final tagFg = done ? AppColors.statusDoneFg : AppColors.statusWorkingFg;
    final tagText = done ? '✓ готово' : 'отменено';

    return DsPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm + 2),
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
                color: done ? AppColors.statusDoneBg : AppColors.cloud,
                borderRadius: BorderRadius.circular(AppRadii.sm),
              ),
              alignment: Alignment.center,
              child: Icon(
                done ? Icons.check_rounded : Icons.close_rounded,
                size: 20,
                color: done ? AppColors.statusDoneFg : AppColors.darkGrey,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    request.specialization ?? 'Заявка',
                    style: AppTypography.bodySM.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.black,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: tagColor,
                          borderRadius: AppRadii.borderFull,
                        ),
                        child: Text(
                          tagText,
                          style: AppTypography.caption.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: tagFg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (request.master != null)
                        Flexible(
                          child: Text(
                            request.master!.name,
                            style: AppTypography.caption.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.darkGrey,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      const SizedBox(width: 6),
                      Text(
                        '·',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.lightGrey,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        DateFormat('dd MMM', 'ru')
                            .format(request.createdAt.toLocal()),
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
            if (done) ...[
              const SizedBox(width: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.yellow,
                  borderRadius: AppRadii.borderFull,
                ),
                child: Text(
                  'Повторить',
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
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// REQUEST DETAIL PAGE — timeline + ETA + мастер + CTA
// ═══════════════════════════════════════════════════════════════════

class RequestDetailFeaturePage extends ConsumerWidget {
  const RequestDetailFeaturePage({required this.id, super.key});
  final String id;

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Отменить заявку?'),
        content: const Text('Это действие нельзя отменить.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Нет'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Отменить'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final result = await ref.read(requestsRepositoryProvider).cancel(id);
    if (!context.mounted) return;
    result.fold(
      (f) => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось отменить')),
      ),
      (_) => ref.invalidate(requestByIdProvider(id)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(requestByIdProvider(id));
    return AppScaffold(
      body: async.when(
        loading: () => const SafeArea(child: AppLoadingView()),
        error: (e, __) => SafeArea(
          child: _isForbidden(e)
              ? const AppEmptyState(
                  title: 'Нет доступа',
                  message: 'У вас нет прав на просмотр этой заявки.',
                  mascot: DsMascotEmotion.angry,
                )
              : AppErrorView(
                  message: 'Не удалось загрузить',
                  onRetry: () => ref.invalidate(requestByIdProvider(id)),
                ),
        ),
        data: (request) {
          if (request == null) {
            return const SafeArea(
              child: AppEmptyState(title: 'Заявка не найдена'),
            );
          }
          return SafeArea(
            bottom: false,
            child: Column(
              children: [
                _DetailTopBar(request: request),
                Expanded(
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
                        child: _DetailHero(request: request),
                      ),
                      if (request.master != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.sm,
                            AppSpacing.md,
                            0,
                          ),
                          child: _DetailMasterCard(
                            master: request.master!,
                            onMessage: () => context.push(
                                AppRoutes.masterDetail(request.master!.id)),
                            onCall: request.master!.phone == null
                                ? null
                                : () {
                                    // Dialer integration is handled by
                                    // platform url_launcher; keep as no-op
                                    // for now to honor the UI-only constraint.
                                  },
                          ),
                        ),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.lg,
                          AppSpacing.lg,
                          AppSpacing.xs,
                        ),
                        child: _DetailSectHead(title: 'Этапы'),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                        ),
                        child: _RequestTimeline(status: request.status),
                      ),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.lg,
                          AppSpacing.lg,
                          AppSpacing.xs,
                        ),
                        child: _DetailSectHead(title: 'Детали заявки'),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        child: _DetailCard(request: request),
                      ),
                    ],
                  ),
                ),
                _DetailSticky(
                  request: request,
                  onCancel:
                      request.canCancel ? () => _cancel(context, ref) : null,
                  onReview: request.canReview
                      ? () => context.push(AppRoutes.submitReview(request.id))
                      : null,
                  onChat: request.master != null
                      ? () => context.push(
                            AppRoutes.masterDetail(request.master!.id),
                          )
                      : null,
                  onSupport: () => openSupportChat(context, ref),
                  onReissue: () {
                    final spec = request.specialization;
                    context.pushNamed(
                      AppRoutes.requestCreateGeneralName,
                      queryParameters: {
                        if (spec != null && spec.isNotEmpty)
                          'specialization': spec,
                      },
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ─── detail-page helpers ───────────────────────────────────────────

class _DetailTopBar extends StatelessWidget {
  const _DetailTopBar({required this.request});
  final ServiceRequest request;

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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Заявка #${request.requestNumber}',
                  style: AppTypography.headingSM.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: AppColors.black,
                    height: 1.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  'Создана ${DateFormat('dd MMM · HH:mm', 'ru').format(request.createdAt.toLocal())}',
                  style: AppTypography.mono.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGrey,
                    letterSpacing: 0.4,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          // Status pill mirrored on the right — far more useful than a
          // dead "…" overflow button while no menu actions exist.
          DsStatusPill(
            status: _requestDsStatus(request.status),
            dense: true,
          ),
        ],
      ),
    );
  }
}

class _DetailHero extends StatelessWidget {
  const _DetailHero({required this.request});
  final ServiceRequest request;

  @override
  Widget build(BuildContext context) {
    final isCancelled = request.isCancelled;
    final status = _requestDsStatus(request.status);
    final title =
        request.specialization != null && request.specialization!.isNotEmpty
            ? request.specialization!
            : 'Заявка';
    final description = request.comment != null && request.comment!.isNotEmpty
        ? request.comment!
        : (request.address ?? '');

    final etaText = _heroEta(request);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        gradient: const LinearGradient(
          begin: Alignment(-0.8, -1),
          end: Alignment(0.8, 1),
          colors: [Color(0xFF17181A), Color(0xFF0B0B0C)],
        ),
        boxShadow: AppShadows.md,
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            top: -80,
            right: -50,
            child: IgnorePointer(
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.yellow.withValues(alpha: 0.18),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.yellow.withValues(alpha: 0.14),
                      blurRadius: 80,
                      spreadRadius: 24,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: isCancelled
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.statusWorkingBg,
                              borderRadius: AppRadii.borderFull,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.cancel_rounded,
                                  size: 14,
                                  color: AppColors.statusWorkingFg,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  _requestStatusLabels[request.status] ??
                                      'Отменена',
                                  style: AppTypography.caption.copyWith(
                                    color: AppColors.statusWorkingFg,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : DsStatusPill(status: status, dense: true),
                  ),
                  if (request.specialization != null)
                    Text(
                      request.specialization!.toUpperCase(),
                      style: AppTypography.caption.copyWith(
                        color: AppColors.white.withValues(alpha: 0.55),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                title,
                style: AppTypography.displayLG.copyWith(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: AppColors.white,
                  height: 1.05,
                ),
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySM.copyWith(
                    color: AppColors.white.withValues(alpha: 0.65),
                    height: 1.4,
                  ),
                ),
              ],
              if (etaText != null && !isCancelled) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm + 2,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    border: Border.all(
                      color: AppColors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'СТАТУС',
                            style: AppTypography.caption.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AppColors.white.withValues(alpha: 0.55),
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            etaText,
                            style: AppTypography.displayLG.copyWith(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: AppColors.yellow,
                              height: 1,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(
                            color: AppColors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: _progressFactor(request.status),
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    AppColors.yellow,
                                    AppColors.statusSoonFg,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  double _progressFactor(String status) {
    switch (status) {
      case 'new':
        return 0.1;
      case 'searching_master':
        return 0.25;
      case 'master_assigned':
        return 0.5;
      case 'master_in_progress':
        return 0.75;
      case 'master_reported_done':
        return 0.9;
      case 'completed':
        return 1;
      default:
        return 0.1;
    }
  }

  String? _heroEta(ServiceRequest r) {
    switch (r.status) {
      case 'new':
      case 'searching_master':
        return 'Ищем';
      case 'master_assigned':
        return 'В пути';
      case 'master_in_progress':
        return 'Идёт';
      case 'master_reported_done':
        return 'Финал';
      case 'completed':
        return 'Готово';
      default:
        return null;
    }
  }
}

class _DetailMasterCard extends StatelessWidget {
  const _DetailMasterCard({
    required this.master,
    required this.onMessage,
    required this.onCall,
  });

  final RequestMasterInfo master;
  final VoidCallback onMessage;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.mist),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.blue, AppColors.yellow],
                  ),
                  shape: BoxShape.circle,
                ),
                child: ClipOval(
                  child: master.photoUrl != null
                      ? CachedNetworkImage(
                          imageUrl: master.photoUrl!,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) =>
                              const _MasterAvatarFallback(),
                        )
                      : const _MasterAvatarFallback(),
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      master.name,
                      style: AppTypography.bodyMD.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.black,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      master.specializations.isNotEmpty
                          ? '${master.specializations.first} · ${master.reviewsCount ?? 0} отзывов'
                          : '${master.reviewsCount ?? 0} отзывов',
                      style: AppTypography.caption.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.darkGrey,
                      ),
                    ),
                  ],
                ),
              ),
              if (master.rating != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs + 2,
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
                        size: 12,
                        color: AppColors.yellow,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        master.rating!.toStringAsFixed(1),
                        style: AppTypography.caption.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: AppColors.yellow,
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
              Expanded(
                child: _PillButton(
                  label: 'Написать',
                  icon: Icons.chat_bubble_outline_rounded,
                  onTap: onMessage,
                  variant: _PillVariant.ghost,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _PillButton(
                  label: 'Позвонить',
                  icon: Icons.call_rounded,
                  onTap: onCall,
                  variant: _PillVariant.dark,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MasterAvatarFallback extends StatelessWidget {
  const _MasterAvatarFallback();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: AppColors.white,
      child: Icon(Icons.person, color: AppColors.darkGrey, size: 24),
    );
  }
}

enum _PillVariant { ghost, dark, yellow }

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.variant,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final _PillVariant variant;

  @override
  Widget build(BuildContext context) {
    late final Color bg;
    late final Color fg;
    switch (variant) {
      case _PillVariant.ghost:
        bg = AppColors.cloud;
        fg = AppColors.black;
      case _PillVariant.dark:
        bg = AppColors.black;
        fg = AppColors.white;
      case _PillVariant.yellow:
        bg = AppColors.yellow;
        fg = AppColors.black;
    }
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: onTap == null ? bg.withValues(alpha: 0.5) : bg,
          borderRadius: AppRadii.borderFull,
          boxShadow: variant == _PillVariant.yellow
              ? [
                  BoxShadow(
                    color: AppColors.yellow.withValues(alpha: 0.35),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTypography.caption.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailSectHead extends StatelessWidget {
  const _DetailSectHead({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: AppTypography.headingMD.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w900,
        color: AppColors.black,
      ),
    );
  }
}

/// Timeline with 5 stages — accepted, found, soon, working, done.
/// Uses [DsStatusPill] labels for label text so we match the brandbook.
class _RequestTimeline extends StatelessWidget {
  const _RequestTimeline({required this.status});
  final String status;

  static const _stages = <({DsStatus status, String fallbackTitle})>[
    (status: DsStatus.accepted, fallbackTitle: 'Заявка принята'),
    (status: DsStatus.found, fallbackTitle: 'Нашли мастера'),
    (status: DsStatus.soon, fallbackTitle: 'Почти у вас'),
    (status: DsStatus.working, fallbackTitle: 'Идёт работа'),
    (status: DsStatus.done, fallbackTitle: 'Всё готово'),
  ];

  int _stageIndex(String status) {
    switch (status) {
      case 'new':
      case 'searching_master':
        return 0;
      case 'master_assigned':
        return 1;
      case 'master_in_progress':
        return 3;
      case 'master_reported_done':
        return 3;
      case 'completed':
        return 4;
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (status.startsWith('cancelled')) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.statusWorkingBg,
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.cancel_outlined,
              color: AppColors.statusWorkingFg,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                _requestStatusLabels[status] ?? 'Заявка отменена',
                style: AppTypography.bodyMD.copyWith(
                  color: AppColors.statusWorkingFg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final current = _stageIndex(status);
    return Stack(
      children: [
        // Vertical gradient line.
        Positioned(
          left: 20,
          top: 28,
          bottom: 28,
          child: Container(
            width: 2,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.statusAcceptedFg,
                  AppColors.statusFoundFg,
                  AppColors.statusSoonFg,
                  AppColors.statusWorkingFg,
                  AppColors.statusDoneFg,
                ],
              ),
            ),
          ),
        ),
        Column(
          children: [
            for (var i = 0; i < _stages.length; i++)
              _TimelineRow(
                index: i,
                total: _stages.length,
                stage: _stages[i].status,
                title: _stages[i].fallbackTitle,
                state: i < current
                    ? _TimelineState.done
                    : i == current
                        ? _TimelineState.current
                        : _TimelineState.upcoming,
              ),
          ],
        ),
      ],
    );
  }
}

enum _TimelineState { done, current, upcoming }

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.index,
    required this.total,
    required this.stage,
    required this.title,
    required this.state,
  });

  final int index;
  final int total;
  final DsStatus stage;
  final String title;
  final _TimelineState state;

  @override
  Widget build(BuildContext context) {
    late final Widget dot;
    switch (state) {
      case _TimelineState.done:
        dot = Container(
          width: 42,
          height: 42,
          decoration: const BoxDecoration(
            color: AppColors.black,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.check_rounded,
            size: 18,
            color: AppColors.yellow,
          ),
        );
      case _TimelineState.current:
        dot = Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.yellow,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppColors.yellow.withValues(alpha: 0.35),
                blurRadius: 0,
                spreadRadius: 5,
              ),
            ],
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.autorenew_rounded,
            size: 18,
            color: AppColors.black,
          ),
        );
      case _TimelineState.upcoming:
        dot = Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.white,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.mist, width: 2),
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.circle_rounded,
            size: 6,
            color: AppColors.lightGrey,
          ),
        );
    }

    final isLast = index == total - 1;
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          dot,
          const SizedBox(width: AppSpacing.sm + 4),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Mirror the DsStatusPill label for the current stage so the
                  // brandbook phrasing is consistent.
                  Text(
                    state == _TimelineState.current
                        ? _dsStatusTitle(stage)
                        : title,
                    style: AppTypography.bodySM.copyWith(
                      fontWeight: FontWeight.w800,
                      color: state == _TimelineState.upcoming
                          ? AppColors.darkGrey
                          : AppColors.black,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _subtitleFor(state),
                    style: AppTypography.caption.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.darkGrey,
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

  String _subtitleFor(_TimelineState s) {
    switch (s) {
      case _TimelineState.done:
        return 'готово';
      case _TimelineState.current:
        return 'сейчас';
      case _TimelineState.upcoming:
        return 'скоро';
    }
  }

  String _dsStatusTitle(DsStatus s) {
    switch (s) {
      case DsStatus.accepted:
        return 'Заявка принята';
      case DsStatus.found:
        return 'Нашли мастера';
      case DsStatus.soon:
        return 'Почти у вас';
      case DsStatus.working:
        return 'Идёт работа';
      case DsStatus.done:
        return 'Всё готово';
    }
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({required this.request});
  final ServiceRequest request;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    void addRow(String label, String? value, {bool mono = false}) {
      if (value == null || value.isEmpty) return;
      rows.add(_DetailRow(label: label, value: value, mono: mono));
    }

    addRow('Адрес', request.address);
    addRow('Телефон', request.phone, mono: true);
    if (request.contactDatetime != null) {
      addRow(
        'Время визита',
        DateFormat('dd MMMM yyyy, HH:mm', 'ru')
            .format(request.contactDatetime!.toLocal()),
      );
    }
    addRow('Комментарий', request.comment);

    if (rows.isEmpty) {
      rows.add(
        const _DetailRow(label: 'Статус', value: 'Дополнительных данных нет'),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.cloud,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Column(children: rows),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.mono = false,
  });

  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs + 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.bodySM.copyWith(
              color: AppColors.darkGrey,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style:
                  (mono ? AppTypography.mono : AppTypography.bodySM).copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.black,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailSticky extends StatelessWidget {
  const _DetailSticky({
    required this.request,
    required this.onCancel,
    required this.onReview,
    required this.onChat,
    required this.onSupport,
    required this.onReissue,
  });

  final ServiceRequest request;
  final VoidCallback? onCancel;
  final VoidCallback? onReview;
  final VoidCallback? onChat;

  /// «Связаться с поддержкой» — opens (or finds) the support room and
  /// navigates to the chat. Always available as the last-resort fallback
  /// when there's neither a master to chat with nor a review to leave.
  final VoidCallback onSupport;

  /// «Создать заново» — for cancelled requests. Pushes the auto-match
  /// flow with the cancelled request's specialization pre-set.
  final VoidCallback onReissue;

  @override
  Widget build(BuildContext context) {
    // Decide what pair of buttons makes sense for the current status.
    final canCancel = onCancel != null;
    final canReview = onReview != null;
    final canChat = onChat != null;

    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm + 2,
        AppSpacing.lg,
        AppSpacing.md + MediaQuery.of(context).padding.bottom,
      ),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.xl),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: Row(
        children: [
          if (canCancel)
            _PillButton(
              label: 'Отменить',
              icon: Icons.close_rounded,
              onTap: onCancel,
              variant: _PillVariant.ghost,
            ),
          if (canCancel) const SizedBox(width: 6),
          Expanded(
            child: canReview
                ? _PillButton(
                    label: 'Оставить отзыв',
                    icon: Icons.star_rounded,
                    onTap: onReview,
                    variant: _PillVariant.yellow,
                  )
                : canChat
                    ? _PillButton(
                        label: 'Написать мастеру',
                        icon: Icons.chat_bubble_outline_rounded,
                        onTap: onChat,
                        variant: _PillVariant.yellow,
                      )
                    : request.isCancelled
                        ? _PillButton(
                            label: 'Создать заново',
                            icon: Icons.refresh_rounded,
                            onTap: onReissue,
                            variant: _PillVariant.yellow,
                          )
                        : _PillButton(
                            label: 'Связаться с поддержкой',
                            icon: Icons.support_agent_rounded,
                            onTap: onSupport,
                            variant: _PillVariant.yellow,
                          ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// KIND TOGGLE + ROWS FOR ORDERS / RENTAL VIEWS
// ═══════════════════════════════════════════════════════════════════

class _KindToggle extends StatelessWidget {
  const _KindToggle({required this.kind, required this.onChanged});

  final RequestKind kind;
  final ValueChanged<RequestKind> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: _KindButton(
              label: 'Мастера',
              active: kind == RequestKind.masters,
              onTap: () => onChanged(RequestKind.masters),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: _KindButton(
              label: 'Заказы',
              active: kind == RequestKind.orders,
              onTap: () => onChanged(RequestKind.orders),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: _KindButton(
              label: 'Аренда',
              active: kind == RequestKind.rental,
              onTap: () => onChanged(RequestKind.rental),
            ),
          ),
        ],
      ),
    );
  }
}

class _KindButton extends StatelessWidget {
  const _KindButton({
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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? AppColors.black : AppColors.cloud,
          borderRadius: AppRadii.borderFull,
        ),
        child: Text(
          label,
          style: AppTypography.bodySM.copyWith(
            color: active ? AppColors.yellow : AppColors.black,
            fontWeight: FontWeight.w900,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({required this.order, required this.onTap});
  final CustomerOrder order;
  final VoidCallback onTap;

  String get _statusLabel {
    switch (order.status) {
      case 'new':
        return 'Новый';
      case 'processing':
        return 'В обработке';
      case 'ready':
        return 'Готов к выдаче';
      case 'delivered':
        return 'Доставлен';
      case 'cancelled':
        return 'Отменён';
      default:
        return order.status;
    }
  }

  ({Color bg, Color fg}) get _statusTone {
    switch (order.status) {
      case 'delivered':
        return (bg: AppColors.successBg, fg: AppColors.success);
      case 'cancelled':
        return (bg: AppColors.dangerBg, fg: AppColors.danger);
      case 'processing':
      case 'ready':
        return (bg: AppColors.yellowWash, fg: AppColors.yellowDeep);
      default:
        return (bg: AppColors.cloud, fg: AppColors.darkGrey);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tone = _statusTone;
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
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
              decoration: const BoxDecoration(
                color: AppColors.yellowWash,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.shopping_bag_rounded,
                color: AppColors.yellowDeep,
                size: 22,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    order.orderNumber.isNotEmpty ? order.orderNumber : 'Заказ',
                    style: AppTypography.bodySM.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${order.items.length} позиц${_itemsPlural(order.items.length)} · ${order.total.toStringAsFixed(0)} ₽',
                    style: AppTypography.caption.copyWith(
                      color: AppColors.darkGrey,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: tone.bg,
                borderRadius: AppRadii.borderFull,
              ),
              child: Text(
                _statusLabel,
                style: AppTypography.caption.copyWith(
                  color: tone.fg,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _itemsPlural(int n) {
    final abs = n.abs();
    final m10 = abs % 10;
    final m100 = abs % 100;
    if (m10 == 1 && m100 != 11) return 'ия';
    if (m10 >= 2 && m10 <= 4 && (m100 < 10 || m100 >= 20)) return 'ии';
    return 'ий';
  }
}

class _RentalRow extends StatelessWidget {
  const _RentalRow({required this.rental});
  final RentalRequest rental;

  String get _statusLabel {
    switch (rental.status) {
      case 'new':
        return 'Новая';
      case 'processing':
        return 'В обработке';
      case 'confirmed':
        return 'Подтверждена';
      case 'completed':
        return 'Завершена';
      case 'cancelled':
        return 'Отменена';
      default:
        return rental.status;
    }
  }

  ({Color bg, Color fg}) get _statusTone {
    switch (rental.status) {
      case 'completed':
        return (bg: AppColors.successBg, fg: AppColors.success);
      case 'cancelled':
        return (bg: AppColors.dangerBg, fg: AppColors.danger);
      case 'confirmed':
        return (bg: AppColors.yellowWash, fg: AppColors.yellowDeep);
      default:
        return (bg: AppColors.cloud, fg: AppColors.darkGrey);
    }
  }

  String get _period {
    final s = rental.startDate;
    final e = rental.endDate;
    if (s == null || e == null) return '—';
    String fmt(DateTime d) => '${d.day.toString().padLeft(2, '0')}.'
        '${d.month.toString().padLeft(2, '0')}';
    return '${fmt(s)} – ${fmt(e)}';
  }

  @override
  Widget build(BuildContext context) {
    final tone = _statusTone;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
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
            decoration: const BoxDecoration(
              color: AppColors.cloud,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.handyman_rounded,
              color: AppColors.black,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rental.equipmentType,
                  style: AppTypography.bodySM.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  '${rental.requestNumber} · $_period',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.darkGrey,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: tone.bg,
              borderRadius: AppRadii.borderFull,
            ),
            child: Text(
              _statusLabel,
              style: AppTypography.caption.copyWith(
                color: tone.fg,
                fontSize: 10,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// NO-MASTERS BOTTOM-SHEET — shown when the city/spec pre-check returns
// `available: false`. Lets the user subscribe to be notified when a
// matching master joins instead of dropping a doomed request.
// ═══════════════════════════════════════════════════════════════════

class _NoMastersDialog extends ConsumerStatefulWidget {
  const _NoMastersDialog({
    required this.cityId,
    required this.specialization,
    this.cityName,
    this.initialPhone,
  });

  final String cityId;
  final String specialization;
  final String? cityName;
  final String? initialPhone;

  @override
  ConsumerState<_NoMastersDialog> createState() => _NoMastersDialogState();
}

class _NoMastersDialogState extends ConsumerState<_NoMastersDialog> {
  late final TextEditingController _phone;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _phone = TextEditingController(text: widget.initialPhone ?? '');
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _subscribe() async {
    final phoneError = validateOptionalPhone(_phone.text);
    if (phoneError != null) {
      setState(() => _error = phoneError);
      return;
    }
    final phone = PhoneField.normalize(_phone.text);
    setState(() {
      _submitting = true;
      _error = null;
    });
    final result =
        await ref.read(requestsRepositoryProvider).subscribeAvailability(
              cityId: widget.cityId,
              specialization: widget.specialization,
              phone: phone.isEmpty ? null : phone,
            );
    if (!mounted) return;
    result.fold(
      (f) => setState(() {
        _submitting = false;
        _error = failureMessage(f, fallback: 'Не удалось оформить подписку');
      }),
      (_) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Подписка оформлена')),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final cityChunk = widget.cityName != null && widget.cityName!.isNotEmpty
        ? ' в городе ${widget.cityName}'
        : '';
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.xl),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.mist,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const Center(
              child: DsMascot(
                emotion: DsMascotEmotion.neutral,
                size: 96,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Пока нет мастеров${widget.specialization.isNotEmpty ? ' (${widget.specialization})' : ''}$cityChunk',
              style: AppTypography.headingLG.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: AppColors.black,
                height: 1.2,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Сообщим, как только подходящий мастер подключится — '
              'оставьте телефон ниже.',
              style: AppTypography.bodySM.copyWith(
                color: AppColors.darkGrey,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            PhoneField(controller: _phone),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _error!,
                style: AppTypography.bodySM.copyWith(
                  color: AppColors.statusWorkingFg,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            DsPrimaryButton(
              label: _submitting ? 'Отправляем…' : 'Уведомить меня',
              onPressed: _submitting ? null : _subscribe,
              loading: _submitting,
              expanded: true,
            ),
            const SizedBox(height: AppSpacing.xs),
            DsPressable(
              onTap: () => Navigator.of(context).pop(),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Text(
                  'Закрыть',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySM.copyWith(
                    color: AppColors.darkGrey,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
