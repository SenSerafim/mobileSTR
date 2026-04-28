import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/router/auth_state_provider.dart';
import 'package:str_mobile/features/cart/cart_feature.dart';
import 'package:str_mobile/features/requests/requests_feature.dart';
import 'package:str_mobile/shared/domain/pagination.dart';

/// Aggregated statistics shown in the profile hero strip.
///
/// One round-trip per source (requests + orders), computed on the client
/// to avoid adding a new backend endpoint. Pagination is capped at 50 —
/// good enough for the "12 заказов / 1 в работе" badge UX without paying
/// for the full history when the user just opens their profile.
@immutable
class MyProfileStats {
  const MyProfileStats({
    required this.totalRequests,
    required this.totalOrders,
    required this.activeRequests,
    required this.completedRequests,
  });

  final int totalRequests;
  final int totalOrders;
  final int activeRequests;
  final int completedRequests;

  int get totalAll => totalRequests + totalOrders;
}

final myProfileStatsProvider = FutureProvider<MyProfileStats>((ref) async {
  // Don't even try when the user is not logged in — the gateway will 401
  // and noise the logs. Returns an empty snapshot the UI can render as "—".
  if (ref.watch(minimalAuthStateProvider) !=
      MinimalAuthState.authenticated) {
    return const MyProfileStats(
      totalRequests: 0,
      totalOrders: 0,
      activeRequests: 0,
      completedRequests: 0,
    );
  }

  final requestsDs = ref.watch(requestsRemoteDatasourceProvider);
  final ordersDs = ref.watch(ordersRemoteDatasourceProvider);

  // Fire both round-trips in parallel; either failure should not poison
  // the whole strip — partial data is more useful than nothing.
  final results = await Future.wait<Object?>([
    requestsDs
        .myRequests(page: 1, limit: 50)
        .then<Object?>((v) => v)
        .catchError((Object _) => null),
    ordersDs
        .myOrders(page: 1, limit: 50)
        .then<Object?>((v) => v)
        .catchError((Object _) => null),
  ]);

  final reqPage = results[0];
  final orderPage = results[1];

  final reqList = reqPage is Pagination<ServiceRequest>
      ? reqPage.data
      : const <ServiceRequest>[];
  final reqMeta = reqPage is Pagination<ServiceRequest>
      ? reqPage.meta.total
      : 0;
  final orderMeta = orderPage is Pagination<CustomerOrder>
      ? orderPage.meta.total
      : 0;

  final active = reqList.where((ServiceRequest r) => r.isActive).length;
  final completed = reqList.where((ServiceRequest r) => r.isCompleted).length;

  return MyProfileStats(
    totalRequests: reqMeta,
    totalOrders: orderMeta,
    activeRequests: active,
    completedRequests: completed,
  );
});

/// The most recent active request, used by `ActiveOrderCard` on the profile
/// to surface "what's happening right now". Returns `null` when nothing
/// is in flight — caller should hide the section.
final activeRequestProvider = FutureProvider<ServiceRequest?>((ref) async {
  if (ref.watch(minimalAuthStateProvider) !=
      MinimalAuthState.authenticated) {
    return null;
  }
  final ds = ref.watch(requestsRemoteDatasourceProvider);
  try {
    final page = await ds.myRequests(page: 1, limit: 5);
    final active = page.data.where((r) => r.isActive).toList();
    if (active.isEmpty) return null;
    // Already sorted by backend (newest first); take the freshest.
    return active.first;
  } on Object {
    return null;
  }
});
