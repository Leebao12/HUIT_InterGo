# Phân Tích & Thiết Kế Hệ Thống Thông Tin (PTTKHTTT) — Đồ Án InternGo

> Tài liệu đặc tả phân tích và thiết kế hệ thống thông tin hoàn chỉnh cho đồ án **InternGo**, đối chiếu trực tiếp với mã nguồn `backend/`, `mobile/` và lược đồ cơ sở dữ liệu `backend/prisma/schema.prisma`.

---

## 1. Tổng quan đề tài, Phạm vi & Tác nhân hệ thống

### 1.1. Mục tiêu & Phạm vi
**InternGo** là nền tảng tuyển dụng thực tập trên thiết bị di động (Android-first) giải quyết bài toán kết nối giữa **Sinh viên / Ứng viên** và **Doanh nghiệp / Nhà tuyển dụng**, bao gồm toàn bộ chu trình:
- Tìm kiếm, lọc và gợi ý việc làm thực tập theo ngành nghề, địa điểm, hình thức làm việc.
- Quản lý hồ sơ ứng viên điện tử và CV PDF; tự động xuất **PDF Snapshot bất biến** khi nộp đơn.
- Đặt lịch, xác nhận, xin dời lịch, hủy và đánh giá phỏng vấn.
- Nhắn tin 1-1 theo ngữ cảnh tin tuyển dụng qua **REST + WebSocket (Socket.IO)** và nhận thông báo đẩy (**Firebase Cloud Messaging**).
- Báo cáo tin vi phạm kèm bằng chứng hình ảnh, kiểm duyệt đa cấp, chuyển quyền công ty và lưu vết kiểm toán (**AuditLog**).

### 1.2. Danh sách 5 Tác nhân (Actors)

| STT | Tác nhân | Mã Role / Định danh | Mô tả vai trò & phạm vi tương tác |
| --- | --- | --- | --- |
| 1 | **Khách (Guest)** | Chưa xác thực | Xem danh sách tin tuyển dụng công khai (`ACTIVE`, `NORMAL`), tìm kiếm/lọc, xem chi tiết công việc; được chuyển hướng đăng nhập khi thực hiện hành động cần tài khoản. |
| 2 | **Ứng viên** | `CANDIDATE` | Quản lý hồ sơ cá nhân, học vấn, kinh nghiệm, kỹ năng, liên kết, ảnh đại diện, CV PDF; lưu việc; nộp/rút đơn ứng tuyển; xác nhận/xin dời phỏng vấn; nhắn tin 1-1; báo cáo tin vi phạm. |
| 3 | **Nhà tuyển dụng** | `RECRUITER` | Tạo/cập nhật hồ sơ công ty (logo, ảnh bìa), xem thông báo kiểm duyệt; đăng/sửa/tạm dừng/đóng tin tuyển dụng; duyệt đơn ứng tuyển; đặt lịch & ghi nhận kết quả phỏng vấn; nhắn tin với ứng viên. |
| 4 | **Quản trị viên** | `ADMIN` | Xem hàng đợi báo cáo vi phạm, xử lý (`WARNING`, `HIDE_JOB`, `LOCK_RECRUITER`) hoặc bác bỏ (`DISMISSED`); chuyển quyền sở hữu công ty; đọc hội thoại vụ việc (`CAN_READ_CASE_CHAT`); tạo Admin mới (`CAN_CREATE_ADMIN`); tra cứu nhật ký kiểm toán (`AuditLog`). |
| 5 | **Hệ thống** | `SYSTEM` (Middleware & Worker) | Xác thực JWT Firebase & trạng thái `ACTIVE`; chống trùng request (`IdempotencyRecord`); giới hạn đồng thời render PDF; tự động đóng tin quá hạn (`EXPIRED`) & hủy lịch phỏng vấn quá hạn (`CANCELLED`); phát tán Push Notification FCM từ `OutboxEvent`; dọn `DeviceToken` hỏng; gửi email OTP qua Brevo. |

---

## 2. Kiến trúc hệ thống (System Architecture)

### 2.1. Sơ đồ kiến trúc tổng thể & Triển khai (Deployment Architecture)

```mermaid
flowchart TB
    subgraph Client["Tầng Client (Flutter Android App)"]
        UI["UI Screens + InternGoColors (Light/Dark) + Skeletons"]
        Router["GoRouter + AuthRoutePolicy"]
        State["Riverpod Providers + Repositories"]
        SocketClient["Socket.IO Client"]
        FCMClient["Firebase Messaging + Local Notifications"]
    end

    subgraph External["Dịch vụ Cloud & Lưu trữ"]
        FBAuth["Firebase Authentication (Email/Password + Google)"]
        FCM["Firebase Cloud Messaging (FCM)"]
        Brevo["Brevo SMTP/API (OTP Quên mật khẩu)"]
        SupaStore["Supabase Private Object Storage (CV, PDF, Ảnh, Bằng chứng)"]
        SupaDB[("Supabase PostgreSQL + Pg Pool")]
    end

    subgraph Backend["Tầng Backend (Node.js 24 + Express 5 trên Northflank)"]
        API["interngo-api (HTTP REST + Socket.IO + PDF Limiter)"]
        Worker["interngo-worker (Scheduler + Outbox Dispatcher)"]
    end

    UI --> Router
    Router --> State
    State -->|"HTTPS REST + Bearer ID Token"| API
    SocketClient <-->|"WebSocket Realtime"| API
    State -->|"Sign In / Refresh Token"| FBAuth
    API -->|"Verify ID Token / Revoke Tokens"| FBAuth
    API -->|"Send Password Reset OTP"| Brevo
    API -->|"Prisma ORM (DB_POOL_MAX=2)"| SupaDB
    API -->|"Upload / Signed Stream"| SupaStore
    Worker -->|"Advisory Lock + Poll Outbox/Deadlines"| SupaDB
    Worker -->|"Multicast Push"| FCM
    FCM -->|"Push Notification"| FCMClient
```

### 2.2. Kiến trúc phân lớp Backend (`backend/src/`)

```mermaid
flowchart LR
    Req["HTTPS Request / Socket"] --> Sec["Security Middleware (helmet, cors, pinoHttp)"]
    Sec --> Auth["Identity Middleware (Firebase JWT + Account ACTIVE)"]
    Auth --> RBAC["RBAC & Capability Guard (allowRoles, requireAdminCapability)"]
    RBAC --> Valid["Zod Request Validation + Idempotency Check"]
    Valid --> Domain["Domain Routers (auth, jobs, applications, interviews, chat, reports, admin)"]
    Domain --> Limit["Concurrency Limiter (PDF max 2)"]
    Domain --> Tx["Prisma Transaction + OutboxEvent + AuditLog"]
    Tx --> DB[("PostgreSQL")]
```

### 2.3. Kiến trúc phân lớp Mobile (`mobile/lib/`)

```mermaid
flowchart TB
    Main["main.dart (Firebase Init + ProviderScope)"] --> App["interngo_app.dart (MaterialApp.router + ThemeMode + GoRouter)"]
    App --> Theme["Theme System (InternGoTheme.light/dark + InternGoColors + CupertinoPageTransitionsBuilder)"]
    App --> Features["Feature Modules (auth, jobs, profile, company, applications, interviews, chat, notifications, reports, admin)"]
    Features --> Providers["Riverpod Providers"]
    Providers --> Repos["Repositories"]
    Repos --> Net["Core Network (ApiClient Dio + Retry + Token Refresh + ChatSocketService)"]
```

---

## 3. Mô hình hóa yêu cầu — Sơ đồ Use Case

### 3.1. Sơ đồ Use Case tổng quát (5 tác nhân)

```mermaid
flowchart LR
    Guest(["Khách"])
    Candidate(["Ứng viên"])
    Recruiter(["Nhà tuyển dụng"])
    Admin(["Quản trị viên"])
    System(["Hệ thống (SYSTEM)"])

    subgraph InternGo["Hệ thống InternGo"]
        UC_Browse(["Xem & Tìm kiếm việc làm công khai"])
        UC_Auth(["Đăng ký / Đăng nhập / Quên mật khẩu"])
        UC_Profile(["Quản lý Hồ sơ điện tử & CV PDF"])
        UC_Apply(["Lưu việc & Nộp/Rút đơn ứng tuyển"])
        UC_Interview_C(["Xác nhận / Xin dời lịch phỏng vấn"])
        UC_Chat(["Nhắn tin Realtime 1-1"])
        UC_Report(["Báo cáo tin tuyển dụng vi phạm"])
        UC_Company(["Quản lý Công ty & Ảnh"])
        UC_Job(["Đăng & Quản lý tin tuyển dụng"])
        UC_ReviewApp(["Duyệt hồ sơ & Đặt/Đánh giá phỏng vấn"])
        UC_Moderate(["Kiểm duyệt báo cáo & Khóa tài khoản"])
        UC_AdminOps(["Chuyển quyền công ty & Quản lý Admin"])
        UC_Audit(["Tra cứu Nhật ký kiểm toán"])
        UC_SysAuto(["Xác thực, Đóng Job/Interview quá hạn & Đẩy FCM"])
    end

    Guest --> UC_Browse
    Guest --> UC_Auth

    Candidate --> UC_Browse
    Candidate --> UC_Profile
    Candidate --> UC_Apply
    Candidate --> UC_Interview_C
    Candidate --> UC_Chat
    Candidate --> UC_Report

    Recruiter --> UC_Company
    Recruiter --> UC_Job
    Recruiter --> UC_ReviewApp
    Recruiter --> UC_Chat

    Admin --> UC_Moderate
    Admin --> UC_AdminOps
    Admin --> UC_Audit

    System --> UC_SysAuto
```

### 3.2. Use Case Phân hệ Xác thực, Tài khoản & Hồ sơ

```mermaid
flowchart LR
    Guest(["Khách"])
    Candidate(["Ứng viên"])
    Recruiter(["Nhà tuyển dụng"])
    System(["Hệ thống"])

    subgraph AuthProfile["Phân hệ Xác thực & Hồ sơ"]
        UC_A1(["Đăng nhập Email/Mật khẩu hoặc Google"])
        UC_A2(["Đăng ký tài khoản & Chọn Role"])
        UC_A3(["Yêu cầu & Xác minh OTP đặt lại mật khẩu"])
        UC_P1(["Cập nhật thông tin cá nhân & Định hướng"])
        UC_P2(["Quản lý Học vấn, Kinh nghiệm, Kỹ năng, Liên kết"])
        UC_P3(["Upload Ảnh đại diện & CV PDF chính"])
        UC_P4(["Quản lý Thông tin công ty, Logo & Ảnh bìa"])
        UC_P5(["Đổi giao diện Sáng / Tối / Tự động"])
        UC_S_OTP(["Gửi mã OTP qua Brevo & Xác thực Token"])
    end

    Guest --> UC_A1
    Guest --> UC_A2
    Guest --> UC_A3

    Candidate --> UC_P1
    Candidate --> UC_P2
    Candidate --> UC_P3
    Candidate --> UC_P5

    Recruiter --> UC_P4
    Recruiter --> UC_P5

    System --> UC_S_OTP
    UC_A3 -.->|"include"| UC_S_OTP
```

### 3.3. Use Case Phân hệ Tuyển dụng, Ứng tuyển & Phỏng vấn

```mermaid
flowchart LR
    Candidate(["Ứng viên"])
    Recruiter(["Nhà tuyển dụng"])
    System(["Hệ thống"])

    subgraph Recruit["Phân hệ Tuyển dụng, Ứng tuyển & Phỏng vấn"]
        UC_J1(["Tìm kiếm, Lọc & Xem gợi ý việc làm"])
        UC_J2(["Lưu / Bỏ lưu tin tuyển dụng"])
        UC_J3(["Đăng, Sửa, Tạm dừng, Đóng tin tuyển dụng"])
        UC_AP1(["Nộp đơn bằng CV PDF hoặc Hồ sơ điện tử"])
        UC_AP2(["Xem PDF Snapshot đã nộp"])
        UC_AP3(["Rút đơn ứng tuyển"])
        UC_AP4(["Xem danh sách ứng viên & Cập nhật trạng thái đơn"])
        UC_IV1(["Đặt lịch, Dời lịch, Hủy & Đánh giá phỏng vấn"])
        UC_IV2(["Xác nhận hoặc Xin dời lịch phỏng vấn"])
        UC_IV3(["Ghi chú nội bộ phỏng vấn"])
        UC_S_PDF(["Render PDF Snapshot & Chống nộp trùng"])
    end

    Candidate --> UC_J1
    Candidate --> UC_J2
    Candidate --> UC_AP1
    Candidate --> UC_AP2
    Candidate --> UC_AP3
    Candidate --> UC_IV2

    Recruiter --> UC_J3
    Recruiter --> UC_AP4
    Recruiter --> UC_IV1
    Recruiter --> UC_IV3

    System --> UC_S_PDF
    UC_AP1 -.->|"include"| UC_S_PDF
```

### 3.4. Use Case Phân hệ Giao tiếp Realtime & Thông báo

```mermaid
flowchart LR
    Candidate(["Ứng viên"])
    Recruiter(["Nhà tuyển dụng"])
    System(["Hệ thống"])

    subgraph Comm["Phân hệ Chat Realtime & Thông báo"]
        UC_C1(["Mở danh sách hội thoại theo tin tuyển dụng"])
        UC_C2(["Gửi tin nhắn & Trả lời tin nhắn (Reply)"])
        UC_C3(["Thu hồi / Xóa tin nhắn phía mình"])
        UC_C4(["Đánh dấu đã đọc (Read Receipt)"])
        UC_N1(["Xem Trung tâm thông báo & Lọc chưa đọc"])
        UC_N2(["Đăng ký DeviceToken nhận Push Notification"])
        UC_S_Push(["Phát tán FCM Outbox & Dọn token lỗi"])
    end

    Candidate --> UC_C1
    Candidate --> UC_C2
    Candidate --> UC_C3
    Candidate --> UC_C4
    Candidate --> UC_N1
    Candidate --> UC_N2

    Recruiter --> UC_C1
    Recruiter --> UC_C2
    Recruiter --> UC_C3
    Recruiter --> UC_C4
    Recruiter --> UC_N1
    Recruiter --> UC_N2

    System --> UC_S_Push
```

### 3.5. Use Case Phân hệ Kiểm duyệt, Báo cáo & Tác nhân Hệ thống

```mermaid
flowchart LR
    Candidate(["Ứng viên"])
    Admin(["Quản trị viên"])
    System(["Hệ thống (SYSTEM / Worker)"])

    subgraph Gov["Phân hệ Kiểm duyệt & Vận hành tự động"]
        UC_R1(["Gửi báo cáo tin vi phạm kèm ảnh bằng chứng"])
        UC_R2(["Theo dõi trạng thái báo cáo đã gửi"])
        UC_M1(["Xem xét báo cáo (REVIEWING)"])
        UC_M2(["Xử lý vi phạm: WARNING / HIDE_JOB / LOCK_RECRUITER"])
        UC_M3(["Bác bỏ báo cáo (DISMISSED)"])
        UC_M4(["Đọc hội thoại vụ việc (CAN_READ_CASE_CHAT)"])
        UC_M5(["Chuyển quyền sở hữu công ty cho Recruiter khác"])
        UC_M6(["Tạo tài khoản Admin mới (CAN_CREATE_ADMIN)"])
        UC_M7(["Tra cứu Nhật ký kiểm toán (AuditLog)"])
        UC_S1(["Xác thực JWT & Kiểm tra AccountStatus ACTIVE"])
        UC_S2(["Quét & Đóng tin tuyển dụng quá hạn (EXPIRED)"])
        UC_S3(["Quét & Hủy lịch phỏng vấn quá hạn (CANCELLED)"])
        UC_S4(["Thu hồi Refresh Token & Ngắt Socket khi khóa user"])
    end

    Candidate --> UC_R1
    Candidate --> UC_R2

    Admin --> UC_M1
    Admin --> UC_M2
    Admin --> UC_M3
    Admin --> UC_M4
    Admin --> UC_M5
    Admin --> UC_M6
    Admin --> UC_M7

    System --> UC_S1
    System --> UC_S2
    System --> UC_S3
    System --> UC_S4
    UC_M2 -.->|"extend (LOCK_RECRUITER)"| UC_S4
```

### 3.6. Đặc tả tóm tắt các Use Case cốt lõi

| Mã UC | Tên Use Case | Tác nhân | Tiền điều kiện | Kết quả đầu ra (Post-condition) |
| --- | --- | --- | --- | --- |
| `UC-01` | Đăng ký Role tài khoản | Guest | Đã có Firebase ID Token hợp lệ | Tạo `User` (`CANDIDATE` hoặc `RECRUITER`) và `CandidateProfile` (nếu là ứng viên). |
| `UC-02` | Nộp đơn ứng tuyển | Candidate | Tin `ACTIVE` & `NORMAL`, đồng ý Consent, đủ điều kiện hồ sơ | Tạo `Application`, `ApplicationSnapshot` (file PDF), `ApplicationConsentRecord`, `OutboxEvent`. |
| `UC-03` | Đặt lịch phỏng vấn | Recruiter | Sở hữu công ty của tin, đơn ở trạng thái hợp lệ | Tạo `Interview` (`PENDING_CONFIRMATION`), chuyển đơn sang `INTERVIEW`, đẩy thông báo. |
| `UC-04` | Nhắn tin Realtime 1-1 | Candidate, Recruiter | Hội thoại hợp lệ, tài khoản `ACTIVE` | Lưu `ChatMessage`, phát sự kiện `chat:message` qua Socket.IO và tạo `OutboxEvent` push FCM. |
| `UC-05` | Xử lý báo cáo vi phạm | Admin | Role `ADMIN`, báo cáo đang ở `SUBMITTED`/`REVIEWING` | Tạo `ModerationAction`, cập nhật `JobReport` -> `RESOLVED`, thực thi ẩn tin/khóa NTD, ghi `AuditLog`. |
| `UC-06` | Quét quá hạn & Đẩy FCM | System (Worker) | Advisory Lock PostgreSQL khả dụng | Đóng Job/Interview quá hạn (`SYSTEM`), gửi FCM multicast & xử lý retry/xóa token hỏng. |

---

## 4. Sơ đồ hoạt động (Activity Diagrams)

### 4.1. Luồng Xác thực & Phân tuyến điều hướng (`authRouteRedirect`)

```mermaid
flowchart TD
    Start(["Khởi động ứng dụng"]) --> CheckCfg{"Firebase & API đã cấu hình?"}
    CheckCfg -- "Chưa" --> Diag["Màn hình Chẩn đoán / Yêu cầu cấu hình"]
    CheckCfg -- "Rồi" --> CheckFB{"Firebase User tồn tại?"}
    CheckFB -- "Chưa" --> GuestHome["Màn hình Khám phá việc làm (Guest)"]
    GuestHome --> SignIn["Đăng nhập Email/MK hoặc Google"]
    CheckFB -- "Rồi" --> GetMe["Gọi GET /api/v1/me"]
    SignIn --> GetMe
    GetMe --> IsReg{"Đã có User trong PostgreSQL?"}
    IsReg -- "Chưa (401)" --> Reg["Màn hình Đăng ký chọn Role (/register)"]
    Reg --> CheckActive
    IsReg -- "Rồi" --> CheckActive{"AccountStatus == ACTIVE?"}
    CheckActive -- "LOCKED / DISABLED" --> Err["Màn hình AuthError (Tài khoản bị khóa)"]
    CheckActive -- "ACTIVE" --> Role{"Kiểm tra UserRole"}
    Role -- "CANDIDATE" --> HomeC["Trang Khám phá việc làm (/candidate)"]
    Role -- "RECRUITER" --> HomeR["Trang Tổng quan NTD (/recruiter)"]
    Role -- "ADMIN" --> HomeA["Trang Quản trị (/admin)"]
```

### 4.2. Luồng Tìm kiếm, Lọc & Gợi ý việc làm

```mermaid
flowchart TD
    S(["Ứng viên vào Khám phá việc làm"]) --> Tab{"Chọn tab hiển thị"}
    Tab -- "Tất cả" --> LoadAll["Gọi GET /v1/jobs?q=...&industry=...&location=...&jobType=..."]
    Tab -- "Phù hợp" --> LoadRec["Gọi GET /v1/jobs/recommended (đối chiếu kỹ năng, ngành, địa điểm)"]
    Tab -- "Đã lưu" --> LoadSaved["Gọi GET /v1/saved-jobs"]
    LoadAll --> Render["Hiển thị JobListSkeleton rồi FadeSlideIn danh sách JobCard"]
    LoadRec --> Render
    LoadSaved --> Render
    Render --> Detail["Chạm vào thẻ -> Mở Chi tiết việc làm (Edge Swipe Back enabled)"]
```

### 4.3. Luồng Ứng tuyển & Tạo PDF Snapshot

```mermaid
flowchart TD
    A(["Ứng viên mở Chi tiết việc làm"]) --> B["Bấm Ứng tuyển ngay"]
    B --> C["Chọn nguồn hồ sơ: PRIMARY_CV hoặc ELECTRONIC_PROFILE"]
    C --> D["Tick xác nhận đồng ý chia sẻ dữ liệu (Consent)"]
    D --> E["Gửi POST /v1/jobs/:jobId/applications kèm Idempotency-Key"]
    E --> F{"Kiểm tra IdempotencyRecord?"}
    F -- "Đã xử lý trước đó" --> ReturnOld["Trả lại kết quả đã lưu (tránh nộp trùng)"]
    F -- "Yêu cầu mới" --> CheckJob{"Tin ACTIVE, chưa hết hạn, chưa nộp?"}
    CheckJob -- "Không" --> Fail["Trả lỗi 400 / 409"]
    CheckJob -- "Có" --> Src{"Nguồn tài liệu?"}
    Src -- "PRIMARY_CV" --> UseCV["Tham chiếu StoredFile CV chính"]
    Src -- "ELECTRONIC_PROFILE" --> GenPDF["Chụp Snapshot JSON -> Render PDF (Concurrency Limiter max 2)"]
    GenPDF --> Upload["Lưu PDF vào Supabase Private Storage"]
    UseCV --> Tx["Transaction: Lưu Application, Snapshot, Consent, History, OutboxEvent"]
    Upload --> Tx
    Tx --> OK["Trả 201 Created & Worker đẩy Push FCM cho Recruiter"]
```

### 4.4. Luồng Đặt lịch & Quản lý Phỏng vấn

```mermaid
flowchart TD
    R1(["Recruiter mở Chi tiết đơn ứng tuyển"]) --> R2["Bấm Đặt lịch phỏng vấn"]
    R2 --> R3["Nhập thời gian, hình thức (ONLINE/IN_PERSON), địa điểm/link"]
    R3 --> R4["POST /v1/applications/:id/interviews"]
    R4 --> S1["Tạo Interview (PENDING_CONFIRMATION) & Application -> INTERVIEW"]
    S1 --> C1{"Ứng viên phản hồi"}
    C1 -- "Xác nhận tham gia" --> C2["Interview -> CONFIRMED"]
    C1 -- "Xin dời lịch + Lý do" --> C3["Interview -> RESCHEDULE_REQUESTED"]
    C3 --> R5["Recruiter cập nhật lịch mới -> PENDING_CONFIRMATION"]
    C2 --> Outcome{"Kết thúc buổi phỏng vấn"}
    Outcome -- "Đã phỏng vấn" --> Done["Recruiter đánh giá & lưu nhận xét -> COMPLETED"]
    Outcome -- "Vắng mặt / Sự cố" --> NotHeld["Đánh dấu NOT_HELD + Lý do"]
    Outcome -- "Hủy buổi phỏng vấn" --> Cancel["Đánh dấu CANCELLED + Lý do"]
```

### 4.5. Luồng Báo cáo vi phạm & Xử lý kiểm duyệt (Admin)

```mermaid
flowchart TD
    U1(["Ứng viên báo cáo tin tuyển dụng"]) --> U2["Chọn lý do, mô tả & tối đa 3 ảnh bằng chứng"]
    U2 --> U3["POST /v1/jobs/:jobId/reports -> Status = SUBMITTED"]
    U3 --> A1["Admin mở Hàng đợi báo cáo & nhận xử lý (REVIEWING)"]
    A1 --> A2{"Cần xem chat liên quan?"}
    A2 -- "Có (cần CAN_READ_CASE_CHAT)" --> ChatRead["Đọc lịch sử chat chỉ-xem & Ghi AuditLog"]
    A2 -- "Không" --> Decide
    ChatRead --> Decide{"Kết luận kiểm duyệt?"}
    Decide -- "Không vi phạm" --> Dismiss["DISMISSED + Ghi AuditLog"]
    Decide -- "Vi phạm" --> Action{"Chọn ModerationAction"}
    Action -- "WARNING" --> Warn["Gửi cảnh cáo tới Công ty"]
    Action -- "HIDE_JOB" --> Hide["Ẩn tin (JobModerationStatus = HIDDEN)"]
    Action -- "LOCK_RECRUITER" --> Lock["Khóa User (LOCKED) + Revoke Token + Ngắt Socket.IO"]
    Warn --> Close["Report -> RESOLVED + Outbox thông báo + AuditLog"]
    Hide --> Close
    Lock --> Close
```

### 4.6. Luồng Chạy ngầm của Hệ thống (`interngo-worker`)

```mermaid
flowchart TD
    Tick(["Chu kỳ Background Runner (mặc định 30s)"]) --> Lock1{"Lấy pg_try_advisory_xact_lock(Scheduler)?"}
    Lock1 -- "Đang bị pod khác giữ" --> Skip1["Bỏ qua lượt quét"]
    Lock1 -- "Thành công" --> ExpireJob["Chuyển Job quá hạn -> EXPIRED (actorType=SYSTEM)"]
    ExpireJob --> CancelIv["Chuyển Interview quá hạn -> CANCELLED (actorType=SYSTEM)"]
    CancelIv --> Lock2{"Lấy pg_try_advisory_xact_lock(Outbox)?"}
    Lock2 -- "Thành công" --> Claim["Claim batch OutboxEvent chưa gửi"]
    Claim --> Push["Gửi multicast Push qua Firebase FCM"]
    Push --> CheckRes{"Kết quả từng DeviceToken"}
    CheckRes -- "Thành công" --> MarkDone["Đánh dấu OutboxEvent hoàn tất"]
    CheckRes -- "Token không hợp lệ" --> CleanToken["Xóa/Vô hiệu hóa DeviceToken hỏng"]
    CheckRes -- "Lỗi mạng tạm thời" --> Retry["Tăng attempts & tính Exponential Backoff"]
```

---

## 5. Sơ đồ tuần tự (Sequence Diagrams)

### 5.1. Tuần tự Đăng nhập & Đặt lại mật khẩu qua OTP

```mermaid
sequenceDiagram
    actor User as Người dùng
    participant App as Flutter App
    participant FB as Firebase Auth
    participant API as Express API
    participant Brevo as Brevo Mailer
    participant DB as PostgreSQL

    Note over User,DB: Luồng 1: Đăng nhập & Nạp phiên làm việc
    User->>App: Nhập Email / Mật khẩu
    App->>FB: signInWithEmailAndPassword
    FB-->>App: Firebase ID Token
    App->>API: GET /api/v1/me (Bearer ID Token)
    API->>FB: verifyIdToken
    FB-->>API: uid, email
    API->>DB: Truy vấn User & AdminPermission
    DB-->>API: UserSession (role, status, permissions)
    API-->>App: 200 OK

    Note over User,DB: Luồng 2: Quên mật khẩu qua OTP
    User->>App: Yêu cầu đặt lại mật khẩu
    App->>API: POST /api/v1/auth/password-reset/request
    API->>DB: Tạo OtpChallenge (hash HMAC)
    API->>Brevo: Gửi email chứa mã OTP
    User->>App: Nhập OTP + Mật khẩu mới
    App->>API: POST /api/v1/auth/password-reset/complete
    API->>DB: Xác minh OtpChallenge còn hạn
    API->>FB: updatePassword(uid, newPassword)
    API-->>App: 200 OK
```

### 5.2. Tuần tự Ứng tuyển việc làm & Gửi Push Notification

```mermaid
sequenceDiagram
    actor C as Ứng viên
    participant App as Flutter App
    participant API as Express API
    participant Limiter as PDF Limiter (max 2)
    participant Store as Supabase Storage
    participant DB as PostgreSQL
    participant Worker as interngo-worker
    participant FCM as Firebase FCM

    C->>App: Xác nhận nộp đơn (ELECTRONIC_PROFILE)
    App->>API: POST /api/v1/jobs/:jobId/applications (Idempotency-Key)
    API->>DB: Kiểm tra Job ACTIVE, IdempotencyRecord & CandidateProfile
    API->>Limiter: generateProfilePdf(snapshot)
    Limiter-->>API: Buffer PDF
    API->>Store: Upload PDF Snapshot
    Store-->>API: storagePath
    API->>DB: Transaction: Application + Snapshot + Consent + History + OutboxEvent
    DB-->>API: Commit OK
    API-->>App: 201 Created

    Worker->>DB: Claim OutboxEvent (Advisory Lock)
    Worker->>DB: Lấy DeviceToken của Recruiter
    Worker->>FCM: sendEachForMulticast
    FCM-->>Worker: Delivery Result
    Worker->>DB: Cập nhật trạng thái OutboxEvent
```

### 5.3. Tuần tự Đặt lịch & Phản hồi Phỏng vấn

```mermaid
sequenceDiagram
    actor R as Nhà tuyển dụng
    participant AppR as App NTD
    participant API as Express API
    participant DB as PostgreSQL
    participant AppC as App Ứng viên
    actor C as Ứng viên

    R->>AppR: Chọn thời gian & hình thức phỏng vấn
    AppR->>API: POST /api/v1/applications/:id/interviews
    API->>DB: Transaction: Tạo Interview (PENDING_CONFIRMATION) + Application=INTERVIEW + OutboxEvent
    DB-->>API: Commit OK
    API-->>AppR: 201 Created

    C->>AppC: Mở Chi tiết phỏng vấn & Bấm "Xác nhận tham gia"
    AppC->>API: POST /api/v1/interviews/:id/confirm
    API->>DB: Transaction: Interview -> CONFIRMED + InterviewHistory + OutboxEvent
    DB-->>API: Commit OK
    API-->>AppC: 200 OK
```

### 5.4. Tuần tự Nhắn tin Realtime 1-1 (Socket.IO + REST)

```mermaid
sequenceDiagram
    actor C as Ứng viên
    participant AppC as App Ứng viên
    participant API as API & Socket.IO Server
    participant DB as PostgreSQL
    participant AppR as App NTD
    actor R as Nhà tuyển dụng

    AppC->>API: Connect Socket.IO (Bearer Token)
    API-->>AppC: Join room user:candidateId
    AppR->>API: Connect Socket.IO (Bearer Token)
    API-->>AppR: Join room user:recruiterId

    AppC->>API: emit("chat:authorize", conversationId)
    API->>DB: authorizeConversationRead
    API-->>AppC: ack(success: true)

    C->>AppC: Gửi tin nhắn (có thể kèm replyToMessageId)
    AppC->>API: POST /api/v1/conversations/:id/messages
    API->>DB: Tạo ChatMessage + OutboxEvent
    API-->>AppC: 201 Created (Message)
    API-->>AppR: emit("chat:message", Message)
    AppR-->>R: Hiển thị tin nhắn mới tức thì

    R->>AppR: Xem tin nhắn
    AppR->>API: POST /api/v1/conversations/:id/read
    API->>DB: Cập nhật ConversationReadState
    API-->>AppC: emit("chat:read", ReadReceipt)
    AppC-->>C: Cập nhật nhãn "Đã xem"
```

### 5.5. Tuần tự Admin kiểm duyệt & Khóa tài khoản Recruiter

```mermaid
sequenceDiagram
    actor Admin as Quản trị viên
    participant App as Flutter App
    participant API as Express API
    participant DB as PostgreSQL
    participant FB as Firebase Auth

    Admin->>App: Xem chat vụ việc
    App->>API: GET /api/v1/admin/cases/:caseId/conversations/:convId
    API->>DB: Kiểm tra AdminPermission(CAN_READ_CASE_CHAT) + Ghi AuditLog
    API-->>App: 200 OK (Lịch sử chat chỉ-xem)

    Admin->>App: Chọn "LOCK_RECRUITER" & Nhập lý do
    App->>API: POST /api/v1/admin/reports/:id/resolve
    API->>DB: Transaction: Report=RESOLVED, ModerationAction, User.status=LOCKED, AccountStatusHistory, AuditLog, OutboxEvent
    DB-->>API: Commit OK
    API->>FB: revokeRefreshTokens(recruiterFirebaseUid)
    API->>API: disconnectUserSockets(recruiterUserId)
    API-->>App: 200 OK
```

---

## 6. Biểu đồ trạng thái các thực thể chính (State Diagrams)

### 6.1. Trạng thái Tài khoản (`AccountStatus`)

```mermaid
stateDiagram-v2
    [*] --> ACTIVE: Đăng ký / Bootstrap
    ACTIVE --> LOCKED: Admin khóa (vi phạm)
    LOCKED --> ACTIVE: Admin mở khóa
    ACTIVE --> DISABLED: Vô hiệu hóa tài khoản
    LOCKED --> DISABLED: Vô hiệu hóa vĩnh viễn
```

### 6.2. Trạng thái Tin tuyển dụng (`JobStatus` & `JobModerationStatus`)

```mermaid
stateDiagram-v2
    [*] --> DRAFT: Tạo bản nháp
    [*] --> ACTIVE: Đăng tuyển ngay
    DRAFT --> ACTIVE: Công khai tin
    ACTIVE --> PAUSED: Tạm dừng tuyển
    PAUSED --> ACTIVE: Mở lại tin
    ACTIVE --> CLOSED: Đóng tin thủ công
    PAUSED --> CLOSED: Đóng tin thủ công
    ACTIVE --> EXPIRED: Hệ thống quét quá hạn
    PAUSED --> EXPIRED: Hệ thống quét quá hạn
```

### 6.3. Trạng thái Đơn ứng tuyển (`ApplicationStatus`)

```mermaid
stateDiagram-v2
    [*] --> SUBMITTED: Ứng viên nộp đơn
    SUBMITTED --> REVIEWING: Recruiter bắt đầu duyệt
    SUBMITTED --> WITHDRAWN: Ứng viên rút đơn
    REVIEWING --> INTERVIEW: Đặt lịch phỏng vấn
    REVIEWING --> REJECTED: Recruiter từ chối
    REVIEWING --> WITHDRAWN: Ứng viên rút đơn
    INTERVIEW --> HIRED: Recruiter tuyển dụng
    INTERVIEW --> REJECTED: Không đạt phỏng vấn
    INTERVIEW --> WITHDRAWN: Ứng viên rút đơn
```

### 6.4. Trạng thái Lịch phỏng vấn (`InterviewStatus`)

```mermaid
stateDiagram-v2
    [*] --> PENDING_CONFIRMATION: Recruiter tạo lịch
    PENDING_CONFIRMATION --> CONFIRMED: Ứng viên xác nhận
    PENDING_CONFIRMATION --> RESCHEDULE_REQUESTED: Ứng viên xin dời lịch
    PENDING_CONFIRMATION --> CANCELLED: Hủy lịch (NTD hoặc Hệ thống quá hạn)
    RESCHEDULE_REQUESTED --> PENDING_CONFIRMATION: Recruiter dời sang giờ mới
    RESCHEDULE_REQUESTED --> CANCELLED: Hủy lịch
    CONFIRMED --> COMPLETED: Phỏng vấn hoàn tất
    CONFIRMED --> NOT_HELD: Không diễn ra
    CONFIRMED --> CANCELLED: Hủy lịch
```

---

## 7. Thiết kế Cơ sở dữ liệu (ERD & Đặc tả kiến trúc dữ liệu)

### 7.1. Sơ đồ Thực thể Kết hợp (ERD)

```mermaid
erDiagram
    User ||--o| CandidateProfile : "has"
    User ||--o{ RecruiterCompany : "manages"
    Company ||--o{ RecruiterCompany : "owned_by"
    Company ||--o{ Job : "publishes"
    Job ||--o{ JobSkill : "requires"
    Skill ||--o{ JobSkill : "referenced_in"

    CandidateProfile ||--o{ Education : "has"
    CandidateProfile ||--o{ Experience : "has"
    CandidateProfile ||--o{ PersonalLink : "has"
    CandidateProfile ||--o{ CandidateSkill : "has"
    Skill ||--o{ CandidateSkill : "tagged_for"

    User ||--o{ StoredFile : "uploads"
    User ||--o{ SavedJob : "saves"
    Job ||--o{ SavedJob : "saved_by"

    User ||--o{ Application : "submits"
    Job ||--o{ Application : "receives"
    Application ||--o| ApplicationSnapshot : "freezes"
    Application ||--o| ApplicationConsentRecord : "records"
    Application ||--o{ ApplicationStatusHistory : "logs"
    Application ||--o{ Interview : "schedules"
    Interview ||--o{ InterviewHistory : "logs"
    Interview ||--o{ InterviewEvaluation : "evaluated_in"
    Interview ||--o{ InterviewInternalNote : "noted_in"

    Job ||--o{ Conversation : "context"
    User ||--o{ Conversation : "participates"
    Conversation ||--o{ ChatMessage : "contains"
    ChatMessage ||--o{ ChatMessageDeletion : "hidden_for"
    Conversation ||--o{ ConversationReadState : "tracks"

    User ||--o{ Notification : "receives"
    User ||--o{ NotificationPreference : "configures"
    User ||--o{ DeviceToken : "registers"

    Job ||--o{ JobReport : "reported_in"
    User ||--o{ JobReport : "reports"
    JobReport ||--o{ ReportEvidence : "attaches"
    JobReport ||--o{ ModerationAction : "triggers"
    JobReport ||--o{ JobReportHistory : "logs"

    User ||--o{ AdminPermission : "granted"
    User ||--o{ AccountStatusHistory : "logs"
    User ||--o{ AuditLog : "performs"
```

### 7.2. Phân nhóm thực thể & Bảo toàn dữ liệu (`backend/prisma/schema.prisma`)

| Nhóm bảng | Các Model chính | Cơ chế đảm bảo toàn vẹn |
| --- | --- | --- |
| **Định danh & Bảo mật** | `User`, `AdminPermission`, `AccountStatusHistory`, `OtpChallenge`, `AuditLog` | `firebaseUid` & `email` là `unique`; mọi thay đổi trạng thái & quyền Admin đều ghi `AuditLog` không thể sửa. |
| **Hồ sơ & Tệp tin** | `CandidateProfile`, `Education`, `Experience`, `Skill`, `CandidateSkill`, `PersonalLink`, `StoredFile` | Tệp tin lưu ở Private Storage, chỉ truy cập qua API có xác thực quyền sở hữu/liên quan. |
| **Doanh nghiệp & Tin tuyển dụng** | `Company`, `RecruiterCompany`, `Job`, `JobSkill`, `JobStatusHistory`, `JobModerationHistory`, `SavedJob` | Tách `JobStatus` (nghiệp vụ NTD) và `JobModerationStatus` (kiểm duyệt Admin) để không xung đột quyền. |
| **Ứng tuyển & Phỏng vấn** | `Application`, `ApplicationSnapshot`, `ApplicationConsentRecord`, `ApplicationStatusHistory`, `Interview`, `InterviewHistory`, `InterviewEvaluation`, `InterviewInternalNote` | `ApplicationSnapshot` đóng băng dữ liệu + PDF tại thời điểm nộp; `IdempotencyRecord` chống gửi trùng. |
| **Giao tiếp & Thông báo** | `Conversation`, `ChatMessage`, `ChatMessageDeletion`, `ConversationReadState`, `Notification`, `NotificationPreference`, `DeviceToken`, `OutboxEvent` | Transactional Outbox (`OutboxEvent`) đảm bảo không mất thông báo đẩy khi gửi qua FCM. |
| **Kiểm duyệt vi phạm** | `JobReport`, `ReportEvidence`, `ModerationAction`, `JobReportHistory` | Mọi quyết định xử lý gắn với `ModerationReason`, `ModerationActionCode` và lưu lịch sử đầy đủ. |

---

## 8. Thiết kế Giao diện, Bảo mật & Phi chức năng

### 8.1. Thiết kế UI/UX Mobile (`mobile/lib/`)
- **Hệ thống màu tập trung (`InternGoColors`):** Định nghĩa qua `ThemeExtension` trong `mobile/lib/app/theme.dart` cho cả **Light Mode** và **Dark Mode**, tích hợp bộ chọn `Tự động / Sáng / Tối` (`ThemeModeSelectorCard`) trong Cài đặt.
- **Trạng thái chờ tải hiện đại:** Dùng bộ Skeleton & Shimmer (`JobListSkeleton`, `DetailPageSkeleton`, `ConversationListSkeleton`, `ChatThreadSkeleton`, `DashboardSkeleton`, `AppRefreshBar`, `ButtonLoadingDots`) thay cho vòng xoay đơn thuần.
- **Chuyển động & Điều hướng:** `FadeSlideIn`, `StaggeredItem`, `PressableScale` tôn trọng `MediaQuery.disableAnimationsOf(context)`; hỗ trợ kéo cạnh trái quay lại trang trước (`CupertinoPageTransitionsBuilder`) và kéo xuống để làm mới (`RefreshIndicator`).

### 8.2. Yêu cầu phi chức năng & Vận hành trên hạ tầng giới hạn (256 MB RAM)
- **Tối ưu bộ nhớ Node.js (`backend/Dockerfile`):** Giới hạn V8 heap `NODE_OPTIONS="--max-old-space-size=144"`, `DB_POOL_MAX=2`, bỏ log healthcheck ở `pinoHttp`, giới hạn song song render PDF (`createConcurrencyLimiter(2)`).
- **Khả năng tách dịch vụ:** Hỗ trợ chạy tách biệt `interngo-api` (`RUN_SCHEDULER=false`) và `interngo-worker` (`node dist/worker.js`) dùng chung PostgreSQL Advisory Lock để không chạy trùng tác vụ nền.

---

## 9. Sơ đồ Nghiệp vụ Mở rộng Mới nhất (ATS Thực tế & OTP Đa mục đích)

> Phần này cập nhật toàn bộ luồng nghiệp vụ mới đã được triển khai và kiểm chứng trên nhánh `main` (PR #10, PR #11, PR #12): **Employer KYC**, **Analytics KPIs & ViewCount**, **Talent Sourcing**, **Advanced Filters & Job Alerts**, **Screening Questions & CV Auto-Parse**, và **OTP Đa mục đích**.

### 9.1. Sơ đồ Use Case Nghiệp vụ Mở rộng

```mermaid
flowchart LR
    Guest(["Khách"])
    Cand(["Ứng viên"])
    Rec(["Nhà tuyển dụng"])
    Adm(["Quản trị viên"])
    Sys(["Hệ thống & Brevo/FCM"])

    subgraph AuthOTP["Phân hệ Bảo mật & OTP Đa mục đích"]
        UC_VerifyEmail(["Xác thực Email qua OTP\n(EMAIL_VERIFY)"])
        UC_ChangePass(["Đổi mật khẩu qua OTP\n(SENSITIVE_ACTION)"])
        UC_ResetPass(["Quên mật khẩu + Cooldown 60s\n(PASSWORD_RESET)"])
    end

    subgraph ATS["Phân hệ ATS & Tuyển dụng Nâng cao"]
        UC_BrowseAdv(["Lọc lương tối thiểu & Sắp xếp\n(salaryMin, salary_desc)"])
        UC_JobAlerts(["Quản lý Job Alerts tự động"])
        UC_OpenWork(["Bật/Tắt Open to Work & Gợi ý điền từ CV"])
        UC_Screening(["Tạo/Trả lời Câu hỏi sàng lọc"])
        UC_Talent(["Tìm kiếm ứng viên & Mời ứng tuyển"])
        UC_KYC(["Gửi hồ sơ KYC doanh nghiệp"])
        UC_KPI(["Xem Dashboard KPI & Lượt xem tin"])
    end

    subgraph AdminOps["Phân hệ Kiểm duyệt & Vận hành"]
        UC_VerifyKYC(["Duyệt / Từ chối KYC doanh nghiệp"])
        UC_AdminKPI(["Xem KPI toàn hệ thống"])
    end

    subgraph AutoSys["Tác nhân Hệ thống"]
        UC_MatchAlert(["Khớp JobAlert khi đăng tin -> Push FCM"])
        UC_SendOtp(["Sinh HMAC-SHA256 OTP & Gửi qua Brevo/Log"])
    end

    Guest --> UC_BrowseAdv
    Guest --> UC_ResetPass

    Cand --> UC_VerifyEmail
    Cand --> UC_ChangePass
    Cand --> UC_BrowseAdv
    Cand --> UC_JobAlerts
    Cand --> UC_OpenWork
    Cand --> UC_Screening

    Rec --> UC_VerifyEmail
    Rec --> UC_ChangePass
    Rec --> UC_KYC
    Rec --> UC_KPI
    Rec --> UC_Talent
    Rec --> UC_Screening

    Adm --> UC_VerifyKYC
    Adm --> UC_AdminKPI
    Adm --> UC_ChangePass

    Sys --> UC_MatchAlert
    Sys --> UC_SendOtp
```

### 9.2. Sơ đồ Hoạt động Luồng Xác thực OTP Đa mục đích (`EMAIL_VERIFY` / `SENSITIVE_ACTION` / `PASSWORD_RESET`)

```mermaid
flowchart TD
    Start(["Người dùng yêu cầu mã OTP"]) --> CheckRate{"Kiểm tra Rate Limit\n<= 3 lần/h/email\n<= 10 lần/15p/IP\nCooldown >= 60s?"}
    CheckRate -- "Vi phạm" --> Err429["Trả 429 OTP_REQUEST_LIMITED / OTP_RESEND_TOO_SOON"]
    CheckRate -- "Hợp lệ" --> GenOTP["Sinh mã 6 chữ số ngẫu nhiên\nHash HMAC-SHA256 + TTL 5 phút\nVô hiệu hóa mã cũ cùng purpose"]
    GenOTP --> MailMode{"OTP_MAILER_MODE /\nNODE_ENV"}
    MailMode -- "log / development" --> LogOTP["Ghi log OTP ra server logger"]
    MailMode -- "brevo / production" --> SendBrevo["Gửi email qua Brevo API\n(Template theo purpose)"]
    SendBrevo -- "Lỗi mạng / reject" --> Invalidate["Hủy challenge + Log lỗi"]
    SendBrevo -- "Thành công" --> Cooldown["Mobile bắt đầu đếm ngược 60s\nCho phép Gửi lại hoặc Đổi email"]
    LogOTP --> Cooldown
    Cooldown --> Submit["Người dùng nhập mã OTP 6 số"]
    Submit --> VerifyTx["PostgreSQL Transaction + pg_advisory_xact_lock\nSo sánh timingSafeEqual (tối đa 5 lần sai)"]
    VerifyTx -- "Sai / Hết hạn" --> IncAttempt["Tăng attempts / Trả 422 hoặc 429"]
    VerifyTx -- "Đúng" --> Action{"Mục đích OTP?"}
    Action -- "EMAIL_VERIFY" --> MarkEmail["Cập nhật User.emailVerifiedAt = now()"]
    Action -- "PASSWORD_RESET / SENSITIVE_ACTION" --> UpdatePass["Firebase updatePassword()\n+ revokeRefreshTokens()"]
    MarkEmail --> Done(["Hoàn tất & làm mới phiên"])
    UpdatePass --> Done
```

### 9.3. Sơ đồ Tuần tự Talent Sourcing, Job Alerts & Screening Questions

```mermaid
sequenceDiagram
    autonumber
    actor Cand as Ứng viên
    actor Rec as Nhà tuyển dụng
    participant API as Backend API
    participant DB as PostgreSQL
    participant FCM as Push Notification

    rect rgb(235, 245, 255)
        Note over Cand,FCM: 1. Job Alerts & Đăng tin kèm Câu hỏi sàng lọc
        Cand->>API: POST /v1/job-alerts (keyword, workMode, salaryMin)
        API->>DB: Lưu JobAlert
        Rec->>API: POST /v1/jobs (kèm screeningQuestions tối đa 5 câu)
        Rec->>API: POST /v1/jobs/:id/publish
        API->>DB: Cập nhật ACTIVE + Truy vấn JobAlert khớp điều kiện
        API->>DB: Tạo Notification (JOB_ALERT) + OutboxEvent
        API-->>FCM: Gửi Push thông báo việc làm mới cho Ứng viên
    end

    rect rgb(240, 250, 240)
        Note over Cand,FCM: 2. Talent Sourcing (Tìm & Mời ứng viên Open-to-Work)
        Cand->>API: PATCH /v1/candidate/profile (isOpenToWork = true)
        Rec->>API: GET /v1/recruiter/candidates?q=...&openToWorkOnly=true
        API-->>Rec: Danh sách ứng viên đang mở tìm việc + kỹ năng
        Rec->>API: POST /v1/recruiter/candidates/:userId/invite (jobId, message)
        API->>DB: Tạo/Mở Conversation + ChatMessage + Notification
        API-->>FCM: Gửi Push + Tin nhắn mời ứng tuyển tới Ứng viên
    end

    rect rgb(255, 245, 235)
        Note over Cand,API: 3. CV Auto-Parse & Ứng tuyển có Screening Answers
        Cand->>API: POST /v1/candidate/profile/cv-parse (CV PDF / rawText)
        API-->>Cand: Gợi ý email, SĐT, giới thiệu & danh sách kỹ năng khớp
        Cand->>API: POST /v1/jobs/:id/applications (screeningAnswers[])
        API->>DB: Kiểm tra đủ câu hỏi required + Tạo ApplicationSnapshot PDF
    end
```

### 9.4. Sơ đồ Tuần tự Xác thực Doanh nghiệp (Employer KYC) & Badge Uy tín

```mermaid
sequenceDiagram
    autonumber
    actor Rec as Nhà tuyển dụng
    actor Adm as Quản trị viên
    actor Cand as Ứng viên
    participant API as Backend API
    participant DB as PostgreSQL

    Rec->>API: POST /v1/companies/:id/verification (taxCode, note)
    API->>DB: Company.verificationStatus = PENDING
    Adm->>API: GET /v1/admin/companies?verificationStatus=PENDING
    API-->>Adm: Hàng đợi hồ sơ doanh nghiệp chờ duyệt
    Adm->>API: PATCH /v1/admin/companies/:id/verification (decision: VERIFIED | REJECTED)
    API->>DB: Cập nhật verificationStatus, verifiedAt, verifiedById + AuditLog
    Cand->>API: GET /v1/jobs & GET /v1/jobs/:id
    API->>DB: Tăng Job.viewCount + Trả company.verificationStatus = VERIFIED
    API-->>Cand: Hiển thị huy hiệu "Đã xác thực" & số lượt xem tin
```

