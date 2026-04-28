import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum ConnectivityStatus { online, offline }

ConnectivityStatus _statusFrom(List<ConnectivityResult> results) {
  if (results.isEmpty) return ConnectivityStatus.offline;
  if (results.length == 1 && results.first == ConnectivityResult.none) {
    return ConnectivityStatus.offline;
  }
  return ConnectivityStatus.online;
}

/// Wrapper around `connectivity_plus` producing a simple online/offline
/// status stream.
class ConnectivityService {
  ConnectivityService([Connectivity? connectivity])
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  Stream<ConnectivityStatus> get stream =>
      _connectivity.onConnectivityChanged.map(_statusFrom);

  Future<bool> isOnline() async {
    final results = await _connectivity.checkConnectivity();
    return _statusFrom(results) == ConnectivityStatus.online;
  }
}

final connectivityServiceProvider =
    Provider<ConnectivityService>((ref) => ConnectivityService());

final connectivityStatusProvider = StreamProvider<ConnectivityStatus>((ref) {
  final svc = ref.watch(connectivityServiceProvider);
  return svc.stream;
});
