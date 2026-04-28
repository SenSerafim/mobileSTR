import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/features/masters/masters_feature.dart';

/// Master search results. Backend `/users/masters` doesn't support `?q=`, so
/// we pull the first page (up to 50 masters) and filter client-side by name
/// / specializations against the query. Good enough for MVP: the active
/// master pool is small. Swap to server-side filter once backend exposes it.
final searchMastersProvider =
    FutureProvider.family<List<MasterSummary>, String>((ref, q) async {
  final needle = q.trim().toLowerCase();
  if (needle.length < 2) return const [];
  final ds = ref.watch(mastersRemoteDatasourceProvider);
  final page = await ds.list(page: 1, limit: 50);
  return page.data.where((m) {
    final nameMatch = m.name.toLowerCase().contains(needle);
    final specMatch =
        m.specializations.any((s) => s.toLowerCase().contains(needle));
    final aboutMatch = (m.about ?? '').toLowerCase().contains(needle);
    return nameMatch || specMatch || aboutMatch;
  }).toList();
});
