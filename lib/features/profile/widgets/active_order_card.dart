import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/features/profile/data/profile_stats_provider.dart';
import 'package:str_mobile/features/requests/requests_feature.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';
import 'package:str_mobile/shared/widgets/brand/ds_status_pill.dart';

/// Active request card pinned right under the stat strip.
///
/// Reads the freshest in-flight request from [activeRequestProvider].
/// When nothing is active the card collapses (returns `SizedBox.shrink`)
/// — the section caption above is hidden too via the parent.
///
/// Tap opens the request detail screen.
class ActiveOrderCard extends ConsumerWidget {
  const ActiveOrderCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(activeRequestProvider);
    final request = async.valueOrNull;

    if (async.isLoading) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Container(
          height: 92,
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            border: Border.all(color: AppColors.mist),
          ),
        ),
      );
    }

    if (request == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: DsPressable(
        onTap: () => context.pushNamed(
          AppRoutes.requestDetailName,
          pathParameters: {'id': request.id},
        ),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            border: Border.all(color: AppColors.mist),
            boxShadow: [
              BoxShadow(
                color: AppColors.black.withValues(alpha: 0.04),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  DsStatusPill(
                    status: _statusToDs(request.status),
                    dense: true,
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppColors.lightGrey,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                _requestTitle(request),
                style: AppTypography.headingMD.copyWith(
                  fontWeight: FontWeight.w800,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                _requestSubtitle(request),
                style: AppTypography.caption.copyWith(
                  fontSize: 12,
                  color: AppColors.darkGrey,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (request.master != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    const Icon(
                      Icons.engineering_rounded,
                      size: 14,
                      color: AppColors.darkGrey,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Мастер: ${request.master!.name}',
                        style: AppTypography.caption.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.black,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Local copy of `_requestDsStatus` from `requests_feature.dart` because
/// the original is private. Source of truth (5 brand stages):
/// `services/order-service/src/.../requests.entity.ts:status`.
DsStatus _statusToDs(String status) {
  switch (status) {
    case 'new':
      return DsStatus.accepted;
    case 'searching_master':
      return DsStatus.found;
    case 'master_assigned':
      return DsStatus.soon;
    case 'master_in_progress':
      return DsStatus.working;
    case 'master_reported_done':
    case 'completed':
      return DsStatus.done;
    default:
      return DsStatus.accepted;
  }
}

String _requestTitle(ServiceRequest r) {
  if (r.specialization != null && r.specialization!.isNotEmpty) {
    return r.specialization!;
  }
  return r.type.isEmpty ? 'Заявка' : r.type;
}

String _requestSubtitle(ServiceRequest r) {
  if (r.address != null && r.address!.isNotEmpty) return r.address!;
  final dt = r.contactDatetime;
  if (dt != null) {
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mn = dt.minute.toString().padLeft(2, '0');
    return 'на $dd.$mm в $hh:$mn';
  }
  if (r.requestNumber.isNotEmpty) return 'Заявка №${r.requestNumber}';
  return 'Заявка';
}
