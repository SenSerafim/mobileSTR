import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/features/home/data/providers.dart';
import 'package:str_mobile/features/requests/requests_feature.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';
import 'package:str_mobile/shared/widgets/brand/ds_v2.dart';

/// Active-order section on the home page.
///
/// * In flight → render the brand [DsActiveOrderCard] with status,
///   ETA and a link to the request detail.
/// * Nothing in flight → friendly empty-state plate inviting the
///   user to start a new request. Keeps the section visible (no
///   collapse) so the home page rhythm stays consistent.
class HomeActiveOrderSection extends ConsumerWidget {
  const HomeActiveOrderSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(activeRequestProvider);

    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: _ActiveOrderSkeleton(),
      ),
      error: (_, __) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: _EmptyActiveOrderCard(
          onTap: () => context.goNamed(AppRoutes.catalogName),
        ),
      ),
      data: (r) {
        if (r == null) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: _EmptyActiveOrderCard(
              onTap: () => context.goNamed(AppRoutes.catalogName),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: DsActiveOrderCard(
            title: r.specialization ?? _typeLabel(r.type),
            subtitle: _subtitleFor(r),
            eta: _etaFor(r),
            status: _mapStatus(r.status),
            orderNumber:
                r.requestNumber.isNotEmpty ? '#${r.requestNumber}' : null,
            onTap: () => context.pushNamed(
              AppRoutes.requestDetailName,
              pathParameters: {'id': r.id},
            ),
          ),
        );
      },
    );
  }

  DsStatus _mapStatus(String status) {
    switch (status) {
      case 'new':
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

  String _subtitleFor(ServiceRequest r) {
    final master = r.master?.name;
    if (master != null && master.isNotEmpty) {
      if (r.status == 'master_in_progress') return 'Мастер $master · работает';
      return 'Мастер $master';
    }
    switch (r.status) {
      case 'searching_master':
        return 'Подбираем мастера в вашем районе';
      case 'new':
        return 'Заявка принята — обрабатываем';
      case 'master_assigned':
        return 'Мастер назначен, выезжает к вам';
      case 'master_reported_done':
        return 'Подтвердите завершение работ';
      default:
        return 'Отслеживайте статус заявки';
    }
  }

  String _etaFor(ServiceRequest r) {
    final when = r.contactDatetime;
    if (when != null) return DateFormat('HH:mm', 'ru').format(when);
    return 'сегодня';
  }

  String _typeLabel(String type) {
    switch (type) {
      case 'plumbing':
        return 'Сантехник';
      case 'electrical':
        return 'Электрик';
      case 'handyman':
        return 'Муж на час';
      case 'cleaning':
        return 'Клининг';
      default:
        return type.isEmpty ? 'Заявка' : type;
    }
  }
}

class _ActiveOrderSkeleton extends StatelessWidget {
  const _ActiveOrderSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 96,
      decoration: BoxDecoration(
        color: AppColors.cloud,
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
    );
  }
}

/// Friendly fallback when there's no active request — keeps the home
/// page rhythm intact instead of collapsing the section. Tapping the
/// plate jumps to the catalog so the user has a clear next step.
class _EmptyActiveOrderCard extends StatelessWidget {
  const _EmptyActiveOrderCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.cloud),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.yellowSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.shopping_bag_outlined,
                size: 22,
                color: AppColors.black,
              ),
            ),
            const SizedBox(width: AppSpacing.sm + 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Активных заказов нет',
                    style: AppTypography.headingSM.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: AppColors.black,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Найдём что нужно — материалы, '
                    'аренда, мастера в одном месте',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.darkGrey,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: AppColors.yellow,
                borderRadius: AppRadii.borderFull,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.yellow.withValues(alpha: 0.32),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Каталог',
                    style: AppTypography.caption.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: AppColors.black,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 14,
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
}
