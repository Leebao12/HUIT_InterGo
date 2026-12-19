# Local Development

## Requirements

- Node.js 24 and npm 11.
- Flutter 3.47 or newer, Dart 3.13 or newer, and a JDK supported by the installed Android Gradle Plugin.
- PostgreSQL 17 or Docker Desktop with Docker Compose.
- Android SDK and an Android emulator or connected Android device for `flutter run`.
- Firebase CLI for local Auth and Storage emulators. Emulator use does not require Firebase project credentials or `firebase login`.

## First-time Windows setup

From the repository root in PowerShell:

```powershell
.\scripts\setup-local-env.ps1
```

The script creates an ignored `.env` with a random OTP HMAC secret, local-only demo catalogs, Firebase Emulator endpoints, and synthetic demo accounts. It leaves an existing `.env` unchanged.

For Docker PostgreSQL:

```powershell
docker compose -f database/docker-compose.yml up -d
```

For a local PostgreSQL 17 Windows service, run `.\scripts\init-local-postgres.ps1` from an elevated PowerShell window. Enter the local `postgres` superuser password when prompted. The script creates or updates only the `interngo` development role/database; the application role does not receive `CREATEDB`.

## Run the local application

Use three PowerShell windows from the repository root.

Window 1, start the Firebase Auth and Storage emulators:

```powershell
.\scripts\start-firebase-emulators.ps1
```

Window 2, install dependencies, migrate, seed, and run the API:

```powershell
Push-Location backend
npm install
npm run db:generate
npm run db:migrate:deploy
npm run db:seed
npm run dev
```

Window 3, start the Android app on a running emulator/device:

```powershell
.\scripts\run-android.ps1
```

The script uses `10.0.2.2` to reach the host API and Firebase Auth Emulator from an Android emulator, and sets a short repository-local Windows temporary path for Gradle. For a USB device, pass an API URL reachable from the device:

```powershell
.\scripts\run-android.ps1 -ApiBaseUrl http://192.168.1.20:4000/api
```

To run the expiry/outbox worker, open a fourth window and run `npm run worker` from `backend/`.

## Development accounts and reset email

The non-production seed creates three Firebase Auth Emulator accounts, matching PostgreSQL users, a synthetic Company, three active Jobs, two seeded Applications with PDF snapshots, an Interview, persisted Chat messages, notifications, a saved Job, and one sample Report. It refuses to seed without a `demo-*` project ID plus local Auth and Storage Emulator hosts. It does not grant Admin permissions.

In development, password-reset OTP codes are written to the API console with a `development-only` label. Production keeps the Brevo adapter and never returns OTP codes in API responses.

## Verification commands

```powershell
Push-Location backend
npm run build
npm test
npm run db:verify-migration
Pop-Location

Push-Location mobile
dart format .
flutter analyze
flutter test
flutter build apk --debug --dart-define=APP_ENV=development --dart-define=USE_FIREBASE_AUTH_EMULATOR=true --dart-define=FIREBASE_PROJECT_ID=demo-interngo --dart-define=FIREBASE_AUTH_EMULATOR_HOST=10.0.2.2 --dart-define=FIREBASE_AUTH_EMULATOR_PORT=9099 --dart-define=API_BASE_URL=http://10.0.2.2:4000/api
Pop-Location
```

Set `$env:TEMP = "$PWD\.tmp"` and `$env:TMP = $env:TEMP` before Flutter/Gradle commands on Windows systems where the default temporary path triggers a Gradle NIO pipe error.

## External environments

- **Firebase production/staging:** configure the Android app and matching Firebase Admin credentials for the same project. Keep emulator variables unset outside development. Configure FCM and a private Storage bucket separately.
- **Brevo:** set `BREVO_API_KEY`, `BREVO_SENDER_EMAIL`, and `BREVO_SENDER_NAME` in the backend runtime environment to enable real reset email delivery.
- **Neon:** set `DATABASE_URL` to the Neon PostgreSQL URL using the provider's required TLS options; run `npm run db:migrate:deploy` once as a release step.
- **Render:** follow [render.md](render.md) for the API service, worker, health checks, secrets, and migration release step.

Never put Firebase Admin credentials, Brevo keys, or production database credentials in Flutter build arguments or committed files. The local development catalog entries and consent text version are placeholders for development, not approved business policy.
