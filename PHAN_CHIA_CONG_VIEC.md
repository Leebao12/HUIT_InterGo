# 📋 BÁO CÁO CHI TIẾT PHÂN CÔNG CÔNG VIỆC VÀ KẾT QUẢ TRIỂN KHAI DỰ ÁN INTERNGO

**Dự án:** InternGo - Nền tảng Kết nối & Quản lý Thực tập (Mobile App & Cloud Backend)  
**Đơn vị:** Khoa Công nghệ Thông tin - Trường Đại học Công Thương TP.HCM (HUIT)  
**Mô hình phân công:** **Feature-Based Ownership** (Mỗi thành viên làm chủ trọn vẹn 1 phân hệ chức năng từ Mobile Flutter ➡️ Backend API/Socket ➡️ Database PostgreSQL/Prisma ➡️ Test Suites & CI/CD).

---

## 📑 MỤC LỤC
1. [TỔNG QUAN DỰ ÁN VÀ NGUYÊN TẮC PHÂN CÔNG](#1-tổng-quan-dự-án-và-nguyên-tắc-phân-công)
2. [HỆ THỐNG SƠ ĐỒ KIẾN TRÚC VÀ NGHIỆP VỤ](#2-hệ-thống-sơ-đồ-kiến-trúc-và-nghiệp-vụ)
   - [2.1 Sơ đồ Kiến trúc Tổng thể và Phân quyền Trách nhiệm](#21-sơ-đồ-kiến-trúc-tổng-thể-và-phân-quyền-trách-nhiệm)
   - [2.2 Sơ đồ Quy trình Git Flow và Tự động hóa CI/CD](#22-sơ-đồ-quy-trình-git-flow-và-tự-động-hóa-cicd)
   - [2.3 Sơ đồ Phân bổ Thực thể Cơ sở Dữ liệu (ERD Matrix)](#23-sơ-đồ-phân-bổ-thực-thể-cơ-sở-dữ-liệu-erd-matrix)
   - [2.4 Sơ đồ Máy Trạng thái Ứng tuyển & Vòng đời Phỏng vấn](#24-sơ-đồ-máy-trạng-thái-ứng-tuyển--vòng-đời-phỏng-vấn)
   - [2.5 Sơ đồ Luồng Xác thực và Phân luồng Điều hướng RBAC](#25-sơ-đồ-luồng-xác-thực-và-phân-luồng-điều-hướng-rbac)
   - [2.6 Sơ đồ Quy trình Tìm kiếm Việc làm và Sinh Snapshot PDF](#26-sơ-đồ-quy-trình-tìm-kiếm-việc-làm-và-sinh-snapshot-pdf)
   - [2.7 Sơ đồ Kiến trúc Socket.IO Realtime & Notification Engine](#27-sơ-đồ-kiến-trúc-socketio-realtime--notification-engine)
3. [NỘI DUNG TRIỂN KHAI CHI TIẾT CỦA 4 THÀNH VIÊN](#3-nội-dung-triển-khai-chi-tiết-của-4-thành-viên)
   - [Thành viên 1: Xác thực, Phân quyền & Quản trị Hệ thống (Admin)](#-thành-viên-1-xác-thực-phân-quyền--quản-trị-hệ-thống-admin)
   - [Thành viên 2: Khám phá Việc làm & Hồ sơ Ứng viên (CV Số)](#-thành-viên-2-khám-phá-việc-làm--hồ-sơ-ứng-viên-cv-số)
   - [Thành viên 3: Tuyển dụng, Nộp đơn & Phỏng vấn](#-thành-viên-3-tuyển-dụng-nộp-đơn--phỏng-vấn)
   - [Thành viên 4: Giao tiếp Realtime (Chat), Thông báo & CI/CD DevOps](#-thành-viên-4-giao-tiếp-realtime-chat-thông-báo--cicd-devops)
4. [BẢNG MA TRẬN PHÂN QUYỀN TRÁCH NHIỆM (RACI MATRIX)](#4-bảng-ma-trận-phân-quyền-trách-nhiệm-raci-matrix)
5. [TỔNG KẾT KẾT QUẢ KIỂM THỬ VÀ NGHIỆM THU HỆ THỐNG](#5-tổng-kết-kết-quả-kiểm-thử-và-nghiệm-thu-hệ-thống)

---

## 1. TỔNG QUAN DỰ ÁN VÀ NGUYÊN TẮC PHÂN CÔNG

### 1.1 Mục tiêu dự án
**InternGo** là giải pháp nền tảng toàn diện giải quyết bài toán thực tập doanh nghiệp cho sinh viên. Hệ thống cho phép:
- Sinh viên (Ứng viên): Tạo lập hồ sơ số, khám phá cơ hội thực tập theo kỹ năng, nộp đơn ứng tuyển trực tuyến và theo dõi lịch phỏng vấn.
- Doanh nghiệp (Nhà tuyển dụng): Đăng tin tuyển dụng, sàng lọc hồ sơ, thiết lập lịch phỏng vấn và trao đổi trực tiếp 1-1 với ứng viên.
- Quản trị viên (Admin): Rà soát kiểm duyệt tin đăng, giải quyết khiếu nại báo cáo vi phạm, quản trị phân quyền và bảo lưu nhật ký kiểm toán hệ thống (Audit Trail).

### 1.2 Nguyên tắc Feature-Based Ownership (Quản lý Theo Tính Năng Khép Kín)
Thay vì chia cắt theo chiều ngang truyền thống (chỉ làm Frontend hoặc chỉ làm Backend), dự án áp dụng mô hình **Feature Ownership**:
- Mỗi thành viên phụ trách **trọn vẹn 1 phân hệ lớn** từ đầu đến cuối (End-to-End).
- Đảm bảo tính độc lập tối đa: Mỗi thành viên có nhánh Git riêng (`feature/...`), tự chịu trách nhiệm về giao diện Flutter, API Controller, Middleware, Prisma Schema migration và bộ bài Unit/Integration test tương ứng.
- Loại bỏ xung đột mã nguồn (merge conflict) và rèn luyện kỹ năng phát triển Fullstack toàn diện.

---

## 2. HỆ THỐNG SƠ ĐỒ KIẾN TRÚC VÀ NGHIỆP VỤ

### 2.1 Sơ đồ Kiến trúc Tổng thể và Phân quyền Trách nhiệm
```mermaid
flowchart TB
    subgraph ClientLayer ["📱 TẦNG ỨNG DỤNG MOBILE (FLUTTER 3.47+ / DART 3.13+)"]
        TV1_M["TV1: Auth & Admin UI\n- Đăng nhập/Đăng ký\n- Admin Hub & Audit\n- AuthRoutePolicy"]
        TV2_M["TV2: Jobs & Profile UI\n- Khám phá việc làm\n- Bộ lọc chuyên sâu\n- Hồ sơ CV số & PDF"]
        TV3_M["TV3: Application UI\n- Nộp đơn & Consent\n- Quản lý tin Recruiter\n- Lịch & Bảng điểm"]
        TV4_M["TV4: Realtime UI\n- Phòng Chat 1-1\n- Hộp thư Thông báo\n- Badges thời gian thực"]
    end

    subgraph GatewayLayer ["🌐 TẦNG MÁY CHỦ API & REALTIME (NODE.JS 24 / EXPRESS 5)"]
        TV1_B["TV1: Auth & Admin Modules\n- Firebase Token Guard\n- RBAC Middleware\n- Report & Audit Engine"]
        TV2_B["TV2: Jobs & Profile Modules\n- Jobs Search & Catalogs\n- Profile Mutations\n- PDFKit Snapshot Engine"]
        TV3_B["TV3: Applications Modules\n- State Machine Manager\n- Interview Reschedule\n- Auto Scheduler Task"]
        TV4_B["TV4: Realtime & DevOps\n- Socket.IO Gateway\n- Notification Dispatcher\n- CI/CD & Deploy Scripts"]
    end

    subgraph DataLayer ["🗄️ TẦNG CƠ SỞ DỮ LIỆU & DỊCH VỤ CLOUD"]
        PG[("PostgreSQL 17 (Prisma ORM)\n39 Tables - Quan hệ ACID")]
        FB_Auth["Firebase Auth Service\nCấp & xác thực JWT Tokens"]
        FB_Store["Firebase/Cloud Storage\nLưu trữ CV PDF & Snapshots"]
    end

    TV1_M -->|REST API| TV1_B
    TV2_M -->|REST API| TV2_B
    TV3_M -->|REST API| TV3_B
    TV4_M <-->|WebSocket & REST| TV4_B

    TV1_B --> FB_Auth
    TV1_B --> PG
    TV2_B --> FB_Store
    TV2_B --> PG
    TV3_B --> PG
    TV4_B --> PG
```

---

### 2.2 Sơ đồ Quy trình Git Flow và Tự động hóa CI/CD
```mermaid
gitGraph
    commit id: "Khởi tạo Repo"
    branch develop
    checkout develop
    commit id: "Setup Skeleton"
    
    branch feature/auth-and-admin
    checkout feature/auth-and-admin
    commit id: "TV1: Auth & RBAC"
    commit id: "TV1: Admin Ops"
    
    checkout develop
    branch feature/jobs-and-profile
    checkout feature/jobs-and-profile
    commit id: "TV2: Jobs Search"
    commit id: "TV2: Profile & PDF"
    
    checkout develop
    branch feature/recruitment-and-interview
    checkout feature/recruitment-and-interview
    commit id: "TV3: State Machine"
    commit id: "TV3: Interviews"
    
    checkout develop
    branch feature/chat-realtime-devops
    checkout feature/chat-realtime-devops
    commit id: "TV4: Socket.IO"
    commit id: "TV4: GitHub CI/CD"
    
    checkout feature/auth-and-admin
    commit id: "CI Check: PASS (TV1)"
    checkout develop
    merge feature/auth-and-admin id: "PR #1 (TV1)"
    
    checkout feature/jobs-and-profile
    commit id: "CI Check: PASS (TV2)"
    checkout develop
    merge feature/jobs-and-profile id: "PR #2 (TV2)"
    
    checkout feature/recruitment-and-interview
    commit id: "CI Check: PASS (TV3)"
    checkout develop
    merge feature/recruitment-and-interview id: "PR #3 (TV3)"
    
    checkout feature/chat-realtime-devops
    commit id: "CI Check: PASS (TV4)"
    checkout develop
    merge feature/chat-realtime-devops id: "PR #4 (TV4)"
    
    checkout main
    merge develop id: "Release v1.0.0 (APK Ready)"
```

---

### 2.3 Sơ đồ Phân bổ Thực thể Cơ sở Dữ liệu (ERD Matrix)
```mermaid
erDiagram
    %% PHÂN HỆ THÀNH VIÊN 1
    USER ||--o{ ACCOUNT_PERMISSION : "TV1: cấp quyền"
    USER ||--o{ AUDIT_LOG : "TV1: ghi nhật ký"
    USER ||--o{ JOB_REPORT : "TV1: báo cáo vi phạm"
    JOB_REPORT ||--o{ MODERATION_ACTION : "TV1: xử lý"

    %% PHÂN HỆ THÀNH VIÊN 2
    USER ||--o| CANDIDATE_PROFILE : "TV2: sở hữu"
    CANDIDATE_PROFILE ||--o{ CANDIDATE_SKILL : "TV2: gắn kỹ năng"
    CANDIDATE_PROFILE ||--o{ EDUCATION : "TV2: học vấn"
    CANDIDATE_PROFILE ||--o{ SAVED_JOB : "TV2: lưu tin"
    JOB ||--o{ JOB_SKILL : "TV2: yêu cầu kỹ năng"
    JOB ||--o{ SAVED_JOB : "TV2: được lưu"

    %% PHÂN HỆ THÀNH VIÊN 3
    USER ||--o{ RECRUITER_COMPANY : "TV3: quản trị công ty"
    COMPANY ||--o{ JOB : "TV3: đăng tin"
    CANDIDATE_PROFILE ||--o{ APPLICATION : "TV3: nộp hồ sơ"
    JOB ||--o{ APPLICATION : "TV3: tiếp nhận đơn"
    APPLICATION ||--|| APPLICATION_SNAPSHOT : "TV3: đóng băng CV"
    APPLICATION ||--o{ APPLICATION_STATUS_HISTORY : "TV3: máy trạng thái"
    APPLICATION ||--o{ INTERVIEW : "TV3: lịch hẹn"
    INTERVIEW ||--o| INTERVIEW_EVALUATION : "TV3: chấm điểm"

    %% PHÂN HỆ THÀNH VIÊN 4
    CANDIDATE_PROFILE ||--o{ CONVERSATION : "TV4: trò chuyện"
    JOB ||--o{ CONVERSATION : "TV4: ngữ cảnh tin"
    CONVERSATION ||--o{ CHAT_MESSAGE : "TV4: tin nhắn"
    USER ||--o{ NOTIFICATION : "TV4: nhận thông báo"
```

---

### 2.4 Sơ đồ Máy Trạng thái Ứng tuyển & Vòng đời Phỏng vấn (Phân hệ TV3)
```mermaid
stateDiagram-v2
    [*] --> SUBMITTED: Ứng viên nộp đơn (Tạo Snapshot PDF)
    SUBMITTED --> REVIEWING: HR mở xem chi tiết lần đầu
    SUBMITTED --> WITHDRAWN: Ứng viên tự rút hồ sơ
    
    REVIEWING --> INTERVIEW: HR thiết lập lịch phỏng vấn
    REVIEWING --> REJECTED: HR từ chối hồ sơ (Ghi rõ lý do)
    REVIEWING --> HIRED: HR tuyển dụng trực tiếp
    REVIEWING --> WITHDRAWN: Ứng viên tự rút hồ sơ
    
    state INTERVIEW {
        [*] --> PENDING_CONFIRMATION: HR lên lịch hẹn
        PENDING_CONFIRMATION --> CONFIRMED: Ứng viên xác nhận
        PENDING_CONFIRMATION --> CANCELLED: Quá hạn / Hủy hẹn
        CONFIRMED --> RESCHEDULE_REQUESTED: Ứng viên xin dời lịch (Tối đa 2 lần)
        RESCHEDULE_REQUESTED --> PENDING_CONFIRMATION: HR chấp thuận lịch mới
        CONFIRMED --> COMPLETED: Phỏng vấn hoàn tất
        CONFIRMED --> NOT_HELD: Không diễn ra (Có lý do)
        NOT_HELD --> PENDING_CONFIRMATION: Tạo lịch thay thế cùng vòng
    }
    
    INTERVIEW --> REVIEWING: Phỏng vấn xong -> Chấm điểm Evaluation (1-5 sao)
    
    HIRED --> [*]: Kết thúc thành công (Terminal)
    REJECTED --> [*]: Hồ sơ bị loại (Chat chuyển Read-Only)
    WITHDRAWN --> [*]: Ứng viên rút đơn
```

---

### 2.5 Sơ đồ Luồng Xác thực và Phân luồng Điều hướng RBAC (Phân hệ TV1)
```mermaid
sequenceDiagram
    autonumber
    actor User as Người dùng
    participant App as Mobile App (GoRouter)
    participant AuthPolicy as AuthRoutePolicy
    participant API as Backend Express API
    participant FB as Firebase Auth Server
    participant DB as PostgreSQL (Prisma)

    User->>App: Mở ứng dụng (Khởi tạo)
    App->>AuthPolicy: Kiểm tra phiên đăng nhập
    alt Chưa đăng nhập (Guest)
        AuthPolicy-->>App: Cho phép xem việc làm công khai (/jobs)
        User->>App: Bấm nút "Nộp đơn ứng tuyển"
        App->>AuthPolicy: Bắt sự kiện yêu cầu quyền Candidate
        AuthPolicy-->>App: Lưu URL đích vào returnTo và chuyển tới /sign-in
    else Đã có Token phiên
        App->>API: Gửi Bearer Firebase ID Token
        API->>FB: Giải mã & Verify Token Signature
        FB-->>API: Trả về UID & Email hợp lệ
        API->>DB: Truy vấn User Role & Account Status
        DB-->>API: Trả về {role: "CANDIDATE" | "RECRUITER" | "ADMIN"}
        API-->>App: Trả về Profile & Quyền hạn
        AuthPolicy-->>App: Điều hướng đúng phân hệ: /candidate, /recruiter hoặc /admin
    end
```

---

### 2.6 Sơ đồ Quy trình Tìm kiếm Việc làm và Sinh Snapshot PDF (Phân hệ TV2)
```mermaid
sequenceDiagram
    autonumber
    actor Candidate as Ứng viên
    participant Mobile as Mobile App (Jobs Screen)
    participant API as Backend Jobs/Profile API
    participant Engine as PDFKit Generator Engine
    participant Storage as Firebase Cloud Storage
    participant DB as PostgreSQL Database

    Candidate->>Mobile: Nhập từ khóa, chọn Ngành nghề & Địa điểm
    Mobile->>API: GET /api/v1/jobs?keyword=...&industryId=...
    API->>DB: Query bảng Job, JobSkill, Catalog (Index tối ưu)
    DB-->>API: Trả về danh sách phân trang việc làm
    API-->>Mobile: Hiển thị thẻ Card việc làm (Tone xanh InternGo)

    Note over Candidate, Mobile: Quy trình xem Snapshot CV số
    Candidate->>Mobile: Nhấn "Xem bản in Snapshot PDF"
    Mobile->>API: GET /api/v1/profile/snapshot-pdf
    API->>DB: Đọc CandidateProfile, Skills, Education, Experience
    API->>Engine: Nạp dữ liệu vào template văn bản PDFKit
    Engine->>Engine: Render bố cục chuẩn trang A4 (Typography & Layout)
    Engine->>Storage: Lưu trữ tệp snapshot vào Private Bucket
    Storage-->>API: Trả về Signed URL / Byte Stream
    API-->>Mobile: Stream dữ liệu application/pdf (14,657 bytes)
    Mobile->>Candidate: Mở bản PDF xem trước với đầy đủ trang
```

---

### 2.7 Sơ đồ Kiến trúc Socket.IO Realtime & Notification Engine (Phân hệ TV4)
```mermaid
sequenceDiagram
    autonumber
    actor Candidate as Ứng viên
    actor Recruiter as Nhà tuyển dụng
    participant SocketServer as Socket.IO Gateway (:4000)
    participant Dispatcher as Notification Dispatcher
    participant DB as PostgreSQL Database

    Candidate->>SocketServer: Kết nối WSS kèm Bearer Token (Handshake)
    SocketServer->>SocketServer: Xác thực Token & Gắn Socket vào Phòng Chat
    
    Candidate->>SocketServer: Gửi sự kiện 'send_message' {conversationId, text}
    SocketServer->>DB: INSERT INTO ChatMessage (Lưu tin nhắn vĩnh viễn)
    SocketServer->>Recruiter: Emit 'new_message' tức thì tới Socket của HR
    
    Note over Dispatcher: Khi có sự kiện Nghiệp vụ (Đổi trạng thái đơn/Lịch PV)
    Candidate->>DB: Nộp đơn ứng tuyển mới
    DB->>Dispatcher: Kích hoạt Trigger nghiệp vụ
    Dispatcher->>DB: INSERT INTO Notification {userId: HR_ID, title, content}
    Dispatcher->>SocketServer: Phát tín hiệu 'notification_received'
    SocketServer->>Recruiter: Cập nhật huy hiệu đỏ Unread Badge trên thanh điều hướng
```

---

## 3. NỘI DUNG TRIỂN KHAI CHI TIẾT CỦA 4 THÀNH VIÊN

---

### 👤 THÀNH VIÊN 1: Xác Thực, Phân Quyền & Quản Trị Hệ Thống (Admin)
- **Họ và tên:** *[Điền Họ và Tên thành viên 1]*
- **Mã số sinh viên (MSSV):** *[Điền MSSV]*
- **Vai trò chuyên trách:** Auth, RBAC & Admin Operations Lead
- **Nhánh Git làm việc:** `feature/auth-and-admin`

#### 1. Các hạng mục Mobile UI (Flutter & Dart) đã hoàn thành
- **Hệ thống màn hình Xác thực** (`mobile/lib/features/auth/auth_screens.dart`):
  - Form Đăng ký và Đăng nhập hỗ trợ ẩn/hiện mật khẩu tức thì.
  - Luồng Quên mật khẩu & xác minh mã OTP gửi về Email người dùng.
  - Bắt lỗi nghiệp vụ trực quan từ Server (mật khẩu yếu, email không đúng định dạng, tài khoản bị khóa).
- **Chính sách điều hướng phân quyền** (`mobile/lib/features/auth/auth_route_policy.dart`):
  - Xây dựng Route Guard ngăn chặn truy cập trái phép.
  - Phân luồng chuẩn xác: Guest vào `/jobs`, Candidate vào `/candidate`, Recruiter vào `/recruiter`, Admin vào `/admin`.
  - Cơ chế ghi nhớ `returnTo`: Khi khách vãng lai nhấn nộp đơn, hệ thống yêu cầu đăng nhập rồi tự động quay lại đúng tin tuyển dụng ban đầu.
- **Trung tâm điều hành Quản trị viên** (`mobile/lib/features/admin/admin_operations_screen.dart`):
  - Quản lý & kiểm duyệt tin: Tạm ẩn tin vi phạm (`HIDE`), khôi phục tin (`RESTORE`).
  - Xử lý Báo cáo vi phạm (Job Reports): Xem chi tiết phản ánh của ứng viên, đưa ra quyết định Duyệt vi phạm (`RESOLVE`) hoặc Bác bỏ (`DISMISS`).
  - Xem Nhật ký kiểm toán (Audit Trail): Lưu lại mọi vết thao tác nhạy cảm kèm lý do thực hiện.
  - Điều chuyển quyền sở hữu doanh nghiệp (Company Transfer): Hỗ trợ chuyển giao công ty giữa 2 tài khoản HR nhưng **bảo lưu toàn bộ lịch sử tin nhắn và đơn ứng tuyển**.
  - Quản lý danh sách Admin & phân quyền năng lực `CAN_CREATE_ADMIN`.

#### 2. Các hạng mục Backend API (Node.js & Express 5) đã hoàn thành
- **Module Auth** (`backend/src/auth/`):
  - Tích hợp Firebase Admin SDK xác thực token JWT an toàn tại middleware.
  - Xử lý đổi mật khẩu, thu hồi token (Token Revocation) ngay khi có thay đổi bảo mật.
  - Tích hợp dịch vụ gửi mail OTP qua Brevo API (`auth/create-password-reset.ts`).
- **Module Admin & Báo cáo** (`backend/src/admin/router.ts` & `backend/src/reports/router.ts`):
  - Xây dựng 10+ REST Endpoints phục vụ kiểm duyệt tin, quản lý tài khoản vi phạm.
  - Ghi nhận tự động dữ liệu vào bảng `AuditLog` với Transaction bảo đảm tính toàn vẹn.

#### 3. Bảng Cơ sở dữ liệu phụ trách (PostgreSQL / Prisma)
- `User`: Lưu thông tin tài khoản người dùng, email, họ tên, vai trò hệ thống (`ROLE`).
- `Account`: Trạng thái hoạt động tài khoản (`ACTIVE`, `LOCKED`, `DISABLED`).
- `AccountPermission`: Danh sách quyền bổ sung của Admin (ví dụ: `CAN_CREATE_ADMIN`).
- `AuditLog`: Bản ghi kiểm toán bất biến (ghi nhận Actor, Action, Target, Reason, Timestamp).
- `Report` / `JobReport`: Danh sách khiếu nại, tố cáo vi phạm từ người dùng.

#### 4. Danh mục Kiểm thử đã thực hiện (Test Suites)
- `backend/tests/auth-router.test.ts`: Kiểm tra đăng ký, đăng nhập, phân quyền token.
- `backend/tests/admin-router.test.ts`: Kiểm tra khóa tài khoản, duyệt tin, chuyển giao công ty.
- `backend/tests/reports-router.test.ts`: Kiểm tra quy trình tiếp nhận và xử lý báo cáo vi phạm.
- `mobile/test/auth_route_policy_test.dart`: Kiểm tra logic điều hướng GoRouter và ghi nhớ `returnTo`.
- `mobile/test/admin_operations_screen_test.dart`: Kiểm tra giao diện Hub Admin và các tương tác kiểm duyệt.
- `mobile/test/admin_repository_test.dart`: Kiểm tra lớp gọi API Client của phân hệ Admin.

---

### 👤 THÀNH VIÊN 2: Khám Phá Việc Làm & Hồ Sơ Ứng Viên (CV Số)
- **Họ và tên:** *[Điền Họ và Tên thành viên 2]*
- **Mã số sinh viên (MSSV):** *[Điền MSSV]*
- **Vai trò chuyên trách:** Jobs Discovery & Candidate Profile Lead
- **Nhánh Git làm việc:** `feature/jobs-and-profile`

#### 1. Các hạng mục Mobile UI (Flutter & Dart) đã hoàn thành
- **Màn hình Khám phá Việc làm** (`mobile/lib/features/jobs/candidate_jobs_screen.dart`):
  - Thiết kế thẻ hiển thị tin tuyển dụng theo chuẩn tone màu xanh thương hiệu **InternGo Blue**.
  - Thanh tìm kiếm tức thì theo tiêu đề công việc, kỹ năng yêu cầu và tên doanh nghiệp.
  - Thành phần quảng bá `JobPromoCarouselPlaceholder` dạng banner động.
  - Phân tab mượt mà giữa danh mục "Gợi ý việc làm" và danh mục "Việc làm đã lưu".
  - Nút lưu/bỏ lưu tin tuyển dụng tức thì kèm phản hồi rung nhẹ (Haptic Feedback).
- **Thành phần Bộ lọc chuyên sâu** (`mobile/lib/features/jobs/candidate_browse_components.dart`):
  - BottomSheet lọc đa tiêu chí: Ngành nghề (`industries`), Hình thức làm việc (`workModes`: Onsite, Remote, Hybrid), Loại hợp đồng (`jobTypes`: Toàn thời gian, Bán thời gian).
- **Màn hình Hồ sơ Ứng viên & CV Số** (`mobile/lib/features/profile/candidate_profile_screen.dart`):
  - Hiển thị thanh tiến độ hoàn thiện hồ sơ cá nhân (Profile Completeness).
  - Quản lý học vấn (Trường, chuyên ngành, GPA, niên khóa), danh sách kỹ năng chuyên môn dạng tags.
  - Upload tệp CV định dạng PDF lên vùng lưu trữ riêng tư an toàn.
  - Tích hợp trình xem trước bản in tóm tắt hồ sơ số dạng **PDF Snapshot** (`snapshot_pdf_page_controls.dart`).

#### 2. Các hạng mục Backend API (Node.js & Express 5) đã hoàn thành
- **Module Việc làm & Danh mục** (`backend/src/jobs/` & `backend/src/catalogs/`):
  - API tìm kiếm việc làm tối ưu với phân trang (Pagination), lọc đa điều kiện kết hợp.
  - Thuật toán gợi ý việc làm dựa trên sự tương đồng giữa kỹ năng của Ứng viên và yêu cầu tuyển dụng.
  - API cung cấp danh mục dùng chung: Bảng ngành nghề, trình độ học vấn, kỳ hạn lương.
- **Module Hồ sơ & Quản lý Tệp** (`backend/src/profile/` & `backend/src/files/`):
  - API cập nhật thông tin cá nhân, trình độ học vấn và kỹ năng của ứng viên.
  - Middleware kiểm soát tệp tin tải lên: Giới hạn dung lượng an toàn (< 5MB), chỉ cho phép định dạng PDF.
  - **Công cụ sinh tự động Snapshot PDF (`profile/snapshot-pdf.ts`)**: Sử dụng thư viện **PDFKit** để tổng hợp toàn bộ hồ sơ ứng viên thành tệp PDF chất lượng cao, định dạng in ấn chuyên nghiệp (chuẩn kích thước 14,657 bytes).

#### 3. Bảng Cơ sở dữ liệu phụ trách (PostgreSQL / Prisma)
- `Job`: Lưu thông tin chi tiết tin tuyển dụng thực tập, mức lương, hạn nộp.
- `JobSkill`: Bảng liên kết yêu cầu kỹ năng cho từng công việc.
- `JobHistory`: Lưu lịch sử thay đổi thông tin và trạng thái của tin tuyển dụng.
- `Catalog`: Bảng danh mục chuẩn hóa dùng chung toàn hệ thống.
- `CandidateProfile`: Hồ sơ chi tiết của ứng viên (mục tiêu nghề nghiệp, số điện thoại, địa chỉ).
- `CandidateSkill`: Danh sách kỹ năng mà ứng viên sở hữu.
- `EducationHistory`: Lịch sử học vấn, bằng cấp và chứng chỉ.
- `SavedJob`: Lưu trữ danh sách các công việc ứng viên đã đánh dấu.
- `FileAttachment`: Bản ghi metadata quản lý các file CV và hình ảnh trên Cloud Storage.

#### 4. Danh mục Kiểm thử đã thực hiện (Test Suites)
- `backend/tests/jobs-router.test.ts`: Kiểm tra tìm kiếm, lọc tin, phân trang, quyền xem tin.
- `backend/tests/catalogs.test.ts`: Kiểm tra tính toàn vẹn của danh mục hệ thống.
- `backend/tests/profile-router.test.ts`: Kiểm tra tạo, sửa hồ sơ cá nhân và tính tỷ lệ hoàn thiện.
- `backend/tests/files-router.test.ts`: Kiểm tra upload file CV, chặn file sai định dạng, bảo vệ quyền riêng tư.
- `mobile/test/candidate_jobs_screen_test.dart`: Kiểm tra giao diện danh sách việc làm, tìm kiếm, lưu tin.
- `mobile/test/snapshot_pdf_page_controls_test.dart`: Kiểm tra thành phần điều khiển phân trang khi xem PDF.

---

### 👤 THÀNH VIÊN 3: Tuyển Dụng, Nộp Đơn & Phỏng Vấn
- **Họ và tên:** *[Điền Họ và Tên thành viên 3]*
- **Mã số sinh viên (MSSV):** *[Điền MSSV]*
- **Vai trò chuyên trách:** Application State Machine & Recruitment Operations Lead
- **Nhánh Git làm việc:** `feature/recruitment-and-interview`

#### 1. Các hạng mục Mobile UI (Flutter & Dart) đã hoàn thành
- **Luồng Nộp đơn Ứng tuyển** (`mobile/lib/features/applications/application_screens.dart`):
  - Giao diện nộp hồ sơ xin thực tập kèm thư giới thiệu (Cover Letter) và chọn CV đính kèm.
  - Tích hợp hộp chọn chấp thuận điều khoản bảo mật dữ liệu (`Consent Mode`).
  - Danh sách hồ sơ đã nộp và dòng thời gian tiến độ trực quan (`SUBMITTED` ➡️ `REVIEWING` ➡️ `INTERVIEW` ➡️ `HIRED` / `REJECTED`).
  - Hộp thoại cho phép ứng viên chủ động rút đơn (`WITHDRAWN`) kèm nhập lý do.
- **Phân hệ Nhà tuyển dụng (Recruiter Job & Company)**:
  - `mobile/lib/features/company/company_screens.dart`: Cập nhật thông tin công ty, logo, ảnh bìa (Đặc biệt xử lý chống lỗi tràn giao diện Overflow khi người dùng chỉnh cỡ chữ hệ thống lên 2.0x).
  - `mobile/lib/features/jobs/recruiter_job_screens.dart`: Đăng tin tuyển dụng mới, quản lý trạng thái tin (`DRAFT`, `ACTIVE`, `PAUSED`, `CLOSED`).
- **Quản lý Lịch phỏng vấn & Chấm điểm** (`mobile/lib/features/interviews/interview_screens.dart`):
  - Lên lịch phỏng vấn Online (kèm link Google Meet/Teams) hoặc Trực tiếp tại trụ sở.
  - Giao diện ứng viên yêu cầu dời lịch phỏng vấn (tối đa 2 lần) hoặc hủy lịch hẹn.
  - Bảng tiêu chí đánh giá sau phỏng vấn: Chấm điểm 5 tiêu chí năng lực (thang điểm 1-5 sao) và ghi chú nhận xét tuyển dụng.

#### 2. Các hạng mục Backend API (Node.js & Express 5) đã hoàn thành
- **Module Nộp đơn (Applications)** (`backend/src/applications/router.ts`):
  - Xây dựng **Máy trạng thái (State Machine)** cho đơn ứng tuyển; ràng buộc giao dịch Transaction chặt chẽ.
  - Chống gian lận nộp đơn: Ngăn chặn tuyệt đối việc 1 ứng viên nộp trùng lặp 2 lần vào cùng 1 tin tuyển dụng.
  - **Tạo Snapshot Bất biến (Immutable Snapshot)**: Đóng băng toàn bộ dữ liệu ứng viên tại thời điểm nộp đơn để làm căn cứ đối soát lịch sử.
  - Tự động chuyển trạng thái từ `SUBMITTED` sang `REVIEWING` ngay khi HR nhấn mở xem chi tiết đơn lần đầu tiên.
- **Module Doanh nghiệp (Companies)** (`backend/src/companies/router.ts`):
  - CRUD thông tin doanh nghiệp, xác thực quyền đại diện tuyển dụng của Recruiter.
- **Module Phỏng vấn & Đánh giá (Interviews)** (`backend/src/interviews/router.ts`):
  - Kiểm tra điều kiện lịch phỏng vấn phải ở thời điểm tương lai.
  - Kiểm soát hạn mức xin dời lịch hẹn (tối đa 2 lần/ứng viên/vòng phỏng vấn).
  - Thu thập bảng điểm đánh giá phỏng vấn; ngăn chặn sửa đổi kết quả khi đơn đã ở trạng thái cuối (`HIRED` hoặc `REJECTED`).
- **Bộ Lập lịch tự động (Background Scheduler)** (`backend/src/scheduler.ts`):
  - Tác vụ ngầm định kỳ quét và tự động chuyển các tin tuyển dụng hết hạn sang trạng thái `EXPIRED`.
  - Tự động hủy các lịch phỏng vấn quá hạn mà ứng viên chưa xác nhận.

#### 3. Bảng Cơ sở dữ liệu phụ trách (PostgreSQL / Prisma)
- `Company`: Hồ sơ doanh nghiệp tuyển dụng.
- `RecruiterCompany`: Quản lý quan hệ sở hữu và lịch sử chuyển nhượng công ty.
- `Application`: Bảng lưu đơn ứng tuyển của ứng viên.
- `ApplicationSnapshot`: Dữ liệu hồ sơ đóng băng tại thời điểm ứng tuyển.
- `ApplicationStatusHistory`: Lịch sử vết trạng thái đơn ứng tuyển.
- `ApplicationConsentRecord`: Bản ghi chấp thuận điều khoản của ứng viên.
- `Interview`: Thông tin buổi phỏng vấn.
- `InterviewSchedule`: Thời gian và địa điểm phỏng vấn chi tiết.
- `InterviewEvaluation`: Bảng điểm đánh giá năng lực 5 tiêu chí.

#### 4. Danh mục Kiểm thử đã thực hiện (Test Suites)
- `backend/tests/applications-router.test.ts`: Kiểm tra quy trình nộp đơn, chặn nộp trùng lặp, chuyển trạng thái.
- `backend/tests/companies-router.test.ts`: Kiểm tra phân quyền cập nhật công ty và xem thông tin.
- `backend/tests/interviews-router.test.ts`: Kiểm tra đặt lịch, giới hạn xin dời lịch, chấm điểm đánh giá.
- `backend/tests/scheduler.test.ts`: Kiểm tra tiến trình tự động đóng tin và hủy lịch quá hạn.
- `mobile/test/application_screens_test.dart`: Kiểm tra giao diện danh sách đơn, nộp đơn, xem snapshot.
- `mobile/test/company_management_screen_test.dart`: Kiểm tra giao diện chỉnh sửa công ty và chống tràn chữ lớn.
- `mobile/test/interview_screens_test.dart`: Kiểm tra giao diện lịch phỏng vấn và màn hình chấm điểm.
- `mobile/test/interview_repository_test.dart`: Kiểm tra logic gọi API phỏng vấn phía Mobile.

---

### 👤 THÀNH VIÊN 4: Giao Tiếp Realtime (Chat), Thông Báo & CI/CD DevOps
- **Họ và tên:** *[Điền Họ và Tên thành viên 4]*
- **Mã số sinh viên (MSSV):** *[Điền MSSV]*
- **Vai trò chuyên trách:** Realtime Chat, Notifications & DevOps Lead
- **Nhánh Git làm việc:** `feature/chat-realtime-devops`

#### 1. Các hạng mục Mobile UI (Flutter & Dart) đã hoàn thành
- **Phòng Chat Trực tiếp 1-1** (`mobile/lib/features/chat/`):
  - Giao diện trò chuyện trực tiếp giữa Ứng viên và Nhà tuyển dụng.
  - Danh sách cuộc hội thoại, hiển thị tin nhắn mới nhất và thời gian gửi.
  - Huy hiệu đếm số tin nhắn chưa đọc (Unread Badge) tức thì trên thanh điều hướng.
  - **Cơ chế Read-Only Thông minh**: Tự động vô hiệu hóa thanh nhập tin nhắn khi đơn ứng tuyển đã bị từ chối (`REJECTED`) hoặc công ty đã chuyển giao quyền sở hữu.
- **Trung tâm Thông báo Đẩy Trong Ứng dụng** (`mobile/lib/features/notifications/notifications_screen.dart`):
  - Hộp thư nhận thông báo về biến động trạng thái đơn ứng tuyển, lời mời phỏng vấn, tin nhắn mới.
  - Thao tác đánh dấu đã đọc từng thông báo hoặc toàn bộ danh sách chỉ với 1 chạm.

#### 2. Các hạng mục Backend & Realtime (Node.js & Socket.IO) đã hoàn thành
- **Hạ tầng WebSocket Realtime** (`backend/src/chat/socket.ts` & `backend/src/chat/router.ts`):
  - Thiết lập Server Socket.IO, xác thực bảo mật Firebase ID Token ngay tại pha bắt tay kết nối (Handshake).
  - Quản lý phòng chat (Rooms) biệt lập cho từng cuộc hội thoại; lưu trữ tin nhắn vĩnh viễn vào cơ sở dữ liệu PostgreSQL.
  - Tự động ngắt kết nối Socket của người dùng ngay khi tài khoản bị Admin khóa (`LOCKED`).
- **Bộ Điều Phối Thông Báo (Notification Dispatcher)** (`backend/src/notifications/`):
  - Xây dựng module điều phối tập trung (`notification-dispatcher.ts`): Tự động phát sinh thông báo khi các phân hệ khác (Nộp đơn, Lịch hẹn, Kiểm duyệt) phát ra sự kiện nghiệp vụ.
  - API quản lý trạng thái đọc và cấu hình nhận thông báo của người dùng.

#### 3. Trách nhiệm Hạ tầng, Tự động hóa & Vận hành DevOps
- **Pipeline Tự động hóa CI/CD** (`.github/workflows/ci.yml`):
  - Thiết lập GitHub Actions tự động kiểm thử mỗi khi có Pull Request:
    - Chạy migration database trong môi trường cô lập PGlite.
    - Biên dịch TypeScript (`npm run build`).
    - Chạy toàn bộ 23 test suites (123 tests) Backend bằng Vitest.
    - Kiểm tra chuẩn mã nguồn Flutter (`flutter analyze`).
    - Chạy 66 bài Unit & Widget test Mobile (`flutter test`).
    - Tự động đóng gói và xuất bản tệp `app-debug.apk`.
- **Bộ Kịch Bản Vận Hành 1-Click (Automation Scripts)**:
  - Viết và tối ưu hóa 2 tệp kịch bản khởi động dự án ở thư mục gốc:
    - [`CHAY_DU_AN.bat`](CHAY_DU_AN.bat): Tự động cấu hình môi trường, khởi động PostgreSQL, Firebase Emulators, Backend API, nạp dữ liệu mẫu (Seed Data) và bật Máy ảo Android chạy app chỉ sau 1 cú nhấp chuột.
    - [`TAT_DU_AN.bat`](TAT_DU_AN.bat): Tự động giải phóng triệt để các cổng mạng (Port 4000, 9099, 9199, 5432), tắt tiến trình ngầm và tùy chọn giải phóng 3 - 6GB RAM máy tính.
- **Cấu hình Triển khai Đám mây (Cloud Deployment)**:
  - Xây dựng cấu hình triển khai Render Web Service (`deployment/render-free.yaml`).
  - Thiết lập quy tắc phân quyền bảo mật trên Firebase/Supabase Storage (`storage.rules`).

#### 4. Bảng Cơ sở dữ liệu phụ trách (PostgreSQL / Prisma)
- `Conversation`: Lưu thông tin phiên trò chuyện giữa ứng viên và nhà tuyển dụng.
- `ChatMessage`: Bản ghi nội dung từng tin nhắn, thời gian gửi, trạng thái đã đọc.
- `ConversationReadState`: Đánh dấu mốc thời gian đọc tin nhắn của từng người tham gia.
- `Notification`: Hộp thư lưu trữ thông báo in-app gửi tới người dùng.
- `DeviceToken`: Lưu trữ token thiết bị để sẵn sàng mở rộng gửi Push Notification qua FCM.
- `OutboxEvent`: Bảng trung gian bảo đảm tính nhất quán (Transactional Outbox Pattern) cho các sự kiện thông báo.

#### 5. Danh mục Kiểm thử đã thực hiện (Test Suites)
- `backend/tests/chat-router.test.ts`: Kiểm tra tạo cuộc trò chuyện, gửi tin nhắn, phân quyền đọc tin.
- `backend/tests/notifications-router.test.ts`: Kiểm tra nhận thông báo, đánh dấu đã đọc.
- `backend/tests/notification-dispatcher.test.ts`: Kiểm tra phát sinh thông báo khi có sự kiện ứng tuyển.
- `backend/scripts/verify-realtime.mjs`: Kịch bản kiểm thử độc lập kiểm tra kết nối Socket.IO 2 chiều.
- `backend/scripts/verify-migration.mjs`: Kịch bản kiểm tra tính toàn vẹn của lịch sử Prisma Migration.
- `mobile/test/chat_models_test.dart`: Kiểm tra tính toàn vẹn của Model tin nhắn và Parse dữ liệu JSON.

---

## 4. BẢNG MA TRẬN PHÂN QUYỀN TRÁCH NHIỆM (RACI MATRIX)

> **Ký hiệu:**  
> - **R (Responsible):** Người trực tiếp triển khai chính.  
> - **A (Accountable):** Người chịu trách nhiệm phê duyệt cuối cùng.  
> - **C (Consulted):** Người được tham vấn chuyên môn/kết nối kỹ thuật.  
> - **I (Informed):** Người được thông báo kết quả.

| Phân hệ / Hạng mục công việc | TV 1 (Auth & Admin) | TV 2 (Jobs & Profile) | TV 3 (Recruit & Apply) | TV 4 (Chat & DevOps) |
| :--- | :---: | :---: | :---: | :---: |
| **Xác thực Firebase, Quên mật khẩu OTP & Phân quyền Role** | **R / A** | I | C | C |
| **Trung tâm Admin Hub, Kiểm duyệt tin, Báo cáo & Audit Trail** | **R / A** | C | C | I |
| **Điều chuyển quyền Doanh nghiệp (Company Transfer)** | **R / A** | I | C | C (Bảo lưu Chat) |
| **Khám phá Việc làm, Tìm kiếm & Lọc tin tuyển dụng** | I | **R / A** | C | I |
| **Quản lý Hồ sơ CV Ứng viên & Bộ tạo PDF Snapshot** | I | **R / A** | C | I |
| **Lưu tin tuyển dụng & Danh mục hệ thống dùng chung (Catalogs)** | I | **R / A** | C | I |
| **Quy trình Nộp đơn & Máy trạng thái Ứng tuyển (State Machine)** | C | C | **R / A** | C (Bắn thông báo) |
| **Đăng tin Tuyển dụng & Quản lý Thông tin Doanh nghiệp** | C | C | **R / A** | I |
| **Điều phối Lịch phỏng vấn & Bảng điểm Đánh giá năng lực** | I | I | **R / A** | C (Lịch Chat/Thông báo) |
| **Hạ tầng WebSocket Socket.IO & Phòng Chat Realtime 1-1** | C | I | C | **R / A** |
| **Hệ thống Phát thông báo biến động nghiệp vụ (In-App)** | C | I | C | **R / A** |
| **Xây dựng Pipeline CI/CD GitHub Actions & Script 1-Click** | I | I | I | **R / A** |

---

## 5. TỔNG KẾT KẾT QUẢ KIỂM THỬ VÀ NGHIỆM THU HỆ THỐNG

### 5.1 Các chỉ số kiểm chuẩn chất lượng (Quality Metrics)
Toàn bộ dự án đã được kiểm tra nghiêm ngặt trên cả môi trường máy phát triển cục bộ và trên hệ thống tự động hóa GitHub Actions CI/CD:

1. **Backend API Server (Node.js & Express 5):**
   - **Biên dịch TypeScript:** `npm run build` đạt kết quả **PASS 100%** (không có bất kỳ lỗi kiểu dữ liệu nào).
   - **Kiểm thử tự động (Vitest):** Đạt **123/123 tests PASS** trên toàn bộ **23 test suites** độc lập.
   - **Cơ sở dữ liệu (PostgreSQL 17):** Lệnh `npm run db:migrate:deploy` thực thi thành công, đồng bộ trọn vẹn **39 bảng dữ liệu**. Script `verify-migration` xác nhận tính toàn vẹn 100% của các migration SQL.
   - **Tài khoản mẫu (Seed Data):** Nạp đầy đủ 3 vai trò mẫu chuẩn nghiệp vụ:
     - Ứng viên: `candidate@interngo.dev`
     - Nhà tuyển dụng: `recruiter@interngo.dev`
     - Quản trị viên: `admin@interngo.dev`
2. **Mobile Client (Flutter Android):**
   - **Kiểm tra chuẩn mã nguồn:** `flutter analyze` đạt **0 lỗi, 0 cảnh báo (No issues found)**.
   - **Định dạng chuẩn:** `dart format` đã rà soát 70 tệp mã nguồn và kiểm tra chuẩn xác.
   - **Kiểm thử tự động (Flutter Test):** Đạt **66/66 bài tests PASS** bao gồm cả Unit tests và Widget tests cho các màn hình phức tạp.
   - **Đóng gói ứng dụng (Artifact):** Biên dịch thành công tệp cài đặt `app-debug.apk` sẵn sàng cài đặt và chạy mượt mà trên máy ảo Android (API 34) cũng như thiết bị thật.

### 5.2 Bảng bằng chứng nghiệm thu các luồng nghiệp vụ cốt lõi (Acceptance Evidence)
Dự án đã nghiệm thu thành công kịch bản liên thông đầy đủ giữa 4 thành viên:

| STT | Luồng Nghiệp vụ Thử nghiệm | Kết quả | Bằng chứng Kỹ thuật & Thực nghiệm |
| :---: | :--- | :---: | :--- |
| **1** | **Đăng ký / Đăng nhập & Điều hướng vai trò** | **PASS** | GoRouter điều hướng chuẩn xác từng vai trò người dùng; token Firebase Emulator được giải mã và kiểm tra quyền hợp lệ. |
| **2** | **Tìm kiếm việc làm & Xuất bản PDF Snapshot** | **PASS** | Lọc tin mượt mà theo ngành nghề; công cụ PDFKit tạo tệp snapshot PDF hợp lệ (14,657 bytes) xem trực tiếp trên ứng dụng. |
| **3** | **Nộp đơn & Ngăn chặn nộp đơn trùng lặp** | **PASS** | Ứng viên nộp đơn thành công; đơn thứ hai vào cùng vị trí bị từ chối với thông báo tiếng Việt chuẩn; lịch sử ứng tuyển được lưu vết đầy đủ. |
| **4** | **Phỏng vấn, Xin dời lịch & Chấm điểm** | **PASS** | Ứng viên dời lịch thành công 2 lần; lần thứ 3 bị chặn do vượt hạn mức quota; HR chấm điểm 5 tiêu chí năng lực (điểm trung bình 4.2/5.0). |
| **5** | **Nhắn tin Realtime qua Socket.IO & Read-Only** | **PASS** | Tin nhắn 1-1 giữa Ứng viên và HR hiển thị tức thì; khi đơn bị từ chối (`REJECTED`), giao diện phòng chat tự động chuyển sang chế độ chỉ đọc. |
| **6** | **Chuyển giao Doanh nghiệp & Bảo lưu Dữ liệu** | **PASS** | Admin chuyển công ty sang HR mới; bảo lưu trọn vẹn 3 tin tuyển dụng, 5 đơn ứng tuyển, 3 cuộc hội thoại và 4 tin nhắn; HR cũ lập tức bị thu hồi quyền truy cập. |
| **7** | **Khởi động và Tắt hệ thống tự động 1-Click** | **PASS** | Thực thi trơn tru qua `CHAY_DU_AN.bat` và `TAT_DU_AN.bat`, tự động xử lý cổng mạng và giải phóng bộ nhớ RAM. |

---

> 🎓 **Kết luận:** Mô hình **Feature-Based Ownership** đã được 4 thành viên triển khai xuất sắc, hoàn thành 100% khối lượng công việc đặt ra với chất lượng mã nguồn cao, kiến trúc chuẩn mực và tính năng vận hành ổn định.
