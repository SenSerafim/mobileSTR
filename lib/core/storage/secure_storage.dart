import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:str_mobile/core/config/app_constants.dart';
import 'package:str_mobile/core/network/token_store.dart';

/// Thin wrapper around `flutter_secure_storage`.
///
/// - Android: EncryptedSharedPreferences
/// - iOS: Keychain (first_unlock_this_device)
class SecureStorage {
  SecureStorage([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(
                // Token must be readable after first unlock (even while
                // device is subsequently locked) so background refresh and
                // push handlers work. Device-bound but not per-session.
                accessibility: KeychainAccessibility.first_unlock,
              ),
            );

  final FlutterSecureStorage _storage;

  Future<String?> readAccess() => _safeRead(AppConstants.keyAccessToken);
  Future<String?> readRefresh() => _safeRead(AppConstants.keyRefreshToken);

  Future<void> writeTokens({
    required String access,
    required String refresh,
  }) async {
    await _safeWrite(AppConstants.keyAccessToken, access);
    await _safeWrite(AppConstants.keyRefreshToken, refresh);
  }

  Future<void> clear() async {
    await _safeDelete(AppConstants.keyAccessToken);
    await _safeDelete(AppConstants.keyRefreshToken);
  }

  Future<String?> _safeRead(String key) async {
    try {
      return await _storage.read(key: key);
    } on Object catch (_) {
      return null;
    }
  }

  Future<void> _safeWrite(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } on Object catch (e, st) {
      if (kDebugMode) {
        debugPrintStack(stackTrace: st, label: 'SecureStorage.write: $e');
      }
    }
  }

  Future<void> _safeDelete(String key) async {
    try {
      await _storage.delete(key: key);
    } on Object catch (_) {
      // ignore
    }
  }
}

/// [TokenStore] backed by [SecureStorage].
class SecureTokenStore implements TokenStore {
  SecureTokenStore(this._storage);
  final SecureStorage _storage;

  @override
  Future<String?> readAccess() => _storage.readAccess();

  @override
  Future<String?> readRefresh() => _storage.readRefresh();

  @override
  Future<void> writeTokens({
    required String access,
    required String refresh,
  }) =>
      _storage.writeTokens(access: access, refresh: refresh);

  @override
  Future<void> clear() => _storage.clear();
}

final secureStorageProvider = Provider<SecureStorage>((ref) => SecureStorage());

final secureTokenStoreProvider = Provider<TokenStore>(
  (ref) => SecureTokenStore(ref.watch(secureStorageProvider)),
);
