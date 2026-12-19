# Android Release Checklist

## Build and configuration

- [ ] Flutter release build uses production API base URL and environment-specific Firebase client configuration; no localhost URL.
- [ ] Android application ID, version, signing configuration and permissions are reviewed.
- [ ] Signing keystore stays outside repository and is injected securely.
- [ ] APK/AAB builds successfully in release mode; no debug banner, test endpoint or demo-only login bypass.

## Backend and data

- [ ] Neon migrations applied and readiness is green.
- [ ] Render API and scheduler worker healthy; outbox delivery monitored.
- [ ] Firebase Auth, private Storage, FCM and Brevo verified in staging/production as appropriate.
- [ ] Production evidence limits explicitly configured; do not use development defaults as policy approval.
- [ ] Retention/deletion policy has been approved before any purge functionality is enabled.

## Security and product flow

- [ ] Candidate, Recruiter and Admin access checked server-side; Admin capabilities least-privilege.
- [ ] CV, snapshot and evidence reads denied without current authorization; no permanent public URLs.
- [ ] Lock and Company transfer revoke API/realtime access promptly.
- [ ] OTP rules, report/moderation, Application transitions and Interview boundaries verified.
- [ ] Vietnamese copy, 390×844 base frame, 360×800 QA, 48×48 dp touch targets and 200% text scaling reviewed.
- [ ] Loading, empty, error, offline, denied and session-expired states reviewed.

## Handoff

- [ ] Demo accounts and scripted flow verified without shared/default production passwords.
- [ ] APK/AAB, source revision, migration version, release notes and support contact recorded.
- [ ] Smoke test completed on a physical Android device.
