/// Project-wide constants. No magic numbers / strings in feature code.
class AppConstants {
  const AppConstants._();

  // HTTP headers
  static const String headerXClient = 'X-Client';
  static const String xClientValue = 'mobile';
  static const String headerXCityId = 'X-City-Id';
  static const String headerAuthorization = 'Authorization';

  // Auth
  static const int smsCodeLength = 4;
  static const int otpResendSeconds = 60;

  // Input masks / validation
  static const String phoneMaskRu = '+7 (###) ###-##-##';
  static const String phoneRegex = r'^\+7\d{10}$';
  static const int passwordMinLength = 8;
  static const int passwordMaxLength = 128;
  /// Mirrors backend PASSWORD_REGEX in libs/common — ≥8 chars, at least one
  /// letter (Latin or Cyrillic) and at least one digit.
  static const String passwordRegex =
      r'^(?=.*[A-Za-zА-Яа-яЁё])(?=.*\d).{8,128}$';
  /// Pragmatic client-side approximation of backend @IsEmail().
  static const String emailRegex =
      r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$';
  static const String passwordHint =
      'Минимум 8 символов, хотя бы одна буква и цифра';

  // Hive boxes
  static const String cartBoxName = 'cart';
  static const String catalogCacheBoxName = 'catalogCache';
  static const String brandingCacheBoxName = 'brandingCache';
  static const String notificationsCacheBoxName = 'notificationsCache';

  // Secure storage keys
  static const String keyAccessToken = 'access_token';
  static const String keyRefreshToken = 'refresh_token';

  // Prefs keys
  static const String prefsCityId = 'city_id';
  static const String prefsCityName = 'city_name';
  static const String prefsThemeMode = 'theme_mode';
  static const String prefsLocale = 'locale';
  static const String prefsFirstRunDone = 'first_run_done';
  static const String prefsLastCatalogFilter = 'last_catalog_filter';
  static const String prefsUserRole = 'user_role';
  static const String prefsMasterVerification = 'master_verification';
  static const String prefsLastCallbackAt = 'last_callback_at';
  static const String prefsPushEnabled = 'push_enabled';
  static const String prefsEmailDigestEnabled = 'email_digest_enabled';

  /// Last navigated route — restored on cold start so a swipe-killed app
  /// returns the user to the screen they left, not to the role landing.
  static const String prefsLastRoute = 'last_route';

  // Anti-spam cooldowns
  static const Duration callbackCooldown = Duration(minutes: 5);

  // Ratings
  static const double minRating = 0.5;
  static const double maxRating = 5;
  static const double ratingStep = 0.5;
  static const double reviewMinTextRating = 2.5;
  static const Duration reviewEditWindow = Duration(hours: 24);
  static const int reviewMinTextLength = 3;

  // Polling
  static const Duration chatPollInterval = Duration(seconds: 5);
  static const Duration notificationsPollInterval = Duration(seconds: 60);
  static const Duration searchDebounce = Duration(milliseconds: 300);
}
