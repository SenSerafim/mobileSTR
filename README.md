# STR Mobile

Flutter client app for STR platform. Talks to the NestJS backend in `str-v1.1/` via API Gateway `/api/v1`, sends header `X-Client: mobile`.

## Requirements

- Flutter 3.24+ / Dart 3.5+
- Android Studio (SDK 34, min 23) or Xcode 15+
- Running backend: `dev.sh` in `str-v1.1/` (Gateway on `:3000`)

## Setup

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

## Run

Android emulator (reaches host via `10.0.2.2`):

```bash
flutter run \
  --dart-define=APP_ENV=dev \
  --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1
```

Or copy `.env.example` to `.env.dev` and:

```bash
flutter run --dart-define-from-file=.env.dev
```

## Lint / test / build

```bash
flutter analyze
flutter test --coverage
flutter build apk --debug \
  --dart-define=APP_ENV=dev \
  --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1
```

## Code generation

```bash
dart run build_runner watch --delete-conflicting-outputs
```

Generates: freezed unions, json_serializable, riverpod providers, hive_ce adapters.

## Branching (per STR DEVELOPMENT STANDARDS)

- `main` — stable/releasable
- `dev` — integration (PR target)
- `dev-frontend` — Serafim's working branch for this repo

Commit format: `тип(область): описание` (`feat | fix | ui | refactor | chore | docs`).
# mobileSTR
