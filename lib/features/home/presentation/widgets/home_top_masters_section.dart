import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/features/home/data/providers.dart';
import 'package:str_mobile/features/home/presentation/widgets/home_product_card.dart';
import 'package:str_mobile/features/home/presentation/widgets/home_products_carousel_section.dart';
import 'package:str_mobile/features/masters/masters_feature.dart';

/// "Топ мастеров недели" — same rail widget as the upper catalog carousels,
/// but fed by [homeTopMastersProvider] (rating-sorted clone of the list).
class HomeTopMastersSection extends ConsumerWidget {
  const HomeTopMastersSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(homeTopMastersProvider);
    return HomeProductsCarouselSection<MasterSummary>(
      title: 'Топ мастеров недели',
      actionLabel: 'Все',
      onActionTap: () => context.pushNamed(AppRoutes.mastersName),
      async: async,
      itemBuilder: (m) => HomeMasterCard(master: m),
      emptyMessage: 'Рейтинг формируется',
    );
  }
}
