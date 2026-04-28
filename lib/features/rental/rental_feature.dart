import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:str_mobile/core/config/app_endpoints.dart';
import 'package:str_mobile/core/error/failure.dart';
import 'package:str_mobile/core/error/failure_mapper.dart';
import 'package:str_mobile/core/error/failure_messages.dart';
import 'package:str_mobile/core/network/dio_client.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/storage/prefs.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/validation/validators.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/features/catalog/catalog_feature.dart';
import 'package:str_mobile/shared/domain/pagination.dart';
import 'package:str_mobile/shared/widgets/app_input.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';
import 'package:str_mobile/shared/widgets/phone_field.dart';

// ═══════════════════════════════════════════════════════════════════
// DOMAIN
// ═══════════════════════════════════════════════════════════════════

@immutable
class RentalRequest {
  const RentalRequest({
    required this.id,
    required this.requestNumber,
    required this.equipmentType,
    required this.status,
    this.address,
    this.startDate,
    this.endDate,
    this.phone,
    this.comment,
  });

  factory RentalRequest.fromJson(Map<String, dynamic> json) => RentalRequest(
        id: json['id'] as String,
        requestNumber: (json['requestNumber'] ?? '') as String,
        equipmentType: (json['equipmentType'] ?? '') as String,
        status: (json['status'] ?? 'new') as String,
        address: json['address'] as String?,
        startDate: json['startDate'] is String
            ? DateTime.tryParse(json['startDate'] as String)
            : null,
        endDate: json['endDate'] is String
            ? DateTime.tryParse(json['endDate'] as String)
            : null,
        phone: json['phone'] as String?,
        comment: json['comment'] as String?,
      );

  final String id;
  final String requestNumber;
  final String equipmentType;
  final String status;
  final String? address;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? phone;
  final String? comment;
}

/// Option shown in the rental type-picker. Sent as-is to backend in the
/// `equipmentType` field of POST /rental-requests.
@immutable
class RentalTypeOption {
  const RentalTypeOption({required this.value, required this.label, this.icon});
  final String value;
  final String label;
  final IconData? icon;
}

/// Fallback icon used when the backend category doesn't map to a specific
/// brand icon and no explicit IconData is provided.
const IconData _defaultRentalIcon = Icons.handyman_rounded;

/// Heuristic Material icon for a backend rental category (name/slug based).
/// Keeps the `_TypePill` visuals working without the old hardcoded Maps.
IconData iconForRentalCategory(String slug, String name) {
  final h = '${slug.toLowerCase()} ${name.toLowerCase()}';
  bool has(List<String> needles) => needles.any(h.contains);
  if (has(['экскав', 'excav'])) return Icons.agriculture_rounded;
  if (has(['бульдоз', 'bulldoz'])) return Icons.construction_rounded;
  if (has(['кран', 'crane'])) return Icons.precision_manufacturing_rounded;
  if (has(['погруз', 'loader'])) return Icons.local_shipping_rounded;
  if (has(['самосвал', 'dump'])) return Icons.fire_truck_rounded;
  if (has(['бетон', 'mixer'])) return Icons.blender_rounded;
  if (has(['виброплит', 'vibro'])) return Icons.grid_view_rounded;
  if (has(['генерат', 'generator'])) return Icons.bolt_rounded;
  if (has(['перфор', 'perforat'])) return Icons.handyman_rounded;
  if (has(['дрел', 'drill', 'шурупов'])) return Icons.settings_rounded;
  if (has(['болгарк', 'grinder', 'ушм'])) return Icons.build_circle_rounded;
  if (has(['свар', 'weld'])) return Icons.flash_on_rounded;
  if (has(['уров', 'level'])) return Icons.straighten_rounded;
  if (has(['плиткорез', 'tile'])) return Icons.grid_on_rounded;
  if (has(['лобзик', 'jigsaw'])) return Icons.waves_rounded;
  return _defaultRentalIcon;
}

// ═══════════════════════════════════════════════════════════════════
// DATA LAYER
// ═══════════════════════════════════════════════════════════════════

class RentalRemoteDatasource {
  RentalRemoteDatasource(this._dio);
  final Dio _dio;

  Future<RentalRequest> create({
    required String equipmentType,
    String? address,
    DateTime? startDate,
    DateTime? endDate,
    String? phone,
    String? comment,
    String? cityId,
  }) async {
    final res = await _dio.post<dynamic>(
      RentalEndpoints.create,
      data: {
        'equipmentType': equipmentType,
        if (address != null && address.isNotEmpty) 'address': address,
        if (startDate != null) 'startDate': startDate.toUtc().toIso8601String(),
        if (endDate != null) 'endDate': endDate.toUtc().toIso8601String(),
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        if (comment != null && comment.isNotEmpty) 'comment': comment,
        if (cityId != null) 'cityId': cityId,
      },
    );
    return RentalRequest.fromJson(res.data as Map<String, dynamic>);
  }

  /// Paginated list of the client's rental-requests. Mirrors
  /// `GET /rental-requests/me` on order-service.
  Future<Pagination<RentalRequest>> myRequests({
    required int page,
    required int limit,
  }) async {
    final res = await _dio.get<dynamic>(
      RentalEndpoints.myList,
      queryParameters: {'page': page, 'limit': limit},
    );
    final data = res.data;
    if (data is Map<String, dynamic>) {
      return Pagination.fromJson(
        data,
        (raw) => RentalRequest.fromJson(raw! as Map<String, dynamic>),
      );
    }
    return Pagination(
      data: const [],
      meta: PageMeta(page: 1, limit: limit, total: 0, totalPages: 0),
    );
  }
}

final rentalRemoteDatasourceProvider = Provider<RentalRemoteDatasource>(
  (ref) => RentalRemoteDatasource(ref.watch(dioProvider)),
);

class RentalRepository {
  RentalRepository(this._remote);
  final RentalRemoteDatasource _remote;

  Future<Either<Failure, RentalRequest>> create({
    required String equipmentType,
    String? address,
    DateTime? startDate,
    DateTime? endDate,
    String? phone,
    String? comment,
    String? cityId,
  }) async {
    try {
      return Right(
        await _remote.create(
          equipmentType: equipmentType,
          address: address,
          startDate: startDate,
          endDate: endDate,
          phone: phone,
          comment: comment,
          cityId: cityId,
        ),
      );
    } on Object catch (e) {
      return Left(mapException(e));
    }
  }
}

final rentalRepositoryProvider = Provider<RentalRepository>(
  (ref) => RentalRepository(ref.watch(rentalRemoteDatasourceProvider)),
);

// ═══════════════════════════════════════════════════════════════════
// RENTAL FORM — v2 brand design
// ═══════════════════════════════════════════════════════════════════

class _RentalFormPage extends ConsumerStatefulWidget {
  const _RentalFormPage({
    required this.title,
    required this.eyebrow,
    required this.heroTitle,
    required this.heroDescription,
    required this.types,
    required this.variant,
    required this.kicker,
    this.lockedType,
  });

  final String title;
  final String eyebrow;
  final String heroTitle;
  final String heroDescription;
  final List<RentalTypeOption> types;
  final DsCatVariant variant;
  final String kicker;

  /// When set, the type picker is hidden and this string is sent as the
  /// `equipmentType` field — used when the user tapped a tile on the rental
  /// hub (we don't want them to re-pick on the form).
  final String? lockedType;

  @override
  ConsumerState<_RentalFormPage> createState() => _RentalFormPageState();
}

class _RentalFormPageState extends ConsumerState<_RentalFormPage> {
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _comment = TextEditingController();
  late String _type = widget.lockedType ??
      (widget.types.isNotEmpty ? widget.types.first.value : '');
  DateTimeRange? _range;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _address.dispose();
    _phone.dispose();
    _comment.dispose();
    super.dispose();
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _range ??
          DateTimeRange(
            start: DateTime.now().add(const Duration(days: 1)),
            end: DateTime.now().add(const Duration(days: 3)),
          ),
    );
    if (picked != null) setState(() => _range = picked);
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_range == null) {
      setState(() => _error = 'Выберите период аренды');
      return;
    }
    if (!_range!.end.isAfter(_range!.start)) {
      setState(() => _error = 'Дата окончания должна быть позже начала');
      return;
    }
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
    setState(() {
      _submitting = true;
      _error = null;
    });
    final cityId = ref.read(prefsProvider).cityId;
    final result = await ref.read(rentalRepositoryProvider).create(
          equipmentType: _type,
          address: _address.text.trim(),
          startDate: _range?.start,
          endDate: _range?.end,
          phone: phone.isEmpty ? null : phone,
          comment: _comment.text.trim(),
          cityId: cityId,
        );
    if (!mounted) return;
    result.fold(
      (f) => setState(() {
        _submitting = false;
        _error = failureMessage(
          f,
          fallback: 'Не удалось создать заявку',
        );
      }),
      (r) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Заявка ${r.requestNumber} создана')),
        );
        context.goNamed(AppRoutes.homeName);
      },
    );
  }

  String _formatRangeDay(DateTime date) {
    try {
      return DateFormat('dd MMM', 'ru').format(date);
    } on Object catch (_) {
      return '${date.day.toString().padLeft(2, '0')}.'
          '${date.month.toString().padLeft(2, '0')}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final rangeLabel = _range != null
        ? '${_formatRangeDay(_range!.start)} – ${_formatRangeDay(_range!.end)}'
        : 'Выбрать период аренды';

    final lockedTypeIcon = widget.lockedType == null
        ? null
        : widget.types
                .firstWhere(
                  (o) => o.value == widget.lockedType,
                  orElse: () => RentalTypeOption(
                    value: widget.lockedType!,
                    label: widget.lockedType!,
                    icon: iconForRentalCategory(
                      widget.lockedType!.toLowerCase(),
                      widget.lockedType!,
                    ),
                  ),
                )
                .icon ??
            _defaultRentalIcon;

    return AppScaffold(
      appBar: DsAppBar(title: widget.title),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.xl2,
        ),
        children: [
          // Auto-match callout — re-uses the language from the masters flow
          // so the user understands rental is also dispatcher-driven (any
          // free unit will be assigned by the operator). Hidden on the
          // generic form (no lockedType) — there the type picker carries
          // the same intent.
          if (widget.lockedType != null) ...[
            _AutoMatchHint(
              title: 'Найдём свободный ${widget.lockedType}',
              subtitle:
                  'Доставим как только освободится — обычно в течение часа',
              icon: lockedTypeIcon ?? _defaultRentalIcon,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          // Brand hero — yellow for tools, dark for equipment.
          _RentalHero(
            eyebrow: widget.eyebrow,
            title: widget.heroTitle,
            description: widget.heroDescription,
            variant: widget.variant,
            kicker: widget.kicker,
          ),
          const SizedBox(height: AppSpacing.lg),
          if (widget.lockedType == null) ...[
            // Type picker — horizontal chip grid (only when the user can
            // still change their mind; locked-type forms above already
            // confirm the choice in the auto-match strip).
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: AppSpacing.xs),
              child: Text(
                'ТИП',
                style: AppTypography.caption.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppColors.darkGrey,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            if (widget.types.isEmpty)
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.cloud,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Text(
                  'В этом городе пока нет подкатегорий аренды. Опишите запрос в комментарии — свяжемся и подберём вручную.',
                  style: AppTypography.bodySM.copyWith(
                    color: AppColors.darkGrey,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              )
            else
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final opt in widget.types)
                    _TypePill(
                      label: opt.label,
                      icon: opt.icon ?? _defaultRentalIcon,
                      selected: _type == opt.value,
                      onTap: () => setState(() => _type = opt.value),
                    ),
                ],
              ),
            const SizedBox(height: AppSpacing.lg),
          ],
          // Period selector — dark/yellow plate matching the hero.
          const _FieldLabel(label: 'ПЕРИОД АРЕНДЫ'),
          const SizedBox(height: AppSpacing.xs),
          DsPressable(
            onTap: _pickRange,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.md,
              ),
              decoration: BoxDecoration(
                color: _range == null ? AppColors.pageBg : AppColors.yellowWash,
                borderRadius: BorderRadius.circular(AppRadii.md),
                border: Border.all(
                  color: _range == null ? AppColors.mist : AppColors.yellow,
                  width: _range == null ? 1 : 1.5,
                ),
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
                      Icons.date_range_rounded,
                      color: AppColors.black,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      rangeLabel,
                      style: AppTypography.headingSM.copyWith(
                        color: AppColors.black,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.darkGrey,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const _FieldLabel(label: 'АДРЕС ДОСТАВКИ'),
          const SizedBox(height: AppSpacing.xs),
          AppInput(controller: _address, label: null, hint: 'Улица, дом'),
          const SizedBox(height: AppSpacing.lg),
          const _FieldLabel(label: 'ТЕЛЕФОН'),
          const SizedBox(height: AppSpacing.xs),
          PhoneField(controller: _phone),
          const SizedBox(height: AppSpacing.lg),
          const _FieldLabel(label: 'КОММЕНТАРИЙ'),
          const SizedBox(height: AppSpacing.xs),
          AppInput(
            controller: _comment,
            label: null,
            hint: 'Например: подъезд со двора',
          ),
          const SizedBox(height: AppSpacing.xl),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Container(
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
            ),
          DsPrimaryButton(
            label: _submitting ? 'Отправляем…' : 'Отправить заявку',
            expanded: true,
            loading: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      ),
    );
  }
}

class _RentalHero extends StatelessWidget {
  const _RentalHero({
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.variant,
    required this.kicker,
  });

  final String eyebrow;
  final String title;
  final String description;
  final DsCatVariant variant;
  final String kicker;

  ({Gradient bg, Color fg, Color chipBg, Color chipFg, Color metaFg}) get _c {
    switch (variant) {
      case DsCatVariant.dark:
        return (
          bg: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFF17181A), Color(0xFF0B0B0C)],
          ),
          fg: AppColors.white,
          chipBg: AppColors.yellow,
          chipFg: AppColors.black,
          metaFg: AppColors.white,
        );
      case DsCatVariant.yellow:
        return (
          bg: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFFFDFAAC), AppColors.yellow],
          ),
          fg: AppColors.black,
          chipBg: AppColors.black,
          chipFg: AppColors.yellow,
          metaFg: AppColors.black,
        );
      case DsCatVariant.coolBlue:
      case DsCatVariant.warm:
        return (
          bg: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFFBCD5EA), Color(0xFFE7EEF5)],
          ),
          fg: AppColors.black,
          chipBg: AppColors.black,
          chipFg: AppColors.yellow,
          metaFg: AppColors.black,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.xl),
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        decoration: BoxDecoration(gradient: c.bg),
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            if (variant == DsCatVariant.dark)
              Positioned(
                top: -80,
                right: -60,
                child: IgnorePointer(
                  child: Container(
                    width: 220,
                    height: 220,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.yellow.withValues(alpha: 0.28),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.yellow.withValues(alpha: 0.18),
                          blurRadius: 80,
                          spreadRadius: 30,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  kicker.toUpperCase(),
                  style: AppTypography.caption.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: variant == DsCatVariant.dark
                        ? AppColors.yellow
                        : AppColors.black.withValues(alpha: 0.55),
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  title,
                  style: AppTypography.displayLG.copyWith(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    height: 1,
                    color: c.fg,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  description,
                  style: AppTypography.bodySM.copyWith(
                    color: variant == DsCatVariant.dark
                        ? AppColors.white.withValues(alpha: 0.7)
                        : AppColors.black.withValues(alpha: 0.7),
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    _HeroPill(
                      label: eyebrow,
                      bg: c.chipBg,
                      fg: c.chipFg,
                    ),
                    const SizedBox(width: 6),
                    _HeroPill(
                      label: 'Доставка включена',
                      bg: variant == DsCatVariant.dark
                          ? AppColors.white.withValues(alpha: 0.1)
                          : AppColors.black.withValues(alpha: 0.08),
                      fg: variant == DsCatVariant.dark
                          ? AppColors.white
                          : AppColors.black,
                      ghost: true,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({
    required this.label,
    required this.bg,
    required this.fg,
    this.ghost = false,
  });

  final String label;
  final Color bg;
  final Color fg;
  final bool ghost;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadii.borderFull,
        border: ghost
            ? Border.all(color: AppColors.white.withValues(alpha: 0.15))
            : null,
      ),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}

class _TypePill extends StatelessWidget {
  const _TypePill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm + 2,
          vertical: AppSpacing.xs + 2,
        ),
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
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: selected ? AppColors.yellow : AppColors.yellowWash,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                icon,
                size: 13,
                color: selected ? AppColors.black : AppColors.yellowDeep,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTypography.caption.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: selected ? AppColors.yellow : AppColors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.label});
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

/// Rental form for heavy equipment — types are resolved from the backend
/// category tree (first root category matching "spectekhnika/equipment/
/// спецтех"). Falls back to an empty list if the backend hasn't returned one
/// yet; the form surfaces this with a friendly note.
class RentalEquipmentFeaturePage extends ConsumerWidget {
  const RentalEquipmentFeaturePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final types = resolveRentalTypes(
      ref,
      slugKeywords: const [
        'spectekhnika',
        'equipment',
        'спецтех',
        'техник',
      ],
    );
    return _RentalFormPage(
      title: 'Аренда техники',
      eyebrow: '${types.length} типов',
      heroTitle: 'Большая\nтехника\nна сутки',
      heroDescription:
          'Экскаваторы, краны, погрузчики — с доставкой и оператором.',
      types: types,
      variant: DsCatVariant.dark,
      kicker: '02 · аренда',
    );
  }
}

/// Rental form for hand tools — types resolved from the backend tree
/// (root "instrument/tool/инструм"). Same fallback story as equipment.
class RentalToolsFeaturePage extends ConsumerWidget {
  const RentalToolsFeaturePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final types = resolveRentalTypes(
      ref,
      slugKeywords: const ['instrument', 'tool', 'инструм'],
    );
    return _RentalFormPage(
      title: 'Аренда инструмента',
      eyebrow: '${types.length} позиций',
      heroTitle: 'Инструмент\nна день\nи на неделю',
      heroDescription: 'Перфораторы, сварка, плиткорезы — от 300 ₽ в сутки.',
      types: types,
      variant: DsCatVariant.yellow,
      kicker: '04 · аренда',
    );
  }
}

/// Reads the cached catalog tree and picks children of the first root
/// category whose slug+name matches any of [slugKeywords]. Returns an empty
/// list while the tree is still loading.
List<RentalTypeOption> resolveRentalTypes(
  WidgetRef ref, {
  required List<String> slugKeywords,
}) {
  final tree = ref.watch(categoriesTreeProvider).valueOrNull;
  if (tree == null) return const [];
  bool matches(Category c) {
    final h = '${c.slug.toLowerCase()} ${c.name.toLowerCase()}';
    return slugKeywords.any(h.contains);
  }

  Category? root;
  for (final c in tree) {
    if (c.parentId == null && matches(c)) {
      root = c;
      break;
    }
  }
  if (root == null) return const [];
  return [
    for (final child in root.children)
      RentalTypeOption(
        value: child.name,
        label: child.name,
        icon: iconForRentalCategory(child.slug, child.name),
      ),
  ];
}

/// Yellow-wash strip shown above the rental form hero when the user opened a
/// pre-locked type — confirms the auto-match nature of rental requests
/// (operator picks any free unit) and mirrors `_PreselectedSpecializationStrip`
/// from the masters flow so the language stays consistent across both flows.
class _AutoMatchHint extends StatelessWidget {
  const _AutoMatchHint({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.yellowWash,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: AppColors.yellow),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: AppColors.yellow,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 20, color: AppColors.black),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const DsLiveDot(color: AppColors.yellowDeep, size: 5),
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
                  title,
                  style: AppTypography.bodySM.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.black,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    color: AppColors.darkGrey,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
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
// PUBLIC ENTRY POINTS — wrappers around _RentalFormPage so other files
// can navigate to the form without poking at the private class.
// ═══════════════════════════════════════════════════════════════════

/// Rental form for a single specific equipment type — opened when the user
/// taps a tile on the rental hub. Type picker is hidden, the auto-match
/// strip confirms the locked type instead.
class RentalTypePage extends ConsumerWidget {
  const RentalTypePage({required this.type, super.key});

  final String type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Reuse the same type-resolution logic so we share the per-city catalog
    // tree filter — the form needs the full list as a context for the
    // [iconForRentalCategory] heuristic, and this also covers the case
    // where the user deep-linked into a type that's no longer offered.
    final tools = resolveRentalTypes(
      ref,
      slugKeywords: const ['instrument', 'tool', 'инструм'],
    );
    final equipment = resolveRentalTypes(
      ref,
      slugKeywords: const [
        'spectekhnika',
        'equipment',
        'спецтех',
        'техник',
      ],
    );
    final isEquipment = equipment.any((o) => o.value == type);
    return _RentalFormPage(
      title: 'Аренда: $type',
      eyebrow: 'Один тип',
      heroTitle: type,
      heroDescription: isEquipment
          ? 'Доставка и оператор включены. Привезём как только освободится.'
          : 'Доставка включена. Привезём как только освободится.',
      types: isEquipment ? equipment : tools,
      variant: isEquipment ? DsCatVariant.dark : DsCatVariant.yellow,
      kicker: isEquipment ? '02 · аренда' : '04 · аренда',
      lockedType: type,
    );
  }
}

/// Rental form without a locked type — opened from the rental hub's
/// auto-match CTA. Lists both tool and equipment categories so the user can
/// pick or describe the task in the comment field.
class RentalGeneralPage extends ConsumerWidget {
  const RentalGeneralPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tools = resolveRentalTypes(
      ref,
      slugKeywords: const ['instrument', 'tool', 'инструм'],
    );
    final equipment = resolveRentalTypes(
      ref,
      slugKeywords: const [
        'spectekhnika',
        'equipment',
        'спецтех',
        'техник',
      ],
    );
    final all = [...tools, ...equipment];
    return _RentalFormPage(
      title: 'Аренда',
      eyebrow: '${all.length} типов',
      heroTitle: 'Опишите\nзадачу — мы\nподберём',
      heroDescription:
          'Не уверены, какой инструмент нужен? Подскажем и привезём.',
      types: all,
      variant: DsCatVariant.dark,
      kicker: 'аренда · автоподбор',
    );
  }
}
