# Candidate Apply and Recruiter Review Acceptance Plan

> **For agentic workers:** Execute this plan task by task with TDD and verify each Android flow on the current `develop` branch.

**Goal:** Nghiệm thu luồng Candidate Apply và Recruiter mở/xem Application bằng giao diện Android, đồng thời sửa các lỗi thực tế mà acceptance phát hiện.

**Architecture:** Giữ nguyên luồng Flutter → REST API → PostgreSQL/Firebase Storage hiện có. Backend tiếp tục là nơi xác thực Job eligibility, profile completeness, consent configuration, uniqueness, snapshot/history/notification transaction và transition khi Recruiter chủ động mở chi tiết.

**Tech Stack:** Flutter/Riverpod/Dio, Node.js/Express/TypeScript, Prisma/PostgreSQL, Firebase Auth/Storage Emulator, Android Emulator API 34, Flutter test và Vitest.

**Spec:** `docs/business/business-rules.md`, `docs/business/state-machines.md`, `docs/business/authorization-matrix.md`, `docs/api/openapi.yaml`, `docs/ui/screen-map.md`, `docs/open-items.md`, `docs/progress.md`, and the current user acceptance brief.

## Global constraints

- A Candidate has at most one Application per Job; withdrawal does not enable re-application.
- Apply requires a currently eligible Job and a profile containing contact information, at least one Education, and at least one Skill.
- The Application, initial `SUBMITTED` history, immutable profile/PDF snapshot, notification and outbox effects must commit consistently.
- `SUBMITTED → REVIEWING` occurs only on the Recruiter's first explicit Application-detail open.
- BIZ-12 remains open: the current development consent text/version is temporary and unapproved; do not represent it as approved policy.
- Preserve canonical demo records. Use the seeded Product Research Job if it has no Application, or create a separate synthetic acceptance record; do not reseed or edit database rows manually to fabricate a pass.
- Keep all work on `develop`; do not rewrite shared history or push to `main`.

## Review focus

- Ineligible, expired, hidden, or already-applied Job: no second or invalid Application can be created.
- Incomplete profile: Candidate receives an actionable Vietnamese message and can navigate to profile completion.
- Missing temporary development consent: UI/API behavior is clear without treating the copy as approved policy.
- Retry after a network response loss: reuse the same idempotency key and do not create another Application.
- Recruiter list, notification, prefetch, and background fetch do not change `SUBMITTED`; opening detail changes it once to `REVIEWING`.

## Checkpoint 1 — Apply and review

### Task 1: Verify current local acceptance environment

**Files:** no source changes.

- [x] Confirm `develop`, remote, and clean tree before work.
- [x] Start the existing PostgreSQL service, Android API 34 AVD, Firebase Auth/Storage emulators, and backend without reseeding.
- [x] Confirm emulator demo identities and existing database records without exposing local secrets.
- [x] Use a separately registered synthetic Candidate against the active UI/UX Designer Job; existing canonical demo Applications were not reseeded or edited.

### Task 2: Pin down Apply UX and error handling

**Files:**
- Inspect: `mobile/lib/features/applications/application_screens.dart`
- Inspect: `mobile/lib/features/applications/application_repository.dart`
- Test: `mobile/test/`

- [x] Add a focused regression test for the observed stale Recruiter list after returning from detail.
- [x] Run the new test and confirm it fails because the old list Future remains after the backend transition.
- [x] Fix list reload after detail pop and make `_reload` use a synchronous `setState` callback; preserve server-side guards and idempotency. Duplicate and consent errors already map to clear Vietnamese text.
- [x] Run focused test, full `flutter analyze`, and `flutter test`.

### Task 3: Android Candidate Apply acceptance

- [x] Login Candidate → Explore → Job Detail → Apply.
- [x] Verify active deadline, profile predicate, and electronic-profile PDF choice (no CV was present).
- [x] Verify missing consent is rejected, accept only the unapproved local development checkbox for synthetic test data, submit once, and open the one-page snapshot PDF on Android.
- [x] Attempt a second Apply; UI shows “Bạn đã ứng tuyển công việc này.” and backend returns the existing single Application.
- [x] Verify the Application is `SUBMITTED` with the immutable snapshot through the UI; the Recruiter API later showed one `REVIEWING` record with two history rows.

### Task 4: Android Recruiter review acceptance

- [x] Sign out Candidate and sign in Recruiter.
- [x] Verify the list shows `SUBMITTED` before detail is opened; list reads do not transition state.
- [x] Open its detail and verify exactly one `SUBMITTED → REVIEWING` history row.
- [x] Reopen and verify history still contains only two rows total.
- [x] Verify Recruiter can open the authorized snapshot PDF.

### Task 5: Regression and checkpoint

- [x] Run relevant backend tests and build; run Flutter analyze/tests and build debug APK.
- [x] Record observed PASS/PARTIAL/FAIL evidence in `docs/progress.md`; update this plan's task boxes.
- [x] Review diff and `.gitignore`; stage only the selected project docs, source, and test files. `.env`, credentials, emulator data, dependencies, and APK/build output remain excluded.
- [ ] Commit this stable checkpoint with a message that matches actual changes, then push only to `origin/develop` without force.

## Completion evidence

Record the selected acceptance Job/Application IDs in a local-only note or summarize them without secrets. `docs/progress.md` must say which actions were directly exercised on Android, which were API/database-only, and any environment limitation. Do not claim an unobserved transition or external provider as verified.
