# Firebase Setup

- Create separate Firebase projects for development/staging and production.
- Enable the authentication provider used by the app (email/password), register Android application IDs and SHA fingerprints, and configure Firebase Auth client settings.
- Configure Firebase Admin service credentials through the hosting secret manager; never commit service-account JSON.
- Provide the Flutter client values (`FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`, and `FIREBASE_PROJECT_ID`; storage bucket/auth domain when used) with build-time `--dart-define` values for each environment. These values initialize Firebase Auth and must match the selected Android Firebase project.
- Enable Firebase Cloud Messaging and private Cloud Storage. Bucket rules deny public access; server Admin SDK accesses files only after API authorization.
- Register FCM tokens per user/device; revoke on sign-out/revocation and never include private resource content in push payloads.
- Verify password-reset/session revocation and locked-user behavior in staging before release.
- Flutter client config files are environment-specific and must not contain server secrets.
