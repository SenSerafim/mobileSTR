import 'package:dio/dio.dart';

/// Cookie names match `libs/common/src/auth/auth-cookies.ts` on the backend.
/// Backend etap-4 (commit 4a3e89f) strips `accessToken`/`refreshToken` from
/// the JSON body and emits them only as httpOnly Set-Cookie headers. The
/// gateway still accepts `Authorization: Bearer …` though, so we keep the
/// header-based session and just learn how to *read* the new cookies.
const _accessCookieName = 'str_access';
const _refreshCookieName = 'str_refresh';

/// Tokens extracted from a `Set-Cookie` response. Either field may be
/// `null` — backend doesn't always rotate both (e.g. `/auth/refresh` may
/// only emit a new access cookie if it decides not to rotate refresh).
class CookieTokens {
  const CookieTokens({this.access, this.refresh});
  final String? access;
  final String? refresh;

  bool get hasAny => access != null || refresh != null;
}

/// Parses the `Set-Cookie` headers off a Dio [Response] and returns the
/// `str_access` / `str_refresh` values.
///
/// Multiple `Set-Cookie` headers can arrive on a single response; Dio
/// surfaces them in `headers.map['set-cookie']` as a list of raw cookie
/// strings (e.g. `"str_access=ey…; Max-Age=900; Path=/; HttpOnly"`).
/// We split each on `;` and pick the first segment which is `name=value`.
CookieTokens extractCookieTokens(Response<dynamic> response) {
  final raw = response.headers.map['set-cookie'];
  if (raw == null || raw.isEmpty) return const CookieTokens();

  String? access;
  String? refresh;
  for (final entry in raw) {
    final firstSegment = entry.split(';').first.trim();
    final eq = firstSegment.indexOf('=');
    if (eq <= 0) continue;
    final name = firstSegment.substring(0, eq);
    final value = firstSegment.substring(eq + 1);
    if (value.isEmpty) continue; // e.g. clearCookie sends an empty value
    if (name == _accessCookieName) {
      access = value;
    } else if (name == _refreshCookieName) {
      refresh = value;
    }
  }
  return CookieTokens(access: access, refresh: refresh);
}

/// Resolves the access/refresh pair coming back from an auth endpoint.
///
/// Tries the legacy JSON body shape first (`{accessToken, refreshToken}`),
/// then falls back to `Set-Cookie`. Returns `null` when neither place
/// carries a complete pair — callers either throw or fall through to a
/// non-rotation path depending on whether tokens are mandatory.
({String access, String refresh})? tryResolveTokens(
  Response<dynamic> response, {
  Map<String, dynamic>? body,
}) {
  String? bodyAccess;
  String? bodyRefresh;
  final src = body ?? (response.data is Map<String, dynamic>
      ? response.data as Map<String, dynamic>
      : null);
  if (src != null) {
    bodyAccess = src['accessToken'] as String?;
    bodyRefresh = src['refreshToken'] as String?;
  }

  final cookies = extractCookieTokens(response);
  final access = bodyAccess ?? cookies.access;
  final refresh = bodyRefresh ?? cookies.refresh;
  if (access == null || refresh == null) return null;
  return (access: access, refresh: refresh);
}

/// Same as [tryResolveTokens] but throws [StateError] when tokens are
/// missing — for endpoints where the absence of a token is a hard
/// failure (verify-code, login, register-with-tokens, change-password).
({String access, String refresh}) resolveTokensOrThrow(
  Response<dynamic> response, {
  Map<String, dynamic>? body,
}) {
  final pair = tryResolveTokens(response, body: body);
  if (pair == null) {
    throw StateError('auth_tokens_missing');
  }
  return pair;
}
