import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/config/app_env.dart';

/// Immutable app-wide config. All tunables in one place.
///
/// Read via `--dart-define` or `--dart-define-from-file=.env.dev`.
@immutable
class AppConfig {
  const AppConfig({
    required this.env,
    required this.baseUrl,
    this.connectTimeout = const Duration(seconds: 15),
    this.receiveTimeout = const Duration(seconds: 20),
    this.sendTimeout = const Duration(seconds: 20),
    this.defaultPageSize = 20,
    this.maxPageSize = 100,
    this.reviewMaxPageSize = 50,
    this.cacheTtl = const Duration(minutes: 10),
    this.brandingCacheTtl = const Duration(hours: 1),
    this.tokenRefreshSkew = const Duration(seconds: 30),
  });

  factory AppConfig.fromEnv() {
    const baseUrl = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'https://dev.doctorstroy.ru/api/v1',
    );
    return AppConfig(env: AppEnv.current, baseUrl: baseUrl);
  }

  final AppEnv env;
  final String baseUrl;
  final Duration connectTimeout;
  final Duration receiveTimeout;
  final Duration sendTimeout;
  final int defaultPageSize;
  final int maxPageSize;
  final int reviewMaxPageSize;
  final Duration cacheTtl;
  final Duration brandingCacheTtl;
  final Duration tokenRefreshSkew;
}

final appConfigProvider = Provider<AppConfig>((ref) => AppConfig.fromEnv());
