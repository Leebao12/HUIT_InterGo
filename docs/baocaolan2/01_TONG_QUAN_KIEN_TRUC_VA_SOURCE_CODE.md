# TỔNG QUAN KIẾN TRÚC & PHÂN TÍCH SOURCE CODE DỰ ÁN INTERNGO
> **Học phần:** Phát triển ứng dụng trên thiết bị di động (PTUDDD)  
> **Giai đoạn báo cáo:** Báo cáo lần 2  
> **Nền tảng mục tiêu:** Android-first Mobile App (Flutter) & Backend API Server (Node.js/Express 5/TypeScript)  
> **Cơ sở dữ liệu:** PostgreSQL (Prisma ORM) & Cloud Storage (Supabase/Firebase) & Realtime (Socket.IO)

---

## 🏗️ 1. TỔNG QUAN HỆ THỐNG & TRIẾT LÝ THIẾT KẾ

Dự án **InternGo** là nền tảng kết nối tuyển dụng thực tập sinh và cơ hội việc làm đầu đời dành cho sinh viên. Hệ thống được thiết kế theo các tiêu chuẩn kỹ thuật hiện đại:
- **Nguyên tắc "Server-Enforced Authorization"**: Mọi quyền hạn, trạng thái nghiệp vụ và tính hợp lệ của dữ liệu đều được xác thực và cưỡng chế tại Backend (Node.js/PostgreSQL). Giao diện Mobile không tự quyết định quyền truy cập hay trạng thái nghiệp vụ.
- **Mô hình "End-to-End Feature Ownership"**: Mỗi module nghiệp vụ lớn được tổ chức theo chiều dọc (Vertical Slice), bao gồm từ Giao diện Flutter ➡️ State Management (Riverpod) ➡️ Network Repository ➡️ Backend API Router/Service ➡️ Prisma Schema/Database Table ➡️ Bộ Test Suites tự động.

```
┌────────────────────────────────────────────────────────────────────────┐
│                      ỨNG DỤNG MOBILE (FLUTTER)                         │
│  - Presentation: Widgets, Screens, Components (Material 3 Theme)      │
│  - Logic: Riverpod Providers, Notifiers, Route Policy                 │
│  - Data: Repositories, Models, ApiClient (Dio)                         │
└──────────────────────────────────┬─────────────────────────────────────┘
                                   │ HTTPS REST API & WSS Socket.IO
                                   ▼
┌────────────────────────────────────────────────────────────────────────┐
│                   HỆ THỐNG BACKEND (EXPRESS 5 + TS)                    │
│  - Middleware: Firebase Token Authentication, Role-based Guard        │
│  - Routers: Auth, Jobs, Profile, Applications, Interviews, Admin...    │
│  - Realtime: Socket.IO Server (Authenticated Handshake, Rooms)         │
│  - Storage: Supabase / Firebase Object Storage (Private/Public)        │
│  - Worker: Scheduler ngầm quét tin hết hạn & dọn dẹp lịch phỏng vấn   │
└──────────────────────────────────┬─────────────────────────────────────┘
                                   │ Prisma ORM Client
                                   ▼
┌────────────────────────────────────────────────────────────────────────┐
│                   CƠ SỞ DỮ LIỆU (POSTGRESQL CLOUD)                     │
│  - 25+ Tables: User, Job, Application, Interview, Report, AuditLog...  │
│  - Transactional State Machines & Immutable Application Snapshots      │
└────────────────────────────────────────────────────────────────────────┘
```

---

## 📂 2. PHÂN TÍCH CẤU TRÚC SOURCE CODE BACKEND

Mã nguồn backend nằm tại thư mục `backend/`, được phát triển bằng **Node.js, Express 5, TypeScript và Prisma ORM**, tuân thủ mô hình module hóa cao:

### 2.1. Cấu trúc thư mục `backend/src/`
- **`app.ts` & `server.ts`**:
  - `app.ts`: Khởi tạo ứng dụng Express 5, cấu hình bảo mật `helmet`, nén dữ liệu `compression`, CORS whitelist, parsing JSON body và gắn kết tất cả các module router vào prefix `/api/v1/`.
  - `server.ts`: Khởi chạy HTTP server kết hợp WebSocket server (Socket.IO) và lắng nghe cổng `PORT` (mặc định 4000).
- **`auth/` (Module Xác thực & Phân quyền)**:
  - `router.ts`: Đăng ký tài khoản, đồng bộ Firebase Auth token, đăng nhập, đặt lại mật khẩu bằng mã OTP 6 số.
  - `identity-middleware.ts`: Xác thực Bearer token qua Firebase Admin SDK, truy vấn bảng `User` trong PostgreSQL để gán ngữ cảnh người dùng (`req.authSession`).
  - `brevo-mailer.ts` & `development-mailer.ts`: Dịch vụ gửi email chứa mã OTP khôi phục mật khẩu.
  - `prisma-otp-store.ts`: Quản lý hạn mức (3 lần/giờ, 5 lần thử sai, hiệu lực 5 phút) và vô hiệu hóa OTP cũ.
- **`jobs/` (Module Việc làm)**:
  - `router.ts`: Tìm kiếm tin tuyển dụng, lọc đa tiêu chí (ngành nghề, hình thức làm việc, địa điểm), phân trang, xem chi tiết tin, lưu tin (`/saved`), thuật toán gợi ý tin (`/recommendations`).
  - `public-job-policy.ts`: Quy tắc hiển thị tin công khai: chỉ hiển thị tin có trạng thái `ACTIVE`, chưa quá hạn `applicationDeadline`, trạng thái kiểm duyệt `NORMAL`, và tài khoản nhà tuyển dụng đang hoạt động.
- **`profile/` & `files/` (Module Hồ sơ & Tệp đính kèm)**:
  - `profile/router.ts`: Quản lý thông tin ứng viên: học vấn (`Education`), kinh nghiệm (`Experience`), kỹ năng chuyên môn (`CandidateSkill`), liên kết cá nhân (`PersonalLink`).
  - `profile/snapshot-pdf.ts`: Bộ sinh tệp PDF Snapshot tự động từ hồ sơ số ứng viên bằng thư viện `PDFKit`.
  - `files/router.ts`: Upload tệp CV (giới hạn 5MB), ảnh logo/ảnh bìa công ty, tệp bằng chứng tố cáo vi phạm.
  - `files/private-object-store.ts`, `supabase-object-store.ts`, `firebase-object-store.ts`: Bộ điều hợp lưu trữ đám mây với cơ chế bảo vệ quyền đọc theo phiên người dùng.
- **`applications/` (Module Đơn ứng tuyển)**:
  - `router.ts`: Tiếp nhận đơn ứng tuyển, kiểm tra chống nộp trùng lặp, tạo snapshot bất biến (immutable snapshot) lưu trữ thông tin ứng viên và CV tại thời điểm nộp đơn, máy trạng thái chuyển đổi tiến độ hồ sơ.
  - `profile-snapshot.ts`: Đóng băng dữ liệu hồ sơ khi nộp đơn để bảo toàn lịch sử tuyển dụng kể cả khi ứng viên chỉnh sửa hồ sơ sau này.
- **`interviews/` (Module Lịch phỏng vấn & Đánh giá)**:
  - `router.ts`: Lên lịch phỏng vấn (bắt buộc thời gian trong tương lai, kiểm tra xung đột lịch half-open intervals), ứng viên yêu cầu dời lịch hẹn (tối đa 2 lần), nhà tuyển dụng cập nhật tham gia và gửi bảng điểm đánh giá 5 tiêu chí (1-5 điểm).
- **`companies/` (Module Doanh nghiệp)**:
  - `router.ts`: Đăng ký và cập nhật hồ sơ pháp lý công ty, upload ảnh logo và cover, xem thông báo kiểm duyệt.
- **`chat/` (Module Giao tiếp Realtime)**:
  - `socket.ts`: Quản lý kết nối WebSocket Socket.IO, xác thực token lúc bắt tay (handshake), quản lý phòng chat 1-1 riêng biệt, tự động ngắt kết nối khi tài khoản bị khóa.
  - `router.ts`: Lấy danh sách hội thoại, lịch sử tin nhắn, đánh dấu đã đọc.
- **`notifications/` (Module Thông báo)**:
  - `router.ts`: Hộp thư thông báo trong ứng dụng (In-App), cài đặt nhận tin theo danh mục.
  - `notification-dispatcher.ts`: Bộ điều phối sự kiện tự động phát thông báo khi có thay đổi trạng thái đơn, lịch phỏng vấn, tin nhắn.
  - `firebase-push.ts`: Đẩy thông báo Cloud Messaging (FCM) tới thiết bị di động.
- **`admin/` & `reports/` (Module Quản trị & Xử lý vi phạm)**:
  - `reports/router.ts`: Ứng viên gửi báo cáo sai phạm tin tuyển dụng kèm ảnh chứng cứ.
  - `admin/router.ts`: Hàng đợi duyệt tin, xử lý vi phạm (Cảnh báo, Ẩn tin, Khóa NTD), xem chat vụ việc ở chế độ chỉ xem (Read-only Case Chat), nhật ký kiểm toán (Audit Trail), chuyển giao công ty (Company Transfer), quản lý phân quyền Admin.
- **`worker/` (Module Tác vụ nền)**:
  - `scheduler.ts`: Tự động quét và đóng các tin tuyển dụng quá hạn (`ACTIVE` ➡️ `EXPIRED`), hủy các lịch phỏng vấn quá hạn mà ứng viên chưa xác nhận.

---

## 📱 3. PHÂN TÍCH CẤU TRÚC SOURCE CODE MOBILE (FLUTTER)

Mã nguồn mobile nằm tại thư mục `mobile/lib/`, được xây dựng bằng **Flutter 3.x, Riverpod (State Management) và GoRouter (Declarative Routing)**:

### 3.1. Cấu trúc thư mục `mobile/lib/`
- **`main.dart`**: Điểm khởi nhập (Entrypoint), khởi tạo Flutter Binding, nạp font chữ `BeVietnamPro`, khởi tạo Firebase Client và cấu hình Riverpod `ProviderScope`.
- **`app/`**:
  - `interngo_app.dart`: Khai báo `appRouterProvider` định tuyến toàn bộ 30+ màn hình của ứng dụng, lắng nghe thay đổi trạng thái xác thực để điều hướng theo vai trò (Role Routing).
  - `theme.dart`: Hệ thống Design System chuẩn Material 3 với bảng màu thương hiệu InternGo Blue (`#0C7FF2`), Deep Blue (`#0758C9`), Navy (`#0B1F3A`), và kiểu chữ `BeVietnamPro`.
  - `app_navigation_bar.dart`: Thanh điều hướng dưới đáy (Bottom Navigation Bar) tự động thích ứng theo vai trò (Ứng viên hoặc Khách vãng lai).
- **`core/`**:
  - `network/api_client.dart`: Lớp bao bọc Dio HTTP client, tự động gắn kèm `Authorization: Bearer <Firebase_ID_Token>`, chuẩn hóa mã lỗi `ApiFailure`.
  - `network/api_health_client.dart`: Kiểm tra tình trạng kết nối tới máy chủ backend.
  - `config/build_environment.dart`: Quản lý cấu hình biến môi trường (`API_BASE_URL`, chế độ Development/Production).
- **`features/` (Các phân hệ chức năng chuyên biệt)**:
  - **`auth/`**: `auth_screens.dart` (Đăng nhập, Đăng ký, Quên mật khẩu OTP, Lỗi xác thực, Role Home Dashboard), `auth_providers.dart`, `auth_route_policy.dart` (Chính sách điều hướng phân quyền chặt chẽ).
  - **`jobs/`**: `candidate_jobs_screen.dart` (Khám phá, Tìm kiếm, Đề xuất, Đã lưu, Chi tiết tin, Nộp đơn), `candidate_browse_components.dart` (Bộ lọc ngành nghề, hình thức làm việc), `recruiter_job_screens.dart` (Quản lý tin đăng, Đăng tin mới).
  - **`profile/`**: `candidate_profile_screen.dart` (Hồ sơ cá nhân, trình độ học vấn, kinh nghiệm, kỹ năng, upload CV PDF, xem snapshot CV).
  - **`applications/`**: `application_screens.dart` (Danh sách đơn của ứng viên/nhà tuyển dụng, chi tiết tiến trình nộp đơn, duyệt đơn, từ chối kèm lý do), `application_pdf_viewer.dart` (Xem tệp PDF Snapshot).
  - **`interviews/`**: `interview_screens.dart` (Lên lịch phỏng vấn, danh sách lịch hẹn, yêu cầu dời lịch hẹn, chấm điểm phỏng vấn 5 tiêu chí).
  - **`company/`**: `company_screens.dart` (Quản lý hồ sơ công ty, logo, ảnh bìa, danh sách quyết định kiểm duyệt từ Admin).
  - **`chat/`**: `conversation_list_screen.dart` (Danh sách các cuộc trò chuyện), `chat_thread_screen.dart` (Phòng chat realtime 1-1, lắng nghe sự kiện Socket.IO).
  - **`notifications/`**: `notifications_screen.dart` (Hộp thư thông báo hệ thống, lọc theo loại, đăng ký nhận push FCM).
  - **`reports/`**: `report_screens.dart` (Gửi báo cáo vi phạm kèm ảnh bằng chứng, quản lý báo cáo cá nhân).
  - **`admin/`**: `admin_operations_screen.dart` (Hàng đợi báo cáo vi phạm, chuyển giao doanh nghiệp, phân quyền `CAN_CREATE_ADMIN`), `admin_audit_screen.dart` (Nhật ký kiểm toán toàn hệ thống).
  - **`diagnostics/`**: `diagnostic_screen.dart` (Kiểm tra trạng thái kết nối backend, chẩn đoán hệ thống).

---

## 💾 4. CƠ SỞ DỮ LIỆU & SCHEMA PRISMA (POSTGRESQL)

Cơ sở dữ liệu được quản lý tập trung tại `backend/prisma/schema.prisma` với hơn 25 bảng thực thể liên kết chặt chẽ:
1. **Quản trị Tài khoản & Phân quyền**: `User`, `Account`, `AdminPermission`, `AccountStatusHistory`, `AuditLog`.
2. **Doanh nghiệp & Tuyển dụng**: `Company`, `RecruiterCompany`, `Job`, `JobSkill`, `JobModerationHistory`, `JobStatusHistory`.
3. **Ứng viên & Hồ sơ**: `CandidateProfile`, `Education`, `Experience`, `Skill`, `CandidateSkill`, `PersonalLink`, `SavedJob`, `StoredFile`.
4. **Ứng tuyển & Hồ sơ bất biến**: `Application`, `ApplicationSnapshot`, `ApplicationStatusHistory`, `ApplicationConsentRecord`.
5. **Phỏng vấn & Đánh giá**: `Interview`, `InterviewHistory`, `InterviewEvaluation`, `InterviewInternalNote`.
6. **Giao tiếp & Tương tác**: `Conversation`, `ChatMessage`, `ConversationReadState`, `Notification`, `NotificationPreference`, `DeviceToken`.
7. **Kiểm duyệt & An toàn**: `JobReport`, `ReportEvidence`, `JobReportHistory`, `ModerationAction`, `OtpChallenge`, `IdempotencyRecord`.

---

## 📊 5. TỔNG KẾT BẢNG SỐ LIỆU SOURCE CODE

| Hạng mục | Số lượng | Ghi chú |
| :--- | :--- | :--- |
| **Mobile Screens (Màn hình Flutter)** | **30+ màn hình** | Bao phủ 100% 4 vai trò: Guest, Candidate, Recruiter, Admin |
| **Mobile Tests (Kiểm thử Flutter)** | **23 test files (66+ tests)** | Unit tests, Widget tests, Layout Overflow & Typography tests |
| **Backend Endpoints (REST API)** | **45+ APIs** | Thiết kế chuẩn RESTful, có tài liệu `docs/api/openapi.yaml` |
| **Backend Test Suites (Vitest)** | **28 test files (123+ tests)** | Kiểm thử tích hợp toàn bộ router, middleware, scheduler |
| **Database Entities (Prisma)** | **25+ bảng** | Ràng buộc khóa ngoại, chỉ mục (indexes), quan hệ chặt chẽ |
| **Hạ tầng CI/CD & Scripts** | **GitHub Actions + BAT** | Tự động hóa kiểm thử và đóng gói bản build APK |
