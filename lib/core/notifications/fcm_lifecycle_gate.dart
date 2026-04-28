import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/notifications/fcm_providers.dart';
import 'package:str_mobile/core/router/auth_state_provider.dart';

/// Виджет-прослойка, которая реагирует на изменения `minimalAuthStateProvider`
/// и вызывает `FcmService.init` / `FcmService.onLogout`.
///
/// Размещается внутри `MaterialApp.router`, чтобы `ref.listen` имел валидный
/// `context`. Паттерн `ref.listen` внутри `build` — тот же, что использует
/// `lib/core/router/router_refresh_notifier.dart` для отслеживания auth-state.
///
/// Cold-start: если refresh-token уже в secure storage, `MinimalAuthState`
/// инициализируется в `.authenticated` ещё до того, как `ref.listen`
/// зарегистрирован. Чтобы не пропустить этот случай, в `initState` делаем
/// разовую проверку текущего состояния и дёргаем init, если юзер уже вошёл.
class FcmLifecycleGate extends ConsumerStatefulWidget {
  const FcmLifecycleGate({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<FcmLifecycleGate> createState() => _FcmLifecycleGateState();
}

class _FcmLifecycleGateState extends ConsumerState<FcmLifecycleGate> {
  static const _firebaseEnabled = bool.fromEnvironment('FIREBASE_ENABLED');

  bool _lastWasAuth = false;

  @override
  void initState() {
    super.initState();
    if (!_firebaseEnabled) return;
    // Даём первому frame'у отрисоваться, только потом дёргаем FCM.init —
    // чтобы зарегистрация устройства не блокировала перерисовку.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final current = ref.read(minimalAuthStateProvider);
      if (current == MinimalAuthState.authenticated) {
        _lastWasAuth = true;
        unawaited(ref.read(fcmServiceProvider).init());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_firebaseEnabled) {
      ref.listen<MinimalAuthState>(minimalAuthStateProvider, (prev, next) {
        final wasAuth = _lastWasAuth;
        final isAuth = next == MinimalAuthState.authenticated;
        _lastWasAuth = isAuth;

        if (isAuth == wasAuth) return;

        final fcm = ref.read(fcmServiceProvider);
        if (isAuth) {
          // Login event.
          unawaited(fcm.init());
        } else {
          // Logout event.
          unawaited(fcm.onLogout());
        }
      });
    }

    return widget.child;
  }
}
