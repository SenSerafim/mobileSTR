import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart' hide State;
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';

import 'package:str_mobile/core/config/app_constants.dart';
import 'package:str_mobile/core/config/app_endpoints.dart';
import 'package:str_mobile/core/error/failure.dart';
import 'package:str_mobile/core/error/failure_mapper.dart';
import 'package:str_mobile/core/network/auth_cookie_extractor.dart';
import 'package:str_mobile/core/network/cache_store.dart';
import 'package:str_mobile/core/network/dio_client.dart';
import 'package:str_mobile/core/network/token_store.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/router/auth_state_provider.dart';
import 'package:str_mobile/core/storage/hive_boxes.dart';
import 'package:str_mobile/core/storage/prefs.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/validation/validators.dart';
import 'package:str_mobile/features/cart/cart_feature.dart';
import 'package:str_mobile/features/geo/geo_feature.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';
import 'package:str_mobile/shared/widgets/phone_field.dart';

// Re-export validators so `import 'auth_feature.dart'` keeps exposing
// validatePhone/validateEmail/... for call-sites in other features.
export 'package:str_mobile/core/validation/validators.dart';

// ═══════════════════════════════════════════════════════════════════
// DOMAIN ENTITIES
// ═══════════════════════════════════════════════════════════════════

@immutable
class AuthUser {
  const AuthUser({
    required this.id,
    required this.phone,
    required this.role,
    required this.phoneVerified,
    required this.mustChangePassword,
    this.name,
    this.email,
    this.cityId,
    this.avatarUrl,
    this.masterVerificationStatus,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final mp = json['masterProfile'];
    final verification = mp is Map<String, dynamic>
        ? (mp['verificationStatus'] ?? mp['verification_status']) as String?
        : null;
    return AuthUser(
      id: json['id'] as String,
      phone: json['phone'] as String,
      role: (json['role'] as String?) ?? 'client',
      phoneVerified: ((json['phoneVerified'] ?? json['phone_verified']) as bool?) ?? false,
      mustChangePassword: ((json['mustChangePassword'] ?? json['must_change_password']) as bool?) ?? false,
      name: json['name'] as String?,
      email: json['email'] as String?,
      cityId: (json['cityId'] ?? json['city_id']) as String?,
      avatarUrl: (json['avatarUrl'] ?? json['avatar_url']) as String?,
      masterVerificationStatus: verification,
    );
  }

  final String id;
  final String phone;
  final String role;
  final bool phoneVerified;
  final bool mustChangePassword;
  final String? name;
  final String? email;
  final String? cityId;
  final String? avatarUrl;
  /// Raw wire value: `pending_docs` / `docs_verified` / `active` /
  /// `rejected` / `suspended`. Present only when `role == 'master'`.
  final String? masterVerificationStatus;
}

@immutable
class AuthTokens {
  const AuthTokens({required this.access, required this.refresh});
  final String access;
  final String refresh;
}

@immutable
class AuthResponse {
  const AuthResponse({required this.tokens, required this.user, this.isNew});

  /// Parses the auth payload from a Dio [Response].
  ///
  /// Backend etap-4 (commit 4a3e89f, `libs/common/src/auth/auth-cookies.ts`)
  /// strips `accessToken`/`refreshToken` out of the JSON body and emits
  /// them as Set-Cookie only. We still want to keep the Bearer-header
  /// session — gateway accepts both — so we read tokens from whichever
  /// place they show up in. This is the source-of-truth resolver for
  /// every auth endpoint (`verify-code`, `login`, `register-with-tokens`
  /// if it ever ships, `change-password`).
  factory AuthResponse.fromResponse(Response<dynamic> response) {
    final body = response.data is Map<String, dynamic>
        ? response.data as Map<String, dynamic>
        : <String, dynamic>{};
    final pair = resolveTokensOrThrow(response, body: body);
    final userJson = body['user'];
    if (userJson is! Map<String, dynamic>) {
      throw const FormatException('auth_response_missing_user');
    }
    return AuthResponse(
      tokens: AuthTokens(access: pair.access, refresh: pair.refresh),
      user: AuthUser.fromJson(userJson),
      isNew: body['isNew'] as bool?,
    );
  }

  final AuthTokens tokens;
  final AuthUser user;
  final bool? isNew;
}

// ═══════════════════════════════════════════════════════════════════
// JWT helpers
// ═══════════════════════════════════════════════════════════════════

/// Decodes a JWT payload without signature verification.
/// Transport-level trust only — never rely on client-side validation.
Map<String, dynamic>? decodeJwtPayload(String token) {
  try {
    final parts = token.split('.');
    if (parts.length != 3) return null;
    final normalized = base64.normalize(parts[1]);
    final decoded = utf8.decode(base64Url.decode(normalized));
    final json = jsonDecode(decoded);
    if (json is Map<String, dynamic>) return json;
    return null;
  } on Object catch (_) {
    return null;
  }
}

// ═══════════════════════════════════════════════════════════════════
// DATA LAYER
// ═══════════════════════════════════════════════════════════════════

class AuthRemoteDatasource {
  AuthRemoteDatasource(this._dio);

  final Dio _dio;

  Future<void> sendCode(String phone) async {
    await _dio.post<dynamic>(AuthEndpoints.sendCode, data: {'phone': phone});
  }

  Future<AuthResponse> verifyCode(String phone, String code) async {
    final res = await _dio.post<dynamic>(
      AuthEndpoints.verifyCode,
      data: {'phone': phone, 'code': code},
    );
    return AuthResponse.fromResponse(res);
  }

  Future<AuthResponse> login(String phone, String password) async {
    final res = await _dio.post<dynamic>(
      AuthEndpoints.login,
      data: {'phone': phone, 'password': password},
    );
    return AuthResponse.fromResponse(res);
  }

  /// Fetches the full `/users/me` response and re-parses it as [AuthUser].
  /// Used right after login/verify when the minimal `user` payload from
  /// `/auth/verify-code` does not include `masterProfile.verificationStatus`.
  Future<AuthUser> fetchMe() async {
    final res = await _dio.get<dynamic>(UserEndpoints.me);
    final body = res.data as Map<String, dynamic>;
    final data = body['data'] as Map<String, dynamic>? ?? body;
    return AuthUser.fromJson(data);
  }

  Future<void> register({
    required String phone,
    required String password,
    required String confirmPassword,
    required String name,
    required String email,
    required String cityId,
    required bool agreementAccepted,
  }) async {
    await _dio.post<dynamic>(
      AuthEndpoints.register,
      data: {
        'phone': phone,
        'password': password,
        'confirmPassword': confirmPassword,
        'name': name,
        'email': email,
        'cityId': cityId,
        'agreementAccepted': agreementAccepted,
      },
    );
  }

  Future<void> forgotPassword(String phone) async {
    await _dio.post<dynamic>(
      AuthEndpoints.forgotPassword,
      data: {'phone': phone},
    );
  }

  Future<void> resetPassword({
    required String phone,
    required String code,
    required String newPassword,
    required String confirmNewPassword,
  }) async {
    await _dio.post<dynamic>(
      AuthEndpoints.resetPassword,
      data: {
        'phone': phone,
        'code': code,
        'newPassword': newPassword,
        'confirmNewPassword': confirmNewPassword,
      },
    );
  }

  /// Returns the rotated token pair — the backend revokes all old refresh
  /// tokens on change-password (password-auth.service.ts:238-257) and issues a
  /// fresh pair, so the caller MUST persist these or the next /auth/refresh
  /// call will 401.
  ///
  /// Tokens come either as JSON (legacy) or as `Set-Cookie` (etap-4) — the
  /// resolver in `auth_cookie_extractor.dart` handles both.
  Future<AuthTokens> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmNewPassword,
  }) async {
    final res = await _dio.post<dynamic>(
      AuthEndpoints.changePassword,
      data: {
        'oldPassword': oldPassword,
        'newPassword': newPassword,
        'confirmNewPassword': confirmNewPassword,
      },
    );
    final pair = resolveTokensOrThrow(res);
    return AuthTokens(access: pair.access, refresh: pair.refresh);
  }

  Future<void> logout(String refreshToken) async {
    await _dio.post<dynamic>(
      AuthEndpoints.logout,
      data: {'refreshToken': refreshToken},
    );
  }
}

final authRemoteDatasourceProvider = Provider<AuthRemoteDatasource>(
  (ref) => AuthRemoteDatasource(ref.watch(dioProvider)),
);

// ═══════════════════════════════════════════════════════════════════
// REPOSITORY
// ═══════════════════════════════════════════════════════════════════

class AuthRepository {
  AuthRepository({
    required AuthRemoteDatasource remote,
    required TokenStore tokenStore,
  })  : _remote = remote,
        _tokenStore = tokenStore;

  final AuthRemoteDatasource _remote;
  final TokenStore _tokenStore;

  Future<Either<Failure, Unit>> sendCode(String phone) =>
      _call(() async {
        await _remote.sendCode(phone);
        return unit;
      });

  Future<Either<Failure, AuthResponse>> verifyCode(
    String phone,
    String code,
  ) =>
      _call(() => _remote.verifyCode(phone, code));

  Future<Either<Failure, AuthResponse>> login(
    String phone,
    String password,
  ) =>
      _call(() => _remote.login(phone, password));

  Future<Either<Failure, AuthUser>> fetchMe() =>
      _call(() => _remote.fetchMe());

  Future<Either<Failure, Unit>> register({
    required String phone,
    required String password,
    required String confirmPassword,
    required String name,
    required String email,
    required String cityId,
    required bool agreementAccepted,
  }) =>
      _call(() async {
        await _remote.register(
          phone: phone,
          password: password,
          confirmPassword: confirmPassword,
          name: name,
          email: email,
          cityId: cityId,
          agreementAccepted: agreementAccepted,
        );
        return unit;
      });

  Future<Either<Failure, Unit>> forgotPassword(String phone) =>
      _call(() async {
        await _remote.forgotPassword(phone);
        return unit;
      });

  Future<Either<Failure, Unit>> resetPassword({
    required String phone,
    required String code,
    required String newPassword,
    required String confirmNewPassword,
  }) =>
      _call(() async {
        await _remote.resetPassword(
          phone: phone,
          code: code,
          newPassword: newPassword,
          confirmNewPassword: confirmNewPassword,
        );
        return unit;
      });

  Future<Either<Failure, Unit>> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmNewPassword,
  }) =>
      _call(() async {
        final tokens = await _remote.changePassword(
          oldPassword: oldPassword,
          newPassword: newPassword,
          confirmNewPassword: confirmNewPassword,
        );
        // Backend rotates tokens on password change — persist so subsequent
        // refreshes don't fail.
        await _tokenStore.writeTokens(
          access: tokens.access,
          refresh: tokens.refresh,
        );
        return unit;
      });

  Future<void> persistTokens(AuthTokens tokens) =>
      _tokenStore.writeTokens(access: tokens.access, refresh: tokens.refresh);

  Future<Either<Failure, Unit>> logout() => _call(() async {
        final refresh = await _tokenStore.readRefresh();
        if (refresh != null && refresh.isNotEmpty) {
          try {
            await _remote.logout(refresh);
          } on Object catch (_) {
            // Best effort — ignore remote errors on logout.
          }
        }
        await _tokenStore.clear();
        return unit;
      });

  Future<Either<Failure, T>> _call<T>(Future<T> Function() fn) async {
    try {
      return Right(await fn());
    } on Object catch (e) {
      return Left(mapException(e));
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    remote: ref.watch(authRemoteDatasourceProvider),
    tokenStore: ref.watch(tokenStoreProvider),
  ),
);

// ═══════════════════════════════════════════════════════════════════
// CONTROLLER
// ═══════════════════════════════════════════════════════════════════

/// Where the UI should redirect after a successful sign-in. Decided by
/// inspecting the JWT payload claims + user object returned by the backend.
enum PostLoginDestination {
  /// Everything is OK — navigate to the client home shell.
  home,

  /// `must_change_password = true` — force-change password before anything
  /// else works.
  mustChangePassword,

  /// `phone_verified = false` — ask to verify phone via SMS.
  needsPhoneVerification,

  /// Role=master AND verificationStatus=active — master cabinet.
  masterCabinet,

  /// Role=master AND verificationStatus in (pending_docs/docs_verified/
  /// rejected/suspended) — master must see verification screen.
  masterPending,

  /// JWT role is admin / operator / franchisee / store — mobile app does
  /// not support those cabinets yet.
  notAClient,
}

@immutable
class AuthActionState {
  const AuthActionState({
    this.loading = false,
    this.error,
    this.info,
    this.fieldErrors = const {},
  });

  final bool loading;
  final String? error;
  final String? info;

  /// Per-field validation errors from a backend 422 (e.g. `phone`,
  /// `password`, `email`). Empty map when the last action did not produce
  /// field-specific errors.
  final Map<String, List<String>> fieldErrors;

  AuthActionState copyWith({
    bool? loading,
    String? error,
    String? info,
    Map<String, List<String>>? fieldErrors,
    bool clearError = false,
    bool clearInfo = false,
    bool clearFieldErrors = false,
  }) {
    return AuthActionState(
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      info: clearInfo ? null : (info ?? this.info),
      fieldErrors: clearFieldErrors
          ? const <String, List<String>>{}
          : (fieldErrors ?? this.fieldErrors),
    );
  }
}

/// Pure function so UI layers can reuse the rule without pulling in the
/// whole controller. Accepts the raw JWT access token and the typed user
/// object returned by the backend.
PostLoginDestination resolvePostLoginDestination({
  required String accessToken,
  required AuthUser user,
}) {
  final payload = decodeJwtPayload(accessToken);
  final role = (payload?['role'] as String?) ?? user.role;
  final mustChange = (payload?['must_change_password'] as bool?) ??
      user.mustChangePassword;
  if (mustChange) return PostLoginDestination.mustChangePassword;
  final phoneVerified =
      (payload?['phone_verified'] as bool?) ?? user.phoneVerified;
  if (!phoneVerified) return PostLoginDestination.needsPhoneVerification;

  if (role == 'master') {
    final status = (payload?['verification_status'] as String?) ??
        user.masterVerificationStatus;
    if (status == 'active') return PostLoginDestination.masterCabinet;
    return PostLoginDestination.masterPending;
  }

  const clientRoles = {'client', 'user'};
  if (clientRoles.contains(role)) return PostLoginDestination.home;
  return PostLoginDestination.notAClient;
}

class AuthController extends StateNotifier<AuthActionState> {
  AuthController(this._ref) : super(const AuthActionState());

  final Ref _ref;

  AuthRepository get _repo => _ref.read(authRepositoryProvider);
  MinimalAuthStateNotifier get _authState =>
      _ref.read(minimalAuthStateProvider.notifier);

  /// Caches role + master verification in Prefs so the router redirect
  /// can read them synchronously. Also hydrates `selectedCityIdProvider`
  /// from the JWT's `city_id` claim — without this, a fresh install /
  /// re-login on a new device would force the user to re-pick a city
  /// even though their account already has one bound on the server.
  void _cacheIdentity(String accessToken, AuthUser user) {
    final payload = decodeJwtPayload(accessToken);
    final role = (payload?['role'] as String?) ?? user.role;
    final prefs = _ref.read(prefsProvider)
      ..userRole = role;
    if (role == 'master') {
      prefs.masterVerification = (payload?['verification_status'] as String?) ??
          user.masterVerificationStatus;
    } else {
      prefs.masterVerification = null;
    }

    // Hydrate cityId from the most authoritative source. Order:
    //   1. JWT `city_id` claim (issued by auth-service, mirrors users.city_id)
    //   2. Auth response's `user.cityId` (legacy field)
    //   3. Existing prefs value (preserve if neither carried a city)
    final jwtCityId = payload?['city_id'] as String?;
    final fallbackCityId = user.cityId ?? '';
    final cityId = (jwtCityId != null && jwtCityId.isNotEmpty)
        ? jwtCityId
        : (fallbackCityId.isNotEmpty ? fallbackCityId : null);
    if (cityId != null && cityId != prefs.cityId) {
      _ref.read(selectedCityIdProvider.notifier).set(cityId);
      // Best-effort fetch of city name for the top bar — it's the only
      // human-readable field the JWT/user response omits. Failure is
      // non-fatal: the home page falls back to "Выбрать город".
      unawaited(_hydrateCityName(cityId));
    }
  }

  Future<void> _hydrateCityName(String cityId) async {
    try {
      final ds = _ref.read(geoRemoteDatasourceProvider);
      final city = await ds.cityById(cityId);
      if (city != null) {
        _ref.read(prefsProvider).cityName = city.name;
      }
    } on Object {
      // ignore — name is cosmetic; the city header still works without it.
    }
  }

  void _clearCachedIdentity() {
    _ref.read(prefsProvider)
      ..userRole = null
      ..masterVerification = null
      // Drop the saved deep-link too — otherwise the next sign-in
      // (possibly a different account) would land on the previous user's
      // last screen, which can leak access intent across sessions.
      ..lastRoute = null;
  }

  /// Wipes user-scoped local state so the next sign-in (potentially a
  /// different account on the same device) starts from a clean slate.
  /// Branding cache stays — it's per-tenant, not per-user.
  Future<void> _clearUserScopedStorage() async {
    // Cart is hydrated into a StateNotifier; reset both the box and the
    // in-memory state so the badge updates immediately.
    try {
      await _ref.read(cartControllerProvider.notifier).clear();
    } on Object {
      // ignore
    }
    // Catalog/notifications response cache. Public-ish but might encode
    // user-specific city/role fan-out — defense-in-depth.
    try {
      await _ref.read(cacheStoreProvider).clear();
    } on Object {
      // ignore
    }
    try {
      await _ref.read(notificationsCacheBoxProvider).clear();
    } on Object {
      // ignore
    }
  }

  String _failureMessage(Failure f) {
    if (f is NetworkFailure) return 'Нет подключения к интернету';
    if (f is TimeoutFailure) return 'Превышено время ожидания';
    if (f is UnauthorizedFailure) return 'Неверные данные';
    if (f is ForbiddenFailure) return 'Доступ запрещён';
    if (f is NotFoundFailure) return 'Не найдено';
    if (f is ValidationFailure) {
      // Surface the first backend-provided validation hint instead of a
      // generic "check the form" — matches web client behaviour.
      for (final messages in f.errors.values) {
        if (messages.isNotEmpty) return messages.first;
      }
      return 'Проверьте поля формы';
    }
    if (f is ServerFailure) {
      switch (f.code) {
        case 'invalid_credentials':
          return 'Неверный логин или пароль';
        case 'phone_not_verified':
          return 'Телефон не подтверждён';
        case 'phone_already_registered':
          return 'Этот номер уже зарегистрирован';
        case 'email_already_registered':
          return 'Этот email уже используется';
        case 'agreement_required':
          return 'Необходимо принять условия оферты';
        case 'too_many_requests':
          return 'Слишком много попыток, попробуйте позже';
        default:
          return f.message;
      }
    }
    return 'Что-то пошло не так';
  }

  void clearMessages() {
    state = state.copyWith(
      clearError: true,
      clearInfo: true,
      clearFieldErrors: true,
    );
  }

  /// Wraps a [Failure] into a state update. Validation failures get routed
  /// to `fieldErrors` for inline per-field display; everything else lands
  /// on the top-level `error` banner.
  AuthActionState _stateFromFailure(Failure f) {
    if (f is ValidationFailure && f.errors.isNotEmpty) {
      return state.copyWith(
        loading: false,
        fieldErrors: f.errors,
        clearError: true,
      );
    }
    return state.copyWith(
      loading: false,
      error: _failureMessage(f),
      clearFieldErrors: true,
    );
  }

  Future<bool> sendCode(String phone) async {
    state = state.copyWith(loading: true, clearError: true, clearInfo: true);
    final result = await _repo.sendCode(phone);
    if (!mounted) return false;
    return result.fold(
      (f) {
        state = state.copyWith(loading: false, error: _failureMessage(f));
        return false;
      },
      (_) {
        state = state.copyWith(loading: false, info: 'Код отправлен');
        return true;
      },
    );
  }

  /// Shared success handler for `verifyCode`/`login`. Persists tokens,
  /// and — crucially for masters — re-fetches `/users/me` because the
  /// `/auth/verify-code` response doesn't always carry
  /// `masterProfile.verificationStatus`.
  Future<PostLoginDestination> _completeSignIn(AuthResponse resp) async {
    await _repo.persistTokens(resp.tokens);

    var effectiveUser = resp.user;
    final payload = decodeJwtPayload(resp.tokens.access);
    final role = (payload?['role'] as String?) ?? resp.user.role;
    var fetchMeFailed = false;
    if (role == 'master' &&
        resp.user.masterVerificationStatus == null &&
        payload?['verification_status'] == null) {
      final me = await _repo.fetchMe();
      me.match(
        (_) => fetchMeFailed = true,
        (u) => effectiveUser = u,
      );
    }

    // Prefs must be written BEFORE flipping auth state — the router's
    // global redirect fires synchronously on `markAuthenticated` and
    // reads `prefs.userRole` to decide the landing surface.
    _cacheIdentity(resp.tokens.access, effectiveUser);
    _authState.markAuthenticated();
    state = state.copyWith(loading: false);

    // fetchMe failed AND the JWT doesn't tell us status either — we have no
    // way of knowing whether the master is active. Default to the
    // verification screen (conservative: keeps pending/rejected masters out
    // of the cabinet) instead of falling through to the client home.
    if (role == 'master' &&
        fetchMeFailed &&
        effectiveUser.masterVerificationStatus == null &&
        payload?['verification_status'] == null) {
      return PostLoginDestination.masterPending;
    }

    return resolvePostLoginDestination(
      accessToken: resp.tokens.access,
      user: effectiveUser,
    );
  }

  /// Returns the destination the UI should navigate to on success, or
  /// `null` on failure (error is already written to `state.error`).
  Future<PostLoginDestination?> verifyCode(String phone, String code) async {
    state = state.copyWith(loading: true, clearError: true, clearInfo: true);
    final result = await _repo.verifyCode(phone, code);
    if (!mounted) return null;
    return result.fold<Future<PostLoginDestination?>>(
      (f) async {
        state = state.copyWith(loading: false, error: _failureMessage(f));
        return null;
      },
      (resp) => _completeSignIn(resp),
    );
  }

  /// See [verifyCode].
  Future<PostLoginDestination?> login(String phone, String password) async {
    state = state.copyWith(
      loading: true,
      clearError: true,
      clearInfo: true,
      clearFieldErrors: true,
    );
    final result = await _repo.login(phone, password);
    if (!mounted) return null;
    return result.fold<Future<PostLoginDestination?>>(
      (f) async {
        state = _stateFromFailure(f);
        return null;
      },
      (resp) => _completeSignIn(resp),
    );
  }

  Future<bool> register({
    required String phone,
    required String password,
    required String confirmPassword,
    required String name,
    required String email,
    required String cityId,
    required bool agreementAccepted,
  }) async {
    state = state.copyWith(
      loading: true,
      clearError: true,
      clearInfo: true,
      clearFieldErrors: true,
    );
    final result = await _repo.register(
      phone: phone,
      password: password,
      confirmPassword: confirmPassword,
      name: name,
      email: email,
      cityId: cityId,
      agreementAccepted: agreementAccepted,
    );
    if (!mounted) return false;
    final failure = result.fold<Failure?>((f) => f, (_) => null);
    if (failure != null) {
      state = _stateFromFailure(failure);
      return false;
    }
    // Backend's /auth/register auto-dispatches the SMS code (see
    // password-auth.service.ts). Calling /auth/send-code here would hit the
    // 60-second rate limit and surface a confusing error to the user.
    state = state.copyWith(loading: false, info: 'Код отправлен');
    return true;
  }

  Future<bool> forgotPassword(String phone) async {
    state = state.copyWith(loading: true, clearError: true, clearInfo: true);
    final result = await _repo.forgotPassword(phone);
    if (!mounted) return false;
    return result.fold(
      (f) {
        state = state.copyWith(loading: false, error: _failureMessage(f));
        return false;
      },
      (_) {
        state = state.copyWith(loading: false, info: 'Проверьте SMS');
        return true;
      },
    );
  }

  Future<bool> resetPassword({
    required String phone,
    required String code,
    required String newPassword,
    required String confirmNewPassword,
  }) async {
    state = state.copyWith(loading: true, clearError: true, clearInfo: true);
    final result = await _repo.resetPassword(
      phone: phone,
      code: code,
      newPassword: newPassword,
      confirmNewPassword: confirmNewPassword,
    );
    if (!mounted) return false;
    return result.fold(
      (f) {
        state = state.copyWith(loading: false, error: _failureMessage(f));
        return false;
      },
      (_) {
        state = state.copyWith(loading: false, info: 'Пароль обновлён');
        return true;
      },
    );
  }

  Future<bool> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmNewPassword,
  }) async {
    state = state.copyWith(loading: true, clearError: true, clearInfo: true);
    final result = await _repo.changePassword(
      oldPassword: oldPassword,
      newPassword: newPassword,
      confirmNewPassword: confirmNewPassword,
    );
    if (!mounted) return false;
    return result.fold(
      (f) {
        state = state.copyWith(loading: false, error: _failureMessage(f));
        return false;
      },
      (_) {
        state = state.copyWith(loading: false, info: 'Пароль изменён');
        return true;
      },
    );
  }

  Future<void> logout() async {
    await _repo.logout();
    _clearCachedIdentity();
    await _clearUserScopedStorage();
    await _authState.markUnauthenticated();
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthActionState>(
  AuthController.new,
);

// Validators moved to lib/core/validation/validators.dart and re-exported
// at the top of this file so existing call-sites keep working.

// ═══════════════════════════════════════════════════════════════════
// SHARED WIDGETS
// ═══════════════════════════════════════════════════════════════════

/// Navigates after a successful sign-in according to the JWT-derived
/// [PostLoginDestination]. Kept in one place to avoid drift between pages.
void navigateAfterAuth(BuildContext context, PostLoginDestination dest) {
  switch (dest) {
    case PostLoginDestination.home:
      context.goNamed(AppRoutes.homeName);
    case PostLoginDestination.mustChangePassword:
      context.goNamed(AppRoutes.changePasswordName);
    case PostLoginDestination.needsPhoneVerification:
      context.goNamed(AppRoutes.authSmsPhoneName);
    case PostLoginDestination.masterCabinet:
      context.goNamed(AppRoutes.masterDashboardName);
    case PostLoginDestination.masterPending:
      context.goNamed(AppRoutes.masterVerificationName);
    case PostLoginDestination.notAClient:
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Этот аккаунт предназначен для web-кабинета. '
            'Войдите через сайт.',
          ),
        ),
      );
      context.goNamed(AppRoutes.homeName);
  }
}

/// Small round icon-button used for back navigation in the v2 auth top bar.
class _AuthTopBackButton extends StatelessWidget {
  const _AuthTopBackButton({this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap ??
          () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.goNamed(AppRoutes.authLoginName);
            }
          },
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
    );
  }
}

/// Yellow squircle with the «ДС» wordmark, glowing — reused on
/// login/register/reset. Rendered as live text in the brand font (GT Walsheim
/// Black) rather than a vector glyph: the brandbook SVG's filled "Д" path
/// reads as a solid black block at small sizes. Live text stays crisp at any
/// resolution and tracks the brand font swap automatically.
class _AuthLogoBadge extends StatelessWidget {
  const _AuthLogoBadge();

  static const double _size = 80;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _size,
      height: _size,
      decoration: BoxDecoration(
        color: AppColors.yellow,
        borderRadius: BorderRadius.circular(_size * 0.28),
        boxShadow: [
          BoxShadow(
            color: AppColors.yellow.withValues(alpha: 0.35),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        'ДС',
        textAlign: TextAlign.center,
        style: AppTypography.displayLG.copyWith(
          fontSize: _size * 0.44,
          fontWeight: FontWeight.w900,
          color: AppColors.black,
          letterSpacing: -1.2,
          height: 1,
        ),
      ),
    );
  }
}

/// Centred hero for register / forgot / reset with a mascot above text.
class _AuthMascotHead extends StatelessWidget {
  const _AuthMascotHead({
    required this.title,
    this.subtitle,
    this.emotion = DsMascotEmotion.neutral,
  });
  final String title;
  final String? subtitle;
  final DsMascotEmotion emotion;

  static const double _mascotSize = 110;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        DsMascot(emotion: emotion, size: _mascotSize),
        const SizedBox(height: AppSpacing.md),
        Text(
          title,
          textAlign: TextAlign.center,
          style: AppTypography.headingXL.copyWith(
            fontSize: 26,
            fontWeight: FontWeight.w900,
            height: 1.08,
            letterSpacing: -0.5,
            color: AppColors.black,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            subtitle!,
            textAlign: TextAlign.center,
            style: AppTypography.bodySM.copyWith(
              color: AppColors.darkGrey,
              fontWeight: FontWeight.w600,
              height: 1.45,
            ),
          ),
        ],
      ],
    );
  }
}

class _AuthErrorBanner extends StatelessWidget {
  const _AuthErrorBanner({required this.error});
  final String error;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: AppColors.dangerBg,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(
          color: AppColors.danger.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: AppColors.danger,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              error,
              style: AppTypography.bodySM.copyWith(
                color: AppColors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Clean underline input — label floats above, a single 1.5px bottom-border
/// reacts to focus/error, no nested "plate" containers. Supports inline
/// prefix, trailing icon, and optional [errorText].
class _AuthPlateField extends StatefulWidget {
  const _AuthPlateField({
    required this.controller,
    required this.label,
    this.hint,
    this.prefix,
    this.keyboardType,
    this.obscureText = false,
    this.inputFormatters,
    this.onChanged,
    this.autofocus = false,
    this.trailing,
    this.errorText,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? prefix;
  final TextInputType? keyboardType;
  final bool obscureText;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final Widget? trailing;
  final String? errorText;

  @override
  State<_AuthPlateField> createState() => _AuthPlateFieldState();
}

class _AuthPlateFieldState extends State<_AuthPlateField> {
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
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;
    final borderColor = hasError
        ? AppColors.danger
        : (_focused ? AppColors.black : AppColors.cloud);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            widget.label,
            style: AppTypography.caption.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.darkGrey,
              letterSpacing: 0.2,
            ),
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: borderColor, width: 1.5),
            ),
          ),
          child: Row(
            children: [
              if (widget.prefix != null) ...[
                Text(
                  widget.prefix!,
                  style: AppTypography.bodyMD.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs + 2),
              ],
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  focusNode: _node,
                  autofocus: widget.autofocus,
                  keyboardType: widget.keyboardType,
                  obscureText: widget.obscureText,
                  inputFormatters: widget.inputFormatters,
                  onChanged: widget.onChanged,
                  cursorColor: AppColors.black,
                  style: AppTypography.bodyMD.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    isCollapsed: true,
                    contentPadding:
                        const EdgeInsets.symmetric(vertical: 14),
                    hintText: widget.hint,
                    hintStyle: AppTypography.bodyMD.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                      color: AppColors.lightGrey,
                    ),
                  ),
                ),
              ),
              if (widget.trailing != null) widget.trailing!,
            ],
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              widget.errorText!,
              style: AppTypography.caption.copyWith(
                fontSize: 12,
                color: AppColors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

/// v2 masked phone field with +7 prefix — replaces [PhoneField] visuals on
/// auth screens without touching the underlying normalization logic.
class _AuthPhoneField extends StatelessWidget {
  _AuthPhoneField({
    required this.controller,
    this.autofocus = false,
    this.errorText,
    this.onChanged,
  });

  final TextEditingController controller;
  final bool autofocus;
  final String? errorText;
  final ValueChanged<String>? onChanged;

  final _formatter = MaskTextInputFormatter(
    mask: '(###) ###-##-##',
    filter: {'#': RegExp('[0-9]')},
  );

  @override
  Widget build(BuildContext context) {
    return _AuthPlateField(
      controller: controller,
      label: 'Ваш номер телефона',
      prefix: '+7',
      hint: '(999) 123-45-67',
      keyboardType: TextInputType.phone,
      inputFormatters: [_formatter],
      autofocus: autofocus,
      errorText: errorText,
      onChanged: onChanged,
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// LOGIN PAGE
// ═══════════════════════════════════════════════════════════════════

class AuthLoginPage extends ConsumerStatefulWidget {
  const AuthLoginPage({super.key});

  @override
  ConsumerState<AuthLoginPage> createState() => _AuthLoginPageState();
}

class _AuthLoginPageState extends ConsumerState<AuthLoginPage> {
  final _phone = TextEditingController();
  final _password = TextEditingController();
  AuthRoleMode _mode = AuthRoleMode.user;
  bool _obscurePassword = true;

  // Inline validation state for login.
  String? _phoneError;
  String? _passwordError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(authControllerProvider.notifier).clearMessages();
    });
  }

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    // Do NOT run the registration-strength validator here — legitimate
    // users may have set their password before the policy tightened. Just
    // check format + non-empty; backend rejects the rest with a clear
    // error that lands on the banner.
    final phoneError = validatePhone(_phone.text);
    final pwdError = _password.text.isEmpty
        ? 'Введите пароль'
        : (_password.text.length < AppConstants.passwordMinLength
            ? 'Не менее ${AppConstants.passwordMinLength} символов'
            : null);
    setState(() {
      _phoneError = phoneError;
      _passwordError = pwdError;
    });
    if (phoneError != null || pwdError != null) return;
    final phone = PhoneField.normalize(_phone.text);
    final dest = await ref
        .read(authControllerProvider.notifier)
        .login(phone, _password.text);
    if (dest == null || !mounted) return;
    _handlePostAuth(dest);
  }

  // NOTE on role disambiguation: the backend stores **one** role per user
  // (`users.role`). Applying as master overwrites a client row. So "log in as
  // client when the account is a master" is impossible without a backend
  // change — we surface that explicitly via the dialogs below instead of
  // silently forcing the user somewhere they didn't pick.
  void _handlePostAuth(PostLoginDestination dest) {
    final pickedMaster = _mode == AuthRoleMode.master;
    final backendIsMaster = dest == PostLoginDestination.masterCabinet ||
        dest == PostLoginDestination.masterPending;
    final backendIsClient = dest == PostLoginDestination.home ||
        dest == PostLoginDestination.needsPhoneVerification;

    if (pickedMaster && backendIsClient) {
      _showPickedMasterGotClientDialog(dest);
      return;
    }
    if (!pickedMaster && backendIsMaster) {
      _showPickedClientGotMasterDialog(dest);
      return;
    }
    navigateAfterAuth(context, dest);
  }

  /// Chose "Я мастер" but the account on this phone is a client. Can't just
  /// log them into the master cabinet — the profile doesn't exist — so offer
  /// to open a master application or continue as client.
  void _showPickedMasterGotClientDialog(PostLoginDestination dest) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Вы ещё не мастер'),
        content: const Text(
          'На этот номер зарегистрирован клиентский аккаунт. Чтобы принимать '
          'заявки, подайте заявку мастера — модерация обычно занимает до '
          'суток.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              navigateAfterAuth(context, dest);
            },
            child: const Text('Войти как клиент'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.goNamed(AppRoutes.becomeMasterName);
            },
            child: const Text('Подать заявку'),
          ),
        ],
      ),
    );
  }

  /// Chose "Я клиент" but the account on this phone is a master. Backend
  /// doesn't store a separate client profile for the same phone, so we can't
  /// enter a client session — offer the master cabinet as the honest fallback.
  void _showPickedClientGotMasterDialog(PostLoginDestination dest) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Этот номер — аккаунт мастера'),
        content: const Text(
          'На этот номер зарегистрирован кабинет мастера. Для клиентского '
          'аккаунта используйте другой номер. Либо продолжите в кабинете '
          'мастера.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              navigateAfterAuth(context, dest);
            },
            child: const Text('В кабинет мастера'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top bar.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg - 2,
                  AppSpacing.sm,
                  AppSpacing.lg - 2,
                  0,
                ),
                child: Row(
                  children: [
                    _AuthTopBackButton(
                      onTap: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.goNamed(AppRoutes.onboardingName);
                        }
                      },
                    ),
                  ],
                ),
              ),
              // Logo badge.
              const SizedBox(height: AppSpacing.lg),
              const Align(
                alignment: Alignment.center,
                child: _AuthLogoBadge(),
              ),
              // Head.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.lg,
                  AppSpacing.xl,
                  AppSpacing.xl,
                ),
                child: Column(
                  children: [
                    Text(
                      'Вход в аккаунт',
                      textAlign: TextAlign.center,
                      style: AppTypography.headingXL.copyWith(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.7,
                        height: 1.05,
                        color: AppColors.black,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    SizedBox(
                      width: 280,
                      child: Text(
                        'Войдите по номеру телефона — пришлём SMS с кодом.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySM.copyWith(
                          color: AppColors.darkGrey,
                          fontWeight: FontWeight.w600,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Role segment.
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: _RoleSwitcher(
                  mode: _mode,
                  onChanged: (m) => setState(() => _mode = m),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              // Phone.
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: _AuthPhoneField(
                  controller: _phone,
                  errorText:
                      _phoneError ?? state.fieldErrors['phone']?.first,
                  onChanged: (_) {
                    if (_phoneError != null ||
                        state.error != null ||
                        state.fieldErrors.isNotEmpty) {
                      setState(() => _phoneError = null);
                      ref
                          .read(authControllerProvider.notifier)
                          .clearMessages();
                    }
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              // Password.
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: _AuthPlateField(
                  controller: _password,
                  label: 'Пароль',
                  hint: '••••••••',
                  obscureText: _obscurePassword,
                  errorText: _passwordError ??
                      state.fieldErrors['password']?.first,
                  onChanged: (_) {
                    if (_passwordError != null ||
                        state.error != null ||
                        state.fieldErrors.isNotEmpty) {
                      setState(() => _passwordError = null);
                      ref
                          .read(authControllerProvider.notifier)
                          .clearMessages();
                    }
                  },
                  trailing: IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                      color: AppColors.darkGrey,
                    ),
                    onPressed: () => setState(
                      () => _obscurePassword = !_obscurePassword,
                    ),
                  ),
                ),
              ),
              // Error.
              if (state.error != null) ...[
                const SizedBox(height: AppSpacing.md),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  child: _AuthErrorBanner(error: state.error!),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              // Main CTA.
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: DsPrimaryButton(
                  label: 'Войти',
                  expanded: true,
                  trailingIcon: Icons.arrow_forward_rounded,
                  loading: state.loading,
                  onPressed: state.loading ? null : _submit,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              // OR divider.
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: Row(
                  children: [
                    const Expanded(
                      child: Divider(color: AppColors.cloud, height: 1),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      'ИЛИ ВОЙТИ',
                      style: AppTypography.caption.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.darkGrey,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    const Expanded(
                      child: Divider(color: AppColors.cloud, height: 1),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              // Alt buttons.
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: Column(
                  children: [
                    _AuthAltButton(
                      icon: Icons.sms_outlined,
                      label: 'Войти по SMS',
                      filled: false,
                      onTap: () => context.goNamed(
                        AppRoutes.authSmsPhoneName,
                        queryParameters: _mode == AuthRoleMode.master
                            ? const {'as': 'master'}
                            : const <String, String>{},
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _AuthAltButton(
                      icon: Icons.engineering_rounded,
                      label: 'Стать мастером',
                      filled: true,
                      onTap: () =>
                          context.goNamed(AppRoutes.becomeMasterName),
                    ),
                  ],
                ),
              ),
              // Footer links.
              const SizedBox(height: AppSpacing.lg),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: Column(
                  children: [
                    DsPressable(
                      onTap: () =>
                          context.goNamed(AppRoutes.authForgotName),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xs + 2,
                        ),
                        child: Text(
                          'Забыли пароль?',
                          style: AppTypography.bodySM.copyWith(
                            color: AppColors.darkGrey,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    DsPressable(
                      onTap: () =>
                          context.goNamed(AppRoutes.authRegisterName),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xs + 2,
                        ),
                        child: Text.rich(
                          TextSpan(
                            text: 'Нет аккаунта? ',
                            style: AppTypography.bodySM.copyWith(
                              color: AppColors.darkGrey,
                              fontWeight: FontWeight.w600,
                            ),
                            children: [
                              TextSpan(
                                text: 'Зарегистрироваться',
                                style: AppTypography.bodySM.copyWith(
                                  color: AppColors.black,
                                  fontWeight: FontWeight.w800,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small outlined / ghost alt button used under the main "ИЛИ ВОЙТИ" divider.
class _AuthAltButton extends StatelessWidget {
  const _AuthAltButton({
    required this.icon,
    required this.label,
    required this.filled,
    required this.onTap,
  });

  final IconData icon;
  final String label;

  /// `filled=true` → cloud (ghost), `filled=false` → outline.
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 48,
        decoration: BoxDecoration(
          color: filled ? AppColors.cloud : Colors.transparent,
          borderRadius: AppRadii.borderFull,
          border: filled
              ? null
              : Border.all(color: AppColors.black, width: 1.5),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: AppColors.black),
            const SizedBox(width: AppSpacing.xs),
            Text(
              label,
              style: AppTypography.headingSM.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppColors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum AuthRoleMode { user, master }

class _RoleSwitcher extends StatelessWidget {
  const _RoleSwitcher({required this.mode, required this.onChanged});
  final AuthRoleMode mode;
  final ValueChanged<AuthRoleMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final isUser = mode == AuthRoleMode.user;
    return LayoutBuilder(
      builder: (context, cx) {
        final slotWidth = (cx.maxWidth - 8) / 2;
        return SizedBox(
          height: 44,
          child: Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: AppColors.cloud,
                  borderRadius: AppRadii.borderFull,
                ),
                padding: const EdgeInsets.all(4),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                top: 4,
                bottom: 4,
                left: isUser ? 4 : slotWidth + 4,
                width: slotWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.black,
                    borderRadius: AppRadii.borderFull,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.black.withValues(alpha: 0.2),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _RoleTab(
                      label: 'Я клиент',
                      selected: isUser,
                      onTap: () => onChanged(AuthRoleMode.user),
                    ),
                  ),
                  Expanded(
                    child: _RoleTab(
                      label: 'Я мастер',
                      selected: !isUser,
                      onTap: () => onChanged(AuthRoleMode.master),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RoleTab extends StatelessWidget {
  const _RoleTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 180),
            style: AppTypography.headingSM.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: selected ? AppColors.white : AppColors.darkGrey,
              letterSpacing: -0.2,
            ),
            child: Text(label),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// SMS PHONE PAGE
// ═══════════════════════════════════════════════════════════════════

class AuthSmsPhonePage extends ConsumerStatefulWidget {
  const AuthSmsPhonePage({this.role = AuthRoleMode.user, super.key});

  final AuthRoleMode role;

  @override
  ConsumerState<AuthSmsPhonePage> createState() => _AuthSmsPhonePageState();
}

class _AuthSmsPhonePageState extends ConsumerState<AuthSmsPhonePage> {
  final _phone = TextEditingController();

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final phoneError = validatePhone(_phone.text);
    if (phoneError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(phoneError)),
      );
      return;
    }
    final phone = PhoneField.normalize(_phone.text);
    final ok = await ref
        .read(authControllerProvider.notifier)
        .sendCode(phone);
    if (ok && mounted) {
      final encoded = Uri.encodeQueryComponent(phone);
      final asQuery =
          widget.role == AuthRoleMode.master ? '&as=master' : '';
      context.go('${AppRoutes.authSmsCodePath}?phone=$encoded$asQuery');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg - 2,
                  AppSpacing.sm,
                  AppSpacing.lg - 2,
                  0,
                ),
                child: Row(
                  children: [
                    _AuthTopBackButton(
                      onTap: () => context.goNamed(AppRoutes.authLoginName),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const _AuthMascotHead(
                title: 'Вход по SMS',
                subtitle:
                    'Введите номер — пришлём код подтверждения на ваш телефон.',
                emotion: DsMascotEmotion.neutral,
              ),
              const SizedBox(height: AppSpacing.xl),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: _AuthPhoneField(
                  controller: _phone,
                  autofocus: true,
                ),
              ),
              if (state.error != null) ...[
                const SizedBox(height: AppSpacing.md),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  child: _AuthErrorBanner(error: state.error!),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: DsPrimaryButton(
                  label: 'Получить код по SMS',
                  expanded: true,
                  trailingIcon: Icons.arrow_forward_rounded,
                  loading: state.loading,
                  onPressed: state.loading ? null : _submit,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Center(
                child: DsPressable(
                  onTap: () =>
                      context.goNamed(AppRoutes.authLoginName),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    child: Text(
                      'Назад к входу',
                      style: AppTypography.bodySM.copyWith(
                        color: AppColors.darkGrey,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// SMS CODE PAGE
// ═══════════════════════════════════════════════════════════════════

class AuthSmsCodePage extends ConsumerStatefulWidget {
  const AuthSmsCodePage({
    required this.phone,
    this.expectedMode = AuthRoleMode.user,
    super.key,
  });

  final String phone;
  final AuthRoleMode expectedMode;

  @override
  ConsumerState<AuthSmsCodePage> createState() => _AuthSmsCodePageState();
}

class _AuthSmsCodePageState extends ConsumerState<AuthSmsCodePage> {
  final _code = TextEditingController();
  int _secondsLeft = 0;
  bool _verifying = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startResendTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startResendTimer() {
    _secondsLeft = AppConstants.otpResendSeconds;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) t.cancel();
    });
  }

  Future<void> _resend() async {
    final ok = await ref
        .read(authControllerProvider.notifier)
        .sendCode(widget.phone);
    if (ok && mounted) _startResendTimer();
  }

  Future<void> _verify() async {
    if (_verifying) return;
    if (_code.text.length != AppConstants.smsCodeLength) {
      const msg = 'Введите 4-значный код';
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(msg)),
      );
      return;
    }
    _verifying = true;
    try {
      final dest = await ref
          .read(authControllerProvider.notifier)
          .verifyCode(widget.phone, _code.text);
      if (dest != null && mounted) _handlePostAuth(dest);
    } finally {
      if (mounted) _verifying = false;
    }
  }

  void _handlePostAuth(PostLoginDestination dest) {
    // User picked "Мастер" but the backend returned a client account —
    // offer to file a master application instead of silently dropping
    // them on the client home.
    if (widget.expectedMode == AuthRoleMode.master &&
        (dest == PostLoginDestination.home ||
            dest == PostLoginDestination.needsPhoneVerification)) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Вы ещё не мастер'),
          content: const Text(
            'Чтобы получать заявки, подайте заявку и пройдите верификацию. '
            'Это займёт до 24 часов.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Отмена'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                context.goNamed(AppRoutes.becomeMasterName);
              },
              child: const Text('Подать заявку'),
            ),
          ],
        ),
      );
      return;
    }
    // User picked "Пользователь" but the account is actually a master —
    // still route to the master cabinet but surface a hint.
    if (widget.expectedMode == AuthRoleMode.user &&
        (dest == PostLoginDestination.masterCabinet ||
            dest == PostLoginDestination.masterPending)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Вход выполнен как мастер')),
      );
    }
    navigateAfterAuth(context, dest);
  }

  /// Masks the full phone (e.g. +7 999 •••-45-67) for the visible header.
  String _maskedPhone() {
    final digits = widget.phone.replaceAll(RegExp('[^0-9]'), '');
    if (digits.length >= 11) {
      final cc = digits.substring(0, 1);
      final area = digits.substring(1, 4);
      final tail = digits.substring(digits.length - 4);
      return '+$cc $area •••-${tail.substring(0, 2)}-${tail.substring(2)}';
    }
    return widget.phone;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    final mascot =
        state.error != null ? DsMascotEmotion.angry : DsMascotEmotion.neutral;
    final secs = _secondsLeft;
    final mm = (secs ~/ 60).toString().padLeft(2, '0');
    final ss = (secs % 60).toString().padLeft(2, '0');
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top back.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg - 2,
                  AppSpacing.sm,
                  AppSpacing.lg - 2,
                  0,
                ),
                child: Row(
                  children: [
                    _AuthTopBackButton(
                      onTap: () =>
                          context.goNamed(AppRoutes.authSmsPhoneName),
                    ),
                  ],
                ),
              ),
              // Mascot.
              const SizedBox(height: AppSpacing.lg),
              Center(child: DsMascot(emotion: mascot, size: 110)),
              // Eyebrow + heading.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.md + 2,
                  AppSpacing.xl,
                  AppSpacing.xl,
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.cloud,
                        borderRadius: AppRadii.borderFull,
                      ),
                      child: Text(
                        'КОД ИЗ SMS',
                        style: AppTypography.caption.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.darkGrey,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text.rich(
                      TextSpan(
                        text: 'Отправили код на\n',
                        style: AppTypography.headingXL.copyWith(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          height: 1.08,
                          letterSpacing: -0.5,
                          color: AppColors.black,
                        ),
                        children: [
                          TextSpan(
                            text: _maskedPhone(),
                            style: AppTypography.mono.copyWith(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: AppColors.black,
                            ),
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text.rich(
                      TextSpan(
                        text: 'Введите 4 цифры из сообщения.\n',
                        style: AppTypography.bodySM.copyWith(
                          color: AppColors.darkGrey,
                          fontWeight: FontWeight.w600,
                          height: 1.45,
                        ),
                        children: [
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: DsPressable(
                              onTap: () => context
                                  .goNamed(AppRoutes.authSmsPhoneName),
                              child: Text(
                                'Изменить номер',
                                style: AppTypography.bodySM.copyWith(
                                  color: AppColors.black,
                                  fontWeight: FontWeight.w800,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              // OTP row.
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: DsOtpRow(
                  length: AppConstants.smsCodeLength,
                  hasError: state.error != null,
                  onChanged: (v) {
                    _code.text = v;
                  },
                  onCompleted: (v) {
                    _code.text = v;
                    if (!state.loading) _verify();
                  },
                ),
              ),
              // Hint.
              const SizedBox(height: AppSpacing.md),
              Center(
                child: Text(
                  'Код действует 5 минут',
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkGrey,
                  ),
                ),
              ),
              // Error.
              if (state.error != null) ...[
                const SizedBox(height: AppSpacing.md),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  child: _AuthErrorBanner(error: state.error!),
                ),
              ],
              // Main CTA.
              const SizedBox(height: AppSpacing.xl),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: DsPrimaryButton(
                  label: 'Войти',
                  expanded: true,
                  trailingIcon: Icons.arrow_forward_rounded,
                  loading: state.loading,
                  onPressed: state.loading ? null : _verify,
                ),
              ),
              // Resend.
              const SizedBox(height: AppSpacing.sm + 4),
              if (_secondsLeft > 0)
                Center(
                  child: Text.rich(
                    TextSpan(
                      text: 'Отправить код ещё раз через  ',
                      style: AppTypography.bodySM.copyWith(
                        color: AppColors.darkGrey,
                        fontWeight: FontWeight.w600,
                      ),
                      children: [
                        TextSpan(
                          text: '$mm:$ss',
                          style: AppTypography.mono.copyWith(
                            color: AppColors.black,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Center(
                  child: DsPressable(
                    onTap: _resend,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.cloud,
                        borderRadius: AppRadii.borderFull,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.refresh_rounded,
                            size: 14,
                            color: AppColors.black,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Отправить код повторно',
                            style: AppTypography.caption.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              // Security note.
              const SizedBox(height: AppSpacing.lg),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.sm + 2),
                  decoration: BoxDecoration(
                    color: AppColors.cloud,
                    borderRadius: BorderRadius.circular(AppRadii.md - 2),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: const BoxDecoration(
                          color: AppColors.yellow,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.shield_outlined,
                          size: 18,
                          color: AppColors.black,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Никогда не сообщайте код',
                              style: AppTypography.headingSM.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppColors.black,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Сотрудники Доктор Строя не запрашивают SMS-коды.',
                              style: AppTypography.caption.copyWith(
                                fontSize: 11,
                                color: AppColors.darkGrey,
                                fontWeight: FontWeight.w600,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// REGISTER PAGE
// ═══════════════════════════════════════════════════════════════════

class AuthRegisterPage extends ConsumerStatefulWidget {
  const AuthRegisterPage({super.key});

  @override
  ConsumerState<AuthRegisterPage> createState() => _AuthRegisterPageState();
}

class _AuthRegisterPageState extends ConsumerState<AuthRegisterPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  City? _selectedCity;
  bool _agreementAccepted = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _detectingCity = false;

  // Inline validation state — populated on submit, cleared on edit.
  String? _nameError;
  String? _emailError;
  String? _phoneError;
  String? _passwordError;
  String? _confirmError;
  String? _cityError;

  @override
  void initState() {
    super.initState();
    // Pre-fill with the previously selected city (set during onboarding's
    // city picker or by a prior session). If no cached city, auto-detect
    // silently via GPS — the user doesn't get a picker step on this screen.
    final prefs = ref.read(prefsProvider);
    final id = prefs.cityId;
    final name = prefs.cityName;
    if (id != null && id.isNotEmpty && name != null && name.isNotEmpty) {
      _selectedCity = City(id: id, name: name);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _detectCity(silent: true);
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  /// Manual override — pushes the full-page city picker (with search and
  /// GPS hero), awaits the user's selection, and persists it. Goes
  /// through `geoRepository.setCityLocal` so `selectedCityIdProvider`
  /// fires and any city-scoped caches reset (see
  /// `cityChangeInvalidatorProvider`).
  Future<void> _pickCity() async {
    final picked = await context.pushNamed<City>(AppRoutes.cityPickerName);
    if (picked == null || !mounted) return;
    setState(() {
      _selectedCity = picked;
      _cityError = null;
    });
    ref.read(geoRepositoryProvider).setCityLocal(picked);
  }

  /// Resolves the current city via device GPS + `/geo/detect`. [silent]
  /// suppresses snackbar feedback on failure — used for the auto-detect run
  /// at page init so a missing-permission state doesn't blast the user.
  Future<void> _detectCity({bool silent = false}) async {
    if (_detectingCity) return;
    setState(() => _detectingCity = true);
    final messenger = silent ? null : ScaffoldMessenger.of(context);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        messenger?.showSnackBar(
          const SnackBar(content: Text('Нет доступа к геолокации')),
        );
        return;
      }
      final servicesOn = await Geolocator.isLocationServiceEnabled();
      if (!servicesOn) {
        messenger?.showSnackBar(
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
        messenger?.showSnackBar(
          const SnackBar(content: Text('Город не определён')),
        );
        return;
      }
      setState(() => _selectedCity = city);
      ref.read(geoRepositoryProvider).setCityLocal(city);
    } on Object catch (_) {
      if (!mounted) return;
      messenger?.showSnackBar(
        const SnackBar(content: Text('Не удалось определить город')),
      );
    } finally {
      if (mounted) setState(() => _detectingCity = false);
    }
  }

  /// Validates every field at once and populates [_..Error] slots. Returns
  /// true if everything is valid. Unlike the old "first-error-wins"
  /// approach, this shows all errors inline so the user fixes them in one
  /// pass.
  bool _validateAll() {
    final name = validateName(_name.text);
    final email = validateEmail(_email.text);
    final phone = validatePhone(_phone.text);
    final pwd = validatePassword(_password.text);
    final confirm =
        validatePasswordConfirmation(_password.text, _confirmPassword.text);
    final cityMissing = _selectedCity == null ? 'Укажите город' : null;
    setState(() {
      _nameError = name;
      _emailError = email;
      _phoneError = phone;
      _passwordError = pwd;
      _confirmError = confirm;
      _cityError = cityMissing;
    });
    return name == null &&
        email == null &&
        phone == null &&
        pwd == null &&
        confirm == null &&
        cityMissing == null;
  }

  Future<void> _submit() async {
    if (!_agreementAccepted) {
      // The submit button is disabled in this case — this guard is a
      // programmatic safety net for keyboard submit / edge cases.
      return;
    }
    // Backend requires cityId. If auto-detect failed, walk the user to
    // the full-page picker instead of rejecting with a cryptic message.
    if (_selectedCity == null) {
      await _pickCity();
      if (!mounted) return;
    }
    if (!_validateAll()) return;
    final phone = PhoneField.normalize(_phone.text);
    final ok = await ref.read(authControllerProvider.notifier).register(
          phone: phone,
          password: _password.text,
          confirmPassword: _confirmPassword.text,
          name: _name.text.trim(),
          email: _email.text.trim(),
          cityId: _selectedCity!.id,
          agreementAccepted: _agreementAccepted,
        );
    if (ok && mounted) {
      final encoded = Uri.encodeQueryComponent(phone);
      context.go('${AppRoutes.authSmsCodePath}?phone=$encoded');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg - 2,
                  AppSpacing.sm,
                  AppSpacing.lg - 2,
                  0,
                ),
                child: Row(
                  children: [
                    _AuthTopBackButton(
                      onTap: () =>
                          context.goNamed(AppRoutes.authLoginName),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const _AuthMascotHead(
                title: 'Регистрация',
                subtitle:
                    'Клиент, специалист и товары — в одной понятной системе.',
                emotion: DsMascotEmotion.happy,
              ),
              const SizedBox(height: AppSpacing.xl),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _AuthPlateField(
                      controller: _name,
                      label: 'Имя',
                      hint: 'Как к вам обращаться',
                      errorText: _nameError ?? state.fieldErrors['name']?.first,
                      onChanged: (_) {
                        if (_nameError != null ||
                            state.fieldErrors.containsKey('name')) {
                          setState(() => _nameError = null);
                          ref
                              .read(authControllerProvider.notifier)
                              .clearMessages();
                        }
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _AuthPlateField(
                      controller: _email,
                      label: 'E-mail',
                      hint: 'name@example.com',
                      keyboardType: TextInputType.emailAddress,
                      errorText:
                          _emailError ?? state.fieldErrors['email']?.first,
                      onChanged: (_) {
                        if (_emailError != null ||
                            state.fieldErrors.containsKey('email')) {
                          setState(() => _emailError = null);
                          ref
                              .read(authControllerProvider.notifier)
                              .clearMessages();
                        }
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _AuthPhoneField(
                      controller: _phone,
                      errorText:
                          _phoneError ?? state.fieldErrors['phone']?.first,
                      onChanged: (_) {
                        if (_phoneError != null ||
                            state.fieldErrors.containsKey('phone')) {
                          setState(() => _phoneError = null);
                          ref
                              .read(authControllerProvider.notifier)
                              .clearMessages();
                        }
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _AuthPlateField(
                      controller: _password,
                      label: 'Пароль',
                      hint: '••••••••',
                      obscureText: _obscurePassword,
                      errorText:
                          _passwordError ?? state.fieldErrors['password']?.first,
                      onChanged: (_) {
                        if (_passwordError != null ||
                            state.fieldErrors.containsKey('password')) {
                          setState(() => _passwordError = null);
                          ref
                              .read(authControllerProvider.notifier)
                              .clearMessages();
                        }
                      },
                      trailing: IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 20,
                          color: AppColors.darkGrey,
                        ),
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Text(
                        AppConstants.passwordHint,
                        style: AppTypography.caption.copyWith(
                          fontSize: 11,
                          color: AppColors.darkGrey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _AuthPlateField(
                      controller: _confirmPassword,
                      label: 'Повторите пароль',
                      hint: '••••••••',
                      obscureText: _obscureConfirm,
                      errorText: _confirmError ??
                          state.fieldErrors['confirmPassword']?.first,
                      onChanged: (_) {
                        if (_confirmError != null ||
                            state.fieldErrors.containsKey('confirmPassword')) {
                          setState(() => _confirmError = null);
                          ref
                              .read(authControllerProvider.notifier)
                              .clearMessages();
                        }
                      },
                      trailing: IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: Icon(
                          _obscureConfirm
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 20,
                          color: AppColors.darkGrey,
                        ),
                        onPressed: () => setState(
                          () => _obscureConfirm = !_obscureConfirm,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    // Detected city (auto-resolved via GPS at init). The
                    // user can tap the row to open the full-page picker.
                    _CityIndicatorRow(
                      cityName: _selectedCity?.name,
                      detecting: _detectingCity,
                      onChangeTap: _pickCity,
                    ),
                    if (_cityError != null || state.fieldErrors.containsKey('cityId')) ...[
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Text(
                          _cityError ??
                              state.fieldErrors['cityId']?.first ??
                              '',
                          style: AppTypography.caption.copyWith(
                            fontSize: 12,
                            color: AppColors.danger,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    _AgreementCheckbox(
                      value: _agreementAccepted,
                      onChanged: (v) =>
                          setState(() => _agreementAccepted = v),
                    ),
                    if (state.error != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      _AuthErrorBanner(error: state.error!),
                    ],
                    const SizedBox(height: AppSpacing.xl),
                    DsPrimaryButton(
                      label: 'Создать аккаунт',
                      expanded: true,
                      trailingIcon: Icons.arrow_forward_rounded,
                      loading: state.loading,
                      enabled: _agreementAccepted,
                      onPressed:
                          (state.loading || !_agreementAccepted) ? null : _submit,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Center(
                      child: DsPressable(
                        onTap: () =>
                            context.goNamed(AppRoutes.authLoginName),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          child: Text.rich(
                            TextSpan(
                              text: 'Уже есть аккаунт? ',
                              style: AppTypography.bodySM.copyWith(
                                color: AppColors.darkGrey,
                                fontWeight: FontWeight.w600,
                              ),
                              children: [
                                TextSpan(
                                  text: 'Войти',
                                  style: AppTypography.bodySM.copyWith(
                                    color: AppColors.black,
                                    fontWeight: FontWeight.w800,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// City selector for the registration form. Shows the auto-detected (or
/// cached) city prominently and offers an equally visible "Выбрать из
/// списка" affordance so the user can pick manually from the full city
/// list when detection is wrong or unavailable.
class _CityIndicatorRow extends StatelessWidget {
  const _CityIndicatorRow({
    required this.cityName,
    required this.detecting,
    required this.onChangeTap,
  });

  final String? cityName;
  final bool detecting;
  final VoidCallback onChangeTap;

  @override
  Widget build(BuildContext context) {
    final hasCity = cityName != null && cityName!.isNotEmpty;
    final primary = detecting
        ? 'Определяем город…'
        : (hasCity ? cityName! : 'Город не определён');
    final secondaryLabel =
        hasCity ? 'Выбрать другой из списка' : 'Выбрать из списка городов';

    return DsPressable(
      onTap: onChangeTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        decoration: BoxDecoration(
          color: AppColors.cloud,
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: AppColors.yellow,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: detecting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.black,
                      ),
                    )
                  : const Icon(
                      Icons.place_rounded,
                      size: 18,
                      color: AppColors.black,
                    ),
            ),
            const SizedBox(width: AppSpacing.sm + 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    primary,
                    style: AppTypography.bodyMD.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: hasCity
                          ? AppColors.black
                          : AppColors.darkGrey,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    secondaryLabel,
                    style: AppTypography.caption.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.darkGrey,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: AppColors.darkGrey,
            ),
          ],
        ),
      ),
    );
  }
}

/// Agreement row with tappable "оферта" / "политика конфиденциальности" links.
/// Mirrors the web `/legal/terms` + `/legal/privacy` anchors.
class _AgreementCheckbox extends StatelessWidget {
  const _AgreementCheckbox({required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final linkStyle = AppTypography.bodySM.copyWith(
      color: AppColors.black,
      fontWeight: FontWeight.w700,
      decoration: TextDecoration.underline,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(
          value: value,
          onChanged: (v) => onChanged(v ?? false),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text.rich(
              TextSpan(
                style: AppTypography.bodySM,
                children: [
                  const TextSpan(text: 'Я принимаю '),
                  TextSpan(
                    text: 'условия оферты',
                    style: linkStyle,
                    recognizer: TapGestureRecognizer()
                      ..onTap = () => context.push(AppRoutes.legalOfferPath),
                  ),
                  const TextSpan(text: ' и '),
                  TextSpan(
                    text: 'политику конфиденциальности',
                    style: linkStyle,
                    recognizer: TapGestureRecognizer()
                      ..onTap = () => context.push(AppRoutes.legalPrivacyPath),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// FORGOT / RESET PASSWORD
// ═══════════════════════════════════════════════════════════════════

class AuthForgotPage extends ConsumerStatefulWidget {
  const AuthForgotPage({super.key});

  @override
  ConsumerState<AuthForgotPage> createState() => _AuthForgotPageState();
}

class _AuthForgotPageState extends ConsumerState<AuthForgotPage> {
  final _phone = TextEditingController();

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final phoneError = validatePhone(_phone.text);
    if (phoneError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(phoneError)),
      );
      return;
    }
    final phone = PhoneField.normalize(_phone.text);
    final ok = await ref
        .read(authControllerProvider.notifier)
        .forgotPassword(phone);
    if (ok && mounted) {
      final encoded = Uri.encodeQueryComponent(phone);
      context.go('${AppRoutes.authResetPath}?phone=$encoded');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg - 2,
                  AppSpacing.sm,
                  AppSpacing.lg - 2,
                  0,
                ),
                child: Row(
                  children: [
                    _AuthTopBackButton(
                      onTap: () =>
                          context.goNamed(AppRoutes.authLoginName),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const _AuthMascotHead(
                title: 'Забыли пароль?',
                subtitle:
                    'Введите номер телефона — вышлем код для восстановления.',
                emotion: DsMascotEmotion.neutral,
              ),
              const SizedBox(height: AppSpacing.xl),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: _AuthPhoneField(
                  controller: _phone,
                  autofocus: true,
                ),
              ),
              if (state.error != null) ...[
                const SizedBox(height: AppSpacing.md),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  child: _AuthErrorBanner(error: state.error!),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: DsPrimaryButton(
                  label: 'Отправить код',
                  expanded: true,
                  trailingIcon: Icons.arrow_forward_rounded,
                  loading: state.loading,
                  onPressed: state.loading ? null : _submit,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Center(
                child: DsPressable(
                  onTap: () =>
                      context.goNamed(AppRoutes.authLoginName),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    child: Text(
                      'Назад к входу',
                      style: AppTypography.bodySM.copyWith(
                        color: AppColors.darkGrey,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AuthResetPage extends ConsumerStatefulWidget {
  const AuthResetPage({required this.phone, super.key});

  final String phone;

  @override
  ConsumerState<AuthResetPage> createState() => _AuthResetPageState();
}

class _AuthResetPageState extends ConsumerState<AuthResetPage> {
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _code.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_code.text.length != AppConstants.smsCodeLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Введите код из SMS')),
      );
      return;
    }
    final firstError = validatePassword(_password.text) ??
        validatePasswordConfirmation(_password.text, _confirmPassword.text);
    if (firstError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(firstError)),
      );
      return;
    }
    final ok = await ref.read(authControllerProvider.notifier).resetPassword(
          phone: widget.phone,
          code: _code.text,
          newPassword: _password.text,
          confirmNewPassword: _confirmPassword.text,
        );
    if (ok && mounted) context.goNamed(AppRoutes.authLoginName);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg - 2,
                  AppSpacing.sm,
                  AppSpacing.lg - 2,
                  0,
                ),
                child: Row(
                  children: [
                    _AuthTopBackButton(
                      onTap: () =>
                          context.goNamed(AppRoutes.authLoginName),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const _AuthMascotHead(
                title: 'Новый пароль',
                subtitle:
                    'Введите код из SMS и придумайте новый надёжный пароль.',
                emotion: DsMascotEmotion.neutral,
              ),
              const SizedBox(height: AppSpacing.xl),
              // Code — use v2 OTP row for consistency.
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.xl + 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'КОД ИЗ SMS',
                    style: AppTypography.caption.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.darkGrey,
                      letterSpacing: 0.55,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: DsOtpRow(
                  length: AppConstants.smsCodeLength,
                  hasError:
                      state.error != null && _code.text.isNotEmpty,
                  onChanged: (v) => _code.text = v,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: _AuthPlateField(
                  controller: _password,
                  label: 'Новый пароль',
                  hint: '••••••••',
                  obscureText: _obscurePassword,
                  trailing: IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                      color: AppColors.darkGrey,
                    ),
                    onPressed: () => setState(
                      () => _obscurePassword = !_obscurePassword,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl + 4,
                ),
                child: Text(
                  AppConstants.passwordHint,
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    color: AppColors.darkGrey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: _AuthPlateField(
                  controller: _confirmPassword,
                  label: 'Повторите пароль',
                  hint: '••••••••',
                  obscureText: _obscureConfirm,
                  trailing: IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: Icon(
                      _obscureConfirm
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                      color: AppColors.darkGrey,
                    ),
                    onPressed: () => setState(
                      () => _obscureConfirm = !_obscureConfirm,
                    ),
                  ),
                ),
              ),
              if (state.error != null) ...[
                const SizedBox(height: AppSpacing.md),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  child: _AuthErrorBanner(error: state.error!),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: DsPrimaryButton(
                  label: 'Сохранить',
                  expanded: true,
                  trailingIcon: Icons.check_rounded,
                  loading: state.loading,
                  onPressed: state.loading ? null : _submit,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Center(
                child: DsPressable(
                  onTap: () =>
                      context.goNamed(AppRoutes.authLoginName),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    child: Text(
                      'Назад к входу',
                      style: AppTypography.bodySM.copyWith(
                        color: AppColors.darkGrey,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// CHANGE PASSWORD
// ═══════════════════════════════════════════════════════════════════

class AuthChangePasswordPage extends ConsumerStatefulWidget {
  const AuthChangePasswordPage({super.key});

  @override
  ConsumerState<AuthChangePasswordPage> createState() =>
      _AuthChangePasswordPageState();
}

class _AuthChangePasswordPageState
    extends ConsumerState<AuthChangePasswordPage> {
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _submitting = false;

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_old.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Введите текущий пароль')),
      );
      return;
    }
    final firstError = validatePassword(_new.text) ??
        validatePasswordConfirmation(_new.text, _confirm.text);
    if (firstError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(firstError)),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final ok =
          await ref.read(authControllerProvider.notifier).changePassword(
                oldPassword: _old.text,
                newPassword: _new.text,
                confirmNewPassword: _confirm.text,
              );
      if (!mounted) return;
      if (ok) context.pop();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg - 2,
                  AppSpacing.sm,
                  AppSpacing.lg - 2,
                  0,
                ),
                child: Row(
                  children: [
                    _AuthTopBackButton(
                      onTap: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.goNamed(AppRoutes.profileName);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const _AuthMascotHead(
                title: 'Смена пароля',
                subtitle:
                    'Введите текущий пароль и придумайте новый — не используйте старые.',
                emotion: DsMascotEmotion.neutral,
              ),
              const SizedBox(height: AppSpacing.xl),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _AuthPlateField(
                      controller: _old,
                      label: 'Текущий пароль',
                      hint: '••••••••',
                      obscureText: _obscureOld,
                      trailing: IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: Icon(
                          _obscureOld
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 20,
                          color: AppColors.darkGrey,
                        ),
                        onPressed: () =>
                            setState(() => _obscureOld = !_obscureOld),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _AuthPlateField(
                      controller: _new,
                      label: 'Новый пароль',
                      hint: '••••••••',
                      obscureText: _obscureNew,
                      trailing: IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: Icon(
                          _obscureNew
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 20,
                          color: AppColors.darkGrey,
                        ),
                        onPressed: () =>
                            setState(() => _obscureNew = !_obscureNew),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Text(
                        AppConstants.passwordHint,
                        style: AppTypography.caption.copyWith(
                          fontSize: 11,
                          color: AppColors.darkGrey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _AuthPlateField(
                      controller: _confirm,
                      label: 'Повторите новый пароль',
                      hint: '••••••••',
                      obscureText: _obscureConfirm,
                      trailing: IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: Icon(
                          _obscureConfirm
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 20,
                          color: AppColors.darkGrey,
                        ),
                        onPressed: () => setState(
                          () => _obscureConfirm = !_obscureConfirm,
                        ),
                      ),
                    ),
                    if (state.error != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      _AuthErrorBanner(error: state.error!),
                    ],
                    const SizedBox(height: AppSpacing.xl),
                    DsPrimaryButton(
                      label: 'Сохранить',
                      expanded: true,
                      trailingIcon: Icons.check_rounded,
                      loading: state.loading || _submitting,
                      onPressed: (state.loading || _submitting)
                          ? null
                          : _submit,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
