import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:str_mobile/core/config/app_constants.dart';
import 'package:str_mobile/core/network/city_provider.dart';

/// Synchronous wrapper around [SharedPreferences] for a small set of
/// typed keys.
class Prefs {
  Prefs(this._prefs);

  final SharedPreferences _prefs;

  String? get cityId => _prefs.getString(AppConstants.prefsCityId);
  set cityId(String? value) {
    if (value == null) {
      _prefs.remove(AppConstants.prefsCityId);
    } else {
      _prefs.setString(AppConstants.prefsCityId, value);
    }
  }

  String? get cityName => _prefs.getString(AppConstants.prefsCityName);
  set cityName(String? value) {
    if (value == null) {
      _prefs.remove(AppConstants.prefsCityName);
    } else {
      _prefs.setString(AppConstants.prefsCityName, value);
    }
  }

  ThemeMode get themeMode {
    final raw = _prefs.getString(AppConstants.prefsThemeMode);
    if (raw == null) return ThemeMode.system;
    return ThemeMode.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => ThemeMode.system,
    );
  }

  set themeMode(ThemeMode mode) {
    _prefs.setString(AppConstants.prefsThemeMode, mode.name);
  }

  Locale get locale {
    final raw = _prefs.getString(AppConstants.prefsLocale) ?? 'ru';
    return Locale(raw);
  }

  set locale(Locale locale) {
    _prefs.setString(AppConstants.prefsLocale, locale.languageCode);
  }

  bool get firstRunDone =>
      _prefs.getBool(AppConstants.prefsFirstRunDone) ?? false;
  set firstRunDone(bool value) {
    _prefs.setBool(AppConstants.prefsFirstRunDone, value);
  }

  String? get lastCatalogFilter =>
      _prefs.getString(AppConstants.prefsLastCatalogFilter);
  set lastCatalogFilter(String? value) {
    if (value == null) {
      _prefs.remove(AppConstants.prefsLastCatalogFilter);
    } else {
      _prefs.setString(AppConstants.prefsLastCatalogFilter, value);
    }
  }

  /// Cached role of the signed-in user. Written on successful sign-in,
  /// cleared on logout. Router redirect reads it synchronously (token
  /// decode is async).
  String? get userRole => _prefs.getString(AppConstants.prefsUserRole);
  set userRole(String? value) {
    if (value == null) {
      _prefs.remove(AppConstants.prefsUserRole);
    } else {
      _prefs.setString(AppConstants.prefsUserRole, value);
    }
  }

  /// Cached master verification status (pending_docs / docs_verified /
  /// active / rejected / suspended). Written on sign-in for role=master.
  String? get masterVerification =>
      _prefs.getString(AppConstants.prefsMasterVerification);
  set masterVerification(String? value) {
    if (value == null) {
      _prefs.remove(AppConstants.prefsMasterVerification);
    } else {
      _prefs.setString(AppConstants.prefsMasterVerification, value);
    }
  }

  /// Timestamp (millisSinceEpoch) of the last successful callback/lead
  /// submission. Drives the 5-minute client-side cooldown so users don't
  /// spam the same form.
  DateTime? get lastCallbackAt {
    final v = _prefs.getInt(AppConstants.prefsLastCallbackAt);
    return v == null ? null : DateTime.fromMillisecondsSinceEpoch(v);
  }

  set lastCallbackAt(DateTime? value) {
    if (value == null) {
      _prefs.remove(AppConstants.prefsLastCallbackAt);
    } else {
      _prefs.setInt(
        AppConstants.prefsLastCallbackAt,
        value.millisecondsSinceEpoch,
      );
    }
  }

  /// Local-only toggle for push notifications. Default = on. Backend has
  /// no per-channel API yet, so disabling this just unregisters the FCM
  /// device token; re-enabling re-registers on next launch.
  bool get pushEnabled =>
      _prefs.getBool(AppConstants.prefsPushEnabled) ?? true;
  set pushEnabled(bool value) {
    _prefs.setBool(AppConstants.prefsPushEnabled, value);
  }

  /// Local-only toggle for email digest. Cosmetic for now — backend
  /// honors a single global preference per user, configured by support.
  bool get emailDigestEnabled =>
      _prefs.getBool(AppConstants.prefsEmailDigestEnabled) ?? true;
  set emailDigestEnabled(bool value) {
    _prefs.setBool(AppConstants.prefsEmailDigestEnabled, value);
  }

  /// Last navigated route. Persisted by the router on every navigation so
  /// that a cold start can resume on the same screen instead of dropping
  /// the user back to the role landing page.
  String? get lastRoute => _prefs.getString(AppConstants.prefsLastRoute);
  set lastRoute(String? value) {
    if (value == null) {
      _prefs.remove(AppConstants.prefsLastRoute);
    } else {
      _prefs.setString(AppConstants.prefsLastRoute, value);
    }
  }
}

/// [CurrentCityProvider] backed by [Prefs].
class PrefsCityProvider implements CurrentCityProvider {
  PrefsCityProvider(this._prefs);
  final Prefs _prefs;

  @override
  String? get cityId => _prefs.cityId;
}

/// Overridden in bootstrap with the real [SharedPreferences] instance.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in bootstrap()',
  ),
);

final prefsProvider = Provider<Prefs>(
  (ref) => Prefs(ref.watch(sharedPreferencesProvider)),
);

final prefsCityProviderProvider = Provider<CurrentCityProvider>(
  (ref) => PrefsCityProvider(ref.watch(prefsProvider)),
);

/// Reactive wrapper around [Prefs.cityId]. Features that need to invalidate
/// caches on city change should watch / listen to this provider.
/// Writers (e.g. GeoRepository) must go through
/// [SelectedCityNotifier.set] so both prefs and state stay in sync.
class SelectedCityNotifier extends StateNotifier<String?> {
  SelectedCityNotifier(this._prefs) : super(_prefs.cityId);

  final Prefs _prefs;

  /// Persist the new city id and notify listeners. Pass `null` to clear.
  void set(String? id) {
    _prefs.cityId = id;
    if (state != id) state = id;
  }
}

final selectedCityIdProvider =
    StateNotifierProvider<SelectedCityNotifier, String?>(
  (ref) => SelectedCityNotifier(ref.watch(prefsProvider)),
);

/// Mutable theme-mode state. Reads initial value from [Prefs], writes back
/// on change.
class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier(this._prefs) : super(_prefs.themeMode);

  final Prefs _prefs;

  void set(ThemeMode mode) {
    state = mode;
    _prefs.themeMode = mode;
  }
}

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>(
  (ref) => ThemeModeNotifier(ref.watch(prefsProvider)),
);

class LocaleNotifier extends StateNotifier<Locale> {
  LocaleNotifier(this._prefs) : super(_prefs.locale);

  final Prefs _prefs;

  void set(Locale locale) {
    state = locale;
    _prefs.locale = locale;
  }
}

final localeProvider = StateNotifierProvider<LocaleNotifier, Locale>(
  (ref) => LocaleNotifier(ref.watch(prefsProvider)),
);
