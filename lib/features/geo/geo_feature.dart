import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart' hide State;
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/config/app_endpoints.dart';
import 'package:str_mobile/core/error/failure.dart';
import 'package:str_mobile/core/error/failure_mapper.dart';
import 'package:str_mobile/core/error/failure_messages.dart';
import 'package:str_mobile/core/network/auth_cookie_extractor.dart';
import 'package:str_mobile/core/network/dio_client.dart';
import 'package:str_mobile/core/network/token_store.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/router/auth_state_provider.dart';
import 'package:str_mobile/core/storage/prefs.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/shared/widgets/app_empty_state.dart';
import 'package:str_mobile/shared/widgets/app_error_view.dart';
import 'package:str_mobile/shared/widgets/app_input.dart';
import 'package:str_mobile/shared/widgets/app_loading_view.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

// ═══════════════════════════════════════════════════════════════════
// DOMAIN ENTITIES
// ═══════════════════════════════════════════════════════════════════

@immutable
class City {
  const City({
    required this.id,
    required this.name,
    this.region,
    this.regionId,
    this.code,
    this.population,
  });

  factory City.fromJson(Map<String, dynamic> json) => City(
        id: json['id'] as String,
        name: json['name'] as String,
        region: json['region'] as String?,
        regionId: (json['regionId'] ?? json['region_id']) as String?,
        code: json['code'] as String?,
        population: (json['population'] as num?)?.toInt(),
      );

  final String id;
  final String name;
  final String? region;
  final String? regionId;
  final String? code;
  final int? population;
}

@immutable
class Region {
  const Region({required this.id, required this.name, this.code});

  factory Region.fromJson(Map<String, dynamic> json) => Region(
        id: json['id'] as String,
        name: json['name'] as String,
        code: json['code'] as String?,
      );

  final String id;
  final String name;
  final String? code;
}

/// City-scoped contacts for the franchise that serves a given city.
///
/// Backed by `GET /geo/cities/:id/contacts`. The backend resolves
/// the city's lead franchisee (or region leader as fallback) and
/// returns their customer-facing contact data plus working hours.
/// When no leader is configured, `source` is `'brand_fallback'` and
/// the contacts come from the brand-level ENV.
@immutable
class CityContacts {
  const CityContacts({
    required this.source,
    required this.franchiseName,
    required this.customerPhone,
    this.customerEmail,
    this.customerAddress,
    this.customerVk,
    this.website,
    this.workHours,
  });

  factory CityContacts.fromJson(Map<String, dynamic> json) {
    final contacts = (json['contacts'] as Map?)?.cast<String, dynamic>() ?? {};
    final hoursRaw = json['workHours'];
    Map<String, String>? hours;
    if (hoursRaw is Map) {
      hours = <String, String>{
        for (final e in hoursRaw.entries)
          if (e.key is String && e.value is String)
            e.key as String: e.value as String,
      };
      if (hours.isEmpty) hours = null;
    }
    return CityContacts(
      source: (json['source'] as String?) ?? 'brand_fallback',
      franchiseName: json['franchiseName'] as String?,
      customerPhone: (contacts['customerPhone'] as String?) ?? '',
      customerEmail: contacts['customerEmail'] as String?,
      customerAddress: contacts['customerAddress'] as String?,
      customerVk: contacts['customerVk'] as String?,
      website: contacts['website'] as String?,
      workHours: hours,
    );
  }

  /// `'city_leader' | 'region_leader' | 'brand_fallback'` — useful for
  /// labelling «Ваш город обслуживает X» vs «Поддержка бренда» in UI.
  final String source;
  final String? franchiseName;
  final String customerPhone;
  final String? customerEmail;
  final String? customerAddress;
  final String? customerVk;
  final String? website;
  final Map<String, String>? workHours;

  bool get hasPhone => customerPhone.isNotEmpty;
  bool get isFranchise =>
      source == 'city_leader' || source == 'region_leader';
}

@immutable
class AddressSuggestion {
  const AddressSuggestion({
    required this.address,
    this.latitude,
    this.longitude,
  });

  factory AddressSuggestion.fromJson(Map<String, dynamic> json) {
    final coords = json['coordinates'];
    double? lat;
    double? lng;
    if (coords is List && coords.length >= 2) {
      lat = (coords[0] as num).toDouble();
      lng = (coords[1] as num).toDouble();
    }
    return AddressSuggestion(
      address: json['address'] as String,
      latitude: lat,
      longitude: lng,
    );
  }

  final String address;
  final double? latitude;
  final double? longitude;
}

@immutable
class DetectResult {
  const DetectResult({required this.needsConfirmation, this.city});

  factory DetectResult.fromJson(Map<String, dynamic> json) {
    final cityJson = json['city'];
    return DetectResult(
      city: cityJson is Map<String, dynamic> ? City.fromJson(cityJson) : null,
      needsConfirmation: (json['needsConfirmation'] as bool?) ?? true,
    );
  }

  final City? city;
  final bool needsConfirmation;
}

// ═══════════════════════════════════════════════════════════════════
// DATA LAYER
// ═══════════════════════════════════════════════════════════════════

class GeoRemoteDatasource {
  GeoRemoteDatasource(this._dio);

  final Dio _dio;

  Future<List<Region>> activeRegions() async {
    final res = await _dio.get<dynamic>(GeoEndpoints.regionsActive);
    final data = res.data;
    if (data is! List) return const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(Region.fromJson)
        .toList();
  }

  Future<List<City>> citiesByRegion(String regionId) async {
    final res = await _dio.get<dynamic>(GeoEndpoints.citiesByRegion(regionId));
    final data = res.data;
    if (data is Map<String, dynamic>) {
      final cities = data['cities'];
      if (cities is List) {
        return cities
            .whereType<Map<String, dynamic>>()
            .map(City.fromJson)
            .toList();
      }
    }
    return const [];
  }

  Future<List<City>> allCities() async {
    final res = await _dio.get<dynamic>(GeoEndpoints.cities);
    final data = res.data;
    if (data is! List) return const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(City.fromJson)
        .toList();
  }

  Future<City?> cityById(String id) async {
    final res = await _dio.get<dynamic>(GeoEndpoints.cityById(id));
    final data = res.data;
    if (data is Map<String, dynamic>) return City.fromJson(data);
    return null;
  }

  /// Public — no auth required. Returns the city's franchisee
  /// contacts, or a brand-level fallback when no leader is configured.
  Future<CityContacts?> cityContacts(String id) async {
    final res = await _dio.get<dynamic>(GeoEndpoints.cityContacts(id));
    final data = res.data;
    if (data is Map<String, dynamic>) return CityContacts.fromJson(data);
    return null;
  }

  Future<DetectResult> detect({
    required double lat,
    required double lng,
  }) async {
    final res = await _dio.get<dynamic>(
      GeoEndpoints.detect,
      queryParameters: {'lat': lat, 'lng': lng},
    );
    final data = res.data;
    if (data is Map<String, dynamic>) return DetectResult.fromJson(data);
    return const DetectResult(needsConfirmation: true);
  }

  Future<List<AddressSuggestion>> suggestAddress(String query) async {
    final res = await _dio.get<dynamic>(
      GeoEndpoints.suggestAddress,
      queryParameters: {'query': query},
    );
    final data = res.data;
    if (data is Map<String, dynamic>) {
      final list = data['suggestions'];
      if (list is List) {
        return list
            .whereType<Map<String, dynamic>>()
            .map(AddressSuggestion.fromJson)
            .toList();
      }
    }
    return const [];
  }

  /// Returns the raw [Response] so the repository can resolve tokens from
  /// either the JSON body (legacy / current internal/reissue-token) or
  /// `Set-Cookie` (if backend later wraps it in `AuthCookieInterceptor`).
  Future<Response<dynamic>> selectCity(String cityId) async {
    final res = await _dio.put<dynamic>(
      GeoEndpoints.selectCity,
      data: {'cityId': cityId},
    );
    if (res.data is! Map<String, dynamic>) {
      throw StateError('geo_select_city_invalid_response');
    }
    return res;
  }
}

final geoRemoteDatasourceProvider = Provider<GeoRemoteDatasource>(
  (ref) => GeoRemoteDatasource(ref.watch(dioProvider)),
);

/// Lookup table city-id → City. Backed by `GET /api/v1/geo/cities` (which is
/// already CDN-cached for 1h on the gateway, see `cities.controller.ts`).
///
/// Used by the profile hero and any place that has a `cityId` and wants to
/// render the human name without taking a per-id round-trip. Errors → empty
/// map; consumers must handle `null` gracefully.
///
/// `keepAlive` prevents the lookup from being dropped when the profile tab
/// goes off-screen — re-running it would just re-hit the gateway cache,
/// but holding 30+ City entries in memory is cheap and the city list
/// doesn't change during a session.
final cityNameLookupProvider = FutureProvider<Map<String, City>>((ref) async {
  ref.keepAlive();
  try {
    final cities = await ref.watch(geoRemoteDatasourceProvider).allCities();
    return {for (final c in cities) c.id: c};
  } on Object {
    return const {};
  }
});

// ═══════════════════════════════════════════════════════════════════
// REPOSITORY
// ═══════════════════════════════════════════════════════════════════

class GeoRepository {
  GeoRepository({
    required GeoRemoteDatasource remote,
    required TokenStore tokenStore,
    required Prefs prefs,
    required SelectedCityNotifier cityState,
  })  : _remote = remote,
        _tokenStore = tokenStore,
        _prefs = prefs,
        _cityState = cityState;

  final GeoRemoteDatasource _remote;
  final TokenStore _tokenStore;
  final Prefs _prefs;
  final SelectedCityNotifier _cityState;

  Future<Either<Failure, List<Region>>> activeRegions() async {
    try {
      return Right(await _remote.activeRegions());
    } on Object catch (e) {
      return Left(mapException(e));
    }
  }

  Future<Either<Failure, List<City>>> citiesByRegion(String regionId) async {
    try {
      return Right(await _remote.citiesByRegion(regionId));
    } on Object catch (e) {
      return Left(mapException(e));
    }
  }

  Future<Either<Failure, List<City>>> allCities() async {
    try {
      return Right(await _remote.allCities());
    } on Object catch (e) {
      return Left(mapException(e));
    }
  }

  Future<Either<Failure, City>> selectCity(City city) async {
    try {
      final response = await _remote.selectCity(city.id);
      // Tokens may live in body (current shape — internal/reissue-token has
      // no AuthCookieInterceptor) or in Set-Cookie if backend ever wraps
      // /geo/select-city. Resolver covers both; missing tokens are fine
      // here (setCityLocal-style flows don't trigger a JWT reissue).
      final pair = tryResolveTokens(response);
      if (pair != null) {
        await _tokenStore.writeTokens(
          access: pair.access,
          refresh: pair.refresh,
        );
      }
      _prefs.cityName = city.name;
      _cityState.set(city.id); // persists + notifies listeners
      return Right(city);
    } on Object catch (e) {
      return Left(mapException(e));
    }
  }

  void setCityLocal(City city) {
    _prefs.cityName = city.name;
    _cityState.set(city.id);
  }
}

final geoRepositoryProvider = Provider<GeoRepository>(
  (ref) => GeoRepository(
    remote: ref.watch(geoRemoteDatasourceProvider),
    tokenStore: ref.watch(tokenStoreProvider),
    prefs: ref.watch(prefsProvider),
    cityState: ref.watch(selectedCityIdProvider.notifier),
  ),
);

// ═══════════════════════════════════════════════════════════════════
// PRESENTATION
// ═══════════════════════════════════════════════════════════════════

class _GeoLoadException implements Exception {
  _GeoLoadException(this.failure);
  final Failure failure;
  @override
  String toString() => 'GeoLoadException: $failure';
}

final _citiesAllProvider = FutureProvider<List<City>>((ref) async {
  final repo = ref.watch(geoRepositoryProvider);
  final result = await repo.allCities();
  return result.fold(
    (f) => throw _GeoLoadException(f),
    (list) => list,
  );
});

/// Opens a modal bottom sheet backed by [_citiesAllProvider] that forces
/// the caller to choose a city from the backend list (no free text).
/// Returns the selected [City] or `null` if the user dismissed the sheet.
Future<City?> showCityPickerSheet(BuildContext context) {
  return showModalBottomSheet<City>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const _CityPickerSheet(),
  );
}

class _CityPickerSheet extends ConsumerStatefulWidget {
  const _CityPickerSheet();

  @override
  ConsumerState<_CityPickerSheet> createState() => _CityPickerSheetState();
}

class _CityPickerSheetState extends ConsumerState<_CityPickerSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_citiesAllProvider);
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: FractionallySizedBox(
        heightFactor: 0.85,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Text(
                'Выберите город',
                style: AppTypography.bodyMD,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
              ),
              child: AppInput(
                controller: _searchController,
                hint: 'Начните вводить название',
                leading: const Icon(Icons.search_rounded),
                onChanged: (v) =>
                    setState(() => _query = v.trim().toLowerCase()),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: async.when(
                loading: () => const AppLoadingView(),
                error: (_, __) => AppErrorView(
                  message: 'Не удалось загрузить список городов',
                  onRetry: () => ref.invalidate(_citiesAllProvider),
                ),
                data: (cities) {
                  final filtered = _query.isEmpty
                      ? cities
                      : cities
                          .where(
                            (c) => c.name.toLowerCase().contains(_query),
                          )
                          .toList();
                  if (filtered.isEmpty) {
                    return const AppEmptyState(title: 'Ничего не найдено');
                  }
                  return ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final c = filtered[i];
                      return ListTile(
                        title: Text(c.name),
                        subtitle: c.region != null ? Text(c.region!) : null,
                        onTap: () => Navigator.of(context).pop(c),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class GeoCityPickerPage extends ConsumerStatefulWidget {
  const GeoCityPickerPage({super.key});

  @override
  ConsumerState<GeoCityPickerPage> createState() =>
      _GeoCityPickerPageState();
}

class _GeoCityPickerPageState extends ConsumerState<GeoCityPickerPage> {
  final _searchController = TextEditingController();
  String _query = '';
  bool _detecting = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Persists the selected city. Authenticated sessions hit
  /// `PUT /geo/select-city` so the backend reissues a JWT with new
  /// `city_id` + `franchise_ids[]` claims; guests just write locally.
  /// In both cases `cityChangeInvalidatorProvider` resets every
  /// city-scoped cache app-wide.
  Future<void> _pick(City city) async {
    final repo = ref.read(geoRepositoryProvider);
    final authState = ref.read(minimalAuthStateProvider);
    // Push-from-register / push-from-edit-profile → pop the City back
    // to the caller. Otherwise this is the post-login forced picker —
    // navigate forward.
    final isPicker = context.canPop();

    if (authState == MinimalAuthState.authenticated) {
      final result = await repo.selectCity(city);
      if (!mounted) return;
      result.fold(
        (failure) => ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              failureMessage(failure, fallback: 'Не удалось сменить город'),
            ),
          ),
        ),
        (_) {
          ref.read(minimalAuthStateProvider.notifier).markAuthenticated();
          if (isPicker) {
            context.pop(city);
          } else {
            context.goNamed(AppRoutes.homeName);
          }
        },
      );
    } else {
      repo.setCityLocal(city);
      if (!mounted) return;
      if (isPicker) {
        context.pop(city);
      } else {
        context.goNamed(AppRoutes.homeName);
      }
    }
  }

  /// Reverse-geocodes device GPS via `/geo/detect`. On a successful
  /// match we pick the city outright (the user can still change it
  /// later from the home top-bar) — no extra confirmation card.
  Future<void> _detectCity() async {
    if (_detecting) return;
    setState(() => _detecting = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Нет доступа к геолокации')),
        );
        return;
      }
      if (!await Geolocator.isLocationServiceEnabled()) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Включите геолокацию')),
        );
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
        ),
      );
      final detect = await ref
          .read(geoRemoteDatasourceProvider)
          .detect(lat: pos.latitude, lng: pos.longitude);
      if (!mounted) return;
      final city = detect.city;
      if (city == null) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Город не определён')),
        );
        return;
      }
      await _pick(city);
    } on Object catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Не удалось определить город')),
      );
    } finally {
      if (mounted) setState(() => _detecting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watch so the checkmark moves to the new selection the instant
    // a confirm comes back (e.g. via GPS detect).
    ref.watch(selectedCityIdProvider);
    final selectedCityName = ref.read(prefsProvider).cityName;
    final citiesAsync = ref.watch(_citiesAllProvider);
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _CpTopBar(
              onBack: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.goNamed(AppRoutes.onboardingName);
                }
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs2,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: _CpSearchBar(
                controller: _searchController,
                onChanged: (v) =>
                    setState(() => _query = v.trim().toLowerCase()),
              ),
            ),
            Expanded(
              child: citiesAsync.when(
                loading: () => const _CpLoading(),
                error: (_, __) => _CpError(
                  onRetry: () => ref.invalidate(_citiesAllProvider),
                ),
                data: (cities) => _buildBody(cities, selectedCityName),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(List<City> cities, String? selectedCityName) {
    if (_query.isNotEmpty) {
      return _SearchResults(
        query: _query,
        cities: cities,
        selectedCityName: selectedCityName,
        onTap: _pick,
      );
    }
    final popular = _popular(cities);
    final alphabetical = [...cities]
      ..sort((a, b) => a.name.compareTo(b.name));
    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl2),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs2,
            AppSpacing.md,
            AppSpacing.xs2,
          ),
          child: _DetectCityButton(
            detecting: _detecting,
            onTap: _detectCity,
          ),
        ),
        if (popular.isNotEmpty) ...[
          const _SectHead(title: 'Популярные'),
          _PopularRow(
            cities: popular,
            selectedCityName: selectedCityName,
            onTap: _pick,
          ),
        ],
        _SectHead(
          title: 'Все города',
          count: '${alphabetical.length}',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Column(
            children: [
              for (final c in alphabetical)
                _CityRow(
                  city: c,
                  selected: selectedCityName == c.name,
                  onTap: () => _pick(c),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: _NotListedCard(),
        ),
      ],
    );
  }

  List<City> _popular(List<City> all) {
    const names = [
      'Москва',
      'Санкт-Петербург',
      'Казань',
      'Краснодар',
      'Ростов-на-Дону',
      'Новосибирск',
    ];
    final byName = {for (final c in all) c.name: c};
    final hits = [for (final n in names) if (byName[n] != null) byName[n]!];
    return hits.isEmpty ? all.take(6).toList() : hits;
  }
}

/// Compact "auto-detect" affordance — single tappable row, never
/// blocks the visible list. Replaces the bulky hero card from v1.
class _DetectCityButton extends StatelessWidget {
  const _DetectCityButton({required this.detecting, required this.onTap});

  final bool detecting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: detecting ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        decoration: BoxDecoration(
          color: AppColors.yellow,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          boxShadow: [
            BoxShadow(
              color: AppColors.yellow.withValues(alpha: 0.32),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            SizedBox(
              width: 36,
              height: 36,
              child: Center(
                child: detecting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.black,
                        ),
                      )
                    : const Icon(
                        Icons.my_location_rounded,
                        size: 22,
                        color: AppColors.black,
                      ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    detecting ? 'Определяем…' : 'Определить по GPS',
                    style: AppTypography.headingSM.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: AppColors.black,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'Найдём ближайший обслуживаемый город',
                    style: AppTypography.caption.copyWith(
                      fontSize: 11,
                      color: AppColors.black.withValues(alpha: 0.7),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.black.withValues(alpha: 0.6),
            ),
          ],
        ),
      ),
    );
  }
}

/// Search-results list. Substring match on city + region; prefix
/// matches rank above substring matches; capped at 60 rows.
class _SearchResults extends StatelessWidget {
  const _SearchResults({
    required this.query,
    required this.cities,
    required this.selectedCityName,
    required this.onTap,
  });

  final String query;
  final List<City> cities;
  final String? selectedCityName;
  final ValueChanged<City> onTap;

  @override
  Widget build(BuildContext context) {
    final hits = cities
        .where(
          (c) =>
              c.name.toLowerCase().contains(query) ||
              (c.region?.toLowerCase().contains(query) ?? false),
        )
        .toList()
      ..sort((a, b) {
        final aPrefix = a.name.toLowerCase().startsWith(query) ? 0 : 1;
        final bPrefix = b.name.toLowerCase().startsWith(query) ? 0 : 1;
        if (aPrefix != bPrefix) return aPrefix - bPrefix;
        return a.name.compareTo(b.name);
      });
    if (hits.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const DsMascot(emotion: DsMascotEmotion.neutral, size: 96),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Ничего не найдено',
              textAlign: TextAlign.center,
              style: AppTypography.headingSM.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Попробуйте другое название\nили определите по GPS',
              textAlign: TextAlign.center,
              style: AppTypography.caption.copyWith(
                fontSize: 12,
                color: AppColors.darkGrey,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs2,
        AppSpacing.md,
        AppSpacing.xl2,
      ),
      itemCount: hits.length.clamp(0, 60),
      itemBuilder: (_, i) {
        final c = hits[i];
        return _CityRow(
          city: c,
          selected: selectedCityName == c.name,
          onTap: () => onTap(c),
        );
      },
    );
  }
}

/// Single row in the city list. Selected city is rendered in brand
/// yellow with a check; everything else is a calm white card.
class _CityRow extends StatelessWidget {
  const _CityRow({
    required this.city,
    required this.selected,
    required this.onTap,
  });

  final City city;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs2 + 2),
      child: DsPressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm + 2,
            vertical: AppSpacing.sm + 1,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.yellow : AppColors.white,
            borderRadius: BorderRadius.circular(14),
            border:
                selected ? null : Border.all(color: AppColors.cloud, width: 1),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: AppColors.yellow.withValues(alpha: 0.3),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      city.name,
                      style: AppTypography.headingSM.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.black,
                      ),
                    ),
                    if (city.region != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        city.region!,
                        style: AppTypography.caption.copyWith(
                          fontSize: 11,
                          color: selected
                              ? AppColors.black.withValues(alpha: 0.6)
                              : AppColors.darkGrey,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.check_rounded
                    : Icons.chevron_right_rounded,
                size: selected ? 20 : 18,
                color: selected
                    ? AppColors.black
                    : AppColors.black.withValues(alpha: 0.4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CpTopBar extends StatelessWidget {
  const _CpTopBar({required this.onBack});
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg - 2,
        AppSpacing.sm,
        AppSpacing.lg - 2,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          DsPressable(
            onTap: onBack,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.cloud,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.chevron_left_rounded,
                size: 22,
                color: AppColors.black,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Ваш город',
                  style: AppTypography.headingMD.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.3,
                    color: AppColors.black,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Каталог адаптируется под вас',
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    color: AppColors.darkGrey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 38),
        ],
      ),
    );
  }
}

class _CpSearchBar extends StatefulWidget {
  const _CpSearchBar({required this.controller, required this.onChanged});
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  State<_CpSearchBar> createState() => _CpSearchBarState();
}

class _CpSearchBarState extends State<_CpSearchBar> {
  late final FocusNode _node;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _node = FocusNode()
      ..addListener(() {
        if (mounted) setState(() => _focused = _node.hasFocus);
      });
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        color: _focused ? AppColors.white : AppColors.cloud,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(
          color: _focused ? AppColors.black : Colors.transparent,
          width: 2,
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.search_rounded,
            size: 18,
            color: AppColors.darkGrey,
          ),
          const SizedBox(width: AppSpacing.xs + 2),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _node,
              onChanged: widget.onChanged,
              cursorColor: AppColors.black,
              style: AppTypography.bodyMD.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.black,
              ),
              decoration: InputDecoration(
                border: InputBorder.none,
                isCollapsed: true,
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 14),
                hintText: 'Введите город или регион…',
                hintStyle: AppTypography.bodyMD.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.lightGrey,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectHead extends StatelessWidget {
  const _SectHead({required this.title, this.count});
  final String title;
  final String? count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xs + 2,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: AppTypography.caption.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.darkGrey,
                letterSpacing: 0.8,
              ),
            ),
          ),
          if (count != null)
            Text(
              count!,
              style: AppTypography.caption.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.darkGrey,
              ),
            ),
        ],
      ),
    );
  }
}

class _PopularRow extends StatelessWidget {
  const _PopularRow({
    required this.cities,
    required this.selectedCityName,
    required this.onTap,
  });

  final List<City> cities;
  final String? selectedCityName;
  final ValueChanged<City> onTap;

  @override
  Widget build(BuildContext context) {
    if (cities.isEmpty) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: cities.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (_, i) {
          final c = cities[i];
          final isActive = c.name == selectedCityName;
          return DsPressable(
            onTap: () => onTap(c),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: isActive ? AppColors.black : AppColors.cloud,
                borderRadius: AppRadii.borderFull,
              ),
              alignment: Alignment.center,
              child: Text(
                c.name,
                style: AppTypography.headingSM.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: isActive ? AppColors.yellow : AppColors.black,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _NotListedCard extends StatelessWidget {
  const _NotListedCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: AppColors.cloud,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Row(
        children: [
          const DsMascot(emotion: DsMascotEmotion.neutral, size: 56),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Вашего города нет?',
                  style: AppTypography.headingSM.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.black,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Расскажем, когда запустимся.',
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    color: AppColors.darkGrey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: AppColors.black,
              borderRadius: AppRadii.borderFull,
            ),
            child: Text(
              'Сообщить',
              style: AppTypography.caption.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppColors.yellow,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CpLoading extends StatelessWidget {
  const _CpLoading();

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}

class _CpError extends StatelessWidget {
  const _CpError({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const DsMascot(emotion: DsMascotEmotion.angry, size: 110),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Не удалось загрузить список городов',
              textAlign: TextAlign.center,
              style: AppTypography.headingSM.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            DsPrimaryButton(
              label: 'Повторить',
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}
