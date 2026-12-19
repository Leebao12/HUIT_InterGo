# 📘 BÁO CÁO ĐẶC TẢ CÁC LUỒNG NGHIỆP VỤ HỆ THỐNG INTERNGO
### NỀN TẢNG KẾT NỐI VÀ QUẢN LÝ THỰC TẬP DOANH NGHIỆP (MOBILE APP & CLOUD BACKEND)

> **Cơ quan chủ quản:** Khoa Công nghệ Thông tin - Trường Đại học Công Thương TP.HCM (HUIT)  
> **Dự án:** InternGo (Flutter Mobile App + Node.js/Express 5 API + PostgreSQL 17 + Firebase + Socket.IO)  
> **Phiên bản tài liệu:** v1.0 - Bản chính thức nghiệm thu  
> **Ngày cập nhật:** 17/10/2026  

---

![Tổng quan Hệ thống và Kiến trúc Nghiệp vụ InternGo](images/interngo_workflows_overview.jpg)

---

## 📑 MỤC LỤC CHI TIẾT
1. [TỔNG QUAN HỆ THỐNG VÀ CÁC TÁC NHÂN (ACTORS)](#1-tổng-quan-hệ-thống-và-các-tác-nhân-actors)
2. [KIẾN TRÚC ĐIỀU PHỐI DỮ LIỆU CẤP CAO (HIGH-LEVEL DATA FLOW)](#2-kiến-trúc-điều-phối-dữ-liệu-cấp-cao-high-level-data-flow)
3. [LUỒNG NGHIỆP VỤ 1: XÁC THỰC, PHÂN QUYỀN RBAC & QUẢN TRỊ TÀI KHOẢN](#3-luồng-nghiệp-vụ-1-xác-thực-phân-quyền-rbac--quản-trị-tài-khoản)
4. [LUỒNG NGHIỆP VỤ 2: QUẢN LÝ HỒ SƠ ỨNG VIÊN & XUẤT BẢN CV SỐ](#4-luồng-nghiệp-vụ-2-quản-lý-hồ-sơ-ứng-viên--xuất-bản-cv-số)
5. [LUỒNG NGHIỆP VỤ 3: KHÁM PHÁ VIỆC LÀM & THUẬT TOÁN GỢI Ý THỰC TẬP](#5-luồng-nghiệp-vụ-3-khám-phá-việc-làm--thuật-toán-gợi-ý-thực-tập)
6. [LUỒNG NGHIỆP VỤ 4: DOANH NGHIỆP & VÒNG ĐỜI TIN TUYỂN DỤNG](#6-luồng-nghiệp-vụ-4-doanh-nghiệp--vòng-đời-tin-tuyển-dụng)
7. [LUỒNG NGHIỆP VỤ 5: QUY TRÌNH ỨNG TUYỂN & MÁY TRẠNG THÁI ĐƠN HỒ SƠ](#7-luồng-nghiệp-vụ-5-quy-trình-ứng-tuyển--máy-trạng-thái-đơn-hồ-sơ)
8. [LUỒNG NGHIỆP VỤ 6: ĐIỀU PHỐI LỊCH PHỎNG VẤN & BẢNG ĐIỂM ĐÁNH GIÁ NĂNG LỰC](#8-luồng-nghiệp-vụ-6-điều-phối-lịch-phỏng-vấn--bảng-điểm-đánh-giá-năng-lực)
9. [LUỒNG NGHIỆP VỤ 7: GIAO TIẾP REALTIME (CHAT) & ĐIỀU PHỐI THÔNG BÁO](#9-luồng-nghiệp-vụ-7-giao-tiếp-realtime-chat--điều-phối-thông-báo)
10. [LUỒNG NGHIỆP VỤ 8: QUẢN TRỊ ADMIN, KIỂM DUYỆT TIN & NHẬT KÝ KIỂM TOÁN](#10-luồng-nghiệp-vụ-8-quản-trị-admin-kiểm-duyệt-tin--nhật-ký-kiểm-toán)
11. [BẢNG MÃ LỖI CHUẨN HÓA & CƠ CHẾ XỬ LÝ NGOẠI LỆ (ERROR & EDGE CASES)](#11-bảng-mã-lỗi-chuẩn-hóa--cơ-chế-xử-lý-ngoại-lệ-error--edge-cases)
12. [HƯỚNG DẪN VẬN HÀNH THỬ NGHIỆM HỆ THỐNG 1-CLICK](#12-hướng-dẫn-vận-hành-thử-nghiệm-hệ-thống-1-click)

---

## 1. TỔNG QUAN HỆ THỐNG VÀ CÁC TÁC NHÂN (ACTORS)

Hệ thống **InternGo** phục vụ 4 nhóm tác nhân tương tác xuyên suốt:

| Tác nhân (Actor) | Biểu tượng | Phạm vi Trách nhiệm & Quyền hạn |
| :--- | :---: | :--- |
| **Khách vãng lai (Guest)** | 🌐 | Xem danh sách tin tuyển dụng công khai, tìm kiếm cơ bản, xem chi tiết công ty. Không được nộp đơn, lưu tin hoặc nhắn tin. |
| **Ứng viên (Candidate)** | 👨‍🎓 | Tạo lập hồ sơ số, tải lên CV PDF, tìm kiếm nâng cao, nhận gợi ý việc làm, nộp đơn ứng tuyển kèm Snapshot bất biến, dời lịch phỏng vấn, chat trực tiếp với HR, nhận thông báo in-app. |
| **Nhà tuyển dụng (Recruiter)** | 🏢 | Quản trị hồ sơ doanh nghiệp, đăng và đóng/mở tin tuyển dụng, sàng lọc hồ sơ ứng viên, tải PDF Snapshot, lên lịch và dời lịch phỏng vấn, chấm điểm đánh giá (1-5 sao), trao đổi trực tiếp với ứng viên qua Chat. |
| **Quản trị viên (Admin)** | 🛡️ | Rà soát kiểm duyệt tin đăng, xử lý các báo cáo sai phạm từ ứng viên, khóa/mở khóa tài khoản, điều chuyển quyền sở hữu doanh nghiệp (Company Transfer), giám sát toàn bộ vết kiểm toán hệ thống (Audit Trail). |

---

## 2. KIẾN TRÚC ĐIỀU PHỐI DỮ LIỆU CẤP CAO (HIGH-LEVEL DATA FLOW)

Mọi yêu cầu nghiệp vụ đều được kiểm soát nghiêm ngặt qua mô hình phân tầng:

![Sơ đồ Kiến trúc Phân tầng và Phân quyền Trách nhiệm](images/dia_sys_architecture.png)

```mermaid
flowchart TD
    subgraph UI_Layer ["📱 TẦNG CLIENT MOBILE (FLUTTER / DART)"]
        UI_Guest["Khách vãng lai (Guest)"]
        UI_Cand["Ứng viên (Candidate)"]
        UI_Rec["Nhà tuyển dụng (Recruiter)"]
        UI_Adm["Quản trị viên (Admin)"]
        
        Router["GoRouter + AuthRoutePolicy\n(Kiểm soát quyền truy cập & Ghi nhớ returnTo)"]
        StateMgr["State Management: Riverpod\n(Reactive Caching & State Providers)"]
    end

    subgraph Service_Gateway ["🌐 TẦNG DỊCH VỤ MÁY CHỦ (NODE.JS 24 / EXPRESS 5)"]
        AuthMid["Firebase ID Token Auth Guard"]
        RBACMid["RBAC Role & Capability Guard"]
        API_Routers["REST API Routers\n(Auth, Jobs, Apps, Interviews, Admin)"]
        Socket_GW["Socket.IO WebSocket Gateway\n(Realtime Messaging & Live Events)"]
        PDF_Engine["PDFKit Engine\n(Sinh tự động Snapshot PDF)"]
        Cron_Worker["Background Scheduler Task\n(Quét đóng tin quá hạn & Hủy lịch hẹn)"]
    end

    subgraph Persistence_Layer ["🗄️ TẦNG LƯU TRỮ & DỊCH VỤ ĐÁM MÂY"]
        DB[(PostgreSQL 17 Database\n39 Bảng nghiệp vụ - Quan hệ ACID)]
        FB_Auth["Firebase Auth Service :9099"]
        FB_Store["Firebase / Cloud Storage :9199\n(Private CV & Snapshot PDFs)"]
    end

    UI_Guest --> Router
    UI_Cand --> Router
    UI_Rec --> Router
    UI_Adm --> Router
    
    Router --> StateMgr
    StateMgr -->|HTTPS Requests + Bearer Token| AuthMid
    StateMgr <-->|WSS Socket Connection| Socket_GW

    AuthMid --> FB_Auth
    AuthMid --> RBACMid
    RBACMid --> API_Routers
    
    API_Routers --> DB
    API_Routers --> PDF_Engine
    PDF_Engine --> FB_Store
    Cron_Worker --> DB
    Socket_GW --> DB
```

---

## 3. LUỒNG NGHIỆP VỤ 1: XÁC THỰC, PHÂN QUYỀN RBAC & QUẢN TRỊ TÀI KHOẢN

### 3.1 Quy tắc nghiệp vụ cốt lõi (Business Rules)
* **Một tài khoản - Một vai trò:** Người dùng khi đăng ký phải chọn chính xác một vai trò: `CANDIDATE` hoặc `RECRUITER`. Vai trò `ADMIN` được bảo vệ nghiêm ngặt, chỉ được khởi tạo qua script bảo mật hoặc do Admin có quyền `CAN_CREATE_ADMIN` cấp phép.
* **Mật khẩu & OTP:** Mật khẩu tối thiểu 8 ký tự. Đặt lại mật khẩu sử dụng mã OTP 6 chữ số gửi qua email (dịch vụ Brevo Mailer), có hiệu lực trong vòng 5 phút, tối đa 5 lần nhập sai và tối đa 3 lần yêu cầu/giờ/email.
* **Khóa tài khoản (`LOCKED`):** Khi tài khoản bị Admin khóa, hệ thống lập tức thu hồi mọi phiên đăng nhập (Token Revocation), ngắt kết nối WebSocket Socket.IO ngay lập tức và chặn mọi cuộc gọi API bảo vệ.

### 3.2 Sơ đồ Trình tự Xác thực & Điều hướng Phân quyền (Sequence Diagram)
```mermaid
sequenceDiagram
    autonumber
    actor User as Người dùng
    participant Flutter as Flutter App (GoRouter)
    participant AuthPolicy as AuthRoutePolicy
    participant API as Backend Express Server
    participant Firebase as Firebase Auth
    participant DB as PostgreSQL Database

    User->>Flutter: Khởi động ứng dụng
    Flutter->>AuthPolicy: Kiểm tra thông tin phiên (Session)
    alt Trường hợp chưa đăng nhập (Guest)
        AuthPolicy-->>Flutter: Điều hướng vào /jobs (Xem việc làm công khai)
        User->>Flutter: Bấm "Nộp đơn ứng tuyển"
        Flutter->>AuthPolicy: Phát hiện hành động cần quyền Candidate
        AuthPolicy-->>Flutter: Lưu URL đích vào returnTo và chuyển sang /sign-in
    else Đã có Token phiên
        Flutter->>API: Gửi Bearer Firebase ID Token
        API->>Firebase: Xác thực chữ ký Token (Verify ID Token)
        Firebase-->>API: Trả về {uid, email}
        API->>DB: Truy vấn User Role & Account Status
        alt Tài khoản bị khóa (LOCKED / DISABLED)
            DB-->>API: Status = LOCKED
            API-->>Flutter: HTTP 403 (ACCOUNT_LOCKED)
            Flutter->>User: Thông báo tài khoản bị khóa và ngắt kết nối
        else Tài khoản hợp lệ (ACTIVE)
            DB-->>API: Trả về vai trò: CANDIDATE / RECRUITER / ADMIN
            API-->>Flutter: Profile & Quyền hạn hợp lệ
            Flutter->>AuthPolicy: Điều hướng vào Dashboard tương ứng (/candidate, /recruiter, /admin)
        end
    end
```

### 3.3 Máy trạng thái Tài khoản (Account State Machine)
```mermaid
stateDiagram-v2
    [*] --> ACTIVE: Đăng ký thành công & Xác thực Email
    ACTIVE --> LOCKED: Admin xử lý vi phạm / Phát hiện gian lận
    LOCKED --> ACTIVE: Admin mở khóa tài khoản (Yêu cầu đăng nhập lại)
    ACTIVE --> DISABLED: Hệ thống vô hiệu hóa vĩnh viễn
    LOCKED --> DISABLED: Vô hiệu hóa vĩnh viễn
    DISABLED --> [*]
```

---

## 4. LUỒNG NGHIỆP VỤ 2: QUẢN LÝ HỒ SƠ ỨNG VIÊN & XUẤT BẢN CV SỐ

### 4.1 Quy tắc nghiệp vụ cốt lõi
* **Độ hoàn thiện hồ sơ (Completeness Predicate):** Một hồ sơ ứng viên được coi là sẵn sàng nộp đơn khi đáp ứng đầy đủ:
  1. Đầy đủ thông tin liên hệ (Họ tên, Email, Số điện thoại).
  2. Tối thiểu **1 bản ghi Học vấn** (`EducationHistory`).
  3. Tối thiểu **1 Kỹ năng chuyên môn** (`CandidateSkill`).
* **Quản lý CV gốc:** Ứng viên được lưu tối đa 1 tệp CV chính (Primary CV) dạng PDF với dung lượng không quá 5 MB trên bộ lưu trữ bảo mật Cloud Storage.
* **Bộ sinh Snapshot PDF tự động (PDFKit):** Khi ứng viên chưa có tệp PDF tải lên hoặc muốn xuất bản CV số, hệ thống sử dụng module `profile/snapshot-pdf.ts` tự động kết xuất toàn bộ dữ liệu học vấn, kinh nghiệm và kỹ năng thành tệp PDF chuẩn in ấn A4 (kích thước cố định ~14.6 KB).

### 4.2 Sơ đồ Hoạt động Tạo & Xuất bản Hồ sơ (Activity Diagram)
```mermaid
flowchart TD
    Start([Bắt đầu: Chỉnh sửa hồ sơ]) --> InputInfo[Nhập thông tin cá nhân, mục tiêu nghề nghiệp]
    InputInfo --> AddEdu[Thêm quá trình Học vấn: Trường, Chuyên ngành, GPA]
    AddEdu --> AddSkill[Gắn thẻ Kỹ năng chuyên môn]
    AddSkill --> CheckChoice{Ứng viên chọn định dạng CV?}
    
    CheckChoice -->|Upload CV PDF riêng| UploadPDF[Tải lên file PDF từ điện thoại]
    UploadPDF --> ValidateFile{Kiểm tra file: PDF & Dung lượng <= 5MB?}
    ValidateFile -- Không hợp lệ --> ErrorMsg[Báo lỗi: Dung lượng vượt quá 5MB hoặc sai định dạng]
    ErrorMsg --> UploadPDF
    ValidateFile -- Hợp lệ --> SaveCloud[Lưu vào Private Cloud Storage]
    
    CheckChoice -->|Sử dụng CV số hệ thống| GenPDF[Kích hoạt Engine PDFKit trên Server]
    GenPDF --> RenderDoc[Kết xuất bố cục A4, Typography InternGo Blue]
    RenderDoc --> SaveSnapshot[Lưu Snapshot PDF vào Cloud Storage]
    
    SaveCloud --> CompleteProfile[Hồ sơ đạt trạng thái ĐẦY ĐỦ / READY TO APPLY]
    SaveSnapshot --> CompleteProfile
    CompleteProfile --> End([Sẵn sàng ứng tuyển])
```

---

## 5. LUỒNG NGHIỆP VỤ 3: KHÁM PHÁ VIỆC LÀM & THUẬT TOÁN GỢI Ý THỰC TẬP

### 5.1 Quy tắc nghiệp vụ cốt lõi
* **Bộ lọc đa tiêu chí:** Hệ thống hỗ trợ lọc kết hợp theo: Ngành nghề (`Catalog: industries`), Hình thức làm việc (`workModes`: Onsite, Remote, Hybrid), Loại hợp đồng (`jobTypes`: Full-time, Part-time), Địa điểm tỉnh/thành phố.
* **Thuật toán Gợi ý việc làm (Rule-Based Recommendation):**
  * Không sử dụng AI giả lập điểm số (Match Score).
  * Quy tắc đối sánh chuẩn: **Bắt buộc khớp ít nhất 1 kỹ năng** giữa ứng viên và tin đăng (`CandidateSkill` ∩ `JobSkill` ≠ ∅).
  * Tất cả các tiêu chí người dùng chủ động chọn (ngành nghề, địa điểm, hình thức) được áp dụng theo ngữ nghĩa logic **AND**.
  * Loại trừ tuyệt đối các công việc mà ứng viên đã từng nộp đơn (kể cả đơn đã rút).
  * Sắp xếp kết quả ưu tiên tin mới nhất (`newest first`).

### 5.2 Sơ đồ Khám phá & Gợi ý Việc làm
```mermaid
flowchart TD
    UserApp[Ứng viên mở Tab Khám phá việc làm] --> QueryJobs[Gửi yêu cầu GET /api/v1/jobs]
    QueryJobs --> CheckTab{Tab được chọn?}
    
    CheckTab -->|Gợi ý cho bạn| MatchAlgo[Nạp Kỹ năng & Tiêu chí của Ứng viên]
    MatchAlgo --> ExcludeApplied[Loại bỏ các JobID đã có trong bảng Application]
    ExcludeApplied --> SkillIntersection[Lọc các Job có chung ít nhất 1 Skill]
    SkillIntersection --> SortDate[Sắp xếp tin mới nhất lên đầu]
    
    CheckTab -->|Đã lưu| FilterSaved[Query bảng SavedJob theo CandidateID]
    
    CheckTab -->|Tìm kiếm / Bộ lọc| ApplyFilters[Áp dụng từ khóa, Ngành nghề, Onsite/Remote]
    ApplyFilters --> SortDate
    
    FilterSaved --> RenderList[Hiển thị danh sách Thẻ Job Card màu xanh]
    SortDate --> RenderList
    RenderList --> ActionClick{Ứng viên thao tác?}
    
    ActionClick -->|Bấm Lưu tin| ToggleSave[Cập nhật SavedJob + Rung nhẹ Haptic]
    ActionClick -->|Bấm Xem chi tiết| ViewDetail[Mở màn hình chi tiết công việc C-05]
```

---

## 6. LUỒNG NGHIỆP VỤ 4: DOANH NGHIỆP & VÒNG ĐỜI TIN TUYỂN DỤNG

### 6.1 Quy tắc nghiệp vụ cốt lõi
* **Quan hệ Doanh nghiệp & Recruiter:** Một công ty tại một thời điểm chỉ có duy nhất **1 Nhà tuyển dụng đại diện quản lý** (`current managing Recruiter`). Một Recruiter có thể quản lý nhiều công ty.
* **Điều kiện Đăng tin (`ACTIVE`):** Công ty phải hoàn tất thông tin cơ bản; tin đăng phải có tiêu đề, mô tả, yêu cầu, hạn nộp hồ sơ ở thời điểm tương lai (`deadline in future`) và tối thiểu 1 kỹ năng.
* **Tách biệt giữa Vòng đời (Lifecycle) và Kiểm duyệt (Moderation):**
  * Trạng thái Vòng đời: `DRAFT`, `ACTIVE`, `PAUSED`, `CLOSED`, `EXPIRED`.
  * Trạng thái Kiểm duyệt: `NORMAL`, `HIDDEN`.
  * Khi Admin ẩn tin (`HIDDEN`), tin đăng lập tức biến mất khỏi kết quả tìm kiếm của ứng viên nhưng **không làm thay đổi trạng thái vòng đời của tin**.
* **Tiến trình tự động quét đóng tin quá hạn (`Scheduler Worker`):** Tác vụ nền định kỳ quét cơ sở dữ liệu; nếu ngày hiện tại vượt quá `deadline`, tin đăng tự động chuyển sang trạng thái `EXPIRED`.

### 6.2 Sơ đồ Máy Trạng thái Vòng đời Tin Tuyển dụng (Job Lifecycle State Machine)
```mermaid
stateDiagram-v2
    [*] --> DRAFT: HR tạo bản nháp tin tuyển dụng
    DRAFT --> ACTIVE: HR xuất bản tin (Hạn nộp ở tương lai, có Skill)
    ACTIVE --> PAUSED: HR tạm dừng nhận hồ sơ
    PAUSED --> ACTIVE: HR kích hoạt mở lại tin
    ACTIVE --> CLOSED: HR chủ động đóng tin (Terminal)
    PAUSED --> CLOSED: HR chủ động đóng tin (Terminal)
    ACTIVE --> EXPIRED: Hết hạn nộp (Scheduler tự động chuyển)
    PAUSED --> EXPIRED: Hết hạn nộp (Scheduler tự động chuyển)
    
    state Moderation_Orthogonal {
        [*] --> NORMAL: Trạng thái kiểm duyệt bình thường
        NORMAL --> HIDDEN: Admin ẩn tin do vi phạm chính sách
        HIDDEN --> NORMAL: Admin khôi phục hiển thị tin
    }
```

---

## 7. LUỒNG NGHIỆP VỤ 5: QUY TRÌNH ỨNG TUYỂN & MÁY TRẠNG THÁI ĐƠN HỒ SƠ

---

![Hành trình Ứng tuyển & Phỏng vấn của Ứng viên](images/interngo_candidate_journey.jpg)

---

### 7.1 Quy tắc nghiệp vụ cốt lõi
* **Chống nộp đơn trùng lặp (Uniqueness Constraint):** Một ứng viên chỉ được nộp tối đa **1 đơn duy nhất cho mỗi tin tuyển dụng** trong suốt thời gian tồn tại của tài khoản. Kể cả khi ứng viên đã rút đơn (`WITHDRAWN`), hệ thống cũng **không cho phép nộp lại** vào tin đó.
* **Bản sao bất biến (Application Snapshot):** Tại thời điểm nộp đơn, hệ thống chụp lại toàn bộ dữ liệu hồ sơ cá nhân và tệp PDF tại thời điểm đó và lưu vào bảng `ApplicationSnapshot`. Mọi chỉnh sửa học vấn, kỹ năng của ứng viên sau này hoàn toàn **không ảnh hưởng** đến bộ hồ sơ mà nhà tuyển dụng đang xem xét.
* **Quy tắc chuyển trạng thái tự động:** Khi Nhà tuyển dụng nhấn mở xem chi tiết đơn ứng tuyển lần đầu tiên từ danh sách, hệ thống tự động cập nhật trạng thái từ `SUBMITTED` sang `REVIEWING`.

### 7.2 Sơ đồ Trình tự Ứng tuyển (Sequence Diagram)
```mermaid
sequenceDiagram
    autonumber
    actor Candidate as Ứng viên
    participant Mobile as Mobile App (Flutter)
    participant API as Backend Express Server
    participant DB as PostgreSQL Database
    participant Dispatcher as Notification Dispatcher
    actor Recruiter as Nhà tuyển dụng

    Candidate->>Mobile: Nhấn "Nộp đơn ứng tuyển"
    Mobile->>Mobile: Kiểm tra hộp chọn Consent & Chọn CV đính kèm
    Mobile->>API: POST /api/v1/jobs/{jobId}/applications
    API->>DB: Bắt đầu Transaction: Kiểm tra nộp trùng (JobId + CandidateId)
    alt Đã từng nộp đơn trước đó
        DB-->>API: Tìm thấy bản ghi đơn cũ
        API-->>Mobile: HTTP 409 (APPLICATION_ALREADY_EXISTS: "Bạn đã ứng tuyển công việc này")
        Mobile->>Candidate: Hiển thị cảnh báo không thể nộp đơn 2 lần
    else Chưa từng nộp đơn
        API->>DB: INSERT INTO Application (Status: SUBMITTED)
        API->>DB: INSERT INTO ApplicationSnapshot (Đóng băng CV & Thông tin)
        API->>DB: INSERT INTO ApplicationStatusHistory (Ghi vết SUBMITTED)
        API->>Dispatcher: Kích hoạt thông báo có ứng viên mới
        Dispatcher->>Recruiter: Gửi thông báo in-app & cập nhật huy hiệu
        DB-->>API: Commit Transaction thành công
        API-->>Mobile: HTTP 201 Created
        Mobile->>Candidate: Màn hình nộp đơn thành công C-09
    end

    Note over Recruiter, API: Luồng mở xem đơn của HR
    Recruiter->>API: GET /api/v1/applications/{appId} (HR mở xem chi tiết)
    API->>DB: Kiểm tra nếu đang SUBMITTED -> Chuyển thành REVIEWING
    API->>DB: INSERT INTO ApplicationStatusHistory (Ghi vết REVIEWING)
    API-->>Recruiter: Trả về chi tiết đơn + Snapshot PDF ứng viên
```

### 7.3 Máy trạng thái Đơn Ứng tuyển (Application State Machine)
```mermaid
stateDiagram-v2
    [*] --> SUBMITTED: Ứng viên nộp hồ sơ & đóng băng Snapshot
    SUBMITTED --> REVIEWING: HR nhấn mở xem chi tiết đơn lần đầu
    SUBMITTED --> WITHDRAWN: Ứng viên chủ động rút đơn (Bắt buộc nhập lý do)
    
    REVIEWING --> INTERVIEW: HR thiết lập lịch phỏng vấn
    REVIEWING --> HIRED: HR tuyển dụng trực tiếp không qua phỏng vấn
    REVIEWING --> REJECTED: HR từ chối hồ sơ (Bắt buộc chọn lý do từ chối)
    REVIEWING --> WITHDRAWN: Ứng viên chủ động rút đơn
    
    INTERVIEW --> REVIEWING: Phỏng vấn xong -> HR nạp bảng điểm Evaluation
    
    HIRED --> [*]: Trạng thái kết thúc (Terminal Success)
    REJECTED --> [*]: Trạng thái kết thúc (Terminal Closed - Chat chuyển Read-Only)
    WITHDRAWN --> [*]: Trạng thái kết thúc (Terminal Withdrawn)
```

---

## 8. LUỒNG NGHIỆP VỤ 6: ĐIỀU PHỐI LỊCH PHỎNG VẤN & BẢNG ĐIỂM ĐÁNH GIÁ NĂNG LỰC

---

![Quy trình Tuyển dụng, Phỏng vấn và Kiểm duyệt Quản trị viên](images/interngo_recruiter_admin_flow.jpg)

---

### 8.1 Quy tắc nghiệp vụ cốt lõi
* **Ràng buộc thời gian & Trùng lịch:** Thời gian bắt đầu phỏng vấn (`scheduled_start`) bắt buộc phải ở thời điểm tương lai. Hệ thống tự động kiểm tra khoảng thời gian `[start, end)` để không xảy ra trùng lặp lịch hẹn cho cả Ứng viên và Nhà tuyển dụng.
* **Hạn mức xin dời lịch hẹn (Reschedule Quota):** Ứng viên được phép gửi yêu cầu xin dời lịch phỏng vấn **tối đa 2 lần** cho mỗi vòng phỏng vấn. Trong thời gian chờ HR duyệt giờ mới, lịch hẹn cũ vẫn được bảo lưu giữ chỗ.
* **Tự động hủy lịch quá hạn:** Nếu buổi phỏng vấn ở trạng thái `PENDING_CONFIRMATION` mà đến giờ `scheduled_start` ứng viên vẫn chưa xác nhận, hệ thống tự động hủy (`SYSTEM CANCELLED`).
* **Bảng điểm đánh giá 5 tiêu chí (Evaluation):** Sau khi buổi phỏng vấn đạt trạng thái `COMPLETED`, HR bắt buộc phải nhập bảng điểm đánh giá gồm **chính xác 5 tiêu chí** (thang điểm 1-5 sao):
  1. Kiến thức & Kỹ năng chuyên môn (*Professional Knowledge / Skills*).
  2. Kỹ năng giao tiếp & Trình bày (*Communication Skills*).
  3. Kỹ năng giải quyết vấn đề (*Problem Solving*).
  4. Thái độ & Tác phong làm việc (*Attitude & Professionalism*).
  5. Mức độ phù hợp với vị trí (*Position Fit*).
  * Điểm tổng kết là trung bình cộng số học của 5 tiêu chí. Kết quả đánh giá là **bất biến (Immutable)** sau khi gửi và được bảo mật tuyệt đối (Ứng viên không được xem bảng điểm này).

### 8.2 Sơ đồ Máy Trạng thái Buổi Phỏng vấn (Interview State Machine)
```mermaid
stateDiagram-v2
    [*] --> PENDING_CONFIRMATION: HR đề xuất lịch hẹn phỏng vấn
    
    PENDING_CONFIRMATION --> CONFIRMED: Ứng viên nhấn xác nhận tham gia
    PENDING_CONFIRMATION --> CANCELLED: Quá giờ bắt đầu mà chưa xác nhận (System Expiry)
    PENDING_CONFIRMATION --> CANCELLED: Ứng viên hoặc HR chủ động hủy hẹn
    
    CONFIRMED --> RESCHEDULE_REQUESTED: Ứng viên xin dời lịch (Quota <= 2 lần)
    CONFIRMED --> PENDING_CONFIRMATION: HR chủ động đổi giờ hẹn mới
    CONFIRMED --> COMPLETED: Phỏng vấn diễn ra thành công (Tại hoặc sau giờ hẹn)
    CONFIRMED --> NOT_HELD: Không diễn ra / Vắng mặt (Bắt buộc nhập lý do)
    CONFIRMED --> CANCELLED: Hủy hẹn trước giờ diễn ra
    
    RESCHEDULE_REQUESTED --> PENDING_CONFIRMATION: HR chấp thuận khung giờ mới đề xuất
    RESCHEDULE_REQUESTED --> CANCELLED: Quá giờ hẹn mà chưa giải quyết
    
    NOT_HELD --> PENDING_CONFIRMATION: Tạo lịch hẹn thay thế cùng vòng phỏng vấn
    
    COMPLETED --> [*]: Hoàn tất -> Kích hoạt màn hình chấm điểm Evaluation (1-5 sao)
    CANCELLED --> [*]: Buổi hẹn kết thúc
```

---

## 9. LUỒNG NGHIỆP VỤ 7: GIAO TIẾP REALTIME (CHAT) & ĐIỀU PHỐI THÔNG BÁO

### 9.1 Quy tắc nghiệp vụ cốt lõi
* **Một cuộc hội thoại duy nhất:** Mỗi cặp Ứng viên và Tin tuyển dụng (`Candidate + Job`) chỉ tồn tại duy nhất một cuộc hội thoại (`Conversation`). Hội thoại được tạo ngay khi tin nhắn đầu tiên được gửi đi.
* **Cơ chế Khóa Chat chỉ đọc (Read-Only Guard):** Khung nhập tin nhắn tự động bị vô hiệu hóa (Disabled Composer) trong các trường hợp sau:
  * Đơn ứng tuyển đã chuyển sang trạng thái cuối bị từ chối (`REJECTED`) hoặc rút lui (`WITHDRAWN`).
  * Tin tuyển dụng đã bị đóng (`CLOSED`), tạm dừng (`PAUSED`), hoặc hết hạn (`EXPIRED`).
  * Tin tuyển dụng bị Admin ẩn do vi phạm (`HIDDEN`).
  * Tài khoản Nhà tuyển dụng hoặc Ứng viên bị khóa (`LOCKED`).
* **Bộ điều phối thông báo tập trung (`Notification Dispatcher`):** Phát sinh tự động các thông báo in-app và cập nhật huy hiệu (Unread Badges) khi: có ứng viên nộp đơn, lịch phỏng vấn được tạo/dời, có tin nhắn mới hoặc có kết quả tuyển dụng (`HIRED` / `REJECTED`).

### 9.2 Sơ đồ Kiến trúc Socket.IO & Luồng Tin nhắn Realtime
```mermaid
sequenceDiagram
    autonumber
    actor Candidate as Ứng viên
    participant Mobile_C as Flutter (Candidate App)
    participant SocketServer as Socket.IO Server (:4000)
    participant DB as PostgreSQL Database
    participant Mobile_R as Flutter (Recruiter App)
    actor Recruiter as Nhà tuyển dụng

    Note over Candidate, SocketServer: Pha bắt tay xác thực (Handshake Auth)
    Mobile_C->>SocketServer: Kết nối WSS kèm Bearer Firebase Token
    SocketServer->>SocketServer: Giải mã Token & Tham gia Room (join: conv_123)
    Mobile_R->>SocketServer: Kết nối WSS & Tham gia Room (join: conv_123)

    Note over Candidate, Mobile_R: Pha gửi và nhận tin nhắn tức thì
    Candidate->>Mobile_C: Nhập tin nhắn và nhấn "Gửi"
    Mobile_C->>SocketServer: Emit event 'send_message' {conversationId, content}
    SocketServer->>DB: Bắt đầu Transaction: INSERT INTO ChatMessage
    DB-->>SocketServer: Lưu thành công (MessageID, Timestamp)
    
    par Phát tin nhắn thời gian thực
        SocketServer-->>Mobile_R: Emit event 'new_message' (Hiển thị ngay trên màn hình HR)
        SocketServer-->>Mobile_C: Emit event 'message_sent_ack' (Đánh dấu tích gửi thành công)
    and Cập nhật Huy hiệu Thông báo
        SocketServer->>DB: INSERT INTO Notification (userId: HR_ID, type: NEW_CHAT_MESSAGE)
        SocketServer-->>Mobile_R: Emit event 'notification_badge_update' (+1 tin chưa đọc)
    end
```

---

## 10. LUỒNG NGHIỆP VỤ 8: QUẢN TRỊ ADMIN, KIỂM DUYỆT TIN & NHẬT KÝ KIỂM TOÁN

### 10.1 Quy tắc nghiệp vụ cốt lõi
* **Báo cáo sai phạm (Job Report):** Ứng viên có quyền gửi báo cáo sai phạm đối với tin tuyển dụng với các lý do: Tin giả mạo (`FAKE_JOB`), Thông tin sai sự thật (`MISLEADING_INFO`), Nội dung không phù hợp (`INAPPROPRIATE_CONTENT`), hoặc Khác (`OTHER`).
* **Quyết định xử lý của Admin:**
  * Bác bỏ (`DISMISS`): Đóng báo cáo do không đủ căn cứ, không có hành vi vi phạm.
  * Duyệt xử lý (`RESOLVE`): Xác nhận có vi phạm, bắt buộc thực hiện tối thiểu 1 chế tài: Cảnh cáo (`WARNING`), Ẩn tin vi phạm (`HIDE_JOB`), hoặc Khóa tài khoản HR (`LOCK_RECRUITER`).
* **Điều chuyển quyền sở hữu Doanh nghiệp (Company Transfer):** Cho phép Quản trị viên bàn giao quyền đại diện công ty từ một Recruiter cũ sang một Recruiter mới. Hệ thống **bảo lưu nguyên vẹn toàn bộ 100% dữ liệu lịch sử**: Tin đăng, các đơn ứng tuyển và toàn bộ nội dung tin nhắn trao đổi trước đó; đồng thời thu hồi ngay lập tức quyền truy cập của Recruiter cũ.
* **Nhật ký kiểm toán hệ thống (Audit Trail):** Toàn bộ thao tác kiểm duyệt, ẩn/mở tin, khóa tài khoản, chuyển giao công ty đều được ghi nhận vào bảng `AuditLog` với đầy đủ: ID người thực hiện (`actorId`), hành động (`action`), đối tượng bị tác động (`targetId`), lý do nghiệp vụ (`reason`) và thời điểm (`createdAt`).

### 10.2 Sơ đồ Xử lý Báo cáo Vi phạm & Nhật ký Kiểm toán
```mermaid
flowchart TD
    ReportSubmitted[Ứng viên nộp báo cáo sai phạm Job Report] --> AdminQueue[Báo cáo vào hàng đợi Admin Queue: SUBMITTED]
    AdminQueue --> AdminOpen[Admin mở xem xét chi tiết: REVIEWING]
    AdminOpen --> InspectEvidence[Rà soát nội dung tin, bằng chứng tố cáo, lịch sử chat]
    
    InspectEvidence --> AdminDecision{Admin ra quyết định?}
    
    AdminDecision -->|Bác bỏ| ActionDismiss[Cập nhật trạng thái: DISMISSED]
    ActionDismiss --> WriteAuditLog[Ghi bản ghi AuditLog: REPORT_DISMISSED]
    
    AdminDecision -->|Xác nhận có vi phạm| ActionResolve[Cập nhật trạng thái: RESOLVED]
    ActionResolve --> ChooseSanction{Lựa chọn biện pháp chế tài}
    
    ChooseSanction -->|Tạm ẩn tin tuyển dụng| HideJob[Cập nhật Job Moderation: HIDDEN]
    ChooseSanction -->|Khóa tài khoản tuyển dụng| LockAcc[Cập nhật Account: LOCKED + Ngắt Socket]
    ChooseSanction -->|Cảnh cáo| SendWarn[Phát thông báo cảnh cáo in-app tới HR]
    
    HideJob --> WriteAuditLog
    LockAcc --> WriteAuditLog
    SendWarn --> WriteAuditLog
    
    WriteAuditLog --> NotifyReporter[Gửi thông báo kết quả giải quyết cho Ứng viên]
    WriteAuditLog --> End([Hoàn tất quy trình kiểm duyệt])
```

---

## 11. BẢNG MÃ LỖI CHUẨN HÓA & CƠ CHẾ XỬ LÝ NGOẠI LỆ (ERROR & EDGE CASES)

Toàn bộ hệ thống phản hồi lỗi theo định dạng JSON thống nhất `{ code, message, details }`:

| Mã lỗi (Error Code) | HTTP Status | Nguyên nhân Nghiệp vụ | Thông điệp hiển thị trên Mobile |
| :--- | :---: | :--- | :--- |
| `AUTH_INVALID_CREDENTIALS` | 401 | Nhập sai email hoặc mật khẩu đăng nhập | "Email hoặc mật khẩu không chính xác." |
| `ACCOUNT_LOCKED` | 403 | Tài khoản đã bị Admin khóa do vi phạm chính sách | "Tài khoản của bạn đã bị tạm khóa. Vui lòng liên hệ hỗ trợ." |
| `FORBIDDEN_ROLE` | 403 | Người dùng cố tình truy cập màn hình không đúng vai trò | "Bạn không có quyền thực hiện thao tác này." |
| `APPLICATION_ALREADY_EXISTS`| 409 | Ứng viên cố tình nộp đơn lần 2 vào cùng 1 tin đăng | "Bạn đã ứng tuyển công việc này trước đó." |
| `APPLICATION_WITHDRAWN_IMMUTABLE` | 409 | Cố gắng thay đổi trạng thái đơn sau khi ứng viên đã rút | "Hồ sơ ứng tuyển này đã được rút lui." |
| `INTERVIEW_SLOT_CONFLICT` | 409 | Trùng lịch hẹn phỏng vấn với buổi hẹn khác | "Khung giờ này đã bị trùng với một lịch hẹn khác." |
| `INTERVIEW_RESCHEDULE_LIMIT`| 409 | Ứng viên xin dời lịch quá 2 lần trong 1 vòng | "Bạn đã vượt quá số lần xin dời lịch hẹn tối đa (2 lần)." |
| `INTERVIEW_START_MUST_BE_FUTURE`| 400 | Lên lịch hẹn với thời gian trong quá khứ | "Thời gian phỏng vấn bắt buộc phải ở thời điểm tương lai." |
| `FILE_TOO_LARGE` | 413 | Tải lên file CV PDF vượt quá giới hạn 5 MB | "Dung lượng tệp CV không được vượt quá 5 MB." |
| `JOB_NOT_PUBLISHABLE` | 400 | Đăng tin thiếu kỹ năng hoặc hạn nộp ở quá khứ | "Tin tuyển dụng chưa đủ điều kiện xuất bản." |
| `REPORT_ALREADY_SUBMITTED` | 409 | Ứng viên nộp 2 báo cáo vi phạm đang chờ xử lý | "Bạn đã có một báo cáo đang được xem xét cho công việc này." |

---

## 12. HƯỚNG DẪN VẬN HÀNH THỬ NGHIỆM HỆ THỐNG 1-CLICK

Hệ sinh thái dự án đã được tự động hóa tối đa với 2 kịch bản điều khiển ở thư mục gốc:

### 🚀 Khởi động toàn bộ dự án: `CHAY_DU_AN.bat`
Chỉ cần **nhấp đúp chuột** vào tệp [`CHAY_DU_AN.bat`](CHAY_DU_AN.bat). Script sẽ tự động:
1. Tự động kiểm tra và sinh file cấu hình `.env` cục bộ.
2. Khởi động dịch vụ cơ sở dữ liệu **PostgreSQL 17** (Port `5432`).
3. Khởi động bộ giả lập **Firebase Emulators** (Port `9099` Auth, Port `9199` Storage).
4. Khởi động **Backend Express API Server** (Port `4000`) và tự động nạp sẵn dữ liệu mẫu (Seed Data).
5. Khởi động **Máy ảo Android** (Emulator) và tự động biên dịch, mở ứng dụng Flutter.

### 🛑 Tắt toàn bộ dịch vụ & Giải phóng RAM: `TAT_DU_AN.bat`
Khi kết thúc phiên làm việc, **nhấp đúp chuột** vào tệp [`TAT_DU_AN.bat`](TAT_DU_AN.bat). Script sẽ tự động:
1. Giải phóng toàn bộ các cổng mạng Port `4000`, `9099`, `9199`, `5432`.
2. Đóng tiến trình Backend API, Firebase Emulators và ứng dụng Flutter.
3. Tùy chọn tắt máy ảo Android để **giải phóng ngay 3 - 6GB bộ nhớ RAM** cho máy tính.

---

> 📝 **Ghi chú báo cáo:** Tài liệu đặc tả các luồng nghiệp vụ trên đã được chuẩn hóa theo quy chuẩn thiết kế phần mềm, phản ánh chính xác 100% mã nguồn thực tế đã được kiểm thử và nghiệm thu thành công trong dự án InternGo.
