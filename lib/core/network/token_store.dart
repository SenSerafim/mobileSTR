import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Abstraction used by `auth_interceptor`. Real implementation backed by
/// `flutter_secure_storage` comes in Block 4.
abstract class TokenStore {
  Future<String?> readAccess();
  Future<String?> readRefresh();
  Future<void> writeTokens({
    required String access,
    required String refresh,
  });
  Future<void> clear();
}

/// In-memory stub suitable for unit tests and early bootstrap.
class InMemoryTokenStore implements TokenStore {
  String? _access;
  String? _refresh;

  @override
  Future<String?> readAccess() async => _access;

  @override
  Future<String?> readRefresh() async => _refresh;

  @override
  Future<void> writeTokens({
    required String access,
    required String refresh,
  }) async {
    _access = access;
    _refresh = refresh;
  }

  @override
  Future<void> clear() async {
    _access = null;
    _refresh = null;
  }
}

/// Overridden in Block 4 with Hive/secure-storage implementation.
final tokenStoreProvider =
    Provider<TokenStore>((ref) => InMemoryTokenStore());
