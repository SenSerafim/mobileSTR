import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/router/analytics_route_observer.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/router/auth_state_provider.dart';
import 'package:str_mobile/core/router/router_refresh_notifier.dart';
import 'package:str_mobile/core/storage/prefs.dart';
import 'package:str_mobile/core/widgets/app_bottom_nav.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/features/auth/auth_feature.dart';
import 'package:str_mobile/features/bootstrap/presentation/splash_page.dart';
import 'package:str_mobile/features/cart/cart_feature.dart';
import 'package:str_mobile/features/catalog/catalog_feature.dart';
import 'package:str_mobile/features/chat/chat_feature.dart';
import 'package:str_mobile/features/geo/geo_feature.dart';
import 'package:str_mobile/features/home/home_feature.dart';
import 'package:str_mobile/features/leads/leads_feature.dart';
import 'package:str_mobile/features/master_cabinet/master_cabinet_feature.dart';
import 'package:str_mobile/features/masters/masters_feature.dart';
import 'package:str_mobile/features/notifications/notifications_feature.dart';
import 'package:str_mobile/features/profile/profile_feature.dart';
import 'package:str_mobile/features/rental/presentation/pages/rental_branch_page.dart';
import 'package:str_mobile/features/rental/rental_feature.dart';
import 'package:str_mobile/features/requests/requests_feature.dart';
import 'package:str_mobile/features/reviews/reviews_feature.dart';
import 'package:str_mobile/features/stubs.dart';
import 'package:str_mobile/shared/widgets/app_error_view.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellHomeKey = GlobalKey<NavigatorState>();
final _shellCatalogKey = GlobalKey<NavigatorState>();
final _shellRequestsKey = GlobalKey<NavigatorState>();
final _shellChatKey = GlobalKey<NavigatorState>();
final _shellProfileKey = GlobalKey<NavigatorState>();

final _masterDashboardKey = GlobalKey<NavigatorState>();
final _masterRequestsKey = GlobalKey<NavigatorState>();
final _masterShopKey = GlobalKey<NavigatorState>();
final _masterNotifKey = GlobalKey<NavigatorState>();
final _masterProfileKey = GlobalKey<NavigatorState>();

GoRouter buildRouter(Ref ref) {
  final refresh = RouterRefreshNotifier(ref);
  final prefs = ref.read(prefsProvider);
  late final GoRouter router;
  router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppRoutes.splashPath,
    refreshListenable: refresh,
    observers: [AnalyticsRouteObserver()],
    redirect: (context, state) => _globalRedirect(ref, state),
    errorBuilder: (context, state) => AppScaffold(
      appBar: AppBar(title: const Text('Ошибка')),
      body: AppErrorView(
        message: state.error?.toString() ?? 'Страница не найдена',
        onRetry: () => context.goNamed(AppRoutes.homeName),
      ),
    ),
    routes: [
      GoRoute(
        path: AppRoutes.splashPath,
        name: AppRoutes.splashName,
        builder: (_, __) => const SplashPage(),
      ),
      GoRoute(
        path: AppRoutes.onboardingPath,
        name: AppRoutes.onboardingName,
        builder: (_, __) => const OnboardingPage(),
      ),
      GoRoute(
        path: AppRoutes.cityPickerPath,
        name: AppRoutes.cityPickerName,
        builder: (_, __) => const GeoCityPickerPage(),
      ),

      // ── Auth ──
      GoRoute(
        path: AppRoutes.authLoginPath,
        name: AppRoutes.authLoginName,
        builder: (_, __) => const AuthLoginPage(),
      ),
      GoRoute(
        path: AppRoutes.authSmsPhonePath,
        name: AppRoutes.authSmsPhoneName,
        builder: (_, state) => AuthSmsPhonePage(
          role: state.uri.queryParameters['as'] == 'master'
              ? AuthRoleMode.master
              : AuthRoleMode.user,
        ),
      ),
      GoRoute(
        path: AppRoutes.authSmsCodePath,
        name: AppRoutes.authSmsCodeName,
        builder: (_, state) => AuthSmsCodePage(
          phone: state.uri.queryParameters['phone'] ?? '',
          expectedMode: state.uri.queryParameters['as'] == 'master'
              ? AuthRoleMode.master
              : AuthRoleMode.user,
        ),
      ),
      GoRoute(
        path: AppRoutes.authRegisterPath,
        name: AppRoutes.authRegisterName,
        builder: (_, __) => const AuthRegisterPage(),
      ),
      GoRoute(
        path: AppRoutes.authForgotPath,
        name: AppRoutes.authForgotName,
        builder: (_, __) => const AuthForgotPage(),
      ),
      GoRoute(
        path: AppRoutes.authResetPath,
        name: AppRoutes.authResetName,
        builder: (_, state) => AuthResetPage(
          phone: state.uri.queryParameters['phone'] ?? '',
        ),
      ),

      // ── Legal / Callback / Become Master ──
      GoRoute(
        path: AppRoutes.legalOfferPath,
        name: AppRoutes.legalOfferName,
        builder: (_, __) => const LegalOfferPage(),
      ),
      GoRoute(
        path: AppRoutes.legalPrivacyPath,
        name: AppRoutes.legalPrivacyName,
        builder: (_, __) => const LegalPrivacyPage(),
      ),
      GoRoute(
        path: AppRoutes.callbackPath,
        name: AppRoutes.callbackName,
        builder: (_, __) => const CallbackFeaturePage(),
      ),
      GoRoute(
        path: AppRoutes.becomeMasterPath,
        name: AppRoutes.becomeMasterName,
        builder: (_, __) => const BecomeMasterFeaturePage(),
      ),

      // ── Shell (5 branches bottom nav) ──
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => _ClientShellScaffold(shell: shell),
        branches: [
          StatefulShellBranch(
            navigatorKey: _shellHomeKey,
            routes: [
              GoRoute(
                path: AppRoutes.homePath,
                name: AppRoutes.homeName,
                builder: (_, __) => const HomeFeaturePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellCatalogKey,
            routes: [
              GoRoute(
                path: AppRoutes.catalogPath,
                name: AppRoutes.catalogName,
                builder: (_, __) => const CatalogRootPage(),
                routes: [
                  GoRoute(
                    path: ':slug',
                    name: AppRoutes.catalogCategoryName,
                    builder: (_, state) => CategoryPage(
                      slug: state.pathParameters['slug']!,
                    ),
                    routes: [
                      GoRoute(
                        path: ':id',
                        name: AppRoutes.catalogProductName,
                        builder: (_, state) => OfferDetailPage(
                          id: state.pathParameters['id']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellRequestsKey,
            routes: [
              GoRoute(
                path: AppRoutes.requestsPath,
                name: AppRoutes.requestsName,
                builder: (_, __) => const RequestsFeaturePage(),
                routes: [
                  GoRoute(
                    path: ':id',
                    name: AppRoutes.requestDetailName,
                    builder: (_, state) => RequestDetailFeaturePage(
                      id: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellChatKey,
            routes: [
              GoRoute(
                path: AppRoutes.chatPath,
                name: AppRoutes.chatName,
                builder: (_, __) => const ChatRoomsFeaturePage(),
                routes: [
                  GoRoute(
                    path: ':roomId',
                    name: AppRoutes.chatRoomName,
                    builder: (_, state) => ChatRoomFeaturePage(
                      roomId: state.pathParameters['roomId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellProfileKey,
            routes: [
              GoRoute(
                path: AppRoutes.profilePath,
                name: AppRoutes.profileName,
                builder: (_, __) => const ProfileFeaturePage(),
              ),
            ],
          ),
        ],
      ),

      // ── Master cabinet shell (5 branches) ──
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppScaffold(
          body: shell,
          bottomNavigationBar: MasterBottomNav(shell: shell),
        ),
        branches: [
          StatefulShellBranch(
            navigatorKey: _masterDashboardKey,
            routes: [
              GoRoute(
                path: AppRoutes.masterDashboardPath,
                name: AppRoutes.masterDashboardName,
                builder: (_, __) => const MasterDashboardPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _masterRequestsKey,
            routes: [
              GoRoute(
                path: AppRoutes.masterRequestsPath,
                name: AppRoutes.masterRequestsName,
                builder: (_, __) => const MasterRequestsPage(),
                routes: [
                  GoRoute(
                    path: ':id',
                    name: AppRoutes.masterRequestDetailName,
                    builder: (_, state) => MasterRequestDetailPage(
                      id: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _masterShopKey,
            routes: [
              GoRoute(
                path: AppRoutes.masterShopPath,
                name: AppRoutes.masterShopName,
                builder: (_, __) => const MasterShoppingPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _masterNotifKey,
            routes: [
              GoRoute(
                path: AppRoutes.masterNotificationsPath,
                name: AppRoutes.masterNotificationsName,
                builder: (_, __) => const MasterNotificationsHubPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _masterProfileKey,
            routes: [
              GoRoute(
                path: AppRoutes.masterProfilePath,
                name: AppRoutes.masterProfileName,
                builder: (_, __) => const MasterProfilePage(),
                routes: [
                  GoRoute(
                    path: 'edit',
                    name: AppRoutes.masterProfileEditName,
                    builder: (_, __) => const MasterProfileEditPage(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.masterPortfolioPath,
        name: AppRoutes.masterPortfolioName,
        builder: (_, __) => const MasterPortfolioPage(),
      ),
      GoRoute(
        path: AppRoutes.masterSchedulePath,
        name: AppRoutes.masterScheduleName,
        builder: (_, __) => const MasterSchedulePage(),
      ),
      GoRoute(
        path: AppRoutes.masterReviewsPath,
        name: AppRoutes.masterReviewsName,
        builder: (_, __) => const MasterReviewsPage(),
      ),
      GoRoute(
        path: AppRoutes.masterOrdersPath,
        name: AppRoutes.masterOrdersName,
        builder: (_, __) => const MasterOrdersPage(),
      ),
      GoRoute(
        path: AppRoutes.masterAnalyticsPath,
        name: AppRoutes.masterAnalyticsName,
        builder: (_, __) => const MasterAnalyticsPage(),
      ),
      GoRoute(
        path: AppRoutes.masterVerificationPath,
        name: AppRoutes.masterVerificationName,
        builder: (_, __) => const MasterVerificationPage(),
      ),
      GoRoute(
        path: AppRoutes.masterSupportPath,
        name: AppRoutes.masterSupportName,
        builder: (_, __) => const MasterSupportPage(),
      ),
      // Чат для мастера — standalone (доступен из «Уведомлений» по кнопке).
      GoRoute(
        path: AppRoutes.masterChatPath,
        name: AppRoutes.masterChatName,
        builder: (_, __) => const ChatRoomsFeaturePage(),
      ),
      GoRoute(
        path: AppRoutes.masterChatRoomPath,
        name: AppRoutes.masterChatRoomName,
        builder: (_, state) => ChatRoomFeaturePage(
          roomId: state.pathParameters['roomId']!,
        ),
      ),

      // ── Standalone (outside shell) ──
      GoRoute(
        path: AppRoutes.searchPath,
        name: AppRoutes.searchName,
        builder: (_, __) => const SearchPage(),
      ),
      GoRoute(
        path: AppRoutes.offerDetailPath,
        name: AppRoutes.offerDetailName,
        builder: (_, state) => OfferDetailPage(
          id: state.pathParameters['id']!,
        ),
      ),
      // Direct request to a specific master. Master id and name come via
      // query params; missing both implicitly degrades to the general flow,
      // but the canonical entry-point for that case is
      // [AppRoutes.requestCreateGeneralPath].
      GoRoute(
        path: AppRoutes.requestCreatePath,
        name: AppRoutes.requestCreateName,
        builder: (_, state) {
          final q = state.uri.queryParameters;
          return CreateRequestPage(
            preselectedMasterId: q['master'],
            preselectedMasterName: q['masterName'],
            preselectedSpecialization: q['specialization'],
          );
        },
      ),
      // General request — backend dispatcher picks a master. When
      // `?specialization=…` is present the picker is hidden so the user
      // can't re-pick.
      GoRoute(
        path: AppRoutes.requestCreateGeneralPath,
        name: AppRoutes.requestCreateGeneralName,
        builder: (_, state) {
          final spec = state.uri.queryParameters['specialization'];
          return CreateRequestPage(
            preselectedSpecialization: spec,
            lockSpecialization: spec != null && spec.isNotEmpty,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.cartPath,
        name: AppRoutes.cartName,
        builder: (_, __) => const CartFeaturePage(),
      ),
      GoRoute(
        path: AppRoutes.checkoutPath,
        name: AppRoutes.checkoutName,
        builder: (_, __) => const CheckoutFeaturePage(),
      ),
      GoRoute(
        path: AppRoutes.ordersPath,
        name: AppRoutes.ordersName,
        builder: (_, __) => const OrdersFeaturePage(),
      ),
      GoRoute(
        path: AppRoutes.orderDetailPath,
        name: AppRoutes.orderDetailName,
        builder: (_, state) => OrderDetailFeaturePage(
          id: state.pathParameters['id']!,
        ),
      ),
      // Unified rental hub — landing page with two sections (tools +
      // equipment) and an auto-match CTA. Replaces the direct-to-form
      // entry-points for tile-based browsing while keeping the legacy
      // `/rentals/equipment` and `/rentals/tools` paths working for
      // deep-links from master cabinet and old session restores.
      GoRoute(
        path: AppRoutes.rentalBranchPath,
        name: AppRoutes.rentalBranchName,
        builder: (_, __) => const RentalBranchPage(),
      ),
      GoRoute(
        path: AppRoutes.rentalGeneralPath,
        name: AppRoutes.rentalGeneralName,
        builder: (_, __) => const RentalGeneralPage(),
      ),
      GoRoute(
        path: AppRoutes.rentalTypePath,
        name: AppRoutes.rentalTypeName,
        builder: (_, state) => RentalTypePage(
          type: Uri.decodeComponent(state.pathParameters['type']!),
        ),
      ),
      GoRoute(
        path: AppRoutes.rentalEquipmentPath,
        name: AppRoutes.rentalEquipmentName,
        builder: (_, __) => const RentalEquipmentFeaturePage(),
      ),
      GoRoute(
        path: AppRoutes.rentalToolsPath,
        name: AppRoutes.rentalToolsName,
        builder: (_, __) => const RentalToolsFeaturePage(),
      ),
      GoRoute(
        path: AppRoutes.mastersPath,
        name: AppRoutes.mastersName,
        builder: (_, __) => const MastersFeaturePage(),
      ),
      GoRoute(
        path: AppRoutes.specializationPath,
        name: AppRoutes.specializationName,
        builder: (_, state) => MastersBySpecializationPage(
          name: Uri.decodeComponent(state.pathParameters['name']!),
        ),
      ),
      GoRoute(
        path: AppRoutes.masterDetailPath,
        name: AppRoutes.masterDetailName,
        builder: (_, state) => MasterDetailFeaturePage(
          id: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: AppRoutes.publicReviewsPath,
        name: AppRoutes.publicReviewsName,
        builder: (_, __) => const PublicReviewsFeedPage(),
      ),
      GoRoute(
        path: AppRoutes.submitReviewPath,
        name: AppRoutes.submitReviewName,
        builder: (_, state) => SubmitReviewFeaturePage(
          requestId: state.pathParameters['requestId']!,
        ),
      ),
      GoRoute(
        path: AppRoutes.notificationsPath,
        name: AppRoutes.notificationsName,
        builder: (_, __) => const NotificationsFeaturePage(),
      ),
      GoRoute(
        path: AppRoutes.editProfilePath,
        name: AppRoutes.editProfileName,
        builder: (_, __) => const EditProfileFeaturePage(),
      ),
      GoRoute(
        path: AppRoutes.addressesPath,
        name: AppRoutes.addressesName,
        builder: (_, __) => const AddressesFeaturePage(),
      ),
      GoRoute(
        path: AppRoutes.favoritesPath,
        name: AppRoutes.favoritesName,
        builder: (_, __) => const FavoritesFeaturePage(),
      ),
      GoRoute(
        path: AppRoutes.settingsPath,
        name: AppRoutes.settingsName,
        builder: (_, __) => const SettingsFeaturePage(),
      ),
      GoRoute(
        path: AppRoutes.changePasswordPath,
        name: AppRoutes.changePasswordName,
        builder: (_, __) => const AuthChangePasswordPage(),
      ),
    ],
  );

  // Persist the current location on every navigation. On a cold restart
  // _globalRedirect reads `prefs.lastRoute` to resume on the same screen
  // instead of dumping the user back to the role landing page.
  router.routeInformationProvider.addListener(() {
    final loc = router.routeInformationProvider.value.uri.toString();
    if (_isResumableRoute(loc)) {
      prefs.lastRoute = loc;
    }
  });

  return router;
}

/// Routes that should NOT be resumed on cold start.
///
/// - splash / onboarding / city-picker / auth — bootstrap-only screens.
/// - `/error` — transient.
/// - empty/`/` — redundant with role landing.
bool _isResumableRoute(String location) {
  if (location.isEmpty || location == '/') return false;
  if (location.startsWith(AppRoutes.splashPath)) return false;
  if (location.startsWith(AppRoutes.onboardingPath)) return false;
  if (location.startsWith(AppRoutes.cityPickerPath)) return false;
  if (location.startsWith('/auth/')) return false;
  return true;
}

String? _globalRedirect(Ref ref, GoRouterState state) {
  final currentPath = state.matchedLocation;
  final authState = ref.read(minimalAuthStateProvider);
  final prefs = ref.read(prefsProvider);

  // 1. Auth state not yet resolved → hold on splash.
  if (authState == MinimalAuthState.unknown) {
    return currentPath == AppRoutes.splashPath ? null : AppRoutes.splashPath;
  }

  final onSplash = currentPath == AppRoutes.splashPath;
  final onOnboarding = currentPath == AppRoutes.onboardingPath;
  final onCityPicker = currentPath == AppRoutes.cityPickerPath;

  // 2. First-run onboarding.
  if (!prefs.firstRunDone) {
    if (onOnboarding) return null;
    // Splash drops straight into onboarding on first launch.
    return AppRoutes.onboardingPath;
  }

  // 3. City must be picked for authenticated sessions. Unauthenticated
  // users pass through freely — the register page handles city resolution
  // (auto-detect + full-page picker) as part of sign-up. This keeps the
  // onboarding → login flow linear instead of forcing a picker step.
  final hasCity = prefs.cityId != null && prefs.cityId!.isNotEmpty;
  if (authState == MinimalAuthState.authenticated && !hasCity) {
    if (onCityPicker) return null;
    return AppRoutes.cityPickerPath;
  }

  // 4. Auth guard for protected routes.
  if (authState == MinimalAuthState.unauthenticated &&
      !AppRoutes.isPublic(currentPath)) {
    final returnTo = Uri.encodeQueryComponent(currentPath);
    return '${AppRoutes.authLoginPath}?returnTo=$returnTo';
  }

  // 5. Authenticated user shouldn't sit on auth screens.
  if (authState == MinimalAuthState.authenticated &&
      currentPath.startsWith('/auth/')) {
    return _landingForRole(prefs);
  }

  // 6. Splash has done its job — move on. Prefer the last visited route
  // for authenticated sessions so a swipe-killed app resumes where the
  // user left off; fall back to the role landing page on first run or
  // when the saved route is no longer allowed for the current role.
  if (onSplash) {
    if (authState == MinimalAuthState.authenticated) {
      final saved = prefs.lastRoute;
      if (saved != null &&
          saved.isNotEmpty &&
          _isAllowedForRole(saved, prefs)) {
        return saved;
      }
    }
    return _landingForRole(prefs);
  }

  // 7. Role-based guard between client shell and master shell.
  if (authState == MinimalAuthState.authenticated) {
    final role = prefs.userRole;
    if (role == 'master' && _isClientShellPath(currentPath)) {
      return _landingForRole(prefs);
    }
    // `/master/...` is the master cabinet prefix; `/masters` and
    // `/masters/:id` are the PUBLIC client-side listing + detail and must
    // stay reachable by any role. Match the trailing slash so we don't
    // accidentally redirect `/masters/<uuid>` back to home.
    if (role != 'master' && _isMasterCabinetPath(currentPath)) {
      return AppRoutes.homePath;
    }
  }

  return null;
}

String _landingForRole(Prefs prefs) {
  final role = prefs.userRole;
  if (role == 'master') {
    final v = prefs.masterVerification;
    if (v == 'active') return AppRoutes.masterDashboardPath;
    return AppRoutes.masterVerificationPath;
  }
  return AppRoutes.homePath;
}

bool _isClientShellPath(String path) {
  // Каталог/корзина/чекаут/заказы материалов открыты обеим ролям —
  // мастер тоже покупает инструмент и стройматериалы.
  return path == AppRoutes.homePath ||
      path.startsWith('/requests') ||
      path.startsWith('/chat') ||
      path == AppRoutes.profilePath;
}

/// True only for routes under the master cabinet (`/master/...`). Never
/// matches `/masters` or `/masters/:id` — those are public client pages.
bool _isMasterCabinetPath(String path) {
  return path == '/master' || path.startsWith('/master/');
}

/// Cheap pre-check before resuming the saved route on cold start.
/// Mirrors the role gate from rule 7 of `_globalRedirect` so we don't
/// hand a master back into the client shell or vice versa.
bool _isAllowedForRole(String location, Prefs prefs) {
  // Strip query for path-only comparisons.
  final path = Uri.tryParse(location)?.path ?? location;
  if (path.isEmpty) return false;

  // Bootstrap screens are never resumed.
  if (path == AppRoutes.splashPath ||
      path == AppRoutes.onboardingPath ||
      path == AppRoutes.cityPickerPath ||
      path.startsWith('/auth/')) {
    return false;
  }

  final role = prefs.userRole;
  if (role == 'master') {
    if (_isClientShellPath(path)) return false;
  } else {
    if (_isMasterCabinetPath(path)) return false;
  }
  return true;
}

/// Скаффолд клиентского shell. Прячет нижний таббар для мастеров —
/// мастер проваливается в /catalog (общий с клиентом каталог), и в этот
/// момент должен видеть полноэкранный каталог + плавающую кнопку
/// «вернуться в кабинет», а не client tab bar, который сбивает с толку.
class _ClientShellScaffold extends ConsumerWidget {
  const _ClientShellScaffold({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(prefsProvider).userRole;
    final isMaster = role == 'master';
    return AppScaffold(
      body: isMaster
          ? Stack(
              children: [
                Positioned.fill(child: shell),
                const _MasterBackToCabinetFab(),
              ],
            )
          : shell,
      bottomNavigationBar: isMaster ? null : AppBottomNav(shell: shell),
    );
  }
}

/// Плавающая кнопка «← Кабинет» в левом верхнем углу для мастера,
/// который зашёл в общий /catalog. Возвращает в /master/dashboard.
class _MasterBackToCabinetFab extends StatelessWidget {
  const _MasterBackToCabinetFab();

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 12,
      right: 16,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => context.goNamed(AppRoutes.masterDashboardName),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1A1A),
              borderRadius: BorderRadius.circular(999),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.arrow_back_rounded,
                  size: 16,
                  color: Color(0xFFEDE939),
                ),
                SizedBox(width: 6),
                Text(
                  'Кабинет',
                  style: TextStyle(
                    color: Color(0xFFEDE939),
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final routerProvider = Provider<GoRouter>((ref) => buildRouter(ref));
