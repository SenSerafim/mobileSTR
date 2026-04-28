import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive.dart';

import 'package:str_mobile/core/config/app_endpoints.dart';
import 'package:str_mobile/core/network/cache_store.dart';
import 'package:str_mobile/core/storage/hive_boxes.dart';

/// [CacheStore] backed by two Hive boxes: one for branding, one for the rest.
class HiveCacheStore implements CacheStore {
  HiveCacheStore({
    required Box<Map<dynamic, dynamic>> defaultBox,
    required Box<Map<dynamic, dynamic>> brandingBox,
  })  : _default = defaultBox,
        _branding = brandingBox;

  final Box<Map<dynamic, dynamic>> _default;
  final Box<Map<dynamic, dynamic>> _branding;

  Box<Map<dynamic, dynamic>> _pick(String key) =>
      key.contains(ConfigEndpoints.branding) ? _branding : _default;

  @override
  Future<CacheEntry?> get(String key) async {
    final raw = _pick(key).get(key);
    if (raw == null) return null;
    try {
      final map = Map<String, dynamic>.from(raw);
      final storedAt = DateTime.parse(map['storedAt'] as String);
      return CacheEntry(value: map['value'], storedAt: storedAt);
    } on Object catch (_) {
      await _pick(key).delete(key);
      return null;
    }
  }

  @override
  Future<void> set(String key, Object? value) async {
    await _pick(key).put(key, <String, dynamic>{
      'value': value,
      'storedAt': DateTime.now().toUtc().toIso8601String(),
    });
  }

  @override
  Future<void> remove(String key) => _pick(key).delete(key);

  @override
  Future<void> clear() async {
    await _default.clear();
    await _branding.clear();
  }
}

final hiveCacheStoreProvider = Provider<CacheStore>(
  (ref) => HiveCacheStore(
    defaultBox: ref.watch(catalogCacheBoxProvider),
    brandingBox: ref.watch(brandingCacheBoxProvider),
  ),
);
