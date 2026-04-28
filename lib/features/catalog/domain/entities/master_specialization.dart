import 'package:flutter/foundation.dart';

/// Aggregated entry: a master specialization plus how many active masters in
/// the current city advertise it. Computed client-side from the masters list
/// (the backend has no `/specializations` endpoint yet — it would be a one-
/// query addition once we have an API for it).
@immutable
class MasterSpecialization {
  const MasterSpecialization({required this.name, required this.count});

  final String name;
  final int count;
}
