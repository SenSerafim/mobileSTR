import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

import 'package:str_mobile/core/config/app_constants.dart';

/// Centralized Hive CE boot. Called once from `bootstrap.dart`.
class HiveBoxes {
  const HiveBoxes._();

  static Box<Map<dynamic, dynamic>>? _catalog;
  static Box<Map<dynamic, dynamic>>? _branding;
  static Box<Map<dynamic, dynamic>>? _notifications;
  static Box<Map<dynamic, dynamic>>? _cart;

  static Box<Map<dynamic, dynamic>> get catalog => _catalog!;
  static Box<Map<dynamic, dynamic>> get branding => _branding!;
  static Box<Map<dynamic, dynamic>> get notifications => _notifications!;
  static Box<Map<dynamic, dynamic>> get cart => _cart!;

  static Future<void> init() async {
    await Hive.initFlutter();
    // Open boxes sequentially — parallel openBox on Android/Impeller cold
    // start can deadlock the Hive CE lock manager on some devices. The
    // extra ~20ms is worth determinism.
    _catalog = await Hive.openBox<Map<dynamic, dynamic>>(
      AppConstants.catalogCacheBoxName,
    );
    _branding = await Hive.openBox<Map<dynamic, dynamic>>(
      AppConstants.brandingCacheBoxName,
    );
    _notifications = await Hive.openBox<Map<dynamic, dynamic>>(
      AppConstants.notificationsCacheBoxName,
    );
    _cart = await Hive.openBox<Map<dynamic, dynamic>>(
      AppConstants.cartBoxName,
    );
  }

  static Future<void> close() async {
    await Hive.close();
    _catalog = null;
    _branding = null;
    _notifications = null;
    _cart = null;
  }
}

/// Each provider is overridden in bootstrap with the real opened box.
final catalogCacheBoxProvider =
    Provider<Box<Map<dynamic, dynamic>>>((ref) {
  throw UnimplementedError(
    'catalogCacheBoxProvider must be overridden in bootstrap()',
  );
});

final brandingCacheBoxProvider =
    Provider<Box<Map<dynamic, dynamic>>>((ref) {
  throw UnimplementedError(
    'brandingCacheBoxProvider must be overridden in bootstrap()',
  );
});

final notificationsCacheBoxProvider =
    Provider<Box<Map<dynamic, dynamic>>>((ref) {
  throw UnimplementedError(
    'notificationsCacheBoxProvider must be overridden in bootstrap()',
  );
});

final cartBoxProvider = Provider<Box<Map<dynamic, dynamic>>>((ref) {
  throw UnimplementedError(
    'cartBoxProvider must be overridden in bootstrap()',
  );
});
