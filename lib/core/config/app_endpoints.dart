/// Single source of truth for backend paths.
///
/// Mirrors routes defined in `services/api-gateway/src/proxy/routes.config.ts`
/// and individual service controllers. **All** path literals in the app must
/// come from this file.
class AppEndpoints {
  const AppEndpoints._();
}

class AuthEndpoints {
  const AuthEndpoints._();
  static const sendCode = '/auth/send-code';
  static const verifyCode = '/auth/verify-code';
  static const login = '/auth/login';
  static const register = '/auth/register';
  static const forgotPassword = '/auth/forgot-password';
  static const resetPassword = '/auth/reset-password';
  static const changePassword = '/auth/change-password';
  static const refresh = '/auth/refresh';
  static const logout = '/auth/logout';
}

class GeoEndpoints {
  const GeoEndpoints._();
  static const cities = '/geo/cities';
  static const citiesAll = '/geo/cities/all';
  static String cityById(String id) => '/geo/cities/$id';
  static String cityContacts(String id) => '/geo/cities/$id/contacts';
  static String nearestCities(String id) => '/geo/cities/$id/nearest';
  static const detect = '/geo/detect';
  static const suggestAddress = '/geo/suggest-address';
  static const dadataRegions = '/geo/dadata/regions';
  static const dadataCities = '/geo/dadata/cities';
  static const regionsActive = '/geo/regions/active';
  static String regionById(String id) => '/geo/regions/$id';
  static String citiesByRegion(String id) => '/geo/regions/$id/cities';
  static const selectCity = '/geo/select-city';
}

class CatalogEndpoints {
  const CatalogEndpoints._();
  static const categories = '/catalog/categories';
  static String categoryBySlug(String slug) => '/catalog/categories/$slug';
  static const products = '/catalog/products';
  static String productById(String id) => '/catalog/products/$id';
  static const offers = '/catalog/offers';
  static String offerById(String id) => '/catalog/offers/$id';
  static String offerRelated(String id) => '/catalog/offers/$id/related';
  static String offerBundle(String id) => '/catalog/offers/$id/bundle';
  static const search = '/catalog/search';
  static const suggest = '/catalog/suggest';
  static const facets = '/catalog/facets';
}

class UserEndpoints {
  const UserEndpoints._();
  static const me = '/users/me';
  static String byId(String id) => '/users/$id';
  static const uploadUrl = '/users/upload-url';
  static const masterApplication = '/users/master-application';
  static const masters = '/users/masters';
  static String masterById(String id) => '/users/masters/$id';
  static String masterPortfolio(String id) => '/users/masters/$id/portfolio';
  static const masterSchedule = '/users/masters/schedule';
}

class ConfigEndpoints {
  const ConfigEndpoints._();
  static const branding = '/config/branding';
}

class ContentEndpoints {
  const ContentEndpoints._();
  static const publicBanners = '/content/public/banners';
  static const publicStories = '/content/public/stories';
  // Modern hero-slides feed (used by web home + mobile carousel) — has
  // proper franchise scoping via leadership lookup (see
  // `services/franchise-service/.../hero-slides.controller.ts`). The
  // legacy `publicBanners` table has no franchise CRUD on backend and
  // is therefore typically empty in production.
  static const publicHeroSlides = '/content/public/hero-slides';
}

class OrderEndpoints {
  const OrderEndpoints._();
  static const create = '/orders';
  static const myList = '/orders/me';
  static String byId(String id) => '/orders/$id';
}

class RequestEndpoints {
  const RequestEndpoints._();
  static const create = '/requests';
  static const myList = '/requests/me';
  static String byId(String id) => '/requests/$id';
  static String cancel(String id) => '/requests/$id/cancel';
  static const checkAvailability = '/requests/check-availability';
  static const subscribeAvailability = '/requests/subscribe-availability';
  // Master-side endpoints (role=master only)
  static const masterList = '/requests/master';
  static String accept(String id) => '/requests/$id/accept';
  static String reject(String id) => '/requests/$id/reject';
  static String complete(String id) => '/requests/$id/complete';
}

class MasterCabinetEndpoints {
  const MasterCabinetEndpoints._();
  static const dashboard = '/masters/me/dashboard';
  static const analytics = '/masters/me/analytics';
}

class RentalEndpoints {
  const RentalEndpoints._();
  static const create = '/rental-requests';
  static const myList = '/rental-requests/me';
}

class ReviewEndpoints {
  const ReviewEndpoints._();
  static const publicFeed = '/reviews/public';
  static String publicByMaster(String id) => '/reviews/public/master/$id';
  static const myAll = '/reviews/me';
  static String submitForRequest(String requestId) =>
      '/reviews/requests/$requestId';
  static String myForRequest(String requestId) =>
      '/reviews/requests/$requestId/mine';
  static String updateById(String id) => '/reviews/$id';
  static String deleteById(String id) => '/reviews/$id';
}

class LeadEndpoints {
  const LeadEndpoints._();
  static const create = '/leads';
}

class NotificationEndpoints {
  const NotificationEndpoints._();
  static const myList = '/notifications/me';
  static const unreadCount = '/notifications/me/unread-count';
  static const readAll = '/notifications/me/read-all';
  static String markRead(String id) => '/notifications/me/$id/read';
  static const registerDevice = '/notifications/register-device';
  static String unregisterDevice(String token) =>
      '/notifications/device/$token';
}

class ChatEndpoints {
  const ChatEndpoints._();
  static const rooms = '/chat/rooms';
  static const unread = '/chat/unread';
  static const openDirect = '/chat/rooms/direct';
  static const support = '/chat/support';
  static const supportContacts = '/chat/support/contacts';
  static String messages(String roomId) => '/chat/rooms/$roomId/messages';
  static String sendMessage(String roomId) => '/chat/rooms/$roomId/messages';
  static String markRead(String roomId) => '/chat/rooms/$roomId/read';
}

class FaqEndpoints {
  const FaqEndpoints._();
  // Public read of franchise FAQ — exposed by `franchise-service`
  // (`PublicFaqController` at `/franchises-public/:franchiseId/faq`).
  // Returns only `is_published=true` rows.
  static String publicForFranchise(String franchiseId) =>
      '/franchises-public/$franchiseId/faq';
}
