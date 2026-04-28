import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/router/auth_state_provider.dart';

/// [Listenable] bridge: fires `notifyListeners` on auth-state changes so
/// `GoRouter.refreshListenable` re-evaluates redirects.
class RouterRefreshNotifier extends ChangeNotifier {
  RouterRefreshNotifier(Ref ref) {
    ref.listen<MinimalAuthState>(
      minimalAuthStateProvider,
      (_, __) => notifyListeners(),
    );
  }
}
