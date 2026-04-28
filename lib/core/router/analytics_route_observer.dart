import 'package:flutter/widgets.dart';

/// No-op [NavigatorObserver]. Block 22 will wire Firebase Analytics
/// `logScreenView` here.
class AnalyticsRouteObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    // TODO(block22): analytics.logScreenView(route.settings.name)
    super.didPush(route, previousRoute);
  }
}
