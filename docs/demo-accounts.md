# Local Demo Accounts

These synthetic accounts are development-only. The seed creates or refreshes them in the Firebase Auth Emulator and creates matching PostgreSQL users. Do not use these credentials with a real Firebase project.

| Role | Name | Email | Development password |
| --- | --- | --- | --- |
| Candidate | Nguyễn Minh Anh | `candidate@interngo.dev` | `Candidate123!` |
| Recruiter | Trần Hoàng Nam | `recruiter@interngo.dev` | `Recruiter123!` |
| Admin | InternGo Demo Admin | `admin@interngo.dev` | `Admin123!` |

The role shells and permissions come from PostgreSQL after the backend verifies the Firebase ID token. Flutter does not choose the account role. The Admin seed does not grant any Admin capability; `CAN_CREATE_ADMIN` remains explicitly assigned through the documented bootstrap/permission flow.

## Acceptance data

End-to-end acceptance accounts are created through the app against the local Firebase Emulator, separate from the three seeded demo identities. Use clearly synthetic names, contact details, education, and skills; do not put real personal data in local acceptance records. The 2026-10-09 Apply/review acceptance used a temporary Candidate account and a seeded Job, and the account is not part of `db:seed`. Its password is intentionally not recorded here. The temporary consent checkbox/version used by the local test is not approved policy; see BIZ-12 in `docs/open-items.md`.

## Create or refresh the accounts

1. Start PostgreSQL.
2. Start both Firebase emulators with `.\scripts\start-firebase-emulators.ps1`.
3. From `backend/`, run `npm run db:migrate:deploy` followed by `npm run db:seed`.
4. Start the API and run the Android app with `.\scripts\run-android.ps1`.

The seed requires `NODE_ENV=development`, a `demo-*` Firebase project ID, and local Auth and Storage Emulator hosts. It fails closed if the emulator settings are absent or a real Firebase project is selected. Re-running the seed refreshes the three emulator passwords and keeps existing application state, while adding any missing synthetic records.

Seeded demo data includes NovaTech Solutions, UI/UX Designer Intern, Flutter Mobile Intern, and Product Research Intern; two Candidate Applications with private PDF snapshots; one pending Interview; persistent Candidate/Recruiter Chat; saved Job state; In-App notifications; and one synthetic report for Admin moderation practice. The Admin begins without permissions.

## Password reset

In `NODE_ENV=development`, the reset OTP is printed to the backend console as a `development-only` event. The reset API still returns only the generic accepted response. Outside development, the API uses the Brevo adapter and never logs or returns the OTP.

## Admin bootstrap

For non-demo environments, the first Admin must already exist as a Firebase Auth identity. Set `ADMIN_BOOTSTRAP_FIREBASE_UID`, the exact `ADMIN_BOOTSTRAP_EMAIL`, an operator reason, and `ADMIN_BOOTSTRAP_CONFIRM=BOOTSTRAP_ADMIN`, then run `npm run db:bootstrap-admin` from `backend/`. It creates the Admin database record and audit event without granting a capability by default. Grant `CAN_CREATE_ADMIN` only when an authorized operator explicitly selects it.
