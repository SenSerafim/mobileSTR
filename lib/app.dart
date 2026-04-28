import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/notifications/fcm_lifecycle_gate.dart';
import 'package:str_mobile/core/router/app_router.dart';
import 'package:str_mobile/core/router/deep_link_handler.dart';
import 'package:str_mobile/core/storage/city_change_invalidator.dart';
import 'package:str_mobile/core/storage/prefs.dart';
import 'package:str_mobile/core/theme/app_theme.dart';

/// Root widget. Reads router / theme / locale from Riverpod and mounts
/// the full `MaterialApp.router`.
class StrApp extends ConsumerWidget {
  const StrApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    // Eagerly create the deep link handler so that incoming URIs start
    // reaching GoRouter on the very first frame. Keep-alive is implicit —
    // the provider depends on `routerProvider` which lives for the whole
    // app, so this reference is never disposed until tear-down.
    ref
      ..watch(deepLinkHandlerProvider)
      // App-wide listener that resets every city-scoped cache when the
      // user picks a new city — see `city_change_invalidator.dart`.
      // Must be mounted before any city-scoped provider is read so the
      // listen ring is established for the lifetime of the session.
      ..watch(cityChangeInvalidatorProvider);

    return MaterialApp.router(
      title: 'STR Mobile',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      // MVP: Russian only. `localeProvider` kept for a future L10n phase but
      // no UI switcher is exposed until real EN translations land.
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      builder: (context, child) =>
          FcmLifecycleGate(child: child ?? const SizedBox.shrink()),
    );
  }
}
