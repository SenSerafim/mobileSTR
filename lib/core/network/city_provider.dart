import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Read-only access to the current city id for `X-City-Id` header.
///
/// Real implementation backed by `Prefs` is wired in Block 4.
abstract class CurrentCityProvider {
  String? get cityId;
}

class StaticCityProvider implements CurrentCityProvider {
  const StaticCityProvider([this._cityId]);
  final String? _cityId;

  @override
  String? get cityId => _cityId;
}

final currentCityProvider =
    Provider<CurrentCityProvider>((ref) => const StaticCityProvider());
