# KẾ HOẠCH PHÂN CHIA CÔNG VIỆC DỰ ÁN INTERNGO (4 THÀNH VIÊN)
**Mô hình phân công:** Feature Ownership (Mỗi thành viên làm chủ 1 chức năng độc lập End-to-End: Mobile UI ➡️ Backend API ➡️ Database/Schema ➡️ Tests).

---

## 📌 I. QUY TRÌNH PHỐI HỢP DỰ ÁN (GIT FLOW & CI/CD)

```
[Nhánh develop] (Nhánh tích hợp chung)
       │
       ├───> feature/auth-and-admin               (Thành viên 1)
       ├───> feature/jobs-and-profile             (Thành viên 2)
       ├───> feature/recruitment-and-interview    (Thành viên 3)
       └───> feature/chat-realtime-devops         (Thành viên 4)
```

1. **Quy tắc làm việc trên nhánh Git**:
   - Nhánh `main`: Bản phát hành chính thức, luôn ở trạng thái chạy ổn định (Production).
   - Nhánh `develop`: Nhánh tích hợp các tính năng hoàn thiện từ 4 thành viên.
   - Mỗi thành viên làm việc độc lập trên nhánh `feature/...` của mình. Sau khi kiểm thử thành công ở máy cá nhân, tạo Pull Request (PR) hợp nhất về `develop`.
2. **Quy tắc Kiểm thử tự động (CI/CD Pipeline)**:
   - Hệ thống GitHub Actions tại `.github/workflows/ci.yml` tự động kiểm tra mỗi khi có Push/PR:
     - **Backend CI**: Kiểm tra database migration (PGlite), biên dịch TypeScript (`npm run build`), chạy 23 test suites (123 tests) qua Vitest (`npm test`).
     - **Mobile CI**: Kiểm tra cú pháp (`flutter analyze`), chạy 66 bài unit & widget tests (`flutter test`), đóng gói ra tệp `app-debug.apk`.
   - **Chỉ được merge vào `develop`/`main` khi toàn bộ bài test CI báo xanh (Pass 100%).

---

## 👥 II. CHI TIẾT CÔNG VIỆC 4 THÀNH VIÊN THEO TỪNG CHỨC NĂNG

---

### 👤 THÀNH VIÊN 1: Chức Năng Xác Thực, Phân Quyền & Quản Trị Hệ Thống (Admin)
> **Mục tiêu**: Xây dựng toàn bộ hệ thống đăng nhập/đăng ký, phân luồng theo vai trò người dùng (Guest, Candidate, Recruiter, Admin) và trung tâm kiểm duyệt, điều hành hệ thống của Quản trị viên.

#### 1. Trách nhiệm Mobile (Flutter)
- **Màn hình Đăng nhập & Đăng ký** (`mobile/lib/features/auth/auth_screens.dart`):
  - Biểu mẫu đăng ký/đăng nhập bằng Email & Password, chế độ ẩn/hiện mật khẩu.
  - Quên mật khẩu & xác thực mã OTP qua email.
- **Chính sách điều hướng phân quyền** (`mobile/lib/features/auth/auth_route_policy.dart`):
  - Điều hướng khách vãng lai (Guest) vào xem việc làm công khai.
  - Chuyển hướng đúng vai trò sau đăng nhập (`/candidate`, `/recruiter`, `/admin`).
  - Lưu trữ và khôi phục điểm đến `returnTo` khi ứng viên nhấn nút nộp đơn trước khi đăng nhập.
- **Phân hệ Quản trị viên (Admin Operations)** (`mobile/lib/features/admin/admin_operations_screen.dart`):
  - Duyệt và ẩn/khôi phục tin tuyển dụng.
  - Xử lý danh sách báo cáo vi phạm (Job Reports) từ ứng viên.
  - Xem nhật ký kiểm toán hệ thống (Audit Logs).
  - Điều chuyển quyền sở hữu doanh nghiệp (Company Transfer) bảo lưu lịch sử chat.
  - Quản lý danh sách tài khoản Admin và phân quyền năng lực `CAN_CREATE_ADMIN`.

#### 2. Trách nhiệm Backend (Node.js & Express 5)
- **Module Auth** (`backend/src/auth/`):
  - API đăng ký, đăng nhập xác thực token Firebase Admin SDK (`auth/router.ts`).
  - Middleware bảo vệ phân quyền theo vai trò (`auth/middleware.ts`).
  - Dịch vụ gửi email OTP đặt lại mật khẩu qua Brevo (`auth/create-password-reset.ts`).
- **Module Admin** (`backend/src/admin/router.ts` & `backend/src/reports/router.ts`):
  - API xử lý báo cáo sai phạm, khóa/mở khóa tin đăng, khóa tài khoản vi phạm.
  - API ghi vết kiểm toán (Audit Trail) cho mọi thao tác của quản trị viên.

#### 3. Trách nhiệm Database (PostgreSQL & Prisma)
- Quản trị các bảng trong `backend/prisma/schema.prisma`:
  - `User`, `Account`, `AccountPermission`, `AuditLog`, `Report`.

#### 4. Danh mục Kiểm thử (Testing Checklist)
- [x] `backend/tests/auth-router.test.ts`
- [x] `backend/tests/admin-router.test.ts`
- [x] `backend/tests/reports-router.test.ts`
- [x] `mobile/test/auth_route_policy_test.dart`
- [x] `mobile/test/admin_operations_screen_test.dart`
- [x] `mobile/test/admin_repository_test.dart`

---

### 👤 THÀNH VIÊN 2: Chức Năng Khám Phá Việc Làm & Hồ Sơ Ứng Viên (CV Số)
> **Mục tiêu**: Xây dựng toàn bộ phân hệ tìm kiếm việc làm thực tập, xem chi tiết tin tuyển dụng, lưu tin và quản lý thông tin năng lực/CV số của Ứng viên.

#### 1. Trách nhiệm Mobile (Flutter)
- **Màn hình Khám phá Việc làm** (`mobile/lib/features/jobs/candidate_jobs_screen.dart`):
  - Hiển thị danh sách việc làm dạng thẻ card tone xanh chuẩn (InternGo Blue).
  - Thanh tìm kiếm theo từ khóa vị trí, tên công ty.
  - Banner quảng bá công việc (`JobPromoCarouselPlaceholder`).
  - Tab chuyển đổi việc làm đề xuất ("Gợi ý") và việc làm đã lưu ("Đã lưu").
- **Bộ lọc & Thành phần tìm kiếm** (`mobile/lib/features/jobs/candidate_browse_components.dart`):
  - BottomSheet lọc theo danh mục ngành nghề (`industries`), hình thức (`workModes`), loại hợp đồng (`jobTypes`).
- **Màn hình Hồ sơ Ứng viên (Profile & CV)** (`mobile/lib/features/profile/candidate_profile_screen.dart`):
  - Quản lý học vấn, danh sách kỹ năng chuyên môn, kinh nghiệm thực tập.
  - Upload tệp CV dạng PDF lên bộ lưu trữ riêng tư.
  - Xem và tải bản in tóm tắt hồ sơ số dạng PDF Snapshot.

#### 2. Trách nhiệm Backend (Node.js & Express 5)
- **Module Việc làm & Danh mục**:
  - `backend/src/jobs/router.ts`: Tìm kiếm, phân trang, lọc tin, gợi ý tin phù hợp theo kỹ năng/vị trí.
  - `backend/src/catalogs/router.ts`: Cung cấp danh mục ngành nghề, trình độ học vấn, kỳ hạn lương, hình thức làm việc.
- **Module Hồ sơ & Tệp tin**:
  - `backend/src/profile/router.ts`: Cập nhật thông tin học vấn, kỹ năng ứng viên.
  - `backend/src/files/router.ts`: Quản lý tải lên CV và tệp đính kèm với giới hạn kích thước an toàn.
  - `backend/src/profile/snapshot-pdf.ts`: Sinh tự động file snapshot PDF chất lượng cao bằng thư viện PDFKit.

#### 3. Trách nhiệm Database (PostgreSQL & Prisma)
- Quản trị các bảng trong `backend/prisma/schema.prisma`:
  - `Job`, `JobSkill`, `JobHistory`, `Catalog`, `CandidateProfile`, `CandidateSkill`, `EducationHistory`, `SavedJob`, `FileAttachment`.

#### 4. Danh mục Kiểm thử (Testing Checklist)
- [x] `backend/tests/jobs-router.test.ts`
- [x] `backend/tests/catalogs.test.ts`
- [x] `backend/tests/profile-router.test.ts`
- [x] `backend/tests/files-router.test.ts`
- [x] `mobile/test/candidate_jobs_screen_test.dart`
- [x] `mobile/test/snapshot_pdf_page_controls_test.dart`

---

### 👤 THÀNH VIÊN 3: Chức Năng Tuyển Dụng, Nộp Đơn & Phỏng Vấn
> **Mục tiêu**: Xây dựng toàn bộ vòng đời ứng tuyển: nộp đơn từ ứng viên, tiếp nhận hồ sơ, quản lý tin của nhà tuyển dụng, lên lịch và chấm điểm phỏng vấn.

#### 1. Trách nhiệm Mobile (Flutter)
- **Luồng Nộp đơn Ứng tuyển** (`mobile/lib/features/applications/application_screens.dart`):
  - Màn hình nộp đơn xin thực tập kèm thư giới thiệu và xác nhận điều khoản chấp thuận (`Consent Mode`).
  - Danh sách và màn hình chi tiết theo dõi tiến độ đơn ứng tuyển (`SUBMITTED`, `REVIEWING`, `INTERVIEW`, `HIRED`, `REJECTED`).
- **Phân hệ Nhà tuyển dụng (Recruiter Jobs & Company)**:
  - `mobile/lib/features/company/company_screens.dart`: Cập nhật thông tin doanh nghiệp, logo, ảnh bìa (chống lỗi tràn layout ở cỡ chữ 2.0x).
  - `mobile/lib/features/jobs/recruiter_job_screens.dart`: Đăng tin tuyển dụng mới, quản lý trạng thái tin (`DRAFT`, `ACTIVE`, `PAUSED`).
- **Quản lý Lịch phỏng vấn & Chấm điểm** (`mobile/lib/features/interviews/interview_screens.dart`):
  - Lên lịch phỏng vấn Online/Trực tiếp, phòng họp/địa chỉ phỏng vấn.
  - Ứng viên yêu cầu dời lịch hẹn hoặc hủy lịch phỏng vấn.
  - Bảng tiêu chí chấm điểm và kết luận đánh giá kết quả sau phỏng vấn.

#### 2. Trách nhiệm Backend (Node.js & Express 5)
- **Module Nộp đơn (Applications)** (`backend/src/applications/router.ts`):
  - Máy trạng thái đơn ứng tuyển, kiểm tra điều kiện không cho nộp trùng 2 lần trên 1 tin.
  - Tạo snapshot bất biến lưu lại thông tin ứng viên tại thời điểm nộp đơn.
- **Module Doanh nghiệp (Companies)** (`backend/src/companies/router.ts`):
  - CRUD thông tin doanh nghiệp và xác minh đại diện tuyển dụng.
- **Module Phỏng vấn (Interviews)** (`backend/src/interviews/router.ts`):
  - Ràng buộc lịch hẹn phải ở tương lai, giới hạn số lần xin dời lịch, ghi nhận bảng điểm đánh giá.
- **Bộ lập lịch ngầm** (`backend/src/scheduler.ts`):
  - Tác vụ tự động quét và đóng các tin tuyển dụng và lịch phỏng vấn đã quá hạn.

#### 3. Trách nhiệm Database (PostgreSQL & Prisma)
- Quản trị các bảng trong `backend/prisma/schema.prisma`:
  - `Company`, `CompanyImage`, `Application`, `ApplicationHistory`, `Interview`, `InterviewSchedule`, `InterviewEvaluation`.

#### 4. Danh mục Kiểm thử (Testing Checklist)
- [x] `backend/tests/applications-router.test.ts`
- [x] `backend/tests/companies-router.test.ts`
- [x] `backend/tests/interviews-router.test.ts`
- [x] `backend/tests/scheduler.test.ts`
- [x] `mobile/test/application_screens_test.dart`
- [x] `mobile/test/company_management_screen_test.dart`
- [x] `mobile/test/interview_screens_test.dart`
- [x] `mobile/test/interview_repository_test.dart`

---

### 👤 THÀNH VIÊN 4: Chức Năng Giao Tiếp Realtime (Chat), Thông Báo & Vận Hành CI/CD
> **Mục tiêu**: Xây dựng kênh trao đổi tin nhắn 1-1 trực tiếp qua WebSocket Socket.IO, trung tâm thông báo đẩy trong ứng dụng, quản trị hạ tầng Cloud và tự động hóa CI/CD.

#### 1. Trách nhiệm Mobile (Flutter)
- **Màn hình Chat Thời gian thực**:
  - Giao diện phòng chat 1-1 giữa Ứng viên và Nhà tuyển dụng.
  - Hiển thị danh sách cuộc trò chuyện, huy hiệu đếm tin nhắn chưa đọc, thời gian nhắn tin tức thì.
  - Chế độ chỉ đọc đối với các đơn ứng tuyển đã kết thúc/từ chối.
- **Màn hình Thông báo hệ thống** (`mobile/lib/features/notifications/notifications_screen.dart`):
  - Hộp thư nhận thông báo thay đổi trạng thái đơn, lời mời phỏng vấn, tin nhắn mới.
  - Đánh dấu đã đọc từng thông báo hoặc toàn bộ hộp thư.

#### 2. Trách nhiệm Backend (Node.js, Socket.IO & Realtime)
- **Hạ tầng WebSocket Realtime** (`backend/src/chat/socket.ts` & `backend/src/chat/router.ts`):
  - Xây dựng server Socket.IO xác thực token Firebase khi bắt tay (handshake).
  - Quản lý phòng chat (rooms) riêng biệt, lưu trữ lịch sử tin nhắn vào PostgreSQL.
  - Ngắt kết nối socket lập tức khi tài khoản bị khóa hoặc chuyển giao doanh nghiệp.
- **Trung tâm thông báo (Notification Center)** (`backend/src/notifications/`):
  - API quản lý danh sách thông báo và cài đặt nhận tin in-app.
  - Bộ điều phối thông báo (`notification-dispatcher.ts`) phát tín hiệu khi có sự kiện nghiệp vụ.

#### 3. Trách nhiệm Hạ tầng, DevOps & CI/CD
- **GitHub Actions Pipeline** (`.github/workflows/ci.yml`):
  - Giám sát pipeline tự động build, test backend và mobile, xuất bản file `app-debug.apk`.
- **Tập lệnh vận hành 1-Click**:
  - Duy trì các file kịch bản chạy nhanh: `CHAY_DU_AN.bat`, `TAT_DU_AN.bat`, `scripts/stop-project.ps1`.
- **Triển khai Cloud & Môi trường**:
  - Cấu hình file triển khai Render Web Service (`deployment/render-free.yaml`).
  - Quản lý bộ lưu trữ đám mây Supabase / Firebase Storage rules (`storage.rules`).

#### 4. Danh mục Kiểm thử (Testing Checklist)
- [x] `backend/tests/chat-router.test.ts`
- [x] `backend/tests/notifications-router.test.ts`
- [x] `backend/tests/notification-dispatcher.test.ts`
- [x] `backend/scripts/verify-realtime.mjs`
- [x] `backend/scripts/verify-migration.mjs`
- [x] `mobile/test/chat_models_test.dart`

---

## 📊 III. MA TRẬN PHÂN CHIA VÀ FILE QUẢN LÝ (TỔNG KẾT)

| Thành viên | Tên Chức Năng | Thư mục Mobile chính | Thư mục Backend chính | Bảng Database phụ trách | Nhánh Git |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **TV 1** | **Xác thực & Quản trị Admin** | `mobile/.../features/auth/`<br>`mobile/.../features/admin/` | `backend/src/auth/`<br>`backend/src/admin/`<br>`backend/src/reports/` | `User`, `Account`, `AuditLog`, `Report` | `feature/auth-and-admin` |
| **TV 2** | **Việc làm & Hồ sơ Ứng viên** | `mobile/.../features/jobs/`<br>`mobile/.../features/profile/` | `backend/src/jobs/`<br>`backend/src/profile/`<br>`backend/src/catalogs/`<br>`backend/src/files/` | `Job`, `CandidateProfile`, `Skill`, `Education`, `SavedJob` | `feature/jobs-and-profile` |
| **TV 3** | **Tuyển dụng & Phỏng vấn** | `mobile/.../features/applications/`<br>`mobile/.../features/interviews/`<br>`mobile/.../features/company/` | `backend/src/applications/`<br>`backend/src/interviews/`<br>`backend/src/companies/`<br>`backend/src/scheduler.ts` | `Company`, `Application`, `Interview`, `InterviewSchedule`, `Evaluation` | `feature/recruitment-and-interview` |
| **TV 4** | **Chat Realtime & CI/CD** | `mobile/.../features/notifications/`<br>`mobile/.../features/chat/` | `backend/src/chat/`<br>`backend/src/notifications/`<br>`.github/workflows/` | `Conversation`, `Message`, `Notification`, CI/CD Pipeline | `feature/chat-realtime-devops` |

---

## 🚀 IV. HƯỚNG DẪN KIỂM TRA TRƯỚC KHI TẠO PULL REQUEST (PRE-PR CHECKLIST)

Trước khi mỗi thành viên tạo Pull Request nhập vào `develop`:
1. **Kiểm tra Backend**:
   ```bash
   cd backend
   npm run build
   npm test
   ```
2. **Kiểm tra Mobile**:
   ```bash
   cd mobile
   flutter analyze
   flutter test
   ```
3. Sau khi đẩy nhánh lên GitHub, kiểm tra xem GitHub Actions có hiển thị **dấu tích xanh (CI Pass)** hay không trước khi bấm Merge.
