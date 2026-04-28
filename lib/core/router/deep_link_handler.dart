import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/router/app_router.dart';
import 'package:str_mobile/core/router/app_routes.dart';

/// Listens to incoming deep links and forwards them to GoRouter.
///
/// Schemes accepted: `stroyservice://...` (from branding default) and
/// `https://` (for universal links; Block 28).
class DeepLinkHandler {
  DeepLinkHandler({
    required GoRouter router,
    AppLinks? appLinks,
  })  : _router = router,
        _appLinks = appLinks ?? AppLinks();

  final GoRouter _router;
  final AppLinks _appLinks;
  StreamSubscription<Uri>? _sub;

  Future<void> init() async {
    try {
      final initial = await _appLinks.getInitialLink();
      if (initial != null) _handle(initial);
    } on Object catch (e) {
      if (kDebugMode) debugPrint('DeepLinkHandler initial: $e');
    }
    _sub = _appLinks.uriLinkStream.listen(_handle);
  }

  Future<void> dispose() async {
    await _sub?.cancel();
  }

  /// Public entry for non-app_links sources (FCM push, in-app notifications).
  /// Accepts a path-only or full-URI deeplink. Missing scheme is tolerated.
  void handleDeeplink(String deeplink) {
    if (deeplink.isEmpty) return;
    try {
      final uri = deeplink.contains('://')
          ? Uri.parse(deeplink)
          : Uri.parse(
              'stroyservice://${deeplink.startsWith('/') ? deeplink.substring(1) : deeplink}');
      _handle(uri);
    } on Object catch (e) {
      if (kDebugMode) debugPrint('DeepLinkHandler.handleDeeplink: $e');
    }
  }

  void _handle(Uri uri) {
    final segments = uri.pathSegments;
    if (segments.isEmpty) {
      _router.goNamed(AppRoutes.homeName);
      return;
    }

    switch (segments.first) {
      case 'requests':
        if (segments.length >= 2) {
          _router.go(AppRoutes.requestDetail(segments[1]));
        } else {
          _router.goNamed(AppRoutes.requestsName);
        }
      case 'orders':
        if (segments.length >= 2) {
          _router.go(AppRoutes.orderDetail(segments[1]));
        } else {
          _router.goNamed(AppRoutes.ordersName);
        }
      case 'masters':
        if (segments.length >= 2) {
          _router.go(AppRoutes.masterDetail(segments[1]));
        } else {
          _router.goNamed(AppRoutes.mastersName);
        }
      case 'catalog':
        if (segments.length >= 3) {
          _router.go(AppRoutes.catalogProduct(segments[1], segments[2]));
        } else if (segments.length >= 2) {
          _router.go(AppRoutes.catalogCategory(segments[1]));
        } else {
          _router.goNamed(AppRoutes.catalogName);
        }
      case 'chat':
        if (segments.length >= 2) {
          _router.go(AppRoutes.chatRoom(segments[1]));
        } else {
          _router.goNamed(AppRoutes.chatName);
        }
      case 'notifications':
        _router.goNamed(AppRoutes.notificationsName);
      case 'callback':
        _router.goNamed(AppRoutes.callbackName);
      default:
        _router.goNamed(AppRoutes.homeName);
    }
  }
}

/// Wires the [DeepLinkHandler] to the app-wide [GoRouter]. Created lazily on
/// first `ref.watch` from the root widget, which happens once after router
/// is built.
final deepLinkHandlerProvider = Provider<DeepLinkHandler>((ref) {
  final router = ref.watch(routerProvider);
  final handler = DeepLinkHandler(router: router);
  // Start listening immediately but don't block the widget tree.
  unawaited(handler.init());
  ref.onDispose(() => unawaited(handler.dispose()));
  return handler;
});
