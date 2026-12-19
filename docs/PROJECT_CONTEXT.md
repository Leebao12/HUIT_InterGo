# InternGo — Ngữ cảnh Dự án Hiện tại (Sau Review)

- **Ngày cập nhật:** 2026-11-28
- **Nhánh Git:** `main` (commit mới nhất: `88d6606` — `Merge pull request #13 from gibor06/docs/update-business-diagrams-main`)
- **Mục đích tài liệu:** Ghi lại bức tranh toàn cảnh về kiến trúc, tech stack, luồng dữ liệu, trạng thái build/test, các vấn đề phát hiện khi review (P1/P2/P3) và các hạng mục còn mở để làm ngữ cảnh chuẩn cho các phiên làm việc tiếp theo.

---

## 1. Tổng quan Hệ thống & Môi trường Cloud

**InternGo** là nền tảng hỗ trợ tìm việc thực tập và tuyển dụng trên Android với 3 vai trò: **Candidate (Ứng viên)**, **Recruiter (Nhà tuyển dụng)** và **Admin (Quản trị viên)**.

```mermaid
flowchart LR
    App["Flutter Android (vn.interngo.interngo_mobile)"] -->|Auth| Firebase["Firebase Auth & FCM"]
    App -->|HTTPS + Socket.IO (Bearer ID Token)| API["Express 5 + Socket.IO (Northflank Free)"]
    API -->|Prisma 7 + pg| DB[("Supabase PostgreSQL (42 tables)")]
    API -->|Private bucket| Storage["Supabase Storage (interngo-private)"]
    API -->|HTTP API| Brevo["Brevo Email OTP"]
```

| Thành phần | Công nghệ & Cấu hình hiện hành |
| :--- | :--- |
| **Mobile** | Flutter `3.47.7` (Dart `^3.13.2`), Android package `vn.interngo.interngo_mobile`, flavor `production` |
| **Backend API & Realtime** | Node.js `>=24.0.0` (CI `24.20.0`), TypeScript ESM, Express `^5.1.0`, Socket.IO `^4.8.4` |
| **Hosting hiện tại** | Northflank Free (`nf-compute-10`, Europe - West London) — `https://p01--interngo-api--mljgq86n9fcx.code.run/api` |
| **Database** | PostgreSQL trên Supabase; Prisma `^7.0.0` (`@prisma/adapter-pg`, `pg`), 5 migrations (42 tables) |
| **File Storage** | Supabase Storage private bucket `interngo-private` (`STORAGE_PROVIDER=supabase`) hoặc Firebase (`firebase`) |
| **Auth / Push / Mail** | Firebase Auth (Email/Password, Google Sign-In), FCM push, Brevo HTTP API cho OTP |
| **Tác vụ nền** | Scheduler & Push Outbox chạy trong process API khi `RUN_SCHEDULER=true` (có thể tách `worker.ts`) |
| **Stage nghiệp vụ** | `NODE_ENV=production` nhưng `APP_STAGE=development` (chờ chốt `BIZ-01`..`BIZ-16` trong `docs/open-items.md`) |

---

## 2. Cấu trúc Thư mục & Entry Points Chính

### 2.1. Toàn repo (`HUIT_InterGo/`)
- `backend/` — API server, Socket.IO, Prisma schema/migrations, background worker, Vitest test suite, `Dockerfile`.
- `mobile/` — Ứng dụng Flutter Android, Riverpod providers, GoRouter routes, Dio client, widget/unit tests.
- `config/` — Mẫu cấu hình mobile (`mobile.production.example.json`) và local config bị Git ignore.
- `scripts/` — Script Windows PowerShell (`build-release.ps1`, `run-android.ps1`, `stop-project.ps1`, `setup-local-env.ps1`) và `verify-cloud.mjs`.
- `docs/` — Tài liệu kiến trúc, 27 ADR (`docs/adr/`), OpenAPI (`docs/api/openapi.yaml`), `docs/open-items.md`, `docs/progress.md`, báo cáo & ảnh chụp màn hình.
- `.github/workflows/ci.yml` — Pipeline CI gồm `backend-ci` (verify migration, build, test, Docker build) và `mobile-ci` (pub get `--enforce-lockfile`, `flutter analyze`, `flutter test`, build dev APK).
- `.knowns/` — Hệ thống quản lý spec/task của Knowns (hiện có spec `specs/2026-11-23/migrate-api-hosting-to-northflank` và task `IG-V2ZKQ4` trạng thái `done`).

### 2.2. Backend (`backend/src/`)
- **Khởi tạo & Cấu hình:**
  - `src/server.ts` — Bootstrap toàn bộ router, `PrivateObjectStore`, `FirebaseAdminServices`, Socket.IO server, `startBackgroundServices`, graceful shutdown (`SIGINT`/`SIGTERM`).
  - `src/app.ts` — Khởi tạo Express app (`helmet`, `cors`, `pino-http` với `X-Request-Id` và redact header `authorization`/`cookie`, `/api/health`, `/api/v1/health/ready`, error handler tập trung).
  - `src/config/env.ts` — Parse & validate biến môi trường qua Zod (`RuntimeEnvironment`), fail-closed khi `APP_STAGE !== 'local'` (cấm emulator, cấm `demo-*` Firebase project, yêu cầu `NODE_ENV=production`).
  - `src/shared/http-error.ts` — Định nghĩa `HttpError` và `errorHandler` chuẩn hóa envelope `{ success: false, error: { code, message, details }, requestId }`.
- **Auth & Middleware:**
  - `src/auth/identity-middleware.ts` — 2 lớp middleware: `createIdentityMiddleware` (verify Firebase Bearer token) → `createAccountMiddleware` (tìm user theo `firebaseUid`, chặn `LOCKED`/`DISABLED`) → `allowRoles(...)`.
  - `src/auth/router.ts` — Đăng ký (`/v1/auth/register`), `/v1/me`, password reset OTP, email verification OTP (`/v1/auth/email-verification/*`), OTP thao tác nhạy cảm (`/v1/auth/otp/sensitive/request`, `/v1/auth/password-change`), và quản lý Admin (`CAN_CREATE_ADMIN`).
  - `src/auth/otp-service.ts`, `src/auth/password-reset-service.ts`, `src/auth/prisma-otp-store.ts`, `src/auth/brevo-mailer.ts`.
- **Domain Routers:**
  - `catalogs/router.ts`, `profile/router.ts`, `companies/router.ts`, `jobs/router.ts`, `applications/router.ts` (snapshot hồ sơ + PDFKit `BeVietnamPro`), `interviews/router.ts`, `recruiter/ats-router.ts` (analytics KPIs, talent sourcing, mời ứng tuyển), `chat/router.ts`, `notifications/router.ts`, `reports/router.ts`, `admin/router.ts`, `files/router.ts`.
- **Realtime & Background:**
  - `src/chat/socket.ts` — Xác thực Socket.IO qua handshake token, join room `user:<userId>`, event `chat:authorize` kiểm tra lại trạng thái `ACTIVE` và quyền đọc conversation (chặn Admin đọc chat thông thường, yêu cầu case-based route).
  - `src/worker/scheduler.ts` & `src/notifications/outbox.ts` — Dùng `pg_try_advisory_xact_lock` để tránh chạy trùng giữa nhiều instance; tự động hết hạn Job/hủy Interview quá hạn và gửi FCM push theo lease + exponential backoff.

### 2.3. Mobile (`mobile/lib/`)
- **Entry & Config:**
  - `main.dart` — Kiểm tra `BuildEnvironment.isConfigured` (nếu thiếu cấu hình sẽ dừng ở `ConfigurationRequiredScreen`), khởi tạo Firebase và `ProviderScope`.
  - `core/config/build_environment.dart` — Đọc `--dart-define`, ép `API_BASE_URL` phải là `https://.../api` với host public (chặn localhost, private IPv4, domain `.local`/`.test`/`.example`, chặn emulator).
  - `core/network/api_client.dart` — Dio wrapper (`connectTimeout: 15s`, `receiveTimeout: 90s` để chịu cold start Northflank Free), ánh xạ mã lỗi backend sang thông báo tiếng Việt qua `ApiFailure`.
  - `app/interngo_app.dart` — `GoRouter` (`appRouterProvider`) đồng bộ với `firebaseUserProvider` và `authSessionProvider` qua `authRouteRedirect` (`features/auth/auth_route_policy.dart`), tích hợp `NotificationPushService`.
- **Feature Modules (`mobile/lib/features/`):**
  - `auth/`, `jobs/`, `applications/`, `interviews/`, `company/`, `profile/`, `chat/`, `notifications/`, `reports/`, `admin/`, `diagnostics/`.

---

## 3. Trạng thái Git & Kiểm tra Thực tế (2026-11-28)

### 3.1. Trạng thái Working Tree (`git status --short`)
Các thay đổi chưa commit đang có trên máy local:
- Modified: `README.md`, `mobile/README.md`, `mobile/pubspec.yaml` (thêm `assets/images/carousel/`), `mobile/lib/features/jobs/candidate_browse_components.dart`, `mobile/lib/features/jobs/candidate_jobs_screen.dart`.
- Untracked: `mobile/assets/images/`.

### 3.2. Kết quả Kiểm tra (Verification Snapshot)
- **Prisma Migrations (`backend`):** `npm run db:verify-migration` → **PASS** (5 migrations applied, 42 tables).
- **Backend Tests (`backend`):** `npm test` → **29/31 files pass (158/159 tests pass)**, **2 suites lỗi**:
  1. `tests/supabase-object-store.test.ts` — lỗi `Cannot find package '@supabase/storage-js'`.
  2. `tests/runtime-startup.test.ts` — fail `starts on native Node and serves liveness without a database` (do `dist/server.js` không khởi động được khi thiếu dependency trên).
- **Flutter Static Analysis (`mobile`):** `flutter analyze` → **PASS** (`No issues found!`).
- **Flutter Tests (`mobile`):** `flutter test --concurrency=2` → **Pass +77 assertions** trước khi phải dừng sớm vì `test/generate_all_screenshots_test.dart` mất >5 phút để render 36 ảnh PNG.
- **Secrets Scan:** Không phát hiện API key/private key/password production lộ trong mã nguồn được Git theo dõi.

---

## 4. Các Vấn đề Cần Xử lý (Theo mức độ ưu tiên)

### 🔴 P1 — Chặn kiểm thử / vận hành local
1. **Thiếu `@supabase/storage-js` trong `backend/node_modules` local**
   - `backend/package.json` đã khai báo `"@supabase/storage-js": "2.117.3"`, nhưng `backend/node_modules/@supabase/storage-js` chưa tồn tại trên máy local khiến `supabase-object-store.test.ts` và `runtime-startup.test.ts` fail.
   - **Hướng xử lý:** Chạy `npm ci && npm run build` trong `backend/` rồi chạy lại `npm test`.

### 🟠 P2 — Nên sửa sớm
2. **Bất nhất quán & rò rỉ thông tin nhẹ trong `backend/src/auth/password-reset-service.ts`**
   - `genericOtpFailure()` trả HTTP `429` cho mã lỗi `OTP_INVALID_OR_EXPIRED` (trong khi `otp-service.ts` trả `422`).
   - Khối `try/catch` quanh `dependencies.store.complete(...)` ở hàm `complete()` nuốt mọi exception và đổi thành `503 DEPENDENCY_UNAVAILABLE`.
   - Trong `request()`, người dùng không tồn tại trả `202 { accepted: true }`, còn người dùng tồn tại nếu chạm ngưỡng gửi lại trong `store.issue()` lại bị ném `429 OTP_REQUEST_LIMITED` / `OTP_RESEND_TOO_SOON` → có thể dùng để dò email đã đăng ký sau 1–3 lần gọi.
3. **`mobile/test/generate_all_screenshots_test.dart` chạy mặc định trong `flutter test`**
   - Làm thời gian chạy `flutter test` kéo dài >5 phút và sinh file PNG trong lúc chạy unit/widget test.
   - **Hướng xử lý:** Gắn tag riêng (ví dụ `@Tags(['screenshot'])` trong `dart_test.yaml`) để CI/local `flutter test` không chạy trừ khi gọi tường minh.
4. **TypeScript type trong `backend/src/notifications/outbox.ts` thiếu `JOB_ALERT`**
   - Dòng 116 đang ép kiểu `category as 'APPLICATION' | 'CHAT' | 'INTERVIEW' | 'REPORT'`, thiếu `'JOB_ALERT'` đã có trong enum `NotificationCategory` của Prisma schema.

### 🟡 P3 — Tối ưu & vệ sinh repo
5. **Tối ưu query trong `backend/src/server.ts` (Socket publish callbacks)**
   - `publishMessage` và `publishMessageUpdate` đang thực hiện 2 truy vấn `prisma.user.findUnique` tách biệt cho `recipient` và `sender`; có thể gộp thành 1 truy vấn `findMany`.
6. **Dọn dẹp / chốt commit các thay đổi giao diện chưa commit ở `mobile/` và `README.md`**
   - Rà soát phần thay đổi carousel/assets (`candidate_browse_components.dart`, `candidate_jobs_screen.dart`, `pubspec.yaml`, `mobile/assets/images/`) trước khi commit lên `main` (vì `main` auto-deploy backend lên Northflank).

---

## 5. Ràng buộc Nghiệp vụ Còn Mở (`docs/open-items.md`)

Không tự ý bật `APP_STAGE=production` hay bịa luật nghiệp vụ cho các mục `BIZ-01`..`BIZ-16` khi chưa được duyệt:
- `BIZ-01` / `BIZ-05`: Chính sách lưu trữ (retention) & xóa dữ liệu tài khoản.
- `BIZ-02`: Giới hạn số file / dung lượng / định dạng bằng chứng báo cáo trên production (`EVIDENCE_MAX_FILES`, `EVIDENCE_MAX_BYTES`).
- `BIZ-03` / `BIZ-04` / `BIZ-13`: Luật lý do đổi lịch, từ chối đổi lịch, và hình thức phỏng vấn.
- `BIZ-11` / `BIZ-16`: Quyền thao tác của Recruiter khi Job bị `HIDDEN` và các trạng thái Job được phép sửa (`JOB_EDITABLE_STATUSES`).
- `BIZ-12` / `BIZ-15`: Văn bản đồng thuận chia sẻ hồ sơ khi Apply (`APPLICATION_CONSENT_MODE`, `APPLICATION_CONSENT_TEXT_VERSION`) và Terms/Privacy khi đăng ký.
- **Nghiệm thu cloud còn chờ:** Google Sign-In release (cấu hình SHA-1/SHA-256 & Web OAuth client trên Firebase), Email OTP qua Brevo, upload/download Supabase private bucket, apply/chat trên 2 thiết bị khác mạng.

---

## 6. Checklist Đề xuất cho Phiên Làm việc Tiếp theo

1. Chạy `cd backend && npm ci && npm run build && npm test` để xác nhận 31/31 test suites pass.
2. Sửa 3 điểm P2 (`password-reset-service.ts`, tag cho `generate_all_screenshots_test.dart`, type `NotificationCategory` trong `outbox.ts`).
3. Kiểm tra lại diff các file Flutter (`candidate_browse_components.dart`, `candidate_jobs_screen.dart`, `pubspec.yaml`, `mobile/assets/images/`) và chạy `flutter test` sau khi tách test screenshot.
4. Thực hiện checklist nghiệm thu E2E trên cloud với APK release `production`.
