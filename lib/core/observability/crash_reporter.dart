import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Abstraction over a crash / error reporting backend.
///
/// The project ships with [ConsoleCrashReporter] by default. When Firebase
/// is wired up (currently planned only for push notifications, but
/// Crashlytics is on the same SDK), swap in a `FirebaseCrashlyticsReporter`
/// by overriding [crashReporterProvider] in `main.dart`. Call sites stay
/// unchanged.
abstract class CrashReporter {
  /// Called by the Flutter framework for widget build / layout / paint
  /// errors.
  void recordFlutterError(FlutterErrorDetails details);

  /// Called for any async / uncaught error captured via [runZonedGuarded]
  /// or `PlatformDispatcher.instance.onError`.
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    bool fatal = false,
    String? reason,
    Map<String, Object?>? metadata,
  });

  /// Wires `FlutterError.onError` and `PlatformDispatcher.onError` to this
  /// reporter. Safe to call multiple times — subsequent calls replace the
  /// previous hooks.
  void install() {
    FlutterError.onError = recordFlutterError;
    PlatformDispatcher.instance.onError = (error, stack) {
      recordError(error, stack, fatal: true);
      return true;
    };
  }
}

/// Default implementation — prints a formatted stack trace in debug mode
/// and no-ops in release (to avoid leaking details to device logs).
class ConsoleCrashReporter implements CrashReporter {
  const ConsoleCrashReporter();

  @override
  void recordFlutterError(FlutterErrorDetails details) {
    if (kDebugMode) {
      FlutterError.presentError(details);
    }
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    bool fatal = false,
    String? reason,
    Map<String, Object?>? metadata,
  }) async {
    if (kDebugMode) {
      final meta = metadata == null ? '' : ' metadata=$metadata';
      debugPrintStack(
        stackTrace: stack,
        label:
            '${fatal ? 'FATAL' : 'ERROR'}${reason != null ? ' [$reason]' : ''}$meta: $error',
      );
    }
  }

  @override
  void install() {
    FlutterError.onError = recordFlutterError;
    PlatformDispatcher.instance.onError = (error, stack) {
      recordError(error, stack, fatal: true);
      return true;
    };
  }
}

/// Overridden in `main.dart` before `runApp` if a richer reporter (e.g.
/// Firebase Crashlytics) becomes available. Feature code reads the reporter
/// via `ref.read(crashReporterProvider).recordError(...)`.
final crashReporterProvider = Provider<CrashReporter>(
  (ref) => const ConsoleCrashReporter(),
);
