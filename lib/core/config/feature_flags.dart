import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Feature flags driven by `--dart-define=ENABLE_<FLAG>=true|false`.
///
/// Flags land here only when they actually gate code paths. Cert pinning
/// and screen-secure were removed — they were declared but never read,
/// which creates a false sense of security. Re-introduce them together
/// with the real implementation (e.g. `IOHttpClientAdapter` pin check,
/// Android `FLAG_SECURE` platform channel).
@immutable
class FeatureFlags {
  const FeatureFlags({
    this.enablePayments = false,
    this.enableChat = true,
    this.enableRentals = true,
    this.enableBiometrics = false,
  });

  factory FeatureFlags.fromEnv() {
    return const FeatureFlags(
      enablePayments: bool.fromEnvironment('ENABLE_PAYMENTS'),
      enableChat: bool.fromEnvironment('ENABLE_CHAT', defaultValue: true),
      enableRentals: bool.fromEnvironment('ENABLE_RENTALS', defaultValue: true),
      enableBiometrics: bool.fromEnvironment('ENABLE_BIOMETRICS'),
    );
  }

  final bool enablePayments;
  final bool enableChat;
  final bool enableRentals;
  final bool enableBiometrics;
}

final featureFlagsProvider =
    Provider<FeatureFlags>((ref) => FeatureFlags.fromEnv());
