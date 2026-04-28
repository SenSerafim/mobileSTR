/// Application environment passed via `--dart-define=APP_ENV=<dev|staging|prod>`.
enum AppEnv {
  dev,
  staging,
  prod;

  static const String _envKey = 'APP_ENV';

  static AppEnv get current {
    const raw = String.fromEnvironment(_envKey, defaultValue: 'dev');
    return AppEnv.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => AppEnv.dev,
    );
  }

  bool get isDev => this == AppEnv.dev;
  bool get isStaging => this == AppEnv.staging;
  bool get isProd => this == AppEnv.prod;
}
