import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/features/masters/masters_feature.dart';

/// First page of masters for the currently selected city. Used by
/// `BranchTilesGrid` to render the «Скоро в городе / N мастеров» meta
/// label on the «Мастера» tile (header `X-City-Id` is applied by
/// `buildDio` automatically).
///
/// The catalog root used to also host a popular-offers carousel via this
/// file; that surface was retired when the root layout switched to the
/// 4-tile + mixed-feed structure (see `mixedOffersProvider`).
final catalogMastersRailProvider =
    FutureProvider<List<MasterSummary>>((ref) async {
  final ds = ref.watch(mastersRemoteDatasourceProvider);
  final page = await ds.list(page: 1, limit: 10);
  return page.data;
});
