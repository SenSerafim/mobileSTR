import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/config/app_constants.dart';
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
import 'package:str_mobile/shared/widgets/brand/brand.dart';
import 'package:str_mobile/shared/widgets/phone_field.dart';

// ═══════════════════════════════════════════════════════════════════
// DOMAIN
// ═══════════════════════════════════════════════════════════════════

enum LeadType {
  callback,
  measurement,
  franchiseApplication;

  String get apiValue {
    switch (this) {
      case LeadType.callback:
        return 'callback';
      case LeadType.measurement:
        return 'measurement';
      case LeadType.franchiseApplication:
        return 'franchise_application';
    }
  }

  String get label {
    switch (this) {
      case LeadType.callback:
        return 'Обратный звонок';
      case LeadType.measurement:
        return 'Замер';
      case LeadType.franchiseApplication:
        return 'Заявка на франшизу';
    }
  }
}

@immutable
class Lead {
  const Lead({required this.id, required this.leadNumber});

  factory Lead.fromJson(Map<String, dynamic> json) => Lead(
        id: json['id'] as String,
        leadNumber: (json['leadNumber'] ?? '') as String,
      );

  final String id;
  final String leadNumber;
}

// ═══════════════════════════════════════════════════════════════════
// DATA LAYER
// ═══════════════════════════════════════════════════════════════════

class LeadsRemoteDatasource {
  LeadsRemoteDatasource(this._dio);
  final Dio _dio;

  Future<Lead> submit({
    required LeadType type,
    String? name,
    String? phone,
    String? email,
    String? cityId,
    String? address,
    Map<String, dynamic>? payload,
  }) async {
    final res = await _dio.post<dynamic>(
      LeadEndpoints.create,
      data: {
        'type': type.apiValue,
        if (name != null && name.isNotEmpty) 'name': name,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        if (email != null && email.isNotEmpty) 'email': email,
        if (cityId != null) 'cityId': cityId,
        if (address != null && address.isNotEmpty) 'address': address,
        if (payload != null) 'payload': payload,
      },
    );
    return Lead.fromJson(res.data as Map<String, dynamic>);
  }
}

final leadsRemoteDatasourceProvider = Provider<LeadsRemoteDatasource>(
  (ref) => LeadsRemoteDatasource(ref.watch(dioProvider)),
);

class LeadsRepository {
  LeadsRepository(this._remote);
  final LeadsRemoteDatasource _remote;

  Future<Either<Failure, Lead>> submit({
    required LeadType type,
    String? name,
    String? phone,
    String? email,
    String? cityId,
    String? address,
  }) async {
    try {
      return Right(
        await _remote.submit(
          type: type,
          name: name,
          phone: phone,
          email: email,
          cityId: cityId,
          address: address,
        ),
      );
    } on Object catch (e) {
      return Left(mapException(e));
    }
  }
}

final leadsRepositoryProvider = Provider<LeadsRepository>(
  (ref) => LeadsRepository(ref.watch(leadsRemoteDatasourceProvider)),
);

// ═══════════════════════════════════════════════════════════════════
// CALLBACK PAGE
// ═══════════════════════════════════════════════════════════════════

class CallbackFeaturePage extends ConsumerStatefulWidget {
  const CallbackFeaturePage({super.key});

  @override
  ConsumerState<CallbackFeaturePage> createState() =>
      _CallbackFeaturePageState();
}

class _CallbackFeaturePageState
    extends ConsumerState<CallbackFeaturePage> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _submitting = false;
  bool _submitted = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final prefs = ref.read(prefsProvider);
    final last = prefs.lastCallbackAt;
    if (last != null) {
      final remaining =
          AppConstants.callbackCooldown - DateTime.now().difference(last);
      if (remaining > Duration.zero) {
        final minutes = remaining.inMinutes + 1;
        setState(() {
          _error = 'Можно отправить ещё одну заявку через $minutes мин';
        });
        return;
      }
    }
    final phoneError = validatePhone(_phone.text);
    if (phoneError != null) {
      setState(() => _error = phoneError);
      return;
    }
    if (_name.text.trim().isNotEmpty) {
      final nameError = validateName(_name.text);
      if (nameError != null) {
        setState(() => _error = nameError);
        return;
      }
    }
    final phone = PhoneField.normalize(_phone.text);
    setState(() {
      _submitting = true;
      _error = null;
    });
    final result = await ref.read(leadsRepositoryProvider).submit(
          type: LeadType.callback,
          name: _name.text.trim().isEmpty ? null : _name.text.trim(),
          phone: phone,
          cityId: prefs.cityId,
        );
    if (!mounted) return;
    result.fold(
      (f) => setState(() {
        _submitting = false;
        _error = failureMessage(
          f,
          fallback: 'Не удалось отправить заявку',
        );
      }),
      (_) {
        prefs.lastCallbackAt = DateTime.now();
        setState(() {
          _submitted = true;
          _submitting = false;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_submitted) {
      return AppScaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                Row(
                  children: [
                    _SquareIconButton(
                      icon: Icons.chevron_left_rounded,
                      onTap: () => dsDefaultBack(context),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Заявка принята',
                        textAlign: TextAlign.center,
                        style: AppTypography.headingSM.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: AppColors.black,
                        ),
                      ),
                    ),
                    const SizedBox(width: 38),
                  ],
                ),
                const Spacer(),
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: AppColors.statusDoneBg,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.statusDoneFg.withValues(alpha: 0.2),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.check_rounded,
                    size: 44,
                    color: AppColors.statusDoneFg,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Заявка принята',
                  style: AppTypography.headingLG.copyWith(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: AppColors.black,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xl,
                  ),
                  child: Text(
                    'Мы свяжемся с вами в ближайшее время',
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyMD.copyWith(
                      color: AppColors.darkGrey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const Spacer(),
                DsPrimaryButton(
                  label: 'На главную',
                  onPressed: () => context.goNamed(AppRoutes.homeName),
                  expanded: true,
                  trailingIcon: Icons.arrow_forward_rounded,
                ),
                SizedBox(height: MediaQuery.of(context).padding.bottom),
              ],
            ),
          ),
        ),
      );
    }

    return AppScaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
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
                    onTap: () => dsDefaultBack(context),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Обратный звонок',
                      textAlign: TextAlign.center,
                      style: AppTypography.headingSM.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: AppColors.black,
                      ),
                    ),
                  ),
                  const SizedBox(width: 38),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                ),
                children: [
                  const SizedBox(height: AppSpacing.sm),
                  const DsHeroDark(
                    title: 'Перезвоним через 5 минут',
                    eyebrow: 'Быстрый контакт',
                    description:
                        'Оставьте номер — мы свяжемся и уточним детали вашей задачи.',
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'ИМЯ (НЕОБЯЗАТЕЛЬНО)',
                    style: AppTypography.caption.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.darkGrey,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  DsInput(
                    controller: _name,
                    hint: 'Как к вам обращаться',
                    prefixIcon: Icons.person_outline_rounded,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'ТЕЛЕФОН',
                    style: AppTypography.caption.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.darkGrey,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  PhoneField(controller: _phone),
                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.statusWorkingBg,
                        borderRadius: BorderRadius.circular(AppRadii.sm),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            size: 18,
                            color: AppColors.statusWorkingFg,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              _error!,
                              style: AppTypography.bodySM.copyWith(
                                color: AppColors.statusWorkingFg,
                                fontWeight: FontWeight.w600,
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
            Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.md + MediaQuery.of(context).padding.bottom,
              ),
              child: DsPrimaryButton(
                label: 'Перезвоните мне',
                onPressed: _submitting ? null : _submit,
                loading: _submitting,
                expanded: true,
                trailingIcon: Icons.call_rounded,
              ),
            ),
          ],
        ),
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
