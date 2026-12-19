# KẾ HOẠCH PHÂN CHIA NGHIỆP VỤ CHO 4 THÀNH VIÊN (INTERNGO)
> **Mô hình triển khai:** Feature-Based Ownership (Mỗi thành viên làm chủ trọn vẹn 1 phân hệ chức năng độc lập End-to-End từ Mobile Flutter ➡️ Backend API ➡️ Database PostgreSQL ➡️ Automated Tests).

---

## 📌 I. SƠ ĐỒ PHÂN CHIA TỔNG THỂ & GIT FLOW

```
[Nhánh develop] ─── (Nhánh tích hợp code chung đã kiểm thử Pass 100%)
       │
       ├───> feature/auth-and-admin            ──> 🛡️ THÀNH VIÊN 1: Xác Thực & Quản Trị Admin
       ├───> feature/jobs-and-profile          ──> 💼 THÀNH VIÊN 2: Khám Phá Việc Làm & CV Số
       ├───> feature/recruitment-and-interview ──> 📝 THÀNH VIÊN 3: Tuyển Dụng & Phỏng Vấn
       └───> feature/chat-realtime-devops      ──> 💬 THÀNH VIÊN 4: Chat Realtime & CI/CD
```

---

## 👥 II. CHI TIẾT NHIỆM VỤ TỪNG THÀNH VIÊN

---

### 1️⃣ THÀNH VIÊN 1: Phân Hệ Xác Thực, Phân Quyền & Quản Trị Hệ Thống (Admin)
- **Git Branch làm việc**: `feature/auth-and-admin`
- **Mục tiêu**: Xây dựng toàn bộ hệ thống đăng ký, đăng nhập, quên mật khẩu OTP, phân luồng điều hướng theo vai trò (Guest, Candidate, Recruiter, Admin) và trung tâm điều hành kiểm duyệt, xử lý vi phạm của Quản trị viên.

#### A. Trách nhiệm Mobile (Flutter):
1. **Màn hình Đăng nhập & Đăng ký** (`mobile/lib/features/auth/auth_screens.dart`):
   - Biểu mẫu đăng nhập bằng Email & Mật khẩu, nút ẩn/hiện mật khẩu, kiểm tra hợp lệ dữ liệu.
   - Biểu mẫu đăng ký tài khoản với lựa chọn vai trò (Ứng viên hoặc Nhà tuyển dụng).
   - Màn hình Quên mật khẩu & xác nhận mã OTP 6 số qua email.
   - Màn hình Thông báo lỗi xác thực và phân luồng đăng nhập lại.
2. **Chính sách điều hướng phân quyền** (`mobile/lib/features/auth/auth_route_policy.dart`):
   - Quản lý trạng thái phiên đăng nhập của người dùng.
   - Điều hướng khách vãng lai (Guest) xem việc làm công khai; lưu lại vị trí đích (`returnTo`) khi khách bấm nộp đơn để quay lại đúng vị trí sau khi đăng nhập.
   - Chuyển hướng đúng vai trò sau khi đăng nhập thành công (`/candidate`, `/recruiter`, `/admin`).
3. **Phân hệ Quản trị viên (Admin Operations)** (`mobile/lib/features/admin/admin_operations_screen.dart`):
   - Hàng đợi tiếp nhận báo cáo vi phạm tin tuyển dụng từ ứng viên (`AdminReportsScreen`).
   - Xử lý vi phạm với các biện pháp chế tài: Cảnh báo (`WARNING`), Ẩn tin (`HIDE_JOB`), Khóa tài khoản nhà tuyển dụng (`LOCK_RECRUITER`).
   - Màn hình xem tệp chứng cứ riêng tư và đọc nội dung chat vụ việc ở chế độ chỉ xem (`AdminCaseConversationScreen`).
   - Nghiệp vụ Chuyển giao quyền sở hữu công ty (`AdminCompanyTransferScreen`).
   - Quản lý danh sách tài khoản Admin và cấp/thu hồi quyền `CAN_CREATE_ADMIN` (`AdminCapabilitiesScreen`).
4. **Nhật ký kiểm toán hệ thống** (`mobile/lib/features/admin/admin_audit_screen.dart`):
   - Hiển thị danh sách lịch sử thao tác của các Admin trên toàn hệ thống.

#### B. Trách nhiệm Backend (Node.js/Express 5 & TypeScript):
1. **Module Auth** (`backend/src/auth/`):
   - API đăng nhập, đăng ký, đồng bộ Firebase Auth ID Token (`auth/router.ts`).
   - Middleware xác thực phiên và phân quyền RBAC (`auth/identity-middleware.ts`).
   - Dịch vụ gửi email mã OTP đặt lại mật khẩu qua Brevo Mailer (`auth/brevo-mailer.ts`, `auth/create-password-reset.ts`).
   - Quản lý hạn mức OTP trong database (`auth/prisma-otp-store.ts`).
2. **Module Admin & Xử lý báo cáo** (`backend/src/admin/router.ts` & `backend/src/reports/router.ts`):
   - API xử lý hàng đợi báo cáo, quyết định kiểm duyệt và chế tài xử phạt.
   - API ghi nhận và tra cứu nhật ký kiểm toán hệ thống (`AuditTrail`).
   - API chuyển giao doanh nghiệp an toàn trong một database transaction.

#### C. Bảng Database phụ trách (PostgreSQL & Prisma):
- `User`: Quản lý thông tin tài khoản người dùng, email, họ tên, vai trò, trạng thái khóa.
- `Account`: Quản lý hồ sơ định danh người dùng.
- `AdminPermission`: Lưu trữ quyền hạn đặc biệt của Admin (như `CAN_CREATE_ADMIN`).
- `AuditLog`: Lưu vết toàn bộ hành vi nhạy cảm của các quản trị viên.
- `OtpChallenge`: Quản lý vòng đời mã OTP khôi phục mật khẩu.

#### D. Bộ Test Suites cần chạy Pass trước khi Merge:
```bash
# Backend Tests
npm test backend/tests/auth-router.test.ts
npm test backend/tests/admin-router.test.ts
npm test backend/tests/reports-router.test.ts

# Mobile Tests
flutter test test/auth_route_policy_test.dart
flutter test test/admin_operations_screen_test.dart
flutter test test/admin_repository_test.dart
```

---

### 2️⃣ THÀNH VIÊN 2: Phân Hệ Khám Phá Việc Làm & Hồ Sơ Ứng Viên (CV Số)
- **Git Branch làm việc**: `feature/jobs-and-profile`
- **Mục tiêu**: Xây dựng toàn bộ phân hệ tìm kiếm việc làm thực tập, xem chi tiết tin, lưu tin, thuật toán gợi ý việc làm và quản lý thông tin năng lực / sinh CV số của Ứng viên.

#### A. Trách nhiệm Mobile (Flutter):
1. **Màn hình Khám phá Việc làm** (`mobile/lib/features/jobs/candidate_jobs_screen.dart`):
   - Hiển thị danh sách tin tuyển dụng dạng thẻ card với bảng màu xanh InternGo Blue chuẩn Material 3.
   - Thanh tìm kiếm việc làm theo từ khóa vị trí, tên công ty.
   - Banners quảng bá việc làm và cơ hội thực tập mới (`JobPromoCarouselPlaceholder`).
   - Tab chuyển đổi giữa "Việc làm đề xuất (Gợi ý)" và "Việc làm đã lưu (Đã lưu)".
2. **Bộ lọc chuyên sâu** (`mobile/lib/features/jobs/candidate_browse_components.dart`):
   - Giao diện BottomSheet lọc tin theo: Ngành nghề, Hình thức làm việc (Onsite, Remote, Hybrid), Loại hợp đồng (Thực tập sinh, Fresher), Địa điểm.
3. **Màn hình Chi tiết tin tuyển dụng** (`CandidateJobDetailScreen`):
   - Hiển thị mô tả công việc, yêu cầu tuyển dụng, chế độ đãi ngộ, mức lương, hạn nộp.
   - Các nút thao tác nhanh: Lưu tin, Báo cáo tin vi phạm, Nhắn tin với HR, Nộp đơn ứng tuyển.
4. **Màn hình Hồ sơ cá nhân (CV Số)** (`mobile/lib/features/profile/candidate_profile_screen.dart`):
   - Quản lý học vấn (`Education`), kinh nghiệm thực tập (`Experience`), danh sách kỹ năng chuyên môn (`Skills`), liên kết cá nhân (GitHub, Portfolio).
   - Tải lên tệp CV PDF (tối đa 5MB) lưu trữ an toàn.
   - Xem và tải tệp PDF Snapshot hồ sơ số do hệ thống kết xuất.

#### B. Trách nhiệm Backend (Node.js/Express 5 & TypeScript):
1. **Module Việc làm & Danh mục**:
   - `backend/src/jobs/router.ts`: API tìm kiếm, phân trang, lọc tin, xem chi tiết tin tuyển dụng.
   - `backend/src/jobs/public-job-policy.ts`: Bộ lọc logic đảm bảo chỉ hiển thị các tin hợp lệ.
   - Thuật toán gợi ý việc làm dựa trên mức độ trùng khớp kỹ năng chuyên môn (`skills`).
   - `backend/src/catalogs/router.ts`: Cung cấp danh mục ngành nghề, trình độ học vấn, hình thức làm việc.
2. **Module Hồ sơ & Tệp tin**:
   - `backend/src/profile/router.ts`: API quản lý thông tin học vấn, kỹ năng, kinh nghiệm của ứng viên.
   - `backend/src/profile/snapshot-pdf.ts`: Bộ sinh tệp PDF Snapshot hồ sơ số tự động bằng thư viện `PDFKit`.
   - `backend/src/files/router.ts`: Quản lý tải lên CV dạng PDF và kiểm tra kích thước an toàn.

#### C. Bảng Database phụ trách (PostgreSQL & Prisma):
- `Job`: Quản lý thông tin chi tiết tin tuyển dụng.
- `JobSkill`: Bảng trung gian liên kết kỹ năng yêu cầu của tin tuyển dụng.
- `CandidateProfile`: Thông tin hồ sơ năng lực của ứng viên.
- `CandidateSkill`: Kỹ năng chuyên môn của ứng viên.
- `Education`: Lịch sử học vấn, trường đại học, chuyên ngành.
- `Experience`: Kinh nghiệm làm việc, dự án thực tập.
- `SavedJob`: Danh sách tin tuyển dụng đã lưu của từng ứng viên.
- `StoredFile`: Quản lý siêu dữ liệu các tệp CV và tài liệu riêng tư.

#### D. Bộ Test Suites cần chạy Pass trước khi Merge:
```bash
# Backend Tests
npm test backend/tests/jobs-router.test.ts
npm test backend/tests/catalogs.test.ts
npm test backend/tests/profile-router.test.ts
npm test backend/tests/files-router.test.ts

# Mobile Tests
flutter test test/candidate_jobs_screen_test.dart
flutter test test/snapshot_pdf_page_controls_test.dart
flutter test test/snapshot_pdf_renderer_test.dart
```

---

### 3️⃣ THÀNH VIÊN 3: Phân Hệ Tuyển Dụng, Nộp Đơn & Phỏng Vấn
- **Git Branch làm việc**: `feature/recruitment-and-interview`
- **Mục tiêu**: Xây dựng toàn bộ vòng đời ứng tuyển: nộp đơn từ ứng viên, tiếp nhận hồ sơ, quản lý tin đăng của nhà tuyển dụng, lên lịch và chấm điểm phỏng vấn.

#### A. Trách nhiệm Mobile (Flutter):
1. **Luồng Nộp đơn Ứng tuyển** (`mobile/lib/features/applications/application_screens.dart`):
   - Màn hình nộp đơn xin thực tập: Chọn nộp bằng CV PDF tải lên hoặc Hồ sơ số điện tử, nhập thư giới thiệu, xác nhận điều khoản chấp thuận (`Consent Mode`).
   - Màn hình danh sách đơn ứng tuyển của Ứng viên (`ApplicationsScreen - Candidate`).
   - Màn hình chi tiết theo dõi tiến độ đơn: Xem lịch sử chuyển trạng thái (`SUBMITTED` ➡️ `REVIEWING` ➡️ `INTERVIEW` ➡️ `HIRED` / `REJECTED`), nút rút đơn (`WITHDRAWN`) kèm lý do.
   - Màn hình xem bản in tóm tắt hồ sơ bất biến (`ApplicationSnapshotPdfScreen`).
2. **Phân hệ Nhà tuyển dụng (Recruiter Jobs & Company)**:
   - Quản lý hồ sơ công ty (`CompanyManagementScreen`): cập nhật thông tin doanh nghiệp, logo, ảnh bìa (chống lỗi tràn layout ở cỡ chữ phóng to 2.0x).
   - Xem thông báo kiểm duyệt từ Admin (`CompanyModerationNoticesScreen`).
   - Quản lý danh sách tin tuyển dụng (`RecruiterJobsScreen`): xem số lượng ứng viên đã nộp đơn trên từng tin, trạng thái tin (`DRAFT`, `ACTIVE`, `PAUSED`, `CLOSED`).
   - Đăng tin tuyển dụng mới & Chỉnh sửa tin (`RecruiterJobEditorScreen`).
   - Hộp hồ sơ ứng viên của Nhà tuyển dụng (`ApplicationsScreen - Recruiter`): duyệt đơn chuyển sang phỏng vấn, từ chối ứng viên kèm lý do cụ thể.
3. **Quản lý Lịch phỏng vấn & Chấm điểm đánh giá** (`mobile/lib/features/interviews/interview_screens.dart`):
   - Màn hình đặt lịch phỏng vấn mới (`ScheduleInterviewScreen`): chọn ngày giờ tương lai, hình thức Online/Offline, link phòng họp / địa chỉ.
   - Danh sách lịch phỏng vấn cho cả Ứng viên và Nhà tuyển dụng.
   - Màn hình chi tiết phỏng vấn: Ứng viên gửi yêu cầu dời lịch hẹn (tối đa 2 lần).
   - Màn hình Bảng chấm điểm đánh giá 5 tiêu chí năng lực (1-5 sao) dành cho Nhà tuyển dụng sau khi hoàn tất phỏng vấn.

#### B. Trách nhiệm Backend (Node.js/Express 5 & TypeScript):
1. **Module Đơn ứng tuyển (Applications)** (`backend/src/applications/`):
   - Máy trạng thái đơn ứng tuyển, kiểm tra điều kiện không cho nộp trùng 2 lần trên 1 tin tuyển dụng.
   - Tạo bản ghi Snapshot bất biến (`profile-snapshot.ts`) lưu trữ thông tin ứng viên và tệp CV tại thời điểm nộp đơn.
2. **Module Doanh nghiệp (Companies)** (`backend/src/companies/router.ts`):
   - CRUD thông tin doanh nghiệp, upload logo và ảnh bìa.
3. **Module Phỏng vấn (Interviews)** (`backend/src/interviews/router.ts`):
   - Ràng buộc lịch hẹn phải ở thời điểm tương lai, kiểm tra chống trùng lịch, giới hạn số lần xin dời lịch hẹn, lưu trữ bảng điểm đánh giá bất biến.
4. **Bộ lập lịch ngầm** (`backend/src/worker/scheduler.ts`):
   - Tác vụ tự động quét và đóng các tin tuyển dụng quá hạn và tự động hủy các lịch phỏng vấn quá hạn chưa xác nhận.

#### C. Bảng Database phụ trách (PostgreSQL & Prisma):
- `Company`: Thông tin pháp lý của doanh nghiệp.
- `RecruiterCompany`: Phân quyền quản lý doanh nghiệp cho nhà tuyển dụng.
- `Application`: Đơn ứng tuyển và trạng thái hiện tại.
- `ApplicationSnapshot`: Dữ liệu hồ sơ đóng băng bất biến tại thời điểm nộp đơn.
- `ApplicationStatusHistory`: Lịch sử các bước chuyển trạng thái đơn.
- `Interview`: Thông tin buổi phỏng vấn.
- `InterviewEvaluation`: Bảng điểm đánh giá 5 tiêu chí sau phỏng vấn.
- `InterviewInternalNote`: Ghi chú nội bộ của nhà tuyển dụng.

#### D. Bộ Test Suites cần chạy Pass trước khi Merge:
```bash
# Backend Tests
npm test backend/tests/applications-router.test.ts
npm test backend/tests/companies-router.test.ts
npm test backend/tests/interviews-router.test.ts
npm test backend/tests/scheduler.test.ts

# Mobile Tests
flutter test test/application_screens_test.dart
flutter test test/company_management_screen_test.dart
flutter test test/interview_screens_test.dart
flutter test test/interview_repository_test.dart
```

---

### 4️⃣ THÀNH VIÊN 4: Phân Hệ Giao Tiếp Realtime (Chat), Thông Báo & Vận Hành CI/CD
- **Git Branch làm việc**: `feature/chat-realtime-devops`
- **Mục tiêu**: Xây dựng kênh trao đổi tin nhắn 1-1 trực tiếp qua WebSocket Socket.IO, trung tâm thông báo đẩy trong ứng dụng, quản trị hạ tầng Cloud và tự động hóa toàn diện CI/CD.

#### A. Trách nhiệm Mobile (Flutter):
1. **Giao diện Chat Thời gian thực**:
   - `ConversationListScreen`: Danh sách các cuộc trò chuyện, hiển thị ảnh đại diện, tên người đối thoại, nội dung tin nhắn cuối, thời gian gửi và huy hiệu đếm số tin nhắn chưa đọc.
   - `ChatThreadScreen`: Phòng chat 1-1 giữa Ứng viên và Nhà tuyển dụng; gửi tin nhắn tức thì, cập nhật tin nhắn realtime không cần tải lại trang.
   - Tự động chuyển sang chế độ chỉ xem (`read-only`) khi đơn ứng tuyển kết thúc hoặc tin tuyển dụng bị đóng/ẩn.
2. **Trung tâm Thông báo hệ thống** (`mobile/lib/features/notifications/notifications_screen.dart`):
   - Hộp thư nhận thông báo thay đổi trạng thái đơn ứng tuyển, lời mời phỏng vấn, tin nhắn mới.
   - Bộ lọc thông báo theo từng danh mục: Đơn ứng tuyển, Lịch phỏng vấn, Tin nhắn, Hệ thống.
   - Thao tác đánh dấu đã đọc từng thông báo hoặc toàn bộ hộp thư.
   - Đăng ký và quản lý thiết bị nhận thông báo đẩy Firebase Cloud Messaging (FCM).

#### B. Trách nhiệm Backend (Node.js, Socket.IO & Realtime):
1. **Hạ tầng WebSocket Realtime** (`backend/src/chat/socket.ts` & `backend/src/chat/router.ts`):
   - Xây dựng server Socket.IO xác thực token Firebase khi bắt tay kết nối (handshake).
   - Quản lý phòng chat (rooms) riêng biệt theo ID cuộc hội thoại, lưu trữ lịch sử tin nhắn vào PostgreSQL.
   - Ngắt kết nối socket lập tức khi tài khoản bị khóa hoặc doanh nghiệp bị chuyển giao.
2. **Trung tâm thông báo (Notification Center)** (`backend/src/notifications/`):
   - API quản lý danh sách thông báo và cài đặt nhận tin in-app.
   - Bộ điều phối thông báo (`notification-dispatcher.ts`): tự động phát tín hiệu tạo thông báo khi có các sự kiện nghiệp vụ xảy ra (nộp đơn, duyệt đơn, lên lịch phỏng vấn, tin nhắn mới).
   - Dịch vụ tích hợp Firebase Admin SDK đẩy tin thông báo FCM tới thiết bị Android.

#### C. Trách nhiệm Hạ tầng, DevOps & CI/CD:
1. **GitHub Actions Pipeline** (`.github/workflows/ci.yml`):
   - Giám sát pipeline tự động kiểm tra code mỗi khi có Push/PR: biên dịch TypeScript, kiểm tra database migration, chạy toàn bộ 123 bài backend test và 66 bài mobile test, xuất bản tệp `app-debug.apk`.
2. **Tập lệnh vận hành 1-Click**:
   - Duy trì các file kịch bản chạy nhanh toàn bộ dự án: `CHAY_DU_AN.bat`, `TAT_DU_AN.bat`, `scripts/stop-project.ps1`.
3. **Triển khai Cloud & Môi trường**:
   - Cấu hình file triển khai Render Web Service (`deployment/render-free.yaml`).
   - Cấu hình quy tắc lưu trữ đám mây Supabase / Firebase Storage rules (`storage.rules`).

#### D. Bảng Database phụ trách (PostgreSQL & Prisma):
- `Conversation`: Cuộc trò chuyện giữa Ứng viên và Nhà tuyển dụng.
- `ChatMessage`: Nội dung từng tin nhắn trong cuộc trò chuyện.
- `ConversationReadState`: Đánh dấu trạng thái đã đọc tin nhắn của từng bên.
- `Notification`: Hộp thư thông báo trong ứng dụng.
- `NotificationPreference`: Cài đặt bật/tắt nhận thông báo theo từng danh mục.
- `DeviceToken`: Lưu trữ FCM device token để đẩy thông báo tới điện thoại.

#### E. Bộ Test Suites cần chạy Pass trước khi Merge:
```bash
# Backend Tests
npm test backend/tests/chat-router.test.ts
npm test backend/tests/notifications-router.test.ts
npm test backend/tests/notification-dispatcher.test.ts

# Mobile Tests
flutter test test/chat_models_test.dart

# Verification Scripts
node backend/scripts/verify-realtime.mjs
```

---

## 📊 III. MA TRẬN PHÂN QUYỀN TRÁCH NHIỆM (RACI MATRIX)

| Chức năng chính | Thành viên 1 | Thành viên 2 | Thành viên 3 | Thành viên 4 |
| :--- | :---: | :---: | :---: | :---: |
| **Xác thực, Phân quyền & OTP** | **R / A** | C | C | I |
| **Quản trị Admin & Xử lý vi phạm** | **R / A** | I | C | I |
| **Khám phá Việc làm & Bộ lọc** | C | **R / A** | C | I |
| **Hồ sơ Ứng viên & Sinh CV Số** | I | **R / A** | C | I |
| **Quản lý Doanh nghiệp & Đăng tin** | I | C | **R / A** | I |
| **Nộp đơn & Máy trạng thái hồ sơ** | I | C | **R / A** | I |
| **Lịch phỏng vấn & Bảng chấm điểm**| I | I | **R / A** | I |
| **Chat Realtime Socket.IO** | C | I | C | **R / A** |
| **Trung tâm Thông báo & Push FCM** | I | I | C | **R / A** |
| **CI/CD Pipeline & Vận hành Cloud** | I | I | I | **R / A** |

*Chú giải:*  
- **R (Responsible)**: Người trực tiếp lập trình và chịu trách nhiệm chính.  
- **A (Accountable)**: Người phê duyệt cuối cùng và đảm bảo tính đúng đắn.  
- **C (Consulted)**: Người được tham vấn ý kiến khi có liên kết nghiệp vụ.  
- **I (Informed)**: Người được thông báo khi tính năng hoàn thành.

---

## 🛡️ IV. QUY TRÌNH KIỂM SOÁT CHẤT LƯỢNG TRƯỚC KHI TẠO PULL REQUEST (PRE-PR CHECKLIST)

Mỗi thành viên trước khi gửi Pull Request hợp nhất code về nhánh `develop` **bắt buộc** phải hoàn tất quy trình kiểm tra 2 bước tại máy cá nhân:

```bash
# Bước 1: Kiểm thử Backend
cd backend
npm run build
npm test

# Bước 2: Kiểm thử Mobile
cd ../mobile
flutter analyze
flutter test
```

> ⚠️ **Quy tắc bất di bất dịch:**  
> 1. Không bao giờ commit hoặc push trực tiếp vào nhánh `main` hoặc `develop`.  
> 2. Chỉ được phép tạo Pull Request khi toàn bộ bài test cục bộ đều đạt **Pass 100%**.  
> 3. Chỉ được phép Merge Pull Request sau khi hệ thống **GitHub Actions CI/CD** hiển thị **dấu tích xanh (CI Passed)**.
