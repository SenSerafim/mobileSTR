import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// GET-response cache entry.
@immutable
class CacheEntry {
  const CacheEntry({required this.value, required this.storedAt});
  final Object? value;
  final DateTime storedAt;

  bool isFresh(Duration ttl) =>
      DateTime.now().difference(storedAt) <= ttl;
}

/// Abstraction used by `cache_interceptor`. Hive implementation in Block 4.
abstract class CacheStore {
  Future<CacheEntry?> get(String key);
  Future<void> set(String key, Object? value);
  Future<void> remove(String key);
  Future<void> clear();
}

/// In-memory default for bootstrap and tests.
class InMemoryCacheStore implements CacheStore {
  final Map<String, CacheEntry> _map = {};

  @override
  Future<CacheEntry?> get(String key) async => _map[key];

  @override
  Future<void> set(String key, Object? value) async {
    _map[key] = CacheEntry(value: value, storedAt: DateTime.now());
  }

  @override
  Future<void> remove(String key) async => _map.remove(key);

  @override
  Future<void> clear() async => _map.clear();
}

final cacheStoreProvider =
    Provider<CacheStore>((ref) => InMemoryCacheStore());
