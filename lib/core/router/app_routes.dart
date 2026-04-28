/// Single source of truth for navigation paths and route names.
///
/// Every `goNamed` / `pushNamed` call must use constants from this class.
/// No `Navigator.push` in feature code.
abstract class AppRoutes {
  // Pre-auth / bootstrap
  static const splashName = 'splash';
  static const splashPath = '/splash';

  static const onboardingName = 'onboarding';
  static const onboardingPath = '/onboarding';

  static const cityPickerName = 'city_picker';
  static const cityPickerPath = '/city-picker';

  // Auth
  static const authLoginName = 'auth_login';
  static const authLoginPath = '/auth/login';

  static const authSmsPhoneName = 'auth_sms_phone';
  static const authSmsPhonePath = '/auth/sms-phone';

  static const authSmsCodeName = 'auth_sms_code';
  static const authSmsCodePath = '/auth/sms-code';

  static const authRegisterName = 'auth_register';
  static const authRegisterPath = '/auth/register';

  static const authForgotName = 'auth_forgot';
  static const authForgotPath = '/auth/forgot';

  static const authResetName = 'auth_reset';
  static const authResetPath = '/auth/reset';

  // Shell (bottom nav)
  static const homeName = 'home';
  static const homePath = '/home';

  static const catalogName = 'catalog';
  static const catalogPath = '/catalog';

  static const catalogCategoryName = 'catalog_category';
  static const catalogCategoryPath = '/catalog/:slug';
  static String catalogCategory(String slug) => '/catalog/$slug';

  static const catalogProductName = 'catalog_product';
  static const catalogProductPath = '/catalog/:slug/:id';
  static String catalogProduct(String slug, String id) => '/catalog/$slug/$id';

  /// Masters filtered by a single specialization name (URL-encoded).
  /// Top-level path so it never collides with the `/catalog/:slug/:id` offer
  /// detail route or the `/masters/:id` master profile route.
  static const specializationName = 'specialization';
  static const specializationPath = '/specializations/:name';
  static String specialization(String name) =>
      '/specializations/${Uri.encodeComponent(name)}';

  static const searchName = 'search';
  static const searchPath = '/search';

  static const offerDetailName = 'offer_detail';
  static const offerDetailPath = '/offers/:id';
  static String offerDetail(String id) => '/offers/$id';

  static const requestsName = 'requests';
  static const requestsPath = '/requests';

  /// Direct request to a specific master. Master id and name are passed via
  /// query params (`?master=<uuid>&masterName=<urlEncoded>`); when both are
  /// missing the form silently degrades to the «general» mode but the canonical
  /// entrypoint for that case is [requestCreateGeneralPath].
  ///
  /// Path is `/new-request` (not `/requests/create`) on purpose — `/requests`
  /// is a shell branch with a `:id` child route; nesting under it would clash
  /// with the request-detail param matcher.
  static const requestCreateName = 'request_create';
  static const requestCreatePath = '/new-request';

  /// General request — no preselected master. Specialization can be pre-set
  /// via `?specialization=<urlEncoded>`; when present the form locks the spec
  /// picker and runs a city/specialization availability pre-check before
  /// submitting.
  static const requestCreateGeneralName = 'request_create_general';
  static const requestCreateGeneralPath = '/auto-match';

  static const requestDetailName = 'request_detail';
  static const requestDetailPath = '/requests/:id';
  static String requestDetail(String id) => '/requests/$id';

  static const chatName = 'chat';
  static const chatPath = '/chat';

  static const chatRoomName = 'chat_room';
  static const chatRoomPath = '/chat/:roomId';
  static String chatRoom(String roomId) => '/chat/$roomId';

  static const profileName = 'profile';
  static const profilePath = '/profile';

  // Outside shell
  static const cartName = 'cart';
  static const cartPath = '/cart';

  static const checkoutName = 'checkout';
  static const checkoutPath = '/checkout';

  static const ordersName = 'orders';
  static const ordersPath = '/orders';

  static const orderDetailName = 'order_detail';
  static const orderDetailPath = '/orders/:id';
  static String orderDetail(String id) => '/orders/$id';

  static const rentalEquipmentName = 'rental_equipment';
  static const rentalEquipmentPath = '/rentals/equipment';

  static const rentalToolsName = 'rental_tools';
  static const rentalToolsPath = '/rentals/tools';

  /// Unified rental hub — tiles for tools and heavy equipment, plus the
  /// «describe the task» CTA wired to [rentalGeneralPath]. Replaces direct
  /// links to the legacy [rentalEquipmentPath] / [rentalToolsPath] forms.
  static const rentalBranchName = 'rental_branch';
  static const rentalBranchPath = '/rentals';

  /// Single rental type — opens the generic form with the type locked. Used
  /// when the user taps a tile inside the rental hub.
  static const rentalTypeName = 'rental_type';
  static const rentalTypePath = '/rentals/type/:type';
  static String rentalType(String type) =>
      '/rentals/type/${Uri.encodeComponent(type)}';

  /// «I don't know what I need» rental form — opens the generic form without
  /// a locked type so the user can pick or describe in the comment field.
  static const rentalGeneralName = 'rental_general';
  static const rentalGeneralPath = '/rentals/general';

  static const mastersName = 'masters';
  static const mastersPath = '/masters';

  static const masterDetailName = 'master_detail';
  static const masterDetailPath = '/masters/:id';
  static String masterDetail(String id) => '/masters/$id';

  static const submitReviewName = 'submit_review';
  static const submitReviewPath = '/reviews/:requestId';
  static String submitReview(String requestId) => '/reviews/$requestId';

  static const publicReviewsName = 'public_reviews';
  static const publicReviewsPath = '/reviews-feed';

  static const notificationsName = 'notifications';
  static const notificationsPath = '/notifications';

  static const editProfileName = 'edit_profile';
  static const editProfilePath = '/profile/edit';

  static const addressesName = 'addresses';
  static const addressesPath = '/profile/addresses';

  static const favoritesName = 'favorites';
  static const favoritesPath = '/profile/favorites';

  static const settingsName = 'settings';
  static const settingsPath = '/profile/settings';

  static const changePasswordName = 'change_password';
  static const changePasswordPath = '/profile/change-password';

  static const legalOfferName = 'legal_offer';
  static const legalOfferPath = '/legal/offer';

  static const legalPrivacyName = 'legal_privacy';
  static const legalPrivacyPath = '/legal/privacy';

  static const callbackName = 'callback';
  static const callbackPath = '/callback';

  static const becomeMasterName = 'become_master';
  static const becomeMasterPath = '/become-master';

  // ── Master cabinet shell ──
  static const masterDashboardName = 'master_dashboard';
  static const masterDashboardPath = '/master/dashboard';

  static const masterRequestsName = 'master_requests';
  static const masterRequestsPath = '/master/requests';

  static const masterRequestDetailName = 'master_request_detail';
  static const masterRequestDetailPath = '/master/requests/:id';
  static String masterRequestDetail(String id) => '/master/requests/$id';

  static const masterChatName = 'master_chat';
  static const masterChatPath = '/master/chat';

  static const masterChatRoomName = 'master_chat_room';
  static const masterChatRoomPath = '/master/chat/:roomId';
  static String masterChatRoom(String roomId) => '/master/chat/$roomId';

  static const masterNotificationsName = 'master_notifications';
  static const masterNotificationsPath = '/master/notifications';

  static const masterProfileName = 'master_profile';
  static const masterProfilePath = '/master/profile';

  static const masterProfileEditName = 'master_profile_edit';
  static const masterProfileEditPath = '/master/profile/edit';

  static const masterPortfolioName = 'master_portfolio';
  static const masterPortfolioPath = '/master/portfolio';

  static const masterScheduleName = 'master_schedule';
  static const masterSchedulePath = '/master/schedule';

  static const masterReviewsName = 'master_reviews';
  static const masterReviewsPath = '/master/reviews';

  static const masterOrdersName = 'master_orders';
  static const masterOrdersPath = '/master/orders';

  static const masterAnalyticsName = 'master_analytics';
  static const masterAnalyticsPath = '/master/analytics';

  static const masterVerificationName = 'master_verification';
  static const masterVerificationPath = '/master/verification';

  static const masterSupportName = 'master_support';
  static const masterSupportPath = '/master/support';

  static const masterShopName = 'master_shop';
  static const masterShopPath = '/master/shop';

  /// Public routes — don't trigger auth guard.
  static bool isPublic(String path) {
    if (path.startsWith('/auth/')) return true;
    if (path == splashPath) return true;
    if (path == onboardingPath) return true;
    if (path == cityPickerPath) return true;
    if (path == callbackPath) return true;
    if (path.startsWith('/legal/')) return true;
    if (path == becomeMasterPath) return true;
    if (path == publicReviewsPath) return true;
    return false;
  }
}
