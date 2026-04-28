import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/features/branding/data/repositories/branding_repository_impl.dart';
import 'package:str_mobile/features/branding/domain/entities/branding.dart';

/// Resolves branding from backend, falling back to [Branding.fallback] on
/// any failure. App never crashes on branding errors.
///
/// `keepAlive` prevents a second `/config/branding` call every time the
/// widget tree stops watching (e.g. tab switch disposes the listener).
final brandingProvider = FutureProvider<Branding>((ref) async {
  ref.keepAlive();
  final repo = ref.watch(brandingRepositoryProvider);
  final result = await repo.get();
  return result.fold(
    (_) => Branding.fallback(),
    (branding) => branding,
  );
});
