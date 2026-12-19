# Implementation Progress

Updated: 2026-10-10

## Phase 0 — Requirements and design artifacts

- Status: Complete before application source implementation.
- Authoritative references, closed business rules, unresolved policy items, conflicts, technical ADRs, architecture, UI handoff, ERD v1, schema notes, API/OpenAPI v1, enums, state machines, and authorization matrix are recorded under `docs/`.
- Cross-check: `docs/decisions/consistency-check.md` records the business rules ↔ enums ↔ state machines ↔ authorization ↔ ERD ↔ API checks. Salary currency was left open in accordance with BIZ-07.
- Open business policy stays in `docs/open-items.md`; Figma is unavailable, and the PDF UI handoff remains the visual source.

## Phase 1 — Foundation and local execution

- Status: Backend, PostgreSQL, Firebase emulators, demo seed, Flutter Android build, and emulator launch are operational locally.
- Host/toolchain: Node 24.19.0, npm 11.17.0, Flutter 3.47.2/Dart 3.13.2, JDK 24.0.1, PostgreSQL 17.11, Android API 34 emulator.
- Database: local PostgreSQL database `interngo`; `npm run db:migrate:deploy` passed in the current verification and reported no pending migrations. Prisma schema contains 39 application tables. `migrate:dev` is not used because the application role intentionally lacks `CREATEDB`; the successful local path is `migrate:deploy`.
- Environment: ignored `.env` contains development-only database, Firebase emulator, catalog, and OTP settings; no production credentials are stored in the repository.
- Firebase: Auth and Storage Emulator project `demo-interngo`; Candidate Android sign-in through Auth Emulator passed. Private CV/snapshot upload and authorized download were verified through the local Storage Emulator in the API acceptance flow.
- Backend: Node/Express and Socket.IO run against PostgreSQL. Health and readiness endpoints returned HTTP 200 in the current session.
- Android: the configured debug APK was built and launched on `emulator-5554` (Android 14/API 34). Candidate Apply, Recruiter review, Application status/history, In-App notifications, REJECTED, Company Transfer with preserved Chat history, and Admin capability flows were exercised with isolated synthetic acceptance data against local services.

## Phase 2 — Authentication and account security

- Status: Local authentication and role-based navigation are operational.
- Firebase email/password registration and sign-in, server-side Firebase ID-token verification, PostgreSQL role/status guards, password-reset OTP limits, password change and token revocation, and `CAN_CREATE_ADMIN` checks are implemented.
- Candidate, Recruiter, and Admin demo sign-ins and their role shells were verified on Android in this acceptance cycle. On the refreshed APK, Candidate sign-out returned to Login, then Recruiter signed in and opened the Recruiter home without clearing app data.
- Development OTP uses the development-only mail adapter; production uses Brevo. Reset UI and real provider credentials still need staging verification.

## Phase 3 — Candidate profile, Company, and private files

- Status: API and Flutter slices exist; core profile and private snapshot behavior were verified locally and on Android.
- Candidate profile data and completeness loaded on Android. A private application snapshot PDF rendered on Android; API download returned `application/pdf` (14,657 bytes) from the Storage Emulator.
- Company CRUD/privacy projections and CV upload/download are implemented. Full Company editing and all profile/file mutations have not been accepted on Android.

## Phase 4 — Jobs and discovery

- Status: Candidate discovery and Recruiter Job management are usable locally.
- Candidate Explore showed the three seeded NovaTech jobs from the backend. Job detail and save/unsave were exercised on Android. Recruiter Job list and edit form were opened on Android.
- Fixed a narrow-screen app-bar overflow: seven direct actions had reduced the title to 22dp at a 390dp viewport. The actions are now in one overflow menu; all eight menu entries (six destinations, refresh and sign-out) pass widget tests, and the full title/menu were confirmed on Android.
- Job transitions, publishing and moderation visibility are implemented and API-tested. Search/filter and every Recruiter lifecycle transition were not all exercised in the latest Android session.

## Phase 5 — Applications and snapshots

- Status: API and mobile list/detail flows are implemented; snapshot and review behavior passed local acceptance.
- Backend validates eligibility and uniqueness, creates an immutable profile/file snapshot, PDF and history/notification/outbox effects, supports withdrawal and Recruiter decisions, and transitions `SUBMITTED → REVIEWING` on explicit Recruiter open.
- Candidate Application submission, list/detail/history, and PDF snapshot rendering were verified on Android. The incomplete-consent request was rejected with Vietnamese guidance; the configured development consent was then accepted for this synthetic local test only. A second submission was rejected with “Bạn đã ứng tuyển công việc này.” and created no second Application.
- Recruiter inbox showed `SUBMITTED` before opening detail. The first explicit detail open changed it to `REVIEWING`; reopening detail kept exactly two history rows (`SUBMITTED`, `REVIEWING`). Recruiter snapshot PDF opened on Android. The current API and a freshly created list screen show `REVIEWING`.
- Acceptance IDs: Job `9f527d90-a8f0-4bb7-83e0-000000000002`; Application `d56e0065-d2c3-4ed3-a320-7e2f0e257202`. The Candidate, education, skill, and PDF contents were synthetic; PostgreSQL, Firebase Auth/Storage Emulator, and API were local. BIZ-12 consent text remains unapproved and open.
- Regression fix verified: returning from a Recruiter detail triggers a list reload. The focused widget test proves a new list request occurs; the defect was caused by `_reload` passing a Future-returning expression to `setState`, which threw and left the previous Future visible. Full Flutter tests and the rebuilt APK pass.

## Phase 6 — Interviews and evaluation

- Status: Candidate and Recruiter interview flows, evaluation, and final Application decisions were exercised on Android against local services with isolated synthetic records.
- Candidate requested two reschedules with `OTHER`; the prior confirmed slot remained intact while a request was pending, both requests were accepted under the configured quota, and the third request was rejected. A past-start confirmation was also rejected; the Candidate then cancelled that separate synthetic schedule using `OTHER`.
- Recruiter recorded one `NOT_HELD` interview (`2340f632-d234-413b-a3ea-bc57af1b2a7f`) with `OTHER` and a synthetic scheduling detail. The Application stayed in `INTERVIEW`, no Evaluation was created, and a replacement Interview was created in the same round.
- A replacement Interview (`5eff1ef6-90c7-463d-ac17-b16ceb8cc5fd`) reached `COMPLETED`; Evaluation scores were `[5, 4, 3, 4, 5]` with mean `4.2`, then Application `052f3dd6-af81-4330-85d9-107039b35057` reached `HIRED`. Candidate status/history and the In-App notification were checked on Android. Candidate evaluation access returned 403; duplicate evaluation and mutation of terminal `HIRED` returned 409.
- Keep BIZ-03, BIZ-04 and BIZ-13 open; acceptance used only baseline-supported states and the existing `OTHER` reason code.

## Phase 7 — Chat and notifications

- Status: Persistent REST/Socket.IO Chat is operational locally; Firebase push remains an external provider setup.
- Candidate sent a message from Android; Recruiter received/read the same persisted message on Android. Authenticated two-client Socket.IO delivery and PostgreSQL persistence passed local acceptance.
- In-App notification persistence/list/read APIs are implemented. Candidate opened the Android notification inbox and saw application, chat, interview, `HIRED`, and `REJECTED` events. A rejected Application's conversation retained its one synthetic message; Android displayed the read-only notice and disabled Send. Real external FCM delivery was not verified.

## Phase 8 — Reports and Admin

- Status: Report moderation, audit, Company Transfer, Admin creation, and the minimum `CAN_CREATE_ADMIN` management flow are implemented. Admin directory APIs and Android selection UI are available.
- Admin report queue/detail and audit log loaded on Android. Backend/API acceptance covers review/resolve/dismiss, Hide/Restore Job, Lock/Unlock Recruiter, Company Transfer, reason checks, case-based read-only Chat and audit.
- Flutter Company Transfer searches/selects Company and Recruiter records, displays the current owner and Job count plus Recruiter contact/status, and requires a reason and confirmation. The Admin directory displays account status and `CAN_CREATE_ADMIN`; grant/revoke and account creation require a caller with that capability. API directory reads are paginated; Admin-user listing is capability-gated.
- Company Transfer was completed on Android for synthetic Company `a55acfde-e96a-4c8b-82ac-e61c6c9ef38b`. Jobs, Applications, three Conversations, and four Messages were preserved. The new Recruiter opened the company, Jobs, Applications, and a retained read-only Chat on Android. A still-valid old-owner token received an empty Company list and `404 RESOURCE_NOT_FOUND` for the Chat and an Application mutation; Socket.IO authorization was also checked after transfer.
- Admin directory search, synthetic Admin creation, `CAN_CREATE_ADMIN` grant/revoke, audit reasons, and the no-capability denial were exercised through the Android Admin UI and local API. Both grant and revoke attempts from the no-capability Admin returned `403 FORBIDDEN`. A temporary local bootstrap permission was revoked through the Android UI after testing; no Admin permission remains active in the local database. Broader capability taxonomy and delegation remain open under BIZ-08.

## Phase 9 — Security and verification

- Final backend verification on 2026-10-10: `npm run build` PASS; `npm test` PASS, 118/118 across 23 files; `npm run db:migrate:deploy` PASS with no pending migrations; local API health returned HTTP 200. The sandbox-only test attempt could not bind localhost and reported `EACCES`; the complete suite passed when run with the local service/network permissions required by its HTTP tests.
- Final Flutter verification: `dart format lib test` PASS, 70 files checked and 0 changed; `flutter analyze` PASS with no issues; `flutter test --no-pub` PASS, 57/57. The rejection-dialog widget regression covers the Recruiter `OTHER` rejection flow without a framework exception.
- Fresh configured debug APK build PASS using the local-development Dart defines in `docs/deployment/local-development.md`. The APK installed successfully on `emulator-5554` (Android 14/API 34), `MainActivity` was foreground, and a captured emulator screen showed the rendered Admin home. APK: `mobile/build/app/outputs/flutter-apk/app-debug.apk` (212,173,615 bytes; SHA-256 `6fbff5200768ae0fb34dcec4a8a36daadd789778c237313655611bd83059c01d`).
- The initial Gradle client-to-daemon loopback error cleared on retry. Updating the earlier emulator install first failed because its debug signing key differed; the old app package was uninstalled, then the fresh APK installed. This cleared app-local login/cache only; PostgreSQL and Firebase Emulator records were preserved. Set `TEMP` and `TMP` to the repository `.tmp` directory for Windows Gradle/backend commands; this is an environment workaround, not an application setting.
- Cold emulator startup emitted skipped-frame and graphics/plugin warnings. The app opened and became usable; cold-start performance should be measured again on a less-loaded emulator/device. Initial `npm install` reported six audit advisories (2 moderate, 4 high); review and upgrade dependencies before release.

## Phase 10 — Staging and release

- Status: Not deployed. Local development does not require these services.
- Staging/production still need Neon PostgreSQL, a Render API/worker, production Firebase Auth/Storage/FCM, Brevo credentials and sender verification, and release signing/configuration.
- Never use `localhost` or `10.0.2.2` in a release build.

## Final local acceptance — 2026-10-10

- State: `LOCAL MVP ACCEPTANCE COMPLETE`. The local acceptance matrix below was completed on an Android 14/API 34 emulator using the configured debug APK, local PostgreSQL, Firebase Auth/Storage emulators, and synthetic acceptance records. No staging or production service was deployed.

| Scenario | Result | Acceptance evidence |
| --- | --- | --- |
| Candidate Apply | PASS | Android Apply, duplicate prevention, Application history and immutable PDF snapshot were verified in the local acceptance flow. |
| Candidate Reschedule | PASS | Two `OTHER` reschedules succeeded, the prior slot remained while pending, and the third request was rejected by the configured quota. |
| `COMPLETED` | PASS | Replacement Interview `5eff1ef6-90c7-463d-ac17-b16ceb8cc5fd` reached `COMPLETED`. |
| `NOT_HELD` | PASS | Interview `2340f632-d234-413b-a3ea-bc57af1b2a7f` reached `NOT_HELD`; Application stayed `INTERVIEW`, no Evaluation was created, and a replacement was scheduled. |
| Evaluation | PASS | Scores `[5, 4, 3, 4, 5]`, mean `4.2`; duplicate evaluation was rejected. |
| `HIRED` | PASS | Application `052f3dd6-af81-4330-85d9-107039b35057` reached terminal `HIRED`; terminal mutation was rejected. |
| `REJECTED` | PASS | Fresh configured APK rejected two synthetic Applications (`OTHER` with required detail and `REQUIREMENTS_MISMATCH`); Candidate status/history and In-App notification were visible, Chat was read-only, and invalid terminal transition returned `409`. |
| Company Transfer | PASS | Admin Android transfer preserved Jobs, Applications, Conversation IDs and Message hashes. New owner opened the company, Jobs, Applications, and retained read-only Chat; old valid owner session received `404` for Chat and Application mutation. |
| Admin Permissions | PASS | Android Admin directory search/create/grant/revoke succeeded with audit reasons. A no-capability Admin showed no capability tile and both API grant/revoke attempts returned `403 FORBIDDEN`. Temporary setup permission was revoked and the DB has no active Admin capability. |
| Chat | PASS | Candidate/Recruiter REST and Socket.IO persistence passed; post-transfer new owner saw all three historical synthetic messages in read-only mode; candidate saw the same retained history. |
| Notifications | PASS | Candidate In-App application-status notification was visible on Android. External FCM delivery remains a staging check. |

- Rejected Applications: `478545e1-e9f9-436c-8bd0-c77c7afe6727` (`OTHER`, detail required) and `d690ac14-05be-4909-b6a5-848f6075fb69` (`REQUIREMENTS_MISMATCH`). Candidate saw both as rejected. The associated Chat `850e9169-a7ee-4a69-85ad-ed083e37466e` retained three synthetic messages and displayed a disabled composer after rejection and after transfer.
- Transfer fixture: Company `a55acfde-e96a-4c8b-82ac-e61c6c9ef38b`; 3 Jobs, 5 Applications, 3 Conversations, 4 Messages remained present. Pre/post message body hashes and Conversation IDs matched. The latest `COMPANY_OWNERSHIP_TRANSFERRED` audit row recorded the old/new Recruiter IDs and the synthetic test reason.
- Admin fixture `acceptance.admin.20261010@example.com` was created in the local emulator, granted and revoked through Android, then verified to have no active capability. The seeded Admin's temporary acceptance grant was also revoked through the Android UI. These are local test records only; no policy decision was added.
- ADB diagnosis: the canonical SDK ADB was version `1.0.41` (`36.0.0-13206524`); the additional local ADB copy had the same SHA-256, so this was not a PATH/version mismatch. The earlier `fdevent` failure came from the Windows sandbox's local `socketpair` restriction combined with a stale ADB server. Recovery was to stop/start the canonical SDK server from an elevated host shell, then verify `adb devices -l` and `sys.boot_completed`; `emulator-5554` came online and the final APK tests completed.
- Remaining staging/release work is external: Neon, production Firebase Auth/Storage/FCM, Brevo sender/API configuration, Render API/worker, release signing, and a production-like E2E pass. These items do not change the local acceptance result.

## External setup still needed

- Real Firebase project/app and credentials for staging/production Auth, Storage and FCM.
- Brevo API key and verified sender for production reset email.
- Neon PostgreSQL URL and Render service/worker for staging.
- Android release signing configuration.
