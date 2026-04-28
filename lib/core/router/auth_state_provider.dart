import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/network/interceptors/auth_interceptor.dart';
import 'package:str_mobile/core/network/token_store.dart';

/// Minimal auth state, used by Block 5 router. Block 8 will replace with
/// full `AuthController` but keep the same public interface.
enum MinimalAuthState { unknown, unauthenticated, authenticated }

class MinimalAuthStateNotifier extends StateNotifier<MinimalAuthState> {
  MinimalAuthStateNotifier(this._tokenStore, this._authFailed)
      : super(MinimalAuthState.unknown) {
    _sub = _authFailed.stream.listen((_) => markUnauthenticated());
  }

  final TokenStore _tokenStore;
  final StreamController<void> _authFailed;
  StreamSubscription<void>? _sub;

  Future<void> init() async {
    try {
      final refresh = await _tokenStore.readRefresh();
      if (refresh != null && refresh.isNotEmpty) {
        state = MinimalAuthState.authenticated;
      } else {
        state = MinimalAuthState.unauthenticated;
      }
    } on Object catch (_) {
      state = MinimalAuthState.unauthenticated;
    }
  }

  void markAuthenticated() {
    state = MinimalAuthState.authenticated;
  }

  Future<void> markUnauthenticated() async {
    await _tokenStore.clear();
    state = MinimalAuthState.unauthenticated;
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

final minimalAuthStateProvider =
    StateNotifierProvider<MinimalAuthStateNotifier, MinimalAuthState>(
  (ref) => MinimalAuthStateNotifier(
    ref.watch(tokenStoreProvider),
    ref.watch(authFailedProvider),
  ),
);
