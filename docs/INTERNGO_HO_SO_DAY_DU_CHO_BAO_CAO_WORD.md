# INTERNGO — HỒ SƠ ĐẦY ĐỦ ĐỂ BIÊN SOẠN BÁO CÁO WORD

**Ngày tổng hợp:** 28/11/2026, giờ Việt Nam.  
**Dự án:** InternGo — ứng dụng kết nối và quản lý tuyển dụng thực tập.  
**Repository:** `gibor06/HUIT_InterGo`.  
**Mốc mã nguồn:** nhánh `main`, commit nền `88d6606`, kèm thay đổi README/logo trong working tree của phiên.  
**Mục đích:** Cung cấp một nguồn Markdown chi tiết để AI khác tạo báo cáo Word, sơ đồ, bảng biểu, slide và câu hỏi bảo vệ.  
**Phạm vi khẳng định:** Tài liệu tổng hợp từ mã nguồn, tài liệu dự án và bằng chứng chạy trong phiên; không phải chứng nhận nghiệm thu toàn bộ cloud.

## 0. Hướng dẫn cho AI tạo báo cáo Word

### 0.1. Nhiệm vụ biên soạn

Hãy dùng file này làm nguồn chính để viết một báo cáo `.docx` bằng tiếng Việt có bố cục học thuật. Nội dung cần giải thích bài toán, yêu cầu, thiết kế, hiện thực, kiểm thử và đánh giá, không chỉ liệt kê tên chức năng. Mỗi sơ đồ phải có tên hình, đoạn giới thiệu và đoạn phân tích. Mỗi bảng có tên bảng và phần giải thích phù hợp.

Bố cục đề xuất: trang bìa; thông tin đề tài/nhóm; lời mở đầu; mục lục tự động; danh mục hình; danh mục bảng; từ viết tắt; các chương nội dung; kết luận; tài liệu tham khảo; phụ lục. Nếu trường có mẫu thì ưu tiên mẫu đó. Khi chưa có mẫu, có thể đề xuất A4, Times New Roman 13, giãn dòng 1,3–1,5; không mô tả đây là quy định của HUIT đã được xác nhận.

Không tự bịa tên giảng viên, thành viên, mã sinh viên, lớp, học kỳ, thời gian phát triển, số người dùng, khảo sát, chi phí, số liệu hiệu năng hoặc kết quả test. Dùng `[CẦN BỔ SUNG: ...]` khi thiếu thông tin.

### 0.2. Xử lý hình và sơ đồ

1. Render các khối Mermaid thành SVG/PNG rồi chèn vào Word, đánh số theo chương. Không để toàn bộ mã Mermaid trong chương chính.
2. Flowchart mô tả kiến trúc/hoạt động không mặc nhiên là UML chuẩn. Sơ đồ tác nhân–chức năng có thể dựng lại bằng UML use case nếu biểu mẫu yêu cầu.
3. ERD rút gọn phục vụ giải thích; từ điển dữ liệu ở phụ lục được trích từ Prisma schema hiện tại.
4. Dùng caption/cross-reference của Word, ví dụ Hình 3.1, Bảng 4.2.
5. Markdown không nhúng nhị phân ảnh. Nếu chỉ có file này, các ảnh tại đường dẫn repo chưa tự có sẵn; để placeholder có chú thích khi thiếu, không tạo ảnh giả rồi gọi là ảnh app thật.
6. Ảnh báo cáo cũ có thể có logo cũ hoặc icon ô vuông. Ghi rõ mốc ảnh; không dùng để chứng minh UI mới đã nghiệm thu.
7. Logo hiện tại ở `mobile/assets/branding/interngo_logo.png`: địa cầu và mũi tên trên ô xanh navy bo góc, nền bên ngoài trong suốt. Không thay bằng chữ N/I hay logo Flutter.

### 0.3. Mức độ bằng chứng

| Nhãn | Ý nghĩa | Cách diễn đạt |
|---|---|---|
| Thiết kế nghiệp vụ | Quy tắc trong tài liệu | “Hệ thống được thiết kế…” |
| Có trong mã | Có model/API/widget/logic | “Mã nguồn hiện triển khai…” |
| Đã kiểm tra local | Có kết quả chạy trên máy | Nêu môi trường, ngày, phạm vi |
| Đã kiểm tra cloud | Có phản hồi endpoint thật | Chỉ kết luận đúng phần đã kiểm tra |
| Chưa xác minh | Thiếu quyền/môi trường/bằng chứng | Giữ nguyên giới hạn |
| OPEN | Chính sách chưa chốt | Không biến thành quy tắc được duyệt |
| Khác biệt | Docs và code chưa thống nhất | Trình bày cả hai, cần đối chiếu |

Không biến “có test” thành “đã kiểm thử tải lớn”, “build APK” thành “cloud hoạt động toàn bộ”, hoặc “Jobs 500” thành “cloud chắc chắn thiếu migration”.

### 0.4. Dàn chương Word đề xuất

| Chương | Nội dung | Minh họa |
|---|---|---|
| 1 | Bài toán, mục tiêu, phạm vi | Context diagram, bảng đối tượng |
| 2 | Yêu cầu và nghiệp vụ | Use case, ma trận tính năng |
| 3 | Thiết kế | Kiến trúc, deployment, ERD, state machine |
| 4 | Hiện thực các phân hệ | Sequence/activity, API, giao diện |
| 5 | Kiểm thử và triển khai | Ma trận test, CI/CD, bằng chứng |
| 6 | Kết luận và phát triển | Kết quả, giới hạn, ưu tiên |
| Phụ lục | API, dữ liệu, ảnh, hỏi đáp | Danh mục chi tiết |

## 1. Tổng quan đề tài

### 1.1. Tên và bối cảnh

Tên sản phẩm là **InternGo**. Tên đề tài đề xuất: **Xây dựng ứng dụng di động kết nối và quản lý tuyển dụng thực tập InternGo**. Tài liệu dự án đặt trong bối cảnh đồ án tại Trường Đại học Công Thương TP.HCM (HUIT); thông tin chính thức về học phần, giảng viên và thành viên cần được bổ sung.

InternGo số hóa quá trình kết nối sinh viên với doanh nghiệp. Từ tìm tin, chuẩn bị CV, nộp đơn, xem tiến độ, xác nhận lịch đến trao đổi và phản ánh tin vi phạm, các bước được liên kết bằng dữ liệu, trạng thái và quyền truy cập.

### 1.2. Bài toán

| Vấn đề | Hệ quả | Giải pháp trong dự án |
|---|---|---|
| Tin thực tập phân tán | Khó tìm và lọc | Danh sách, tìm kiếm và catalog |
| Không rõ tiến độ hồ sơ | Khó theo dõi | Trạng thái và lịch sử đơn |
| CV thay đổi sau khi gửi | Không rõ bản đã nộp | Snapshot hồ sơ/PDF riêng |
| Lịch trao đổi rời rạc | Bỏ sót, trùng lịch | Xác nhận, kiểm tra overlap |
| Chat thiếu ngữ cảnh | Khó gắn với cơ hội | Hội thoại theo Candidate–Job |
| Tin sai phạm | Thiếu quy trình xử lý | Report, moderation, audit |
| Dữ liệu riêng tư | Nguy cơ xem nhầm CV | Private file và server authorization |

Đây là phân tích nhu cầu; không có khảo sát định lượng để tự bổ sung tỷ lệ phần trăm.

### 1.3. Mục tiêu và phạm vi

- App Android cho Candidate, Recruiter, Admin trong cùng sản phẩm.
- Quản lý hồ sơ, công ty, tin, đơn, lịch, đánh giá, chat và báo cáo.
- Firebase chứng minh danh tính; backend/database quyết định quyền nghiệp vụ.
- Snapshot bất biến, transaction/history, idempotency, private file và outbox.
- Có test tự động và quy trình đóng gói backend/mobile.

| Trong phạm vi | Không nên tuyên bố đã có |
|---|---|
| Android-first Flutter | Đã phát hành iOS/web |
| Admin trong app | Web Admin độc lập |
| Gợi ý theo luật | AI/ML hoặc match score |
| Sinh PDF hồ sơ | AI/OCR trích xuất PDF CV |
| CRUD Job Alert | Gửi tự động mọi cảnh báo đã nghiệm thu |
| Tests và build | Benchmark tải lớn, pentest, SLA |

### 1.4. Bối cảnh hệ thống — Hình 1.1

```mermaid
flowchart LR
    C["Ứng viên"] -->|"Tìm việc, nộp hồ sơ"| S["InternGo"]
    R["Nhà tuyển dụng"] -->|"Đăng tin, xét đơn"| S
    A["Quản trị viên"] -->|"Kiểm duyệt và hỗ trợ"| S
    S -->|"Cơ hội, trạng thái, lịch"| C
    S -->|"Ứng viên và lịch sử"| R
    S -->|"Báo cáo và audit"| A
```

Sơ đồ thể hiện ranh giới sản phẩm với ba tác nhân nghiệp vụ. Firebase/Storage/email là các hệ thống hỗ trợ kỹ thuật ở phần triển khai.

### 1.5. Quy trình tổng thể — Hình 1.2

```mermaid
flowchart LR
    A["Đăng ký / Đăng nhập"] --> B["Hoàn thiện hồ sơ"]
    B --> C["Tìm tin"] --> D["Ứng tuyển"]
    D --> E["Recruiter xem và xử lý"]
    E --> F["Phỏng vấn / Đánh giá"]
    F --> G["Tuyển hoặc từ chối"]
    C -.-> H["Chat / Thông báo"]
    E -.-> H
    F -.-> H
```

## 2. Tác nhân và yêu cầu

### 2.1. Tác nhân

| Tác nhân | Mục tiêu | Ranh giới |
|---|---|---|
| Guest | Xem cơ hội | Chỉ dữ liệu công khai |
| Candidate | Tìm và ứng tuyển | Hồ sơ/đơn/lịch của mình |
| Recruiter | Tuyển dụng | Công ty hiện quản lý |
| Admin | Quản trị, kiểm duyệt | Theo quyền/mục đích, không sửa mọi nghiệp vụ |
| Worker | Công việc nền | Quy tắc hệ thống, batch và lock |

### 2.2. Sơ đồ tác nhân–chức năng — Hình 2.1

```mermaid
flowchart TB
    Guest["Khách"] --> Browse["Xem và tìm tin công khai"]
    C["Candidate"] --> Profile["Hồ sơ / CV"]
    C --> Browse
    C --> Apply["Apply / Rút đơn"]
    C --> ScheduleC["Xác nhận / Đề xuất lịch"]
    C --> Report["Báo cáo"]
    C --> Chat["Chat / Thông báo"]
    R["Recruiter"] --> Company["Công ty / Xác minh"]
    R --> Jobs["Quản lý tin"]
    R --> Process["Xét đơn / Lịch / Đánh giá"]
    R --> Talent["Tìm và mời ứng viên"]
    R --> Chat
    A["Admin"] --> Moderate["Kiểm duyệt / Khóa"]
    A --> Transfer["Chuyển công ty"]
    A --> Audit["Capability / Audit"]
```

### 2.3. Danh mục chức năng

Mã FR dưới đây dùng để tổng hợp báo cáo, không phải task/AC nghiệm thu trong Knowns.

| ID | Nhóm | Nội dung |
|---|---|---|
| FR-01 | Auth | Email/password và Google qua Firebase khi cấu hình đầy đủ |
| FR-02 | Registration | User nghiệp vụ liên kết UID; chọn Candidate/Recruiter |
| FR-03 | OTP | Reset password, verify email, sensitive password change |
| FR-04 | Profile | Liên hệ, học vấn, kinh nghiệm, kỹ năng, nguyện vọng, links |
| FR-05 | Files | CV, avatar, company images, snapshot, evidence |
| FR-06 | Discovery | Search/filter/sort/pagination/public detail |
| FR-07 | Personalization | Saved jobs và rule-based recommendations |
| FR-08 | Company | Quản lý và yêu cầu xác minh |
| FR-09 | Job | Draft/edit/publish/pause/resume/close/expire |
| FR-10 | Apply | Nguồn hồ sơ, consent theo policy, screening answers, snapshot |
| FR-11 | Process | Explicit open, withdraw, hire/reject và history |
| FR-12 | Interview | Schedule/confirm/reschedule/cancel/attendance |
| FR-13 | Evaluation | 5 tiêu chí, 1–5, trung bình, bất biến |
| FR-14 | Chat | Text, history, reply, recall, delete-for-me, read receipt |
| FR-15 | Notifications | Inbox/read/preferences/device tokens/push |
| FR-16 | Reports | Nội dung và evidence private |
| FR-17 | Admin | Moderation, lock/unlock, transfer, capabilities, audit |
| FR-18 | ATS | Analytics, open-to-work sourcing, invitation |
| FR-19 | JobAlert | Quản lý bộ lọc cảnh báo |
| FR-20 | Diagnostics | Health/readiness/error codes/màn chẩn đoán |

### 2.4. Yêu cầu phi chức năng

| Nhóm | Cơ chế/định hướng | Giới hạn bằng chứng |
|---|---|---|
| Bảo mật | Token, role, status, ownership, capability | Không thay thế pentest |
| Riêng tư | File private, kiểm tra quyền mỗi lần đọc | Không tuyên bố chứng nhận pháp lý |
| Nhất quán | Transaction, history, conditional update | Không có distributed transaction với Storage |
| Chống trùng | Idempotency, unique constraints | Cần guard đúng cho từng luồng |
| Phục hồi | REST refetch, outbox retry | Socket/push không có cam kết delivery tuyệt đối |
| Quan sát | Request ID, Pino, health | Readiness chưa kiểm tra mọi cột schema |
| Hiệu năng | Pagination, bounded uploads/batches | Chưa có số request/giây được đo |
| UX | Loading/empty/error, Việt hóa, theme | Chưa nghiệm thu toàn bộ thiết bị |

## 3. Công nghệ và tổ chức mã nguồn

### 3.1. Công nghệ

| Công nghệ | Vai trò |
|---|---|
| Flutter/Dart | Android UI |
| Riverpod | State và dependency providers |
| GoRouter | Navigation, route policy |
| Dio | HTTP/multipart/file bytes |
| Firebase Auth | Identity và token |
| Express 5/TypeScript/Node.js | REST và business guards |
| Zod | Validation request/config |
| Prisma 7 + pg adapter | PostgreSQL ORM/transaction |
| Socket.IO | Realtime sau commit |
| Supabase Storage / Firebase Storage adapter | Private object store theo cấu hình |
| Brevo HTTP API | Email OTP |
| FCM | Push thiết bị |
| PDFKit + Be Vietnam Pro | PDF snapshot tiếng Việt |
| Android PdfRenderer / MethodChannel | Render PDF private |
| Vitest/Supertest/Flutter Test | Kiểm thử |
| PGlite | Migration verification tạm |
| Docker/Gradle/GitHub Actions | Package và CI |

| Nguồn phiên bản | Mốc |
|---|---|
| Backend engines | Node >=24 |
| CI/Docker | Node 24.20.0 |
| CI mobile | Flutter 3.47.7 stable, Java 17 |
| Pubspec | Dart ^3.13.2 |
| Máy kiểm tra | Flutter 3.47.2, Dart 3.13.2, Node 24.19.0 |

Phân biệt phiên bản khai báo với phiên bản đã dùng thực tế.

### 3.2. Cấu trúc repo

```text
HUIT_InterGo/
├── mobile/
│   ├── lib/app/           # Router/theme/navigation
│   ├── lib/core/          # Config/network/shared widgets
│   ├── lib/features/      # Auth/profile/jobs/applications...
│   ├── assets/branding/   # Logo chung
│   ├── android/           # Flavor/signing/native PDF
│   └── test/
├── backend/
│   ├── src/               # Routers/adapters/worker
│   ├── prisma/            # Schema/migrations/bootstrap
│   ├── scripts/           # Verification
│   ├── assets/            # Font và public CA
│   └── tests/
├── config/                # Mẫu config mobile
├── scripts/               # Run/build/stop/cloud checks
├── deployment/            # Northflank/Render legacy
├── database/
├── docs/
├── .knowns/
└── .github/workflows/
```

### 3.3. Kiến trúc logic — Hình 3.1

```mermaid
flowchart TB
    subgraph Mobile["Flutter"]
        UI["Screens / Widgets"] --> State["Riverpod"]
        State --> Repo["Repositories / Models"]
        Repo --> Client["Dio / Firebase / Socket client"]
    end
    subgraph Backend["Express / TypeScript"]
        Middleware["Identity / Account / Role"] --> Routes["Feature routers và guards"]
        Routes --> Prisma["Prisma / Transactions"]
        Routes --> Adapter["Storage / Mail / Push adapters"]
    end
    Client --> Middleware
    Prisma --> DB[(PostgreSQL)]
```

Tài liệu kiến trúc định hướng router mỏng và tách use case/repository; mã hiện tại vẫn đặt nhiều query/transition trong router. Báo cáo nên mô tả tổ chức module nghiệp vụ và adapter, không khẳng định đã áp dụng hoàn chỉnh Clean Architecture.

## 4. Triển khai và vận hành

### 4.1. Deployment diagram — Hình 4.1

```mermaid
flowchart TB
    subgraph Device["Android / AVD"]
        App["InternGo APK"]
    end
    subgraph NF["Northflank"]
        API["Express REST"]
        IO["Socket.IO"]
        Worker["Scheduler / Outbox"]
    end
    subgraph SB["Supabase"]
        DB[(PostgreSQL)]
        Storage["Private Storage"]
    end
    subgraph FB["Firebase"]
        Auth["Authentication"]
        FCM["Cloud Messaging"]
    end
    Mail["Brevo Email"]
    App -->|"HTTPS"| API
    App <-->|"Socket.IO qua TLS"| IO
    App --> Auth
    API --> Auth
    API --> DB
    IO --> DB
    Worker --> DB
    API --> Storage
    API --> Mail
    Worker --> FCM
    FCM --> App
```

API base được ghi và gọi trong phiên: `https://p01--interngo-api--mljgq86n9fcx.code.run/api`. REST nghiệp vụ chủ yếu dưới `/api/v1`. Socket dùng cùng origin, không dùng nguyên `/api/v1` làm origin.

### 4.2. Ranh giới tin cậy

| Thành phần | Trách nhiệm |
|---|---|
| Client | Input không tin cậy; ẩn nút không phải authorization |
| Firebase | Chứng minh danh tính |
| Backend | Thực thi business rules và quyền tài nguyên |
| PostgreSQL | Nguồn dữ liệu nghiệp vụ, trạng thái, lịch sử |
| Storage | Bytes private; object path không cấp quyền |
| Push/socket payload | Tín hiệu, không thay quyền đọc dữ liệu |

Theo runbook, Northflank là host chính, một instance, scheduler trong API và auto-deploy từ main. Phiên này chưa đọc được dashboard để xác nhận gói tài nguyên/commit/cấu hình thực tế. Manifest Render còn là legacy/rollback; một số tài liệu cutover cũ chưa đồng bộ.

Advisory lock điều phối scheduler không tự chứng minh hỗ trợ nhiều replica API. Scale-out còn cần shared Socket.IO fanout/session/revocation và kiểm tra topology.

### 4.3. Health và môi trường

| Endpoint | Chứng minh | Không chứng minh |
|---|---|---|
| `/api/health` | Process HTTP phản hồi | DB/schema/nghiệp vụ |
| `/api/v1/health/ready` | DB probe/runner theo config | Mọi bảng/cột tương thích |
| `/api/v1/public/catalogs` | Danh mục đọc được | Jobs query chạy đúng |
| `/api/v1/jobs` | Danh sách public | Auth/upload/apply/chat/push |

Probe DB hiện gọi `SELECT 1`. Readiness 200 vẫn có thể đi cùng Jobs 500.

| Môi trường | Mục đích | Lưu ý |
|---|---|---|
| Local | Phát triển/test/dữ liệu thử | Không đại diện cloud |
| Development flavor | Xem app thử | Package hậu tố `.dev` |
| Production flavor | Client ký phát hành | Cần config/native Firebase/keystore |
| Shared cloud | Nhiều thiết bị dùng chung API | Phải đúng secrets/schema/commit |

`NODE_ENV` điều khiển runtime; `APP_STAGE` phân biệt môi trường nghiệp vụ. Đổi environment không tự phê duyệt consent/policy OPEN.

## 5. Xác thực, OTP và quyền

### 5.1. Đăng ký/đăng nhập

Người dùng tạo hoặc đăng nhập Firebase identity; app lấy token và gọi backend. Registration tạo User PostgreSQL gắn UID/email đã xác minh, role chỉ Candidate/Recruiter; Candidate có profile. Admin đầu tiên qua bootstrap có kiểm soát. Role không đổi qua sửa profile.

### 5.2. Sequence xác thực — Hình 5.1

```mermaid
sequenceDiagram
    actor U as Người dùng
    participant A as Flutter
    participant F as Firebase Auth
    participant B as Backend
    participant D as PostgreSQL
    U->>A: Đăng nhập
    A->>F: Email/password hoặc Google
    F-->>A: ID token
    A->>B: Bearer token
    B->>F: Xác minh identity
    B->>D: Tìm User theo UID
    D-->>B: Role/status/capability
    B->>B: Kiểm tra ownership/tài nguyên
    B-->>A: Dữ liệu hoặc 401/403
```

### 5.3. OTP

| Quy tắc | Baseline/mã |
|---|---|
| Mã | 6 chữ số |
| Hạn dùng | 5 phút |
| Nhập sai | Tối đa 5 lần/challenge |
| Gửi lại | Tối thiểu 60 giây |
| Email | Baseline 3 yêu cầu/giờ/email |
| IP | Giới hạn cấu hình riêng |
| Lưu OTP | Hash/HMAC, không lưu mã thô để đối chiếu |
| Email | Brevo; development có adapter được đánh dấu riêng |
| Hoàn tất reset/change | Cập nhật Firebase password và revoke refresh sessions |

Mã mở rộng có purpose EMAIL_VERIFY và SENSITIVE_ACTION. Không tự kết luận mọi endpoint đã bắt buộc email verified khi chưa có guard đó.

### 5.4. Activity reset password — Hình 5.2

```mermaid
flowchart TD
    A["Yêu cầu reset"] --> B["Kiểm tra rate limit"]
    B --> C["Sinh OTP, lưu hash/hạn dùng"] --> D["Gửi email"]
    D --> E["Nhập OTP + mật khẩu mới"]
    E --> F{"Hợp lệ?"}
    F -->|Không| G["Từ chối / giới hạn"]
    F -->|Có| H["Cập nhật Firebase password"]
    H --> I["Revoke sessions"] --> J["Đăng nhập lại"]
```

### 5.5. Ma trận quyền

| Tài nguyên | Candidate | Recruiter | Admin |
|---|---|---|---|
| Profile/CV hiện tại | Của mình | Không có quyền đọc chung | Hỗ trợ có quyền/mục đích |
| Public Job | Tin đủ điều kiện | Theo quản lý công ty | Moderation theo quyền |
| Application/snapshot | Của mình | Công ty đang quản lý | Read-only hỗ trợ và audit |
| Interview | Tác vụ Candidate liên quan | Schedule/process công ty | Đọc có mục đích |
| Evaluation | Không | Tạo/đọc hợp lệ | Đọc theo quyền |
| Internal note | Không | Recruiter hiện quản lý | Không có quyền chung |
| Chat | Hội thoại liên quan | Owner hiện tại | Case/reason/capability/audit |
| Report | Của mình | Quyết định công bố | Xử lý theo quyền |
| Tạo Admin | Không | Không | CAN_CREATE_ADMIN |

Firebase chứng minh “là ai”; backend/PostgreSQL quyết định “được làm gì”. Tài khoản LOCKED/DISABLED bị chặn API bảo vệ; unlock cần đăng nhập mới theo baseline.

## 6. Hồ sơ, CV và file

### 6.1. Hồ sơ

Thông tin gồm liên hệ, học vấn, kinh nghiệm, kỹ năng, giới thiệu, nguyện vọng ngành/trình độ/địa điểm/type, personal links, avatar, primary CV và isOpenToWork. Baseline đầy đủ yêu cầu liên hệ, ít nhất một học vấn, một kỹ năng. Công thức phần trăm còn OPEN.

| File | Quy tắc |
|---|---|
| CV | PDF, baseline tối đa 5 MB, private |
| Snapshot | File riêng gắn Application |
| Avatar/company images | Có loại nội dung và giới hạn |
| Evidence | Private và cấu hình theo policy |

Backend kiểm tra content signature/MIME/giới hạn, không chỉ phần mở rộng. Multipart parsing bị chặn theo giới hạn để tránh nhận vô hạn vào memory.

### 6.2. Đọc file — Hình 6.1

```mermaid
sequenceDiagram
    actor U as Người dùng
    participant A as App
    participant B as Backend
    participant D as PostgreSQL
    participant S as Private Storage
    U->>A: Mở file
    A->>B: GET file + token
    B->>D: Kiểm tra quyền hiện tại
    alt Được phép
        B->>S: Đọc object
        S-->>B: Bytes
        B-->>A: Stream
    else Không được phép
        B-->>A: Từ chối
    end
```

### 6.3. Giới hạn CV parser

Endpoint cv-parse dùng regex gợi ý email/phone và so khớp skill từ text/profile cùng một số trường ghép trong mã. Chưa đọc nội dung PDF bằng AI/OCR/parser PDF. Không viết “AI tự phân tích CV” như tính năng đã hoàn thành.

## 7. Công ty và tin tuyển dụng

Một Recruiter có thể quản lý nhiều Company; mỗi Company có một quản lý hiện tại, lưu lịch sử qua RecruiterCompany. Publish-ready company cần tên/ngành/mô tả/địa chỉ/email/phone; website/tax code/images tùy dữ liệu.

Schema mở rộng có verificationStatus UNVERIFIED/PENDING/VERIFIED/REJECTED. Có API yêu cầu/duyệt xác minh không đồng nghĩa xác thực pháp lý ngoài hệ thống. Public-job policy hiện không tự yêu cầu company VERIFIED; không bổ sung ràng buộc này vào báo cáo như code đang có.

### 7.1. Đăng tin — Hình 7.1

```mermaid
flowchart TD
    A["Recruiter đăng nhập"] --> B["Chọn công ty quản lý"]
    B --> C["Tạo DRAFT"] --> D["Nhập nội dung, skills, type/mode, địa điểm, deadline"]
    D --> E{"Publish-ready?"}
    E -->|Không| F["Bổ sung dữ liệu"] --> D
    E -->|Có| G["ACTIVE"] --> H["Public nếu thỏa policy"]
```

### 7.2. State machine Job — Hình 7.2

```mermaid
stateDiagram-v2
    [*] --> DRAFT
    DRAFT --> ACTIVE: Publish hợp lệ
    ACTIVE --> PAUSED: Pause
    PAUSED --> ACTIVE: Resume trước hạn và còn hợp lệ
    ACTIVE --> CLOSED: Close
    PAUSED --> CLOSED: Close
    ACTIVE --> EXPIRED: Đến deadline
    PAUSED --> EXPIRED: Đến deadline
    CLOSED --> [*]
    EXPIRED --> [*]
```

| State | Ý nghĩa | Nhận đơn mới |
|---|---|---|
| DRAFT | Nháp | Không |
| ACTIVE | Đang tuyển | Có nếu đủ policy |
| PAUSED | Tạm dừng | Không |
| CLOSED | Đóng terminal | Không |
| EXPIRED | Hết hạn terminal | Không |

Moderation NORMAL↔HIDDEN độc lập lifecycle. Restore không mở lại CLOSED/EXPIRED. Edit policy còn OPEN; development mặc định DRAFT, production cần cấu hình, không tự cho sửa mọi trạng thái.

### 7.3. Điều kiện public

`publicJobWhere` yêu cầu ACTIVE, NORMAL, deadline tương lai, các trường nội dung bắt buộc không rỗng, catalog key hợp lệ, có skill, company đủ dữ liệu và current Recruiter ACTIVE. Chỉ nhìn status ở UI không đủ.

### 7.4. Screening

Mã hiện tại có screeningQuestions trên Job và screeningAnswers trên Application. Question có id, question, required; request schema giới hạn tối đa 5 câu. Apply kiểm tra câu bắt buộc đã có câu trả lời. Chưa có AI/chấm điểm tự động cho answers.

## 8. Tìm kiếm, lưu và gợi ý

### 8.1. Luồng tìm kiếm — Hình 8.1

```mermaid
flowchart LR
    A["Từ khóa / bộ lọc"] --> B["Public eligibility"]
    B --> C["Ngành/location/type/mode/lương/skills"]
    C --> D["Sort / pagination"] --> E["Kết quả"]
    E --> F["Detail / Save / Chat / Apply"]
```

Guest xem public; saved/recommendation/apply cần account thích hợp. SavedJob độc lập Application, unique Candidate+Job.

### 8.2. Gợi ý theo luật — Hình 8.2

```mermaid
flowchart TD
    A["Profile"] --> B{"Có skills?"}
    B -->|Không| C["Code hiện tại: kết quả gợi ý rỗng"]
    B -->|Có| D["Public Jobs có ít nhất 1 skill khớp"]
    D --> E["AND các preference được cung cấp"]
    E --> F["Loại Job đã Apply"]
    F --> G["Mới nhất trước + lý do khớp"]
```

Preference gồm ngành/trình độ/location/job type. Location theo EXACT hoặc CONTAINS_INSENSITIVE cấu hình. Không có phần trăm phù hợp/match score/ML. Không khẳng định fallback gợi ý chung khi thiếu skills, vì API hiện trả rỗng ở nhánh đó.

### 8.3. Job Alert

Schema/API lưu filter keyword/industry/location/type/mode/salaryMin. Chưa có bằng chứng đầy đủ về worker gửi mọi cảnh báo tin mới; gọi là quản lý bộ lọc hoặc ghi rõ cần kiểm chứng dispatcher.

## 9. Apply, snapshot và đơn ứng tuyển

### 9.1. Use case UC-APPLY

| Thuộc tính | Nội dung |
|---|---|
| Actor | Candidate ACTIVE |
| Tiền điều kiện | Account nghiệp vụ, Job hợp lệ, chưa có đơn |
| Input | Job ID, documentSource, consent, screening answers, Idempotency-Key |
| Luồng | Validation → chuẩn bị PDF → transaction → SUBMITTED |
| Hậu điều kiện | Application + snapshot + history/effects |
| Ngoại lệ | Tin hết điều kiện, trùng, thiếu CV/consent/answer, Storage lỗi, conflict |

### 9.2. Sequence — Hình 9.1

```mermaid
sequenceDiagram
    actor C as Candidate
    participant A as Flutter
    participant B as Backend
    participant S as Storage
    participant D as PostgreSQL
    C->>A: Chọn nguồn hồ sơ
    A->>B: Apply + Idempotency-Key
    B->>B: Kiểm tra account/job/trùng/consent/answers
    alt PRIMARY_CV
        B->>S: Copy CV sang snapshot riêng
    else ELECTRONIC_PROFILE
        B->>B: Sinh PDF
        B->>S: Lưu PDF
    end
    B->>D: Transaction, khóa và kiểm tra lại trạng thái
    B->>D: Application, Snapshot, History,<br/>Notification, Outbox, Idempotency
    D-->>B: Commit
    B-->>A: 201
    Note over B,S: DB thất bại: cố gắng cleanup object đã tạo
```

Không có một transaction phân tán tuyệt đối giữa PostgreSQL và Storage; đây là giai đoạn chuẩn bị object và xử lý bù nếu DB fail.

| Dữ liệu | Sau khi sửa hồ sơ/CV |
|---|---|
| Profile hiện tại | Có thể đổi |
| Primary CV | Có thể thay/xóa theo quyền |
| Snapshot JSON đơn cũ | Giữ thời điểm Apply |
| Snapshot PDF | Object riêng, không alias CV hiện tại |
| Hash | Ghi nhận nội dung snapshot |

### 9.3. State machine — Hình 9.2

```mermaid
stateDiagram-v2
    [*] --> SUBMITTED
    SUBMITTED --> REVIEWING: Recruiter explicit open
    SUBMITTED --> WITHDRAWN: Rút hợp lệ
    REVIEWING --> WITHDRAWN: Rút hợp lệ
    REVIEWING --> INTERVIEW: Tạo lịch
    INTERVIEW --> REVIEWING: Hoàn tất phỏng vấn
    REVIEWING --> HIRED: Đủ guard
    REVIEWING --> REJECTED: Đủ guard và lý do
    HIRED --> [*]
    REJECTED --> [*]
    WITHDRAWN --> [*]
```

Sơ đồ biểu diễn luồng chính; nhánh cancellation/expiry/NOT_HELD phải đọc cùng phần khác biệt docs–code.

### 9.4. Quy tắc quan trọng

- Một Candidate–Job chỉ có một Application; rút không cho nộp lại.
- REVIEWING do explicit open, không phải list/prefetch.
- Withdraw từ SUBMITTED/REVIEWING; reason bắt buộc; OTHER cần giải thích.
- Recruiter chỉ xử lý dữ liệu công ty hiện quản lý.
- HIRED/REJECTED từ REVIEWING; mọi COMPLETED interview phải có Evaluation trước quyết định cuối.
- History/effects được thực hiện theo transaction của luồng.
- Terminal không có undo mặc định.
- Consent text/version/legal basis còn policy OPEN; config không phải phê duyệt pháp lý.

## 10. Phỏng vấn và đánh giá

### 10.1. Đặt lịch — Hình 10.1

```mermaid
flowchart TD
    A["Recruiter chọn đơn REVIEWING"] --> B["Chọn thời gian"]
    B --> C{"Tương lai, không có active khác,<br/>không overlap participants?"}
    C -->|Không| D["Báo conflict / chọn lại"]
    C -->|Có| E["PENDING_CONFIRMATION"]
    E --> F["Application INTERVIEW + thông báo"]
    F --> G{"Candidate xác nhận trước start?"}
    G -->|Có| H["CONFIRMED"]
    G -->|Không| I["System CANCELLED khi đến hạn"]
```

### 10.2. State machine Interview — Hình 10.2

```mermaid
stateDiagram-v2
    [*] --> PENDING_CONFIRMATION
    PENDING_CONFIRMATION --> CONFIRMED: Xác nhận trước start
    PENDING_CONFIRMATION --> CANCELLED: Hủy hoặc quá hạn
    CONFIRMED --> RESCHEDULE_REQUESTED: Candidate đề xuất
    RESCHEDULE_REQUESTED --> PENDING_CONFIRMATION: Chấp nhận slot mới
    RESCHEDULE_REQUESTED --> CANCELLED: Hủy hoặc timeout
    CONFIRMED --> PENDING_CONFIRMATION: Recruiter đổi lịch
    CONFIRMED --> COMPLETED: Ghi nhận đã diễn ra
    CONFIRMED --> NOT_HELD: Không diễn ra, có reason
    CONFIRMED --> CANCELLED: Hủy hợp lệ
    COMPLETED --> [*]
    NOT_HELD --> [*]
    CANCELLED --> [*]
```

### 10.3. Các guard

| Nội dung | Quy tắc |
|---|---|
| Active Interview | Tối đa một cho một Application |
| Overlap | Kiểm tra Candidate và Recruiter hiện quản lý |
| Khoảng | `[start,end)`: 9–10 và 10–11 không trùng |
| Concurrency | Advisory transaction locks và re-read |
| Candidate đề xuất | Tối đa 2 lần theo Application+round |
| Slot cũ | Giữ trong khi yêu cầu chưa giải quyết |
| Slot mới | Tương lai, không conflict |
| Chấp nhận/đổi chủ động | Candidate xác nhận lại |
| Decline đề xuất | Policy còn OPEN |
| CONFIRMED quá end | Không tự COMPLETED |
| NOT_HELD | Có reason, không evaluation |

### 10.4. Evaluation

| Tiêu chí | Giá trị |
|---|---|
| Kiến thức/kỹ năng chuyên môn | Số nguyên 1–5 |
| Giao tiếp | Số nguyên 1–5 |
| Giải quyết vấn đề | Số nguyên 1–5 |
| Thái độ/tác phong | Số nguyên 1–5 |
| Phù hợp vị trí | Số nguyên 1–5 |

Trung bình = tổng năm điểm / 5, không có N/A trong baseline. Ví dụ minh họa 4+3+4+5+4 → 4,0, không phải dữ liệu người thật. Chỉ sau COMPLETED; bất biến sau nộp; Candidate không đọc. Admin đọc theo mục đích/quyền. Internal notes là dữ liệu riêng của bên tuyển dụng.

## 11. Chat, notification và worker

### 11.1. Hội thoại

Conversation unique Candidate+Job, có thể trước Apply rồi liên kết Application. Luồng chuẩn không tạo hội thoại rỗng chỉ vì mở màn. ATS invite có thể tạo hội thoại kèm message cùng transaction.

### 11.2. Sequence chat — Hình 11.1

```mermaid
sequenceDiagram
    actor S as Người gửi
    participant A as Flutter
    participant B as REST API
    participant D as PostgreSQL
    participant IO as Socket.IO
    actor R as Người nhận
    participant W as Outbox
    participant F as FCM
    S->>A: Gửi text
    A->>B: POST message + Idempotency-Key
    B->>B: Quyền và read-only guard
    B->>D: Lưu message và event
    D-->>B: Commit
    B-->>A: Message
    B->>IO: Emit sau commit
    IO-->>R: Event nếu online
    W->>D: Claim event có lease
    W->>F: Push nếu đủ điều kiện
    F-->>R: Thông báo
```

| Thành phần | Vai trò |
|---|---|
| REST | Create/history/read markers |
| Socket | chat:message, chat:message_updated, chat:read |
| chat:authorize | Kiểm tra hội thoại, không tự chọn room |
| Server room | user:<userId> do server quản lý |
| Reconnect | Refresh token khi cần và refetch REST |
| Dedup | Message ID và request idempotency |

Không hứa socket delivery tuyệt đối. Message đã commit còn ở DB; tải lại bằng REST. Hiện là text chat, không khẳng định voice/video/file chat.

### 11.3. Read-only và notification

Chat bị hạn chế ghi khi Application terminal, Job paused/closed/expired/hidden/hết hạn hoặc không có Recruiter active theo policy. Người còn quyền có thể đọc lịch sử; LOCKED/DISABLED bị chặn API bảo vệ. Admin đọc chat cần case ID, reason, CAN_READ_CASE_CHAT, audit.

| Kênh | Đặc điểm |
|---|---|
| In-app | Notification lưu DB |
| Socket | Event cho kết nối hiện tại |
| Push/FCM | Phụ thuộc token, preference, provider |
| Outbox | Công việc bền vững, retry sau commit |

Tắt push không xóa in-app. Deep link không cấp quyền. Push không chứa CV/evidence/token đầy đủ.

### 11.4. Background — Hình 11.2

```mermaid
flowchart TD
    A["Chu kỳ runner"] --> B{"Lấy được advisory lock?"}
    B -->|Không| C["Bỏ lượt"]
    B -->|Có| D["Batch đến hạn"]
    D --> E["Jobs → EXPIRED"]
    D --> F["Lịch chờ quá hạn → CANCELLED"]
    E --> G["History/effects transaction"]
    F --> G
    H["Outbox đến hạn"] --> I["Claim lease / attempts"]
    I --> J{"Gửi thành công?"}
    J -->|Có| K["Delivered"]
    J -->|Lỗi tạm| L["Backoff / retry"]
```

Offset nhắc lịch là OPEN; không tự đưa ra 24h/30 phút như chức năng được duyệt.

## 12. Report, moderation và Admin

### 12.1. Luồng report — Hình 12.1

```mermaid
flowchart TD
    A["Candidate báo cáo"] --> B["Reason, description, evidence nếu có"]
    B --> C{"Có report mở cùng Candidate+Job?"}
    C -->|Có| D["Từ chối trùng"]
    C -->|Không| E["SUBMITTED"] --> F["Admin REVIEWING"]
    F --> G{"Kết luận"}
    G -->|Vi phạm| H["RESOLVED + action"]
    G -->|Không đủ căn cứ| I["DISMISSED"]
    H --> J["History, audit, notification"]
    I --> J
```

| Nội dung | Quy tắc |
|---|---|
| Reasons | FAKE_JOB, MISLEADING_INFO, INAPPROPRIATE_CONTENT, OTHER |
| Description | Bắt buộc |
| Evidence | Tùy chọn, private và giới hạn cấu hình |
| Open report | Một SUBMITTED/REVIEWING theo Candidate+Job |
| Gửi report | Không tự ẩn Job |
| RESOLVED | Ít nhất một action |
| Actions | WARNING, HIDE_JOB, LOCK_RECRUITER |
| Recruiter thấy | Quyết định/lý do công bố, không reporter/evidence gốc mặc định |

### 12.2. Transfer — Hình 12.2

```mermaid
sequenceDiagram
    actor A as Admin
    participant B as Backend
    participant D as PostgreSQL
    A->>B: Company, Recruiter mới, reason
    B->>B: Kiểm tra quyền/target
    B->>D: Transaction kết thúc ownership cũ, tạo ownership mới
    B->>D: Audit và history
    D-->>B: Commit
    Note over B,D: Truy cập sau đó theo owner hiện tại
```

Transfer không xóa đơn/chat/lịch sử. Người cũ mất quyền; không tin membership client cũ. CAN_CREATE_ADMIN kiểm soát tạo/cấp/thu hồi quyền tạo Admin. CAN_READ_CASE_CHAT là case-chat capability. Không suy ra Admin được đọc mọi dữ liệu hoặc tự cấp mọi capability.

## 13. Dữ liệu và tính nhất quán

### 13.1. ERD rút gọn — Hình 13.1

```mermaid
erDiagram
    USER ||--o| CANDIDATE_PROFILE : has
    USER ||--o{ RECRUITER_COMPANY : manages
    COMPANY ||--o{ RECRUITER_COMPANY : ownership_history
    COMPANY ||--o{ JOB : publishes
    CANDIDATE_PROFILE ||--o{ CANDIDATE_SKILL : has
    SKILL ||--o{ CANDIDATE_SKILL : selected
    JOB ||--o{ JOB_SKILL : requires
    SKILL ||--o{ JOB_SKILL : referenced
    USER ||--o{ APPLICATION : submits
    JOB ||--o{ APPLICATION : receives
    APPLICATION ||--|| APPLICATION_SNAPSHOT : freezes
    APPLICATION_SNAPSHOT ||--|| STORED_FILE : document
    APPLICATION ||--o{ INTERVIEW : schedules
    INTERVIEW ||--o| INTERVIEW_EVALUATION : evaluates
    USER ||--o{ CONVERSATION : participates
    JOB ||--o{ CONVERSATION : relates
    CONVERSATION ||--o{ CHAT_MESSAGE : contains
    USER ||--o{ JOB_REPORT : submits
    JOB ||--o{ JOB_REPORT : receives
    USER ||--o{ NOTIFICATION : receives
```

### 13.2. Nhóm mô hình

| Nhóm | Models tiêu biểu |
|---|---|
| Danh tính | User, AdminPermission, OtpChallenge |
| Profile | CandidateProfile, Education, Experience, PersonalLink |
| Kỹ năng | Skill, CandidateSkill, JobSkill |
| Company/jobs | Company, RecruiterCompany, Job |
| Cá nhân hóa | SavedJob, JobAlert |
| Apply | Application, Snapshot, ConsentRecord, StatusHistory |
| Interview | Interview, History, Evaluation, InternalNote |
| Chat | Conversation, Message, Deletion, ReadState |
| Moderation | Report, Evidence, Action, Histories, Audit |
| Hạ tầng | StoredFile, Notification, Preference, DeviceToken, Outbox, Idempotency |

UID/email unique; Candidate+Job uniqueness theo từng quan hệ; snapshot riêng; ownership history; active/open guards; điểm/time checks; UUID và UTC timestamptz. Không tự purge khi retention OPEN. Phụ lục có model/field/constraints trích từ schema; các constraint SQL-only cần xem migrations.

### 13.3. Idempotency — Hình 13.2

```mermaid
flowchart LR
    A["Request + key"] --> B{"Record còn hiệu lực?"}
    B -->|Cùng payload| C["Replay response"]
    B -->|Khác payload| D["Reject reuse"]
    B -->|Chưa| E["Validation / quyền"]
    E --> F["Business transaction"]
    F --> G["History / notification / outbox"]
    G --> H["Lưu response idempotency / commit"]
```

Cửa sổ replay có hạn cấu hình; business uniqueness không mất hiệu lực khi cửa sổ này hết hạn.

## 14. Giao diện

### 14.1. Nhóm màn hình

| Nhóm | Nội dung |
|---|---|
| Auth | Login/register/reset/verify/change password/errors |
| Candidate | Discover/saved/detail/apply/profile/applications/interviews/reports |
| Recruiter | Dashboard/company/jobs/editor/applications/interviews/talent |
| Giao tiếp | Conversations/thread/notifications |
| Admin | Reports/case chat/audit/transfer/capabilities/company verification |
| Hệ thống | Loading/empty/error/config missing/diagnostics |

### 14.2. Navigation — Hình 14.1

```mermaid
flowchart TD
    A["Mở app"] --> B{"Config phù hợp?"}
    B -->|Không| C["Configuration required"]
    B -->|Có| D{"Phiên và role"}
    D -->|Guest| E["Khám phá public"]
    D -->|Candidate| F["Discover / Saved / Đơn / Chat / Profile"]
    D -->|Recruiter| G["Dashboard / Tin / Đơn / Chat / Công ty"]
    D -->|Admin| H["Quản trị theo capability"]
    E -->|Apply| I["Auth và return route an toàn"]
```

Giao diện dùng tông xanh, Be Vietnam Pro, theme light/dark và các trạng thái loading/empty/error. Logo mới thống nhất auth/loading/header/launcher; asset thay đổi chưa đồng nghĩa đã publish store. Ảnh cũ có ô vuông icon chưa chứng minh lỗi runtime mọi thiết bị; cần chụp lại bản mới để kết luận.

| Trạng thái | Diễn giải |
|---|---|
| Loading | Chờ API/phiên, không luôn là mất mạng |
| Empty | Truy vấn thành công không có dữ liệu |
| 500 | Server lỗi, cần request ID/log |
| 401/403 | Identity/account/quyền cần kiểm tra |
| Read-only | Được xem lịch sử, không mutation |
| Config missing | Thiếu/không đúng Dart/native config |

## 15. Khác biệt và policy còn mở

### 15.1. Phát hiện cần giữ trong báo cáo

| ID | Phát hiện | Mức kết luận |
|---|---|---|
| GAP-01 | Cloud Jobs 500 lặp lại | Đã thấy phản hồi; nguyên nhân chưa xác nhận |
| GAP-02 | Local từng thiếu jobs.view_count vì chỉ foundation migration | Đã bổ sung 4 migration; local 200, 3 jobs |
| GAP-03 | Readiness SELECT 1 | Không kiểm tra mọi schema column |
| GAP-04 | Docs NOT_HELD giữ Application INTERVIEW, attendance code gọi revert cho COMPLETED hoặc NOT_HELD | Có thể REVIEWING khi không còn active; cần reconcile |
| GAP-05 | Hủy/expiry cũng có nhánh revert khi hết active | Sơ đồ baseline chưa mô tả đủ code |
| GAP-06 | Mobile verification gửi decision, backend strict parse status | Contract mismatch từ đọc mã, chưa sửa/nghiệm thu |
| GAP-07 | Mobile JobAlert gửi name, backend strict schema không có name | Có nguy cơ 400; cần integration test |
| GAP-08 | Talent toggle openToWorkOnly, backend luôn isOpenToWork=true | Toggle chưa chứng minh xem được mọi Candidate |
| GAP-09 | CV parse regex | Không phải AI/PDF parser hoàn chỉnh |
| GAP-10 | Alert CRUD, chưa bằng chứng dispatcher đầy đủ | Không tuyên bố gửi tự động hoàn thiện |
| GAP-11 | Runbook cũ còn Render/cutover | Cần đồng bộ thêm tài liệu |
| GAP-12 | Router chứa nhiều business/query logic | Không phóng đại kiến trúc tách tầng |

Các GAP đọc mã chưa mặc nhiên đã được tái hiện E2E. Bản tổng hợp này không sửa các GAP đó.

### 15.2. OPEN policy

| Chủ đề | Chưa chốt |
|---|---|
| Retention/deletion | Giữ/xóa snapshot, audit, evidence, tài khoản |
| Evidence | Count/size/formats được duyệt |
| Interview | Reason chủ động, decline đề xuất, mode/link, reminders |
| Profile | Phần trăm hoàn thiện |
| Catalogs | Type/mode/salary/industry/education/location normalization |
| Admin | Delegation ngoài baseline |
| Hidden Job | Recruiter tiếp tục xử lý đơn cũ hay không |
| Consent | Nội dung/version/legal basis |
| Registration | Terms/Privacy acceptance |
| Job edit | State được sửa và tác động ứng viên cũ |
| Apply note | Lưu/hiển thị cover message |

Development defaults/config không tự đóng chính sách pháp lý/nghiệp vụ.

## 16. Kiểm thử và bằng chứng

### 16.1. Các tầng

| Tầng | Phạm vi | Giới hạn |
|---|---|---|
| Backend unit/API | Guards/router/OTP/policy | Nhiều mock/fake |
| Migration verifier | PGlite áp SQL tạm | Không migrate cloud hoặc thay mọi test PostgreSQL |
| Local DB route | Query thật local | Không chứng minh cloud |
| Flutter tests | Model/repository/widget | Không thay provider/device E2E |
| Runtime startup | Compiled native Node | Cần build artifact mới |
| Cloud smoke | Health/ready/catalogs/jobs/optional me | Không kiểm tra toàn bộ mutation |
| E2E cần thêm | Candidate→Recruiter→Admin | Chưa đủ bằng chứng provider thật |

### 16.2. Kịch bản đề xuất

TC bên dưới là checklist, không phải tuyên bố đã chạy toàn bộ.

| ID | Thao tác | Kỳ vọng |
|---|---|---|
| TC-01 | Invalid token | 401, không lộ dữ liệu |
| TC-02 | Sai owner/role đọc file | Bị chặn |
| TC-03 | Giả PDF/quá giới hạn | Từ chối |
| TC-04 | Publish thiếu required data | Lỗi field/guard |
| TC-05 | Apply đồng thời/trùng | Không hai đơn |
| TC-06 | Đổi profile sau Apply | Snapshot giữ nguyên |
| TC-07 | List/prefetch đơn | Không tự REVIEWING |
| TC-08 | Rút rồi nộp lại | Từ chối |
| TC-09 | Overlap/touching interval | Conflict/cho phép đúng quy tắc |
| TC-10 | Xác nhận quá start | Từ chối |
| TC-11 | CONFIRMED quá end | Không auto complete |
| TC-12 | Evaluation sai state/scores | Từ chối |
| TC-13 | Finalize thiếu evaluation | EVALUATION_REQUIRED |
| TC-14 | Chat terminal/hidden | Read-only theo quyền |
| TC-15 | Report mở trùng | Từ chối |
| TC-16 | Resolve không action | Từ chối |
| TC-17 | Former owner sau transfer | Không truy cập |
| TC-18 | Admin thiếu capability | Không tạo/cấp quyền |
| TC-19 | Push provider lỗi | Nghiệp vụ giữ commit, retry |
| TC-20 | Schema lệch khi SELECT 1 pass | Cần query nghiệp vụ riêng |

### 16.3. Kết quả quan sát 28/11/2026

| Nội dung | Kết quả |
|---|---|
| Backend build | Đã thành công |
| Full tests lần đầu | 161 đạt, 1 startup thất bại |
| Startup sau build lại | 1 đạt khi chạy riêng; không mô tả là chạy lại toàn suite |
| Jobs router tập trung | 9/9 đạt |
| Migration verifier | 5 migrations, 42 tables trong DB tạm |
| Local schema | Đủ 5 migrations sau bổ sung |
| Local Jobs | 200, success=true, 3 việc làm local |
| Cloud health/ready/catalogs | Có các lần PASS |
| Cloud Jobs | 500 lặp lại; từng có timeout mạng trước retry |
| Cloud root cause | Chưa đọc DB/log; chưa xác nhận |
| Release-config fixtures | 3/3 đạt |
| Flutter analyze sau logo | No issues found |
| Auth/browse widget tests | 3 đạt |
| APK development | Build/cài/mở emulator-5554; so hash xác nhận asset logo trong APK |
| Bộ ảnh UI live mới | Chưa hoàn chỉnh, công cụ có lần không chụp được |
| Firebase client/native thật | Chưa đủ file cho nghiệm thu login |
| Cloud auth/file/apply/chat/FCM | Chưa nghiệm thu đầy đủ |

Số file từng đếm trước AppLogo: backend/src 45, mobile/lib 57, backend/tests 31, mobile/test 29. Đây là số file, không phải test count/coverage.

### 16.4. Chẩn đoán cloud — Hình 16.1

```mermaid
flowchart TD
    A["App gọi đúng URL"] --> B["Health/ready có thể 200"]
    B --> C["Jobs 500"] --> D["Đối chiếu request ID/log"]
    D --> E["Kiểm tra commit, schema/migration,<br/>DB quyền/config/query/data"]
    E --> F["Sửa nguyên nhân đã xác nhận"]
    F --> G["Cloud smoke + app verification"]
```

Local thiếu migration không chứng minh cloud thiếu migration. Không đổi server error thành dữ liệu demo rồi gọi là sửa cloud.

## 17. Build, CI/CD và cấu hình

### 17.1. Phân loại config

| Client | Server-only |
|---|---|
| API_BASE_URL, APP_ENV | DATABASE_URL, MIGRATION_DATABASE_URL |
| Firebase client project/app options | Firebase Admin JSON/private key |
| Google Web client ID | Supabase storage/server key |
| Native google-services.json | BREVO_API_KEY, OTP_HMAC_SECRET |

Signing keystore/password không đưa Git/Word/chat. Firebase client API options không phải Firebase Admin credential.

### 17.2. Lệnh tham khảo

```powershell
cd backend
npm ci
npm run build
npm test
npm run db:verify-migration
cd ..
cd mobile
flutter pub get --enforce-lockfile
flutter analyze
flutter test --concurrency=2
cd ..
node scripts/verify-cloud.mjs https://p01--interngo-api--mljgq86n9fcx.code.run/api
# Khi đủ production config/native Firebase/keystore:
.\scripts\build-release.ps1 -CheckOnly
.\scripts\run-android.ps1 -DeviceId emulator-5554
.\scripts\build-release.ps1
.\scripts\build-release.ps1 -Format appbundle
```

Lệnh migration/bootstrap/seed/reset là thao tác operator cần target/backup/quyền phù hợp, không tự chạy chỉ vì tài liệu có lệnh. API startup không tự migrate/reset/seed. Stop-project script chỉ force-stop app production, không dừng cloud hay giải phóng cổng DB/emulator.

### 17.3. CI/CD — Hình 17.1

```mermaid
flowchart LR
    A["Nhánh từ main"] --> B["Code / local tests"]
    B --> C["Pull Request"] --> D["CI"]
    D --> E["Review / merge"]
    E --> F["Deploy theo cấu hình host"] --> G["Smoke / E2E"]
    E --> H["Production client config + signing"] --> I["APK / AAB"]
```

CI khai báo backend migration/build/tests/Docker, Flutter analyze/tests/debug development compile. APK CI placeholder không phải production dùng thật. Auto-deploy main là thông tin runbook chưa đối chiếu dashboard trong phiên.

## 18. Phân công, slide và demo

Mô hình tham khảo từ tài liệu phân công là feature-based ownership: phụ trách phân hệ xuyên mobile/API/data/tests. Không bịa tên cá nhân hoặc khẳng định cách chia việc loại bỏ toàn bộ merge conflict.

| Nhóm tham khảo | Phạm vi |
|---|---|
| Thành viên 1 | Auth/quyền/Admin/moderation/audit |
| Thành viên 2 | Profile/CV/discovery/recommendation |
| Thành viên 3 | Company/jobs/applications/interviews |
| Thành viên 4 | Chat/notifications/realtime/CI |

Đối chiếu PHAN_CHIA_CONG_VIEC.md trước khi gán thành tích; không tự gán tác giả bổ sung ATS/OTP/branding.

| Slide | Nội dung |
|---|---|
| 1–3 | Bìa, bài toán, tác nhân |
| 4–7 | Chức năng, kiến trúc, triển khai, ERD |
| 8–12 | Auth, Job/search, Apply/snapshot, đơn, phỏng vấn |
| 13–14 | Chat/push, Report/Admin |
| 15–17 | Tests/demo, giới hạn/phát triển, hỏi đáp |

Demo đề xuất trên môi trường được phép: Guest browse → Candidate profile/Apply → Recruiter explicit open → schedule → Candidate confirm → attendance/evaluation → decision → chat/history → report → Admin. Cloud đang lỗi thì không dùng kịch bản này làm bằng chứng đã hoàn thành; demo local phải chú thích local.

## 19. Câu hỏi bảo vệ

| STT | Câu hỏi | Đáp án gợi ý |
|---|---|---|
| 1 | InternGo giải quyết gì? | Tập trung tuyển dụng thực tập từ tin đến hồ sơ/lịch/chat/kiểm duyệt. |
| 2 | Khác một app đăng tin? | Có workflow trạng thái, snapshot, lịch xác nhận và audit. |
| 3 | Vì sao Flutter? | Hệ widget và Dart cho Android; không suy ra đã phát hành đa nền tảng. |
| 4 | Firebase/DB có trùng? | Identity so với dữ liệu nghiệp vụ/quyền. |
| 5 | Tại sao không cho app đọc DB trực tiếp? | Backend tập trung guard và transaction. |
| 6 | Riverpod/GoRouter/Dio? | State-DI/navigation/HTTP. |
| 7 | Clean Architecture đầy đủ? | Chưa; router còn nhiều business logic. |
| 8 | Chạy nhiều replica ngay? | Cần shared fanout/session/revocation và kiểm tra. |
| 9 | Guest có xem được? | Có tin đủ public policy. |
| 10 | Đổi role qua profile? | Không. |
| 11 | Saved = Apply? | Không, độc lập. |
| 12 | ACTIVE sao chưa thấy? | Còn deadline/moderation/company/recruiter/catalog. |
| 13 | PAUSED khác CLOSED? | Có thể resume hợp lệ so với terminal. |
| 14 | HIDDEN = EXPIRED? | Không; moderation riêng lifecycle. |
| 15 | Mở lại EXPIRED? | Baseline tạo tin mới. |
| 16 | Sửa CV sau Apply? | Đơn cũ giữ snapshot. |
| 17 | Vì sao file snapshot riêng? | Không phụ thuộc mutable primary CV. |
| 18 | Apply hai lần cùng lúc? | Unique và idempotency/transaction. |
| 19 | Rút rồi nộp lại? | Không theo uniqueness. |
| 20 | Khi nào REVIEWING? | Recruiter explicit open. |
| 21 | Bắt buộc interview mới hire? | Không; nhưng COMPLETED interview phải đủ evaluation. |
| 22 | 9–10 và 10–11 trùng? | Không theo [start,end). |
| 23 | Đề xuất đổi lịch mấy lần? | Hai theo Application+round. |
| 24 | Slot cũ giải phóng ngay? | Không khi request chưa giải quyết. |
| 25 | Hết end tự COMPLETED? | Không. |
| 26 | NOT_HELD được đánh giá? | Không; Application state còn docs–code gap. |
| 27 | Điểm tính thế nào? | Năm số nguyên 1–5, trung bình cộng. |
| 28 | Candidate xem evaluation? | Không. |
| 29 | Chat trước Apply? | Có theo Candidate+Job. |
| 30 | Socket ngắt mất message? | Đã commit DB thì refetch REST. |
| 31 | Socket bỏ qua REST guards? | Không; create qua REST, emit sau commit. |
| 32 | Report tự ẩn tin? | Không. |
| 33 | Resolve không action? | Không hợp lệ. |
| 34 | Admin xem mọi chat? | Không; case/reason/capability/audit. |
| 35 | Transfer xóa đơn? | Không, đổi ownership giữ lịch sử. |
| 36 | Recommendation AI? | Không, rule-based. |
| 37 | CV parser OCR? | Chưa, regex text. |
| 38 | Alert chắc tự gửi? | Chưa chứng minh dispatcher. |
| 39 | Ẩn UI đủ bảo mật? | Không, server checks. |
| 40 | Đoán file ID đọc được CV? | ID không cấp quyền. |
| 41 | History cùng transaction? | Tránh trạng thái/lịch sử lệch. |
| 42 | Storage OK DB fail? | Cleanup/bù, không transaction phân tán tuyệt đối. |
| 43 | Push lỗi rollback Apply? | Không; outbox sau commit. |
| 44 | In-app khác push? | Bản ghi DB và kênh vận chuyển. |
| 45 | Health 200 Jobs 500? | Probe chưa kiểm tra query/schema nghiệp vụ. |
| 46 | Local 200 là cloud đúng? | Không; target/config/commit khác. |
| 47 | Cloud chắc thiếu migration? | Chưa; thiếu log/schema để xác nhận. |
| 48 | Verifier migrate cloud? | Không, PGlite tạm. |
| 49 | CI APK là release thật? | Không; cần config/signing/acceptance. |
| 50 | Đã test tải lớn? | Chưa có bằng chứng. |
| 51 | UTC để làm gì? | Chuẩn hóa lưu thời gian, hiển thị địa phương. |
| 52 | Xóa snapshot sau 30 ngày? | Không tự đặt retention khi OPEN. |
| 53 | Outbox hơn gọi FCM ngay? | Giữ ý định gửi cùng transaction, retry sau lỗi. |
| 54 | Mutex một process đủ? | Không luôn đủ; cần DB locks/constraints. |
| 55 | Ưu tiên cải thiện? | Cloud Jobs, docs/contracts, E2E rồi mở rộng. |

### 19.1. Tình huống thảo luận sâu

| Tình huống | Hướng phân tích |
|---|---|
| Transfer trong lúc gửi chat | Re-read owner, lock và recipient hiện tại; không tin cache |
| Candidate sửa CV giữa Apply | Snapshot cần nhất quán tại thời điểm được ghi nhận; xem race/transaction boundaries |
| Client gửi lại sau timeout | Idempotency và unique, kiểm tra trạng thái thay vì tạo mới mù |
| FCM outage | Outbox retry; không làm mất business record |
| Job bị ẩn sau nộp | Candidate giữ quyền đọc đơn/snapshot; new actions chịu guard |
| DB có migration mới chưa áp | Kiểm tra target, backup, migration state; không reset dữ liệu thật |
| Screenshot icon ô vuông | Phân biệt capture/font test với runtime; cần ảnh thiết bị thật |

## 20. Kết luận và hướng phát triển

Theo mã và kiểm tra local, dự án đã có các phân hệ liên kết và các cơ chế đáng phân tích: snapshot bất biến, authorization backend, transaction/history/audit, idempotency, lịch có guard và outbox. Tuy nhiên cloud Jobs còn lỗi; contract/policy còn khác biệt; provider E2E chưa đủ bằng chứng. Báo cáo phải nêu cả giá trị đạt được và giới hạn.

| Ưu tiên | Công việc | Tiêu chí hoàn thành |
|---|---|---|
| P0 | Sửa Jobs cloud | Root cause xác nhận, API 200, app tải thật |
| P1 | Reconcile NOT_HELD/cancel | Docs/code/tests thống nhất |
| P1 | Verification/JobAlert contracts | Test client–server |
| P1 | Firebase client thật | Login/Google/OTP nghiệm thu |
| P1 | File/apply/chat/push E2E | Bằng chứng staging/quyền/lỗi |
| P2 | Schema readiness/deploy checks | Chặn schema không tương thích theo thiết kế |
| P2 | Tách business services | Giảm lặp, giữ đúng nghiệp vụ |
| P2 | Docs/ảnh | Không lẫn host/logo/kết quả cũ |
| P3 | CV parser/alert dispatcher | Thiết kế, privacy, tests và acceptance |
| P3 | Load/monitor/scale | Có số liệu đo và shared topology |

## 21. Nguồn và checklist xuất Word

Nguồn là repo local tại ngày tổng hợp, không phải nghiên cứu web mới. Nếu chỉ có file này, AI nhận các phần trích như một snapshot; cập nhật tương lai cần đọc lại repo.

| Nguồn từ repo root | Nội dung |
|---|---|
| README.md | Hướng dẫn hiện tại và trạng thái |
| docs/business/business-rules.md | Business baseline |
| docs/business/state-machines.md | States/guards |
| docs/business/authorization-matrix.md | Quyền |
| docs/open-items.md | OPEN policy |
| docs/architecture/ | Logic/mobile/backend/security |
| docs/database/ | ERD/schema baseline |
| backend/prisma/schema.prisma | Models hiện tại |
| backend/prisma/migrations/ | SQL constraints và lịch sử |
| backend/src/server.ts, app.ts | Runtime/health/wiring |
| backend/src/*/router.ts | API và business implementation |
| backend/src/recruiter/ats-router.ts | ATS extensions |
| backend/src/worker/, notifications/outbox.ts | Background |
| mobile/lib/ | UI/routes/repositories |
| docs/api/ | Contract baseline, có thể chậm hơn extensions |
| deployment/northflank.md | Runbook host chính theo repo |
| docs/deployment/server-release.md | Có nội dung host cũ cần đối chiếu |
| .github/workflows/ci.yml | CI khai báo |
| docs/testing/ | Kịch bản/kế hoạch, không tự là kết quả chạy |
| PHAN_CHIA_CONG_VIEC.md | Phân công tham khảo |
| docs/baocaolan2/ | Báo cáo/ảnh mốc trước |

- [ ] Heading, mục lục, danh mục hình/bảng tự động.
- [ ] Render sơ đồ, có chú giải và phân tích.
- [ ] Không lẫn thiết kế, code và acceptance.
- [ ] Giữ cloud 500/chưa xác minh đến khi có bằng chứng mới.
- [ ] Không tự thêm AI/CV parsing/alert/uptime claims.
- [ ] Không bỏ bảng docs–code gaps.
- [ ] Không lộ secrets/token/DSN/signing.
- [ ] Không bịa thông tin cá nhân/số liệu.
- [ ] Ảnh thiếu có placeholder, ảnh cũ có mốc.
- [ ] Bảng dữ liệu/API dài đưa phụ lục.
- [ ] Render Word kiểm tra font/ngắt trang/tràn bảng/caption.

# PHỤ LỤC KỸ THUẬT

Các phần dưới được trích xuất từ repo tại thời điểm tạo file. Danh sách endpoint không chứng minh đã nghiệm thu; relation trong Prisma không luôn là một cột vật lý. Xem migrations cho SQL-only constraints.


## Phụ lục A. Đặc tả use case bổ sung

Các mã UC là ký hiệu trình bày, không phải mã task nghiệm thu.

### UC-AUTH — Đăng ký/đăng nhập

| Thuộc tính | Mô tả |
|---|---|
| Tác nhân | Guest, Candidate, Recruiter |
| Tiền điều kiện | Có Firebase identity/config thích hợp; đăng ký chỉ chọn Candidate/Recruiter. |
| Luồng chính | Nhập thông tin → Firebase cấp token → backend tạo/đọc User nghiệp vụ → điều hướng theo role. |
| Ngoại lệ | Token lỗi; account chưa đăng ký; LOCKED/DISABLED; provider/config lỗi. |
| Lưu ý | Không lấy role tùy ý từ client. Admin qua bootstrap/capability. |

### UC-PROFILE — Quản lý profile/CV

| Thuộc tính | Mô tả |
|---|---|
| Tác nhân | Candidate |
| Tiền điều kiện | Account ACTIVE; thao tác dữ liệu của mình. |
| Luồng chính | Đọc profile → cập nhật thông tin/học vấn/kinh nghiệm/kỹ năng → upload/thay CV → tải lại kết quả. |
| Ngoại lệ | CV sai signature/quá giới hạn; catalog sai; storage lỗi. |
| Lưu ý | Snapshot các đơn đã nộp không đổi theo profile hiện tại. |

### UC-COMPANY — Quản lý công ty

| Thuộc tính | Mô tả |
|---|---|
| Tác nhân | Recruiter |
| Tiền điều kiện | Đang quản lý Company hoặc được phép tạo Company. |
| Luồng chính | Tạo/cập nhật công ty → bổ sung dữ liệu → tùy chọn yêu cầu xác minh. |
| Ngoại lệ | Sai owner; dữ liệu thiếu; verification contract gap hiện tại cần sửa. |
| Lưu ý | Không đồng nhất trạng thái VERIFIED với chứng thực pháp lý ngoài hệ thống. |

### UC-PUBLISH — Xuất bản tin

| Thuộc tính | Mô tả |
|---|---|
| Tác nhân | Recruiter |
| Tiền điều kiện | Company hiện quản lý, Job DRAFT; dữ liệu publish-ready. |
| Luồng chính | Chọn tin → yêu cầu publish → server kiểm tra catalog/deadline/skills/company → ACTIVE và history. |
| Ngoại lệ | Thiếu field; deadline cũ; owner đổi; account bị khóa. |
| Lưu ý | Không chỉ thay status ở Flutter. |

### UC-SEARCH — Tìm và xem tin

| Thuộc tính | Mô tả |
|---|---|
| Tác nhân | Guest/Candidate |
| Tiền điều kiện | API base hợp lệ; backend/query hoạt động. |
| Luồng chính | Nhập filter → API áp public policy → phân trang → xem detail → tùy chọn save/apply/chat. |
| Ngoại lệ | Không có kết quả; network timeout; server 500. |
| Lưu ý | Empty thành công khác INTERNAL_ERROR. |

### UC-OPEN — Recruiter mở đơn

| Thuộc tính | Mô tả |
|---|---|
| Tác nhân | Recruiter |
| Tiền điều kiện | Application thuộc công ty đang quản lý. |
| Luồng chính | Chọn đơn → explicit-open endpoint → nếu SUBMITTED thì REVIEWING → đọc snapshot/history. |
| Ngoại lệ | Former owner; tài khoản không active; trạng thái đã đổi. |
| Lưu ý | List/prefetch không tự thực hiện transition này. |

### UC-WITHDRAW — Rút đơn

| Thuộc tính | Mô tả |
|---|---|
| Tác nhân | Candidate |
| Tiền điều kiện | Đơn của mình, SUBMITTED hoặc REVIEWING. |
| Luồng chính | Chọn rút → nhập reason/detail nếu OTHER → server conditional update → history/effects. |
| Ngoại lệ | Terminal/INTERVIEW; thiếu reason; concurrent transition. |
| Lưu ý | WITHDRAWN terminal; không cho Apply lại cùng Job. |

### UC-INTERVIEW — Quản lý lịch

| Thuộc tính | Mô tả |
|---|---|
| Tác nhân | Candidate/Recruiter |
| Tiền điều kiện | Đúng quan hệ và trạng thái; Job không bị hidden cho new actions. |
| Luồng chính | Recruiter schedule → Candidate confirm hoặc đề xuất → kiểm tra overlap/quota → ghi history. |
| Ngoại lệ | Past time; overlap; quá quota; trạng thái đổi. |
| Lưu ý | CONFIRMED không tự complete; NOT_HELD có docs–code gap ở Application state. |

### UC-EVALUATE — Đánh giá và kết thúc đơn

| Thuộc tính | Mô tả |
|---|---|
| Tác nhân | Recruiter |
| Tiền điều kiện | Interview COMPLETED; đủ quyền; Application state phù hợp khi finalize. |
| Luồng chính | Nộp 5 scores → tính mean → lưu evaluation bất biến → hire/reject khi mọi completed interview đủ evaluation. |
| Ngoại lệ | Sai range/state; thiếu evaluation; thiếu reject reason. |
| Lưu ý | Candidate không có quyền xem đánh giá nội bộ. |

### UC-CHAT — Trao đổi

| Thuộc tính | Mô tả |
|---|---|
| Tác nhân | Candidate/Recruiter |
| Tiền điều kiện | Account active; conversation liên quan; read-only predicate cho phép ghi. |
| Luồng chính | Gửi text+key → commit DB → response/emit → refetch REST khi reconnect. |
| Ngoại lệ | Wrong owner; terminal/hidden; duplicate key khác payload; provider/socket lỗi. |
| Lưu ý | Delivery realtime best-effort, dữ liệu lưu PostgreSQL. |

### UC-REPORT — Báo cáo và xử lý

| Thuộc tính | Mô tả |
|---|---|
| Tác nhân | Candidate/Admin |
| Tiền điều kiện | Candidate có quyền report; Admin đủ quyền đọc/xử lý. |
| Luồng chính | Gửi report/evidence → SUBMITTED → REVIEWING → RESOLVED có action hoặc DISMISSED → audit. |
| Ngoại lệ | Report mở trùng; evidence sai; resolve thiếu action; trạng thái đổi. |
| Lưu ý | Recruiter không thấy raw reporter/evidence theo quyền mặc định. |

### UC-TRANSFER — Chuyển công ty

| Thuộc tính | Mô tả |
|---|---|
| Tác nhân | Admin |
| Tiền điều kiện | Đủ quyền; Company và target Recruiter hợp lệ; có reason. |
| Luồng chính | Chọn target → xác nhận → transaction đổi ownership → audit → quyền về owner mới. |
| Ngoại lệ | Target không hợp lệ; conflict ownership; thiếu reason. |
| Lưu ý | Giữ history/đơn/chat; former Recruiter mất quyền. |

### UC-INVITE — Tìm và mời ứng viên

| Thuộc tính | Mô tả |
|---|---|
| Tác nhân | Recruiter |
| Tiền điều kiện | Company/job thuộc quyền; Candidate đủ điều kiện open-to-work. |
| Luồng chính | Tìm theo keyword/filter → chọn Candidate/Job → gửi message → transaction conversation/message/notification/outbox. |
| Ngoại lệ | Job không hợp lệ; Candidate không nhận mời; payload thiếu message. |
| Lưu ý | Kiểm tra end-to-end vì invitation route khác pipeline chat chuẩn. |

## Phụ lục B. Danh mục REST API từ mã nguồn

Các path dưới đã thêm prefix `/api` của `createApp`. Route extraction chỉ lấy định nghĩa literal trực tiếp; không thay thế đọc middleware, request schemas hoặc OpenAPI. Các phương thức và mục đích phải được diễn giải theo module. Health được định nghĩa ở app.ts.

| HTTP | Path | Nguồn |
|---|---|---|
| GET | `/api/v1/admin/companies` | `backend/src/admin/router.ts:113` |
| GET | `/api/v1/admin/recruiters` | `backend/src/admin/router.ts:159` |
| GET | `/api/v1/admin/users` | `backend/src/admin/router.ts:184` |
| PATCH | `/api/v1/admin/jobs/:jobId/moderation` | `backend/src/admin/router.ts:228` |
| POST | `/api/v1/admin/companies/:companyId/transfer` | `backend/src/admin/router.ts:267` |
| POST | `/api/v1/admin/reports/:reportId/review` | `backend/src/admin/router.ts:306` |
| POST | `/api/v1/admin/reports/:reportId/resolve` | `backend/src/admin/router.ts:325` |
| POST | `/api/v1/admin/reports/:reportId/dismiss` | `backend/src/admin/router.ts:494` |
| PATCH | `/api/v1/admin/recruiters/:userId/account-status` | `backend/src/admin/router.ts:541` |
| GET | `/api/v1/admin/audit-logs` | `backend/src/admin/router.ts:584` |
| GET | `/api/v1/admin/cases/:caseId/conversations/:conversationId` | `backend/src/admin/router.ts:604` |
| PATCH | `/api/v1/admin/companies/:companyId/verification` | `backend/src/admin/router.ts:644` |
| GET | `/api/v1/admin/analytics` | `backend/src/admin/router.ts:733` |
| GET | `/api/health` | `backend/src/app.ts:68` |
| GET | `/api/v1/health/ready` | `backend/src/app.ts:72` |
| POST | `/api/v1/jobs/:jobId/applications` | `backend/src/applications/router.ts:243` |
| GET | `/api/v1/applications` | `backend/src/applications/router.ts:501` |
| GET | `/api/v1/applications/:applicationId` | `backend/src/applications/router.ts:537` |
| POST | `/api/v1/applications/:applicationId/open` | `backend/src/applications/router.ts:554` |
| POST | `/api/v1/applications/:applicationId/withdraw` | `backend/src/applications/router.ts:595` |
| PATCH | `/api/v1/applications/:applicationId` | `backend/src/applications/router.ts:635` |
| GET | `/api/v1/applications/:applicationId/snapshot` | `backend/src/applications/router.ts:688` |
| POST | `/api/v1/auth/password-reset/request` | `backend/src/auth/router.ts:89` |
| POST | `/api/v1/auth/password-reset/complete` | `backend/src/auth/router.ts:95` |
| POST | `/api/v1/auth/email-verification/request` | `backend/src/auth/router.ts:101` |
| POST | `/api/v1/auth/email-verification/verify` | `backend/src/auth/router.ts:112` |
| POST | `/api/v1/auth/otp/sensitive/request` | `backend/src/auth/router.ts:124` |
| POST | `/api/v1/auth/password-change` | `backend/src/auth/router.ts:135` |
| POST | `/api/v1/auth/register` | `backend/src/auth/router.ts:147` |
| GET | `/api/v1/me` | `backend/src/auth/router.ts:197` |
| POST | `/api/v1/admin/users` | `backend/src/auth/router.ts:215` |
| PUT | `/api/v1/admin/permissions` | `backend/src/auth/router.ts:282` |
| GET | `/api/v1/public/catalogs` | `backend/src/catalogs/router.ts:17` |
| GET | `/api/v1/catalogs` | `backend/src/catalogs/router.ts:28` |
| GET | `/api/v1/conversations` | `backend/src/chat/router.ts:462` |
| GET | `/api/v1/jobs/:jobId/conversation` | `backend/src/chat/router.ts:506` |
| GET | `/api/v1/conversations/:conversationId` | `backend/src/chat/router.ts:527` |
| POST | `/api/v1/jobs/:jobId/messages` | `backend/src/chat/router.ts:544` |
| GET | `/api/v1/conversations/:conversationId/messages` | `backend/src/chat/router.ts:625` |
| POST | `/api/v1/conversations/:conversationId/messages` | `backend/src/chat/router.ts:658` |
| POST | `/api/v1/conversations/:conversationId/messages/:messageId/recall` | `backend/src/chat/router.ts:687` |
| DELETE | `/api/v1/conversations/:conversationId/messages/:messageId` | `backend/src/chat/router.ts:731` |
| POST | `/api/v1/conversations/:conversationId/read` | `backend/src/chat/router.ts:750` |
| GET | `/api/v1/companies` | `backend/src/companies/router.ts:140` |
| POST | `/api/v1/companies` | `backend/src/companies/router.ts:149` |
| GET | `/api/v1/companies/:companyId/moderation-notices` | `backend/src/companies/router.ts:176` |
| GET | `/api/v1/companies/:companyId` | `backend/src/companies/router.ts:218` |
| PATCH | `/api/v1/companies/:companyId` | `backend/src/companies/router.ts:262` |
| POST | `/api/v1/companies/:companyId/verification` | `backend/src/companies/router.ts:298` |
| PUT | `/api/v1/candidate/cv` | `backend/src/files/router.ts:68` |
| DELETE | `/api/v1/candidate/cv` | `backend/src/files/router.ts:119` |
| POST | `/api/v1/files` | `backend/src/files/router.ts:163` |
| GET | `/api/v1/files/:fileId` | `backend/src/files/router.ts:223` |
| GET | `/api/v1/interviews` | `backend/src/interviews/router.ts:421` |
| GET | `/api/v1/interviews/:interviewId` | `backend/src/interviews/router.ts:461` |
| POST | `/api/v1/interviews/:interviewId/confirm` | `backend/src/interviews/router.ts:491` |
| POST | `/api/v1/applications/:applicationId/interviews` | `backend/src/interviews/router.ts:541` |
| POST | `/api/v1/interviews/:interviewId/attendance` | `backend/src/interviews/router.ts:688` |
| GET | `/api/v1/interviews/:interviewId/evaluation` | `backend/src/interviews/router.ts:742` |
| PUT | `/api/v1/interviews/:interviewId/evaluation` | `backend/src/interviews/router.ts:771` |
| POST | `/api/v1/interviews/:interviewId/reschedule-requests` | `backend/src/interviews/router.ts:818` |
| POST | `/api/v1/interviews/:interviewId/cancel` | `backend/src/interviews/router.ts:892` |
| POST | `/api/v1/interviews/:interviewId/reschedule-requests/accept` | `backend/src/interviews/router.ts:950` |
| POST | `/api/v1/interviews/:interviewId/change-schedule` | `backend/src/interviews/router.ts:1011` |
| GET | `/api/v1/interviews/:interviewId/internal-notes` | `backend/src/interviews/router.ts:1072` |
| POST | `/api/v1/interviews/:interviewId/internal-notes` | `backend/src/interviews/router.ts:1096` |
| PUT | `/api/v1/interviews/:interviewId/internal-notes/:noteId` | `backend/src/interviews/router.ts:1138` |
| GET | `/api/v1/companies/:companyId/jobs` | `backend/src/jobs/router.ts:225` |
| GET | `/api/v1/jobs` | `backend/src/jobs/router.ts:257` |
| GET | `/api/v1/public/jobs/:jobId` | `backend/src/jobs/router.ts:307` |
| GET | `/api/v1/jobs/recommendations` | `backend/src/jobs/router.ts:325` |
| POST | `/api/v1/jobs` | `backend/src/jobs/router.ts:394` |
| GET | `/api/v1/jobs/:jobId` | `backend/src/jobs/router.ts:432` |
| PATCH | `/api/v1/jobs/:jobId` | `backend/src/jobs/router.ts:470` |
| POST | `/api/v1/jobs/:jobId/publish` | `backend/src/jobs/router.ts:536` |
| PATCH | `/api/v1/jobs/:jobId/lifecycle` | `backend/src/jobs/router.ts:619` |
| PUT | `/api/v1/jobs/:jobId/save` | `backend/src/jobs/router.ts:668` |
| DELETE | `/api/v1/jobs/:jobId/save` | `backend/src/jobs/router.ts:683` |
| GET | `/api/v1/saved-jobs` | `backend/src/jobs/router.ts:690` |
| GET | `/api/v1/job-alerts` | `backend/src/jobs/router.ts:715` |
| POST | `/api/v1/job-alerts` | `backend/src/jobs/router.ts:738` |
| DELETE | `/api/v1/job-alerts/:alertId` | `backend/src/jobs/router.ts:779` |
| GET | `/api/v1/notifications` | `backend/src/notifications/router.ts:82` |
| POST | `/api/v1/notifications/read-all` | `backend/src/notifications/router.ts:115` |
| POST | `/api/v1/notifications/:notificationId/read` | `backend/src/notifications/router.ts:125` |
| GET | `/api/v1/notification-preferences` | `backend/src/notifications/router.ts:143` |
| PUT | `/api/v1/notification-preferences` | `backend/src/notifications/router.ts:155` |
| PUT | `/api/v1/device-tokens` | `backend/src/notifications/router.ts:177` |
| DELETE | `/api/v1/device-tokens` | `backend/src/notifications/router.ts:191` |
| GET | `/api/v1/candidate/profile` | `backend/src/profile/router.ts:164` |
| PATCH | `/api/v1/candidate/profile` | `backend/src/profile/router.ts:174` |
| PUT | `/api/v1/candidate/profile/educations` | `backend/src/profile/router.ts:213` |
| PUT | `/api/v1/candidate/profile/experiences` | `backend/src/profile/router.ts:237` |
| PUT | `/api/v1/candidate/profile/skills` | `backend/src/profile/router.ts:260` |
| PUT | `/api/v1/candidate/profile/links` | `backend/src/profile/router.ts:280` |
| GET | `/api/v1/skills` | `backend/src/profile/router.ts:296` |
| POST | `/api/v1/candidate/profile/cv-parse` | `backend/src/profile/router.ts:308` |
| GET | `/api/v1/recruiter/analytics` | `backend/src/recruiter/ats-router.ts:30` |
| GET | `/api/v1/recruiter/candidates` | `backend/src/recruiter/ats-router.ts:93` |
| POST | `/api/v1/recruiter/candidates/:candidateUserId/invite` | `backend/src/recruiter/ats-router.ts:148` |
| POST | `/api/v1/reports` | `backend/src/reports/router.ts:114` |
| GET | `/api/v1/reports/mine` | `backend/src/reports/router.ts:260` |
| GET | `/api/v1/admin/reports` | `backend/src/reports/router.ts:282` |
| GET | `/api/v1/admin/reports/:reportId` | `backend/src/reports/router.ts:304` |

### Envelope phản hồi và lỗi

```json
{"success":true,"data":"<dữ liệu tùy endpoint>","requestId":"<id>"}
```

```json
{"success":false,"error":{"code":"INTERNAL_ERROR","message":"An unexpected error occurred.","details":{}},"requestId":"<id>"}
```

Ví dụ cấu trúc, không phải payload thật chứa người dùng. Liveness có envelope riêng `{ "status": "ok" }`; không áp success envelope cho mọi endpoint một cách máy móc.

| HTTP/mã | Ý nghĩa thường gặp |
|---|---|
| 400 VALIDATION_ERROR | Request/schema không hợp lệ |
| 401 AUTHENTICATION_REQUIRED | Identity/đăng ký nghiệp vụ cần kiểm tra |
| 403 FORBIDDEN/ACCOUNT_LOCKED/ACCOUNT_DISABLED | Quyền hoặc trạng thái account |
| 404 RESOURCE_NOT_FOUND | Không thấy hoặc không có quyền tài nguyên |
| 409 BUSINESS/STATE/CONFLICT | Điều kiện/trạng thái thay đổi, trùng |
| 413 FILE_TOO_LARGE | Vượt giới hạn file |
| 415 UNSUPPORTED_MEDIA_TYPE | Nội dung file không hỗ trợ |
| 422 OTP_INVALID_OR_EXPIRED | OTP không hoàn tất được |
| 500 INTERNAL_ERROR | Lỗi chưa xử lý thành lỗi nghiệp vụ an toàn |
| 503 SERVICE_NOT_CONFIGURED/DEPENDENCY_UNAVAILABLE | Config hoặc dependency chưa sẵn sàng |

Mã HTTP cụ thể cần xem endpoint; bảng chỉ tổng hợp, không thay contract đầy đủ.

## Phụ lục C. Enum từ Prisma schema

Đây là tên định danh của schema hiện tại; không tự dịch rồi thay tên trong API/DB.

| Enum | Giá trị |
|---|---|
| `UserRole` | `CANDIDATE`, `RECRUITER`, `ADMIN` |
| `AccountStatus` | `ACTIVE`, `LOCKED`, `DISABLED` |
| `CompanyVerificationStatus` | `UNVERIFIED`, `PENDING`, `VERIFIED`, `REJECTED` |
| `JobStatus` | `DRAFT`, `ACTIVE`, `PAUSED`, `CLOSED`, `EXPIRED` |
| `JobModerationStatus` | `NORMAL`, `HIDDEN` |
| `ApplicationStatus` | `SUBMITTED`, `REVIEWING`, `INTERVIEW`, `HIRED`, `REJECTED`, `WITHDRAWN` |
| `InterviewStatus` | `PENDING_CONFIRMATION`, `CONFIRMED`, `RESCHEDULE_REQUESTED`, `COMPLETED`, `NOT_HELD`, `CANCELLED` |
| `ReportStatus` | `SUBMITTED`, `REVIEWING`, `RESOLVED`, `DISMISSED` |
| `WithdrawReason` | `OTHER_OFFER`, `CHANGE_OF_PLAN`, `PERSONAL_REASON`, `OTHER` |
| `RejectReason` | `REQUIREMENTS_MISMATCH`, `POSITION_FILLED`, `OTHER` |
| `InterviewCancelRescheduleReason` | `SCHEDULE_CONFLICT`, `PERSONAL_REASON`, `TECHNICAL_ISSUE`, `OTHER` |
| `InterviewNotHeldReason` | `CANDIDATE_UNAVAILABLE`, `RECRUITER_UNAVAILABLE`, `OTHER` |
| `JobReportReason` | `FAKE_JOB`, `MISLEADING_INFO`, `INAPPROPRIATE_CONTENT`, `OTHER` |
| `ModerationReason` | `MISLEADING`, `FRAUD`, `POLICY_VIOLATION`, `OTHER` |
| `ModerationActionCode` | `WARNING`, `HIDE_JOB`, `LOCK_RECRUITER` |
| `ApplicationDocumentSource` | `PRIMARY_CV`, `ELECTRONIC_PROFILE` |
| `NotificationCategory` | `APPLICATION`, `CHAT`, `INTERVIEW`, `REPORT`, `JOB_ALERT` |
| `AdminPermissionCode` | `CAN_CREATE_ADMIN`, `CAN_READ_CASE_CHAT` |
| `FilePurpose` | `CANDIDATE_CV`, `APPLICATION_SNAPSHOT`, `REPORT_EVIDENCE`, `AVATAR`, `COMPANY_LOGO`, `COMPANY_COVER` |
| `RecordActorType` | `USER`, `SYSTEM` |
| `DevicePlatform` | `ANDROID`, `IOS`, `WEB` |

## Phụ lục D. Từ điển dữ liệu — 41 model trong Prisma

Trích từ `backend/prisma/schema.prisma`. Dấu `?` biểu thị tùy chọn; `[]` biểu thị danh sách/quan hệ nhiều. Trường kiểu model là relation, không tự coi là cột vật lý. UUID/timestamp/decimal/default/map/index được giữ theo khai báo. `@updatedAt` là cơ chế ORM; không tự diễn giải như trigger DB. SQL migration có thể bổ sung constraints không xuất hiện trong Prisma. Số model không bắt buộc bằng số bảng trong migration verifier vì có bảng metadata hoặc bảng SQL khác.

### D. User — `users`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `firebaseUid` | `String` | Dữ liệu | `@unique @map("firebase_uid") @db.VarChar(128)` |
| `email` | `String` | Dữ liệu | `@unique @db.VarChar(320)` |
| `displayName` | `String` | Dữ liệu | `@map("display_name") @db.VarChar(160)` |
| `role` | `UserRole` | Dữ liệu | `—` |
| `status` | `AccountStatus` | Dữ liệu | `@default(ACTIVE)` |
| `emailVerifiedAt` | `DateTime?` | Dữ liệu | `@map("email_verified_at") @db.Timestamptz(6)` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `updatedAt` | `DateTime` | Dữ liệu | `@updatedAt @map("updated_at") @db.Timestamptz(6)` |
| `candidateProfile` | `CandidateProfile?` | Quan hệ | `—` |
| `recruiterCompanies` | `RecruiterCompany[]` | Quan hệ | `—` |
| `storedFiles` | `StoredFile[]` | Quan hệ | `—` |
| `savedJobs` | `SavedJob[]` | Quan hệ | `—` |
| `applications` | `Application[]` | Quan hệ | `@relation("ApplicationCandidate")` |
| `notifications` | `Notification[]` | Quan hệ | `—` |
| `notificationPreferences` | `NotificationPreference[]` | Quan hệ | `—` |
| `deviceTokens` | `DeviceToken[]` | Quan hệ | `—` |
| `reports` | `JobReport[]` | Quan hệ | `@relation("ReportReporter")` |
| `messages` | `ChatMessage[]` | Quan hệ | `—` |
| `chatMessageDeletions` | `ChatMessageDeletion[]` | Quan hệ | `—` |
| `adminPermissions` | `AdminPermission[]` | Quan hệ | `—` |
| `accountStatusHistory` | `AccountStatusHistory[]` | Quan hệ | `—` |
| `auditLogs` | `AuditLog[]` | Quan hệ | `—` |
| `conversations` | `Conversation[]` | Quan hệ | `—` |
| `conversationReadStates` | `ConversationReadState[]` | Quan hệ | `—` |
| `jobAlerts` | `JobAlert[]` | Quan hệ | `—` |

Khai báo cấp model:

```prisma
@@map("users")
```

### D. CandidateProfile — `candidate_profiles`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `userId` | `String` | Dữ liệu | `@id @map("user_id") @db.Uuid` |
| `fullName` | `String` | Dữ liệu | `@map("full_name") @db.VarChar(160)` |
| `phone` | `String?` | Dữ liệu | `@db.VarChar(40)` |
| `contactEmail` | `String?` | Dữ liệu | `@map("contact_email") @db.VarChar(320)` |
| `introduction` | `String?` | Dữ liệu | `@db.Text` |
| `desiredIndustryKey` | `String?` | Dữ liệu | `@map("desired_industry_key") @db.VarChar(100)` |
| `desiredEducationKey` | `String?` | Dữ liệu | `@map("desired_education_key") @db.VarChar(100)` |
| `desiredLocation` | `String?` | Dữ liệu | `@map("desired_location") @db.VarChar(160)` |
| `desiredJobTypeKey` | `String?` | Dữ liệu | `@map("desired_job_type_key") @db.VarChar(100)` |
| `isOpenToWork` | `Boolean` | Dữ liệu | `@default(true) @map("is_open_to_work")` |
| `avatarFileId` | `String?` | Dữ liệu | `@unique @map("avatar_file_id") @db.Uuid` |
| `primaryCvFileId` | `String?` | Dữ liệu | `@unique @map("primary_cv_file_id") @db.Uuid` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `updatedAt` | `DateTime` | Dữ liệu | `@updatedAt @map("updated_at") @db.Timestamptz(6)` |
| `user` | `User` | Quan hệ | `@relation(fields: [userId], references: [id], onDelete: Cascade)` |
| `avatarFile` | `StoredFile?` | Quan hệ | `@relation("CandidateAvatar", fields: [avatarFileId], references: [id], onDelete: SetNull)` |
| `primaryCvFile` | `StoredFile?` | Quan hệ | `@relation("CandidatePrimaryCv", fields: [primaryCvFileId], references: [id], onDelete: SetNull)` |
| `educations` | `Education[]` | Quan hệ | `—` |
| `experiences` | `Experience[]` | Quan hệ | `—` |
| `skills` | `CandidateSkill[]` | Quan hệ | `—` |
| `personalLinks` | `PersonalLink[]` | Quan hệ | `—` |

Khai báo cấp model:

```prisma
@@map("candidate_profiles")
```

### D. Education — `educations`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `candidateUserId` | `String` | Dữ liệu | `@map("candidate_user_id") @db.Uuid` |
| `institution` | `String?` | Dữ liệu | `@db.VarChar(200)` |
| `program` | `String?` | Dữ liệu | `@db.VarChar(200)` |
| `degree` | `String?` | Dữ liệu | `@db.VarChar(160)` |
| `startDate` | `DateTime?` | Dữ liệu | `@map("start_date") @db.Date` |
| `endDate` | `DateTime?` | Dữ liệu | `@map("end_date") @db.Date` |
| `description` | `String?` | Dữ liệu | `@db.Text` |
| `profile` | `CandidateProfile` | Quan hệ | `@relation(fields: [candidateUserId], references: [userId], onDelete: Cascade)` |

Khai báo cấp model:

```prisma
@@index([candidateUserId])
@@map("educations")
```

### D. Experience — `experiences`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `candidateUserId` | `String` | Dữ liệu | `@map("candidate_user_id") @db.Uuid` |
| `organization` | `String?` | Dữ liệu | `@db.VarChar(200)` |
| `title` | `String?` | Dữ liệu | `@db.VarChar(160)` |
| `startDate` | `DateTime?` | Dữ liệu | `@map("start_date") @db.Date` |
| `endDate` | `DateTime?` | Dữ liệu | `@map("end_date") @db.Date` |
| `description` | `String?` | Dữ liệu | `@db.Text` |
| `profile` | `CandidateProfile` | Quan hệ | `@relation(fields: [candidateUserId], references: [userId], onDelete: Cascade)` |

Khai báo cấp model:

```prisma
@@index([candidateUserId])
@@map("experiences")
```

### D. Skill — `skills`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `name` | `String` | Dữ liệu | `@unique @db.VarChar(100)` |
| `normalizedName` | `String` | Dữ liệu | `@unique @map("normalized_name") @db.VarChar(100)` |
| `candidateUsers` | `CandidateSkill[]` | Quan hệ | `—` |
| `jobs` | `JobSkill[]` | Quan hệ | `—` |

Khai báo cấp model:

```prisma
@@map("skills")
```

### D. CandidateSkill — `candidate_skills`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `candidateUserId` | `String` | Dữ liệu | `@map("candidate_user_id") @db.Uuid` |
| `skillId` | `String` | Dữ liệu | `@map("skill_id") @db.Uuid` |
| `profile` | `CandidateProfile` | Quan hệ | `@relation(fields: [candidateUserId], references: [userId], onDelete: Cascade)` |
| `skill` | `Skill` | Quan hệ | `@relation(fields: [skillId], references: [id], onDelete: Cascade)` |

Khai báo cấp model:

```prisma
@@id([candidateUserId, skillId])
@@map("candidate_skills")
```

### D. StoredFile — `stored_files`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `ownerUserId` | `String` | Dữ liệu | `@map("owner_user_id") @db.Uuid` |
| `purpose` | `FilePurpose` | Dữ liệu | `—` |
| `objectPath` | `String` | Dữ liệu | `@unique @map("object_path") @db.VarChar(1024)` |
| `mediaType` | `String` | Dữ liệu | `@map("media_type") @db.VarChar(160)` |
| `byteSize` | `BigInt` | Dữ liệu | `@map("byte_size")` |
| `sha256` | `String` | Dữ liệu | `@db.Char(64)` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `owner` | `User` | Quan hệ | `@relation(fields: [ownerUserId], references: [id], onDelete: Restrict)` |
| `candidateAvatar` | `CandidateProfile?` | Quan hệ | `@relation("CandidateAvatar")` |
| `candidatePrimaryCv` | `CandidateProfile?` | Quan hệ | `@relation("CandidatePrimaryCv")` |
| `companyLogo` | `Company?` | Quan hệ | `@relation("CompanyLogo")` |
| `companyCover` | `Company?` | Quan hệ | `@relation("CompanyCover")` |
| `applicationSnapshot` | `ApplicationSnapshot?` | Quan hệ | `—` |
| `reportEvidence` | `ReportEvidence?` | Quan hệ | `—` |

Khai báo cấp model:

```prisma
@@index([ownerUserId, purpose])
@@map("stored_files")
```

### D. Company — `companies`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `name` | `String` | Dữ liệu | `@db.VarChar(200)` |
| `industryKey` | `String` | Dữ liệu | `@map("industry_key") @db.VarChar(100)` |
| `description` | `String` | Dữ liệu | `@db.Text` |
| `address` | `String` | Dữ liệu | `@db.VarChar(500)` |
| `contactEmail` | `String` | Dữ liệu | `@map("contact_email") @db.VarChar(320)` |
| `contactPhone` | `String` | Dữ liệu | `@map("contact_phone") @db.VarChar(40)` |
| `website` | `String?` | Dữ liệu | `@db.VarChar(2048)` |
| `taxCode` | `String?` | Dữ liệu | `@map("tax_code") @db.VarChar(100)` |
| `verificationStatus` | `CompanyVerificationStatus` | Dữ liệu | `@default(UNVERIFIED) @map("verification_status")` |
| `verificationNote` | `String?` | Dữ liệu | `@map("verification_note") @db.Text` |
| `verifiedAt` | `DateTime?` | Dữ liệu | `@map("verified_at") @db.Timestamptz(6)` |
| `verifiedById` | `String?` | Dữ liệu | `@map("verified_by_id") @db.Uuid` |
| `logoFileId` | `String?` | Dữ liệu | `@unique @map("logo_file_id") @db.Uuid` |
| `coverFileId` | `String?` | Dữ liệu | `@unique @map("cover_file_id") @db.Uuid` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `updatedAt` | `DateTime` | Dữ liệu | `@updatedAt @map("updated_at") @db.Timestamptz(6)` |
| `logoFile` | `StoredFile?` | Quan hệ | `@relation("CompanyLogo", fields: [logoFileId], references: [id], onDelete: SetNull)` |
| `coverFile` | `StoredFile?` | Quan hệ | `@relation("CompanyCover", fields: [coverFileId], references: [id], onDelete: SetNull)` |
| `recruiters` | `RecruiterCompany[]` | Quan hệ | `—` |
| `jobs` | `Job[]` | Quan hệ | `—` |

Khai báo cấp model:

```prisma
@@map("companies")
```

### D. RecruiterCompany — `recruiter_companies`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `companyId` | `String` | Dữ liệu | `@map("company_id") @db.Uuid` |
| `recruiterUserId` | `String` | Dữ liệu | `@map("recruiter_user_id") @db.Uuid` |
| `startedAt` | `DateTime` | Dữ liệu | `@default(now()) @map("started_at") @db.Timestamptz(6)` |
| `endedAt` | `DateTime?` | Dữ liệu | `@map("ended_at") @db.Timestamptz(6)` |
| `transferAuditLogId` | `String?` | Dữ liệu | `@map("transfer_audit_log_id") @db.Uuid` |
| `company` | `Company` | Quan hệ | `@relation(fields: [companyId], references: [id], onDelete: Restrict)` |
| `recruiter` | `User` | Quan hệ | `@relation(fields: [recruiterUserId], references: [id], onDelete: Restrict)` |

Khai báo cấp model:

```prisma
@@index([companyId, endedAt])
@@index([recruiterUserId, endedAt])
@@map("recruiter_companies")
```

### D. Job — `jobs`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `companyId` | `String` | Dữ liệu | `@map("company_id") @db.Uuid` |
| `title` | `String` | Dữ liệu | `@db.VarChar(200)` |
| `description` | `String` | Dữ liệu | `@db.Text` |
| `requirements` | `String` | Dữ liệu | `@db.Text` |
| `benefits` | `String?` | Dữ liệu | `@db.Text` |
| `educationRequirementKey` | `String?` | Dữ liệu | `@map("education_requirement_key") @db.VarChar(100)` |
| `jobTypeKey` | `String?` | Dữ liệu | `@map("job_type_key") @db.VarChar(100)` |
| `workModeKey` | `String?` | Dữ liệu | `@map("work_mode_key") @db.VarChar(100)` |
| `location` | `String?` | Dữ liệu | `@db.VarChar(200)` |
| `salaryMinimum` | `Decimal?` | Dữ liệu | `@map("salary_minimum") @db.Decimal(14, 2)` |
| `salaryMaximum` | `Decimal?` | Dữ liệu | `@map("salary_maximum") @db.Decimal(14, 2)` |
| `salaryPeriodKey` | `String?` | Dữ liệu | `@map("salary_period_key") @db.VarChar(100)` |
| `applicationDeadline` | `DateTime` | Dữ liệu | `@map("application_deadline") @db.Timestamptz(6)` |
| `status` | `JobStatus` | Dữ liệu | `@default(DRAFT)` |
| `moderationStatus` | `JobModerationStatus` | Dữ liệu | `@default(NORMAL) @map("moderation_status")` |
| `viewCount` | `Int` | Dữ liệu | `@default(0) @map("view_count")` |
| `screeningQuestions` | `Json` | Dữ liệu | `@default("[]") @map("screening_questions")` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `updatedAt` | `DateTime` | Dữ liệu | `@updatedAt @map("updated_at") @db.Timestamptz(6)` |
| `company` | `Company` | Quan hệ | `@relation(fields: [companyId], references: [id], onDelete: Restrict)` |
| `skills` | `JobSkill[]` | Quan hệ | `—` |
| `savedBy` | `SavedJob[]` | Quan hệ | `—` |
| `applications` | `Application[]` | Quan hệ | `—` |
| `conversations` | `Conversation[]` | Quan hệ | `—` |
| `reports` | `JobReport[]` | Quan hệ | `—` |
| `statusHistory` | `JobStatusHistory[]` | Quan hệ | `—` |
| `moderationHistory` | `JobModerationHistory[]` | Quan hệ | `—` |

Khai báo cấp model:

```prisma
@@index([status, moderationStatus, applicationDeadline])
@@index([companyId, createdAt])
@@map("jobs")
```

### D. JobStatusHistory — `job_status_history`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `jobId` | `String` | Dữ liệu | `@map("job_id") @db.Uuid` |
| `fromStatus` | `JobStatus?` | Dữ liệu | `@map("from_status")` |
| `toStatus` | `JobStatus` | Dữ liệu | `@map("to_status")` |
| `actorType` | `RecordActorType` | Dữ liệu | `@map("actor_type")` |
| `actorUserId` | `String?` | Dữ liệu | `@map("actor_user_id") @db.Uuid` |
| `occurredAt` | `DateTime` | Dữ liệu | `@default(now()) @map("occurred_at") @db.Timestamptz(6)` |
| `job` | `Job` | Quan hệ | `@relation(fields: [jobId], references: [id], onDelete: Restrict)` |

Khai báo cấp model:

```prisma
@@index([jobId, occurredAt])
@@map("job_status_history")
```

### D. JobModerationHistory — `job_moderation_history`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `jobId` | `String` | Dữ liệu | `@map("job_id") @db.Uuid` |
| `fromStatus` | `JobModerationStatus?` | Dữ liệu | `@map("from_status")` |
| `toStatus` | `JobModerationStatus` | Dữ liệu | `@map("to_status")` |
| `reason` | `ModerationReason` | Dữ liệu | `—` |
| `detail` | `String?` | Dữ liệu | `@db.Text` |
| `actorAdminId` | `String` | Dữ liệu | `@map("actor_admin_id") @db.Uuid` |
| `auditLogId` | `String` | Dữ liệu | `@map("audit_log_id") @db.Uuid` |
| `occurredAt` | `DateTime` | Dữ liệu | `@default(now()) @map("occurred_at") @db.Timestamptz(6)` |
| `job` | `Job` | Quan hệ | `@relation(fields: [jobId], references: [id], onDelete: Restrict)` |

Khai báo cấp model:

```prisma
@@index([jobId, occurredAt])
@@map("job_moderation_history")
```

### D. JobSkill — `job_skills`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `jobId` | `String` | Dữ liệu | `@map("job_id") @db.Uuid` |
| `skillId` | `String` | Dữ liệu | `@map("skill_id") @db.Uuid` |
| `job` | `Job` | Quan hệ | `@relation(fields: [jobId], references: [id], onDelete: Cascade)` |
| `skill` | `Skill` | Quan hệ | `@relation(fields: [skillId], references: [id], onDelete: Restrict)` |

Khai báo cấp model:

```prisma
@@id([jobId, skillId])
@@map("job_skills")
```

### D. SavedJob — `saved_jobs`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `candidateUserId` | `String` | Dữ liệu | `@map("candidate_user_id") @db.Uuid` |
| `jobId` | `String` | Dữ liệu | `@map("job_id") @db.Uuid` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `candidate` | `User` | Quan hệ | `@relation(fields: [candidateUserId], references: [id], onDelete: Cascade)` |
| `job` | `Job` | Quan hệ | `@relation(fields: [jobId], references: [id], onDelete: Cascade)` |

Khai báo cấp model:

```prisma
@@id([candidateUserId, jobId])
@@index([candidateUserId, createdAt])
@@map("saved_jobs")
```

### D. Application — `applications`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `candidateUserId` | `String` | Dữ liệu | `@map("candidate_user_id") @db.Uuid` |
| `jobId` | `String` | Dữ liệu | `@map("job_id") @db.Uuid` |
| `status` | `ApplicationStatus` | Dữ liệu | `@default(SUBMITTED)` |
| `submittedAt` | `DateTime` | Dữ liệu | `@default(now()) @map("submitted_at") @db.Timestamptz(6)` |
| `idempotencyKey` | `String?` | Dữ liệu | `@map("idempotency_key") @db.VarChar(200)` |
| `terminalReasonCode` | `String?` | Dữ liệu | `@map("terminal_reason_code") @db.VarChar(100)` |
| `terminalReasonDetail` | `String?` | Dữ liệu | `@map("terminal_reason_detail") @db.Text` |
| `screeningAnswers` | `Json` | Dữ liệu | `@default("[]") @map("screening_answers")` |
| `candidate` | `User` | Quan hệ | `@relation("ApplicationCandidate", fields: [candidateUserId], references: [id], onDelete: Restrict)` |
| `job` | `Job` | Quan hệ | `@relation(fields: [jobId], references: [id], onDelete: Restrict)` |
| `snapshot` | `ApplicationSnapshot?` | Quan hệ | `—` |
| `consent` | `ApplicationConsentRecord?` | Quan hệ | `—` |
| `statusHistory` | `ApplicationStatusHistory[]` | Quan hệ | `—` |
| `interviews` | `Interview[]` | Quan hệ | `—` |
| `conversation` | `Conversation?` | Quan hệ | `—` |

Khai báo cấp model:

```prisma
@@unique([candidateUserId, jobId])
@@index([jobId, status, submittedAt])
@@index([candidateUserId, submittedAt])
@@map("applications")
```

### D. ApplicationSnapshot — `application_snapshots`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `applicationId` | `String` | Dữ liệu | `@unique @map("application_id") @db.Uuid` |
| `source` | `ApplicationDocumentSource` | Dữ liệu | `—` |
| `profileSnapshot` | `Json` | Dữ liệu | `@map("profile_snapshot")` |
| `storedFileId` | `String` | Dữ liệu | `@unique @map("stored_file_id") @db.Uuid` |
| `contentSha256` | `String` | Dữ liệu | `@map("content_sha256") @db.Char(64)` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `application` | `Application` | Quan hệ | `@relation(fields: [applicationId], references: [id], onDelete: Restrict)` |
| `file` | `StoredFile` | Quan hệ | `@relation(fields: [storedFileId], references: [id], onDelete: Restrict)` |

Khai báo cấp model:

```prisma
@@map("application_snapshots")
```

### D. ApplicationConsentRecord — `application_consent_records`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `applicationId` | `String` | Dữ liệu | `@unique @map("application_id") @db.Uuid` |
| `textVersion` | `String` | Dữ liệu | `@map("text_version") @db.VarChar(100)` |
| `actorUserId` | `String` | Dữ liệu | `@map("actor_user_id") @db.Uuid` |
| `companyId` | `String` | Dữ liệu | `@map("company_id") @db.Uuid` |
| `acceptedAt` | `DateTime` | Dữ liệu | `@default(now()) @map("accepted_at") @db.Timestamptz(6)` |
| `application` | `Application` | Quan hệ | `@relation(fields: [applicationId], references: [id], onDelete: Restrict)` |

Khai báo cấp model:

```prisma
@@map("application_consent_records")
```

### D. ApplicationStatusHistory — `application_status_history`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `applicationId` | `String` | Dữ liệu | `@map("application_id") @db.Uuid` |
| `fromStatus` | `ApplicationStatus?` | Dữ liệu | `@map("from_status")` |
| `toStatus` | `ApplicationStatus` | Dữ liệu | `@map("to_status")` |
| `actorType` | `RecordActorType` | Dữ liệu | `@map("actor_type")` |
| `actorUserId` | `String?` | Dữ liệu | `@map("actor_user_id") @db.Uuid` |
| `reasonCode` | `String?` | Dữ liệu | `@map("reason_code") @db.VarChar(100)` |
| `reasonDetail` | `String?` | Dữ liệu | `@map("reason_detail") @db.Text` |
| `occurredAt` | `DateTime` | Dữ liệu | `@default(now()) @map("occurred_at") @db.Timestamptz(6)` |
| `application` | `Application` | Quan hệ | `@relation(fields: [applicationId], references: [id], onDelete: Restrict)` |

Khai báo cấp model:

```prisma
@@index([applicationId, occurredAt])
@@map("application_status_history")
```

### D. Interview — `interviews`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `applicationId` | `String` | Dữ liệu | `@map("application_id") @db.Uuid` |
| `round` | `Int` | Dữ liệu | `—` |
| `scheduledStart` | `DateTime` | Dữ liệu | `@map("scheduled_start") @db.Timestamptz(6)` |
| `scheduledEnd` | `DateTime` | Dữ liệu | `@map("scheduled_end") @db.Timestamptz(6)` |
| `proposedStart` | `DateTime?` | Dữ liệu | `@map("proposed_start") @db.Timestamptz(6)` |
| `proposedEnd` | `DateTime?` | Dữ liệu | `@map("proposed_end") @db.Timestamptz(6)` |
| `status` | `InterviewStatus` | Dữ liệu | `@default(PENDING_CONFIRMATION)` |
| `modeKey` | `String?` | Dữ liệu | `@map("mode_key") @db.VarChar(100)` |
| `location` | `String?` | Dữ liệu | `@db.VarChar(500)` |
| `meetingLink` | `String?` | Dữ liệu | `@map("meeting_link") @db.VarChar(2048)` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `updatedAt` | `DateTime` | Dữ liệu | `@updatedAt @map("updated_at") @db.Timestamptz(6)` |
| `application` | `Application` | Quan hệ | `@relation(fields: [applicationId], references: [id], onDelete: Restrict)` |
| `history` | `InterviewHistory[]` | Quan hệ | `—` |
| `evaluation` | `InterviewEvaluation?` | Quan hệ | `—` |
| `internalNotes` | `InterviewInternalNote[]` | Quan hệ | `—` |

Khai báo cấp model:

```prisma
@@index([applicationId, status])
@@index([scheduledStart, scheduledEnd, status])
@@map("interviews")
```

### D. InterviewHistory — `interview_history`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `interviewId` | `String` | Dữ liệu | `@map("interview_id") @db.Uuid` |
| `applicationId` | `String` | Dữ liệu | `@map("application_id") @db.Uuid` |
| `round` | `Int` | Dữ liệu | `—` |
| `fromStatus` | `InterviewStatus?` | Dữ liệu | `@map("from_status")` |
| `toStatus` | `InterviewStatus` | Dữ liệu | `@map("to_status")` |
| `actorType` | `RecordActorType` | Dữ liệu | `@map("actor_type")` |
| `actorUserId` | `String?` | Dữ liệu | `@map("actor_user_id") @db.Uuid` |
| `reasonCode` | `String?` | Dữ liệu | `@map("reason_code") @db.VarChar(100)` |
| `reasonDetail` | `String?` | Dữ liệu | `@map("reason_detail") @db.Text` |
| `oldStart` | `DateTime?` | Dữ liệu | `@map("old_start") @db.Timestamptz(6)` |
| `oldEnd` | `DateTime?` | Dữ liệu | `@map("old_end") @db.Timestamptz(6)` |
| `proposedStart` | `DateTime?` | Dữ liệu | `@map("proposed_start") @db.Timestamptz(6)` |
| `proposedEnd` | `DateTime?` | Dữ liệu | `@map("proposed_end") @db.Timestamptz(6)` |
| `occurredAt` | `DateTime` | Dữ liệu | `@default(now()) @map("occurred_at") @db.Timestamptz(6)` |
| `interview` | `Interview` | Quan hệ | `@relation(fields: [interviewId], references: [id], onDelete: Restrict)` |

Khai báo cấp model:

```prisma
@@index([applicationId, round, occurredAt])
@@index([interviewId, occurredAt])
@@map("interview_history")
```

### D. InterviewEvaluation — `interview_evaluations`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `interviewId` | `String` | Dữ liệu | `@unique @map("interview_id") @db.Uuid` |
| `professionalKnowledgeSkills` | `Int` | Dữ liệu | `@map("professional_knowledge_skills")` |
| `communicationSkills` | `Int` | Dữ liệu | `@map("communication_skills")` |
| `problemSolving` | `Int` | Dữ liệu | `@map("problem_solving")` |
| `attitudeProfessionalism` | `Int` | Dữ liệu | `@map("attitude_professionalism")` |
| `positionFit` | `Int` | Dữ liệu | `@map("position_fit")` |
| `meanScore` | `Decimal` | Dữ liệu | `@map("mean_score") @db.Decimal(3, 2)` |
| `submittedByUserId` | `String` | Dữ liệu | `@map("submitted_by_user_id") @db.Uuid` |
| `submittedAt` | `DateTime` | Dữ liệu | `@default(now()) @map("submitted_at") @db.Timestamptz(6)` |
| `interview` | `Interview` | Quan hệ | `@relation(fields: [interviewId], references: [id], onDelete: Restrict)` |

Khai báo cấp model:

```prisma
@@map("interview_evaluations")
```

### D. InterviewInternalNote — `interview_internal_notes`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `interviewId` | `String` | Dữ liệu | `@map("interview_id") @db.Uuid` |
| `noteId` | `String` | Dữ liệu | `@map("note_id") @db.Uuid` |
| `version` | `Int` | Dữ liệu | `—` |
| `recruiterUserId` | `String` | Dữ liệu | `@map("recruiter_user_id") @db.Uuid` |
| `body` | `String` | Dữ liệu | `@db.Text` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `interview` | `Interview` | Quan hệ | `@relation(fields: [interviewId], references: [id], onDelete: Restrict)` |

Khai báo cấp model:

```prisma
@@unique([noteId, version])
@@index([interviewId, createdAt])
@@map("interview_internal_notes")
```

### D. Conversation — `conversations`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `candidateUserId` | `String` | Dữ liệu | `@map("candidate_user_id") @db.Uuid` |
| `jobId` | `String` | Dữ liệu | `@map("job_id") @db.Uuid` |
| `applicationId` | `String?` | Dữ liệu | `@unique @map("application_id") @db.Uuid` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `updatedAt` | `DateTime` | Dữ liệu | `@updatedAt @map("updated_at") @db.Timestamptz(6)` |
| `candidate` | `User` | Quan hệ | `@relation(fields: [candidateUserId], references: [id], onDelete: Restrict)` |
| `job` | `Job` | Quan hệ | `@relation(fields: [jobId], references: [id], onDelete: Restrict)` |
| `application` | `Application?` | Quan hệ | `@relation(fields: [applicationId], references: [id], onDelete: Restrict)` |
| `messages` | `ChatMessage[]` | Quan hệ | `—` |
| `readStates` | `ConversationReadState[]` | Quan hệ | `—` |

Khai báo cấp model:

```prisma
@@unique([candidateUserId, jobId])
@@index([candidateUserId, updatedAt])
@@map("conversations")
```

### D. ChatMessage — `chat_messages`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `conversationId` | `String` | Dữ liệu | `@map("conversation_id") @db.Uuid` |
| `senderUserId` | `String` | Dữ liệu | `@map("sender_user_id") @db.Uuid` |
| `body` | `String` | Dữ liệu | `@db.VarChar(4000)` |
| `clientIdempotencyKey` | `String` | Dữ liệu | `@map("client_idempotency_key") @db.VarChar(200)` |
| `replyToMessageId` | `String?` | Dữ liệu | `@map("reply_to_message_id") @db.Uuid` |
| `recalledAt` | `DateTime?` | Dữ liệu | `@map("recalled_at") @db.Timestamptz(6)` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `conversation` | `Conversation` | Quan hệ | `@relation(fields: [conversationId], references: [id], onDelete: Restrict)` |
| `sender` | `User` | Quan hệ | `@relation(fields: [senderUserId], references: [id], onDelete: Restrict)` |
| `replyToMessage` | `ChatMessage?` | Quan hệ | `@relation("ChatMessageReplies", fields: [replyToMessageId], references: [id], onDelete: SetNull)` |
| `replies` | `ChatMessage[]` | Quan hệ | `@relation("ChatMessageReplies")` |
| `readStates` | `ConversationReadState[]` | Quan hệ | `—` |
| `deletions` | `ChatMessageDeletion[]` | Quan hệ | `—` |

Khai báo cấp model:

```prisma
@@unique([senderUserId, clientIdempotencyKey])
@@index([conversationId, createdAt, id])
@@index([replyToMessageId])
@@map("chat_messages")
```

### D. ChatMessageDeletion — `chat_message_deletions`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `messageId` | `String` | Dữ liệu | `@map("message_id") @db.Uuid` |
| `userId` | `String` | Dữ liệu | `@map("user_id") @db.Uuid` |
| `deletedAt` | `DateTime` | Dữ liệu | `@default(now()) @map("deleted_at") @db.Timestamptz(6)` |
| `message` | `ChatMessage` | Quan hệ | `@relation(fields: [messageId], references: [id], onDelete: Cascade)` |
| `user` | `User` | Quan hệ | `@relation(fields: [userId], references: [id], onDelete: Cascade)` |

Khai báo cấp model:

```prisma
@@id([messageId, userId])
@@index([userId, messageId])
@@map("chat_message_deletions")
```

### D. ConversationReadState — `conversation_read_states`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `conversationId` | `String` | Dữ liệu | `@map("conversation_id") @db.Uuid` |
| `userId` | `String` | Dữ liệu | `@map("user_id") @db.Uuid` |
| `lastReadMessageId` | `String?` | Dữ liệu | `@map("last_read_message_id") @db.Uuid` |
| `lastReadAt` | `DateTime?` | Dữ liệu | `@map("last_read_at") @db.Timestamptz(6)` |
| `conversation` | `Conversation` | Quan hệ | `@relation(fields: [conversationId], references: [id], onDelete: Cascade)` |
| `user` | `User` | Quan hệ | `@relation(fields: [userId], references: [id], onDelete: Cascade)` |
| `lastReadMessage` | `ChatMessage?` | Quan hệ | `@relation(fields: [lastReadMessageId], references: [id], onDelete: SetNull)` |

Khai báo cấp model:

```prisma
@@id([conversationId, userId])
@@map("conversation_read_states")
```

### D. Notification — `notifications`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `userId` | `String` | Dữ liệu | `@map("user_id") @db.Uuid` |
| `category` | `NotificationCategory` | Dữ liệu | `—` |
| `eventKey` | `String` | Dữ liệu | `@map("event_key") @db.VarChar(100)` |
| `title` | `String` | Dữ liệu | `@db.VarChar(200)` |
| `body` | `String` | Dữ liệu | `@db.VarChar(1000)` |
| `resourceType` | `String` | Dữ liệu | `@map("resource_type") @db.VarChar(100)` |
| `resourceId` | `String` | Dữ liệu | `@map("resource_id") @db.Uuid` |
| `readAt` | `DateTime?` | Dữ liệu | `@map("read_at") @db.Timestamptz(6)` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `user` | `User` | Quan hệ | `@relation(fields: [userId], references: [id], onDelete: Restrict)` |

Khai báo cấp model:

```prisma
@@index([userId, createdAt])
@@map("notifications")
```

### D. NotificationPreference — `notification_preferences`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `userId` | `String` | Dữ liệu | `@map("user_id") @db.Uuid` |
| `category` | `NotificationCategory` | Dữ liệu | `—` |
| `pushEnabled` | `Boolean` | Dữ liệu | `@default(true) @map("push_enabled")` |
| `user` | `User` | Quan hệ | `@relation(fields: [userId], references: [id], onDelete: Cascade)` |

Khai báo cấp model:

```prisma
@@id([userId, category])
@@map("notification_preferences")
```

### D. DeviceToken — `device_tokens`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `userId` | `String` | Dữ liệu | `@map("user_id") @db.Uuid` |
| `token` | `String` | Dữ liệu | `@unique @db.Text` |
| `tokenHash` | `String` | Dữ liệu | `@unique @map("token_hash") @db.Char(64)` |
| `platform` | `DevicePlatform` | Dữ liệu | `—` |
| `revokedAt` | `DateTime?` | Dữ liệu | `@map("revoked_at") @db.Timestamptz(6)` |
| `lastSeenAt` | `DateTime` | Dữ liệu | `@default(now()) @map("last_seen_at") @db.Timestamptz(6)` |
| `user` | `User` | Quan hệ | `@relation(fields: [userId], references: [id], onDelete: Cascade)` |

Khai báo cấp model:

```prisma
@@index([userId, revokedAt])
@@map("device_tokens")
```

### D. JobReport — `job_reports`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `candidateUserId` | `String` | Dữ liệu | `@map("candidate_user_id") @db.Uuid` |
| `jobId` | `String` | Dữ liệu | `@map("job_id") @db.Uuid` |
| `reason` | `JobReportReason` | Dữ liệu | `—` |
| `description` | `String` | Dữ liệu | `@db.Text` |
| `status` | `ReportStatus` | Dữ liệu | `@default(SUBMITTED)` |
| `resolutionReason` | `String?` | Dữ liệu | `@map("resolution_reason") @db.Text` |
| `resolvedByAdminId` | `String?` | Dữ liệu | `@map("resolved_by_admin_id") @db.Uuid` |
| `resolvedAt` | `DateTime?` | Dữ liệu | `@map("resolved_at") @db.Timestamptz(6)` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `updatedAt` | `DateTime` | Dữ liệu | `@updatedAt @map("updated_at") @db.Timestamptz(6)` |
| `reporter` | `User` | Quan hệ | `@relation("ReportReporter", fields: [candidateUserId], references: [id], onDelete: Restrict)` |
| `job` | `Job` | Quan hệ | `@relation(fields: [jobId], references: [id], onDelete: Restrict)` |
| `evidence` | `ReportEvidence[]` | Quan hệ | `—` |
| `actions` | `ModerationAction[]` | Quan hệ | `—` |
| `history` | `JobReportHistory[]` | Quan hệ | `—` |

Khai báo cấp model:

```prisma
@@index([status, createdAt])
@@index([candidateUserId, jobId])
@@map("job_reports")
```

### D. ReportEvidence — `report_evidence`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `reportId` | `String` | Dữ liệu | `@map("report_id") @db.Uuid` |
| `storedFileId` | `String` | Dữ liệu | `@unique @map("stored_file_id") @db.Uuid` |
| `mediaType` | `String` | Dữ liệu | `@map("media_type") @db.VarChar(160)` |
| `byteSize` | `BigInt` | Dữ liệu | `@map("byte_size")` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `report` | `JobReport` | Quan hệ | `@relation(fields: [reportId], references: [id], onDelete: Restrict)` |
| `file` | `StoredFile` | Quan hệ | `@relation(fields: [storedFileId], references: [id], onDelete: Restrict)` |

Khai báo cấp model:

```prisma
@@index([reportId])
@@map("report_evidence")
```

### D. ModerationAction — `moderation_actions`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `reportId` | `String` | Dữ liệu | `@map("report_id") @db.Uuid` |
| `targetType` | `String` | Dữ liệu | `@map("target_type") @db.VarChar(50)` |
| `targetId` | `String` | Dữ liệu | `@map("target_id") @db.Uuid` |
| `action` | `ModerationActionCode` | Dữ liệu | `—` |
| `reason` | `ModerationReason` | Dữ liệu | `—` |
| `detail` | `String?` | Dữ liệu | `@db.Text` |
| `actorAdminId` | `String` | Dữ liệu | `@map("actor_admin_id") @db.Uuid` |
| `publishedAt` | `DateTime?` | Dữ liệu | `@map("published_at") @db.Timestamptz(6)` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `report` | `JobReport` | Quan hệ | `@relation(fields: [reportId], references: [id], onDelete: Restrict)` |

Khai báo cấp model:

```prisma
@@index([reportId, createdAt])
@@map("moderation_actions")
```

### D. JobReportHistory — `job_report_history`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `reportId` | `String` | Dữ liệu | `@map("report_id") @db.Uuid` |
| `fromStatus` | `ReportStatus?` | Dữ liệu | `@map("from_status")` |
| `toStatus` | `ReportStatus` | Dữ liệu | `@map("to_status")` |
| `actorType` | `RecordActorType` | Dữ liệu | `@map("actor_type")` |
| `actorUserId` | `String?` | Dữ liệu | `@map("actor_user_id") @db.Uuid` |
| `reason` | `String?` | Dữ liệu | `@db.Text` |
| `occurredAt` | `DateTime` | Dữ liệu | `@default(now()) @map("occurred_at") @db.Timestamptz(6)` |
| `report` | `JobReport` | Quan hệ | `@relation(fields: [reportId], references: [id], onDelete: Restrict)` |

Khai báo cấp model:

```prisma
@@index([reportId, occurredAt])
@@map("job_report_history")
```

### D. AdminPermission — `admin_permissions`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `adminUserId` | `String` | Dữ liệu | `@map("admin_user_id") @db.Uuid` |
| `code` | `AdminPermissionCode` | Dữ liệu | `—` |
| `grantedById` | `String` | Dữ liệu | `@map("granted_by_id") @db.Uuid` |
| `grantedAt` | `DateTime` | Dữ liệu | `@default(now()) @map("granted_at") @db.Timestamptz(6)` |
| `revokedAt` | `DateTime?` | Dữ liệu | `@map("revoked_at") @db.Timestamptz(6)` |
| `reason` | `String` | Dữ liệu | `@db.Text` |
| `admin` | `User` | Quan hệ | `@relation(fields: [adminUserId], references: [id], onDelete: Restrict)` |

Khai báo cấp model:

```prisma
@@index([adminUserId, code, revokedAt])
@@map("admin_permissions")
```

### D. AccountStatusHistory — `account_status_history`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `userId` | `String` | Dữ liệu | `@map("user_id") @db.Uuid` |
| `fromStatus` | `AccountStatus?` | Dữ liệu | `@map("from_status")` |
| `toStatus` | `AccountStatus` | Dữ liệu | `@map("to_status")` |
| `actorType` | `RecordActorType` | Dữ liệu | `@map("actor_type")` |
| `actorUserId` | `String?` | Dữ liệu | `@map("actor_user_id") @db.Uuid` |
| `reason` | `String` | Dữ liệu | `@db.Text` |
| `occurredAt` | `DateTime` | Dữ liệu | `@default(now()) @map("occurred_at") @db.Timestamptz(6)` |
| `user` | `User` | Quan hệ | `@relation(fields: [userId], references: [id], onDelete: Restrict)` |

Khai báo cấp model:

```prisma
@@index([userId, occurredAt])
@@map("account_status_history")
```

### D. AuditLog — `audit_logs`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `actorUserId` | `String` | Dữ liệu | `@map("actor_user_id") @db.Uuid` |
| `action` | `String` | Dữ liệu | `@db.VarChar(120)` |
| `resourceType` | `String` | Dữ liệu | `@map("resource_type") @db.VarChar(100)` |
| `resourceId` | `String` | Dữ liệu | `@map("resource_id") @db.Uuid` |
| `reason` | `String?` | Dữ liệu | `@db.Text` |
| `caseId` | `String?` | Dữ liệu | `@map("case_id") @db.Uuid` |
| `metadata` | `Json` | Dữ liệu | `@default("{}")` |
| `requestId` | `String?` | Dữ liệu | `@map("request_id") @db.VarChar(100)` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `actor` | `User` | Quan hệ | `@relation(fields: [actorUserId], references: [id], onDelete: Restrict)` |

Khai báo cấp model:

```prisma
@@index([actorUserId, createdAt])
@@index([resourceType, resourceId, createdAt])
@@map("audit_logs")
```

### D. OtpChallenge — `otp_challenges`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `email` | `String` | Dữ liệu | `@db.VarChar(320)` |
| `codeHash` | `String` | Dữ liệu | `@map("code_hash") @db.Char(64)` |
| `purpose` | `String` | Dữ liệu | `@db.VarChar(50)` |
| `issuedAt` | `DateTime` | Dữ liệu | `@default(now()) @map("issued_at") @db.Timestamptz(6)` |
| `expiresAt` | `DateTime` | Dữ liệu | `@map("expires_at") @db.Timestamptz(6)` |
| `nextResendAt` | `DateTime` | Dữ liệu | `@map("next_resend_at") @db.Timestamptz(6)` |
| `attempts` | `Int` | Dữ liệu | `@default(0)` |
| `consumedAt` | `DateTime?` | Dữ liệu | `@map("consumed_at") @db.Timestamptz(6)` |
| `invalidatedAt` | `DateTime?` | Dữ liệu | `@map("invalidated_at") @db.Timestamptz(6)` |
| `ipHash` | `String?` | Dữ liệu | `@map("ip_hash") @db.Char(64)` |

Khai báo cấp model:

```prisma
@@index([email, purpose, issuedAt])
@@index([expiresAt, consumedAt, invalidatedAt])
@@map("otp_challenges")
```

### D. OutboxEvent — `outbox_events`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `eventType` | `String` | Dữ liệu | `@map("event_type") @db.VarChar(160)` |
| `eventVersion` | `Int` | Dữ liệu | `@default(1) @map("event_version")` |
| `aggregateType` | `String` | Dữ liệu | `@map("aggregate_type") @db.VarChar(100)` |
| `aggregateId` | `String` | Dữ liệu | `@map("aggregate_id") @db.Uuid` |
| `payload` | `Json` | Dữ liệu | `—` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `availableAt` | `DateTime` | Dữ liệu | `@default(now()) @map("available_at") @db.Timestamptz(6)` |
| `deliveredAt` | `DateTime?` | Dữ liệu | `@map("delivered_at") @db.Timestamptz(6)` |
| `attempts` | `Int` | Dữ liệu | `@default(0)` |
| `lastErrorCode` | `String?` | Dữ liệu | `@map("last_error_code") @db.VarChar(100)` |

Khai báo cấp model:

```prisma
@@index([deliveredAt, availableAt])
@@map("outbox_events")
```

### D. IdempotencyRecord — `idempotency_records`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `actorUserId` | `String` | Dữ liệu | `@map("actor_user_id") @db.Uuid` |
| `operation` | `String` | Dữ liệu | `@db.VarChar(160)` |
| `key` | `String` | Dữ liệu | `@db.VarChar(200)` |
| `requestHash` | `String` | Dữ liệu | `@map("request_hash") @db.Char(64)` |
| `responseStatus` | `Int?` | Dữ liệu | `@map("response_status")` |
| `responseBody` | `Json?` | Dữ liệu | `@map("response_body")` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `expiresAt` | `DateTime` | Dữ liệu | `@map("expires_at") @db.Timestamptz(6)` |

Khai báo cấp model:

```prisma
@@unique([actorUserId, operation, key])
@@index([expiresAt])
@@map("idempotency_records")
```

### D. PersonalLink — `personal_links`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `candidateUserId` | `String` | Dữ liệu | `@map("candidate_user_id") @db.Uuid` |
| `label` | `String` | Dữ liệu | `@db.VarChar(100)` |
| `url` | `String` | Dữ liệu | `@db.VarChar(2048)` |
| `profile` | `CandidateProfile` | Quan hệ | `@relation(fields: [candidateUserId], references: [userId], onDelete: Cascade)` |

Khai báo cấp model:

```prisma
@@index([candidateUserId])
@@map("personal_links")
```

### D. JobAlert — `job_alerts`

| Trường | Kiểu Prisma | Phân loại | Khai báo/ràng buộc |
|---|---|---|---|
| `id` | `String` | Dữ liệu | `@id @default(uuid()) @db.Uuid` |
| `candidateUserId` | `String` | Dữ liệu | `@map("candidate_user_id") @db.Uuid` |
| `keyword` | `String?` | Dữ liệu | `@db.VarChar(160)` |
| `industryKey` | `String?` | Dữ liệu | `@map("industry_key") @db.VarChar(100)` |
| `location` | `String?` | Dữ liệu | `@db.VarChar(160)` |
| `jobTypeKey` | `String?` | Dữ liệu | `@map("job_type_key") @db.VarChar(100)` |
| `workModeKey` | `String?` | Dữ liệu | `@map("work_mode_key") @db.VarChar(100)` |
| `salaryMin` | `Decimal?` | Dữ liệu | `@map("salary_min") @db.Decimal(14, 2)` |
| `createdAt` | `DateTime` | Dữ liệu | `@default(now()) @map("created_at") @db.Timestamptz(6)` |
| `candidate` | `User` | Quan hệ | `@relation(fields: [candidateUserId], references: [id], onDelete: Cascade)` |

Khai báo cấp model:

```prisma
@@index([candidateUserId, createdAt])
@@map("job_alerts")
```

## Phụ lục E. Danh mục ảnh báo cáo có trong repo

Các ảnh trong `docs/baocaolan2/screenshots/` là ảnh ở mốc báo cáo trước, không mặc định có logo mới hoặc dữ liệu cloud thật. File này chỉ chứa liên kết tương đối; để AI chèn hình cần gửi kèm ảnh/thư mục repo. Tiêu đề suy ra từ tên file, cần mở ảnh kiểm tra trước khi viết chú thích nghiệm thu.

| STT | Ảnh | Nội dung theo tên file |
|---|---|---|
| 1 | [01_dang_nhap.png](baocaolan2/screenshots/01_dang_nhap.png) | dang nhap |
| 2 | [02_dang_ky.png](baocaolan2/screenshots/02_dang_ky.png) | dang ky |
| 3 | [03_quen_mat_khau.png](baocaolan2/screenshots/03_quen_mat_khau.png) | quen mat khau |
| 4 | [04_loi_xac_thuc.png](baocaolan2/screenshots/04_loi_xac_thuc.png) | loi xac thuc |
| 5 | [05_ung_vien_kham_pha_viec_lam.png](baocaolan2/screenshots/05_ung_vien_kham_pha_viec_lam.png) | ung vien kham pha viec lam |
| 6 | [06_ung_vien_viec_lam_da_luu.png](baocaolan2/screenshots/06_ung_vien_viec_lam_da_luu.png) | ung vien viec lam da luu |
| 7 | [07_ung_vien_chi_tiet_viec_lam.png](baocaolan2/screenshots/07_ung_vien_chi_tiet_viec_lam.png) | ung vien chi tiet viec lam |
| 8 | [08_ung_vien_nop_don.png](baocaolan2/screenshots/08_ung_vien_nop_don.png) | ung vien nop don |
| 9 | [09_ung_vien_ho_so_ca_nhan.png](baocaolan2/screenshots/09_ung_vien_ho_so_ca_nhan.png) | ung vien ho so ca nhan |
| 10 | [10_ung_vien_danh_sach_don.png](baocaolan2/screenshots/10_ung_vien_danh_sach_don.png) | ung vien danh sach don |
| 11 | [11_ung_vien_chi_tiet_don.png](baocaolan2/screenshots/11_ung_vien_chi_tiet_don.png) | ung vien chi tiet don |
| 12 | [12_ung_vien_danh_sach_phong_van.png](baocaolan2/screenshots/12_ung_vien_danh_sach_phong_van.png) | ung vien danh sach phong van |
| 13 | [13_ung_vien_chi_tiet_phong_van.png](baocaolan2/screenshots/13_ung_vien_chi_tiet_phong_van.png) | ung vien chi tiet phong van |
| 14 | [14_ung_vien_gui_bao_cao.png](baocaolan2/screenshots/14_ung_vien_gui_bao_cao.png) | ung vien gui bao cao |
| 15 | [15_ung_vien_danh_sach_bao_cao.png](baocaolan2/screenshots/15_ung_vien_danh_sach_bao_cao.png) | ung vien danh sach bao cao |
| 16 | [16_danh_sach_cuoc_tro_chuyen.png](baocaolan2/screenshots/16_danh_sach_cuoc_tro_chuyen.png) | danh sach cuoc tro chuyen |
| 17 | [17_phong_chat_1_1.png](baocaolan2/screenshots/17_phong_chat_1_1.png) | phong chat 1 1 |
| 18 | [18_trung_tam_thong_bao.png](baocaolan2/screenshots/18_trung_tam_thong_bao.png) | trung tam thong bao |
| 19 | [19_nha_tuyen_dung_trang_chu.png](baocaolan2/screenshots/19_nha_tuyen_dung_trang_chu.png) | nha tuyen dung trang chu |
| 20 | [20_nha_tuyen_dung_quan_ly_cong_ty.png](baocaolan2/screenshots/20_nha_tuyen_dung_quan_ly_cong_ty.png) | nha tuyen dung quan ly cong ty |
| 21 | [21_nha_tuyen_dung_thong_bao_kiem_duyet.png](baocaolan2/screenshots/21_nha_tuyen_dung_thong_bao_kiem_duyet.png) | nha tuyen dung thong bao kiem duyet |
| 22 | [22_nha_tuyen_dung_danh_sach_tin.png](baocaolan2/screenshots/22_nha_tuyen_dung_danh_sach_tin.png) | nha tuyen dung danh sach tin |
| 23 | [23_nha_tuyen_dung_dang_tin_moi.png](baocaolan2/screenshots/23_nha_tuyen_dung_dang_tin_moi.png) | nha tuyen dung dang tin moi |
| 24 | [24_nha_tuyen_dung_danh_sach_ung_vien.png](baocaolan2/screenshots/24_nha_tuyen_dung_danh_sach_ung_vien.png) | nha tuyen dung danh sach ung vien |
| 25 | [25_nha_tuyen_dung_chi_tiet_don.png](baocaolan2/screenshots/25_nha_tuyen_dung_chi_tiet_don.png) | nha tuyen dung chi tiet don |
| 26 | [26_nha_tuyen_dung_dat_lich_phong_van.png](baocaolan2/screenshots/26_nha_tuyen_dung_dat_lich_phong_van.png) | nha tuyen dung dat lich phong van |
| 27 | [27_nha_tuyen_dung_danh_sach_phong_van.png](baocaolan2/screenshots/27_nha_tuyen_dung_danh_sach_phong_van.png) | nha tuyen dung danh sach phong van |
| 28 | [28_nha_tuyen_dung_chi_tiet_phong_van.png](baocaolan2/screenshots/28_nha_tuyen_dung_chi_tiet_phong_van.png) | nha tuyen dung chi tiet phong van |
| 29 | [29_admin_trang_chu.png](baocaolan2/screenshots/29_admin_trang_chu.png) | admin trang chu |
| 30 | [30_admin_danh_sach_bao_cao.png](baocaolan2/screenshots/30_admin_danh_sach_bao_cao.png) | admin danh sach bao cao |
| 31 | [31_admin_chi_tiet_bao_cao.png](baocaolan2/screenshots/31_admin_chi_tiet_bao_cao.png) | admin chi tiet bao cao |
| 32 | [32_admin_xem_chat_bao_cao.png](baocaolan2/screenshots/32_admin_xem_chat_bao_cao.png) | admin xem chat bao cao |
| 33 | [33_admin_nhat_ky_kiem_toan.png](baocaolan2/screenshots/33_admin_nhat_ky_kiem_toan.png) | admin nhat ky kiem toan |
| 34 | [34_admin_chuyen_giao_cong_ty.png](baocaolan2/screenshots/34_admin_chuyen_giao_cong_ty.png) | admin chuyen giao cong ty |
| 35 | [35_admin_phan_quyen_he_thong.png](baocaolan2/screenshots/35_admin_phan_quyen_he_thong.png) | admin phan quyen he thong |
| 36 | [36_chan_doan_ket_noi.png](baocaolan2/screenshots/36_chan_doan_ket_noi.png) | chan doan ket noi |

Logo hiện tại: [interngo_logo.png](../mobile/assets/branding/interngo_logo.png). Nguồn logo đã được người dùng cung cấp; phiên đã tạo bản tách nền ngoài. Không tuyên bố đã đăng ký nhãn hiệu/quyền sở hữu pháp lý.

## Phụ lục F. Migration, kiểm thử và phân hệ trong source

### F.1. Migrations

| Migration | Nguồn |
|---|---|
| `20261007130000_foundation` | `backend/prisma/migrations/20261007130000_foundation/migration.sql` |
| `20261014160000_realtime_adapter` | `backend/prisma/migrations/20261014160000_realtime_adapter/migration.sql` |
| `20261125093000_chat_messenger_features` | `backend/prisma/migrations/20261125093000_chat_messenger_features/migration.sql` |
| `20261126150000_real_world_ats_enhancements` | `backend/prisma/migrations/20261126150000_real_world_ats_enhancements/migration.sql` |
| `20261126160000_otp_email_verification` | `backend/prisma/migrations/20261126160000_otp_email_verification/migration.sql` |

### F.2. Backend test suites

Danh sách file, không phải bằng chứng toàn bộ test đã chạy lại sau mọi thay đổi.

- `backend/tests/admin-router.test.ts`
- `backend/tests/app.test.ts`
- `backend/tests/applications-router.test.ts`
- `backend/tests/auth-middleware.test.ts`
- `backend/tests/auth-router.test.ts`
- `backend/tests/background-runner.test.ts`
- `backend/tests/catalogs.test.ts`
- `backend/tests/chat-router.test.ts`
- `backend/tests/cloud-config.test.ts`
- `backend/tests/companies-router.test.ts`
- `backend/tests/concurrency.test.ts`
- `backend/tests/config.test.ts`
- `backend/tests/database-health.test.ts`
- `backend/tests/database-tls.test.ts`
- `backend/tests/demo-seed-policy.test.ts`
- `backend/tests/files-router.test.ts`
- `backend/tests/interviews-router.test.ts`
- `backend/tests/jobs-router.test.ts`
- `backend/tests/notification-dispatcher.test.ts`
- `backend/tests/notifications-router.test.ts`
- `backend/tests/otp-upgrade.test.ts`
- `backend/tests/password-reset-mailer.test.ts`
- `backend/tests/password-reset-service.test.ts`
- `backend/tests/profile-router.test.ts`
- `backend/tests/profile-snapshot.test.ts`
- `backend/tests/real-world-ats.test.ts`
- `backend/tests/release-config.test.ts`
- `backend/tests/reports-router.test.ts`
- `backend/tests/runtime-startup.test.ts`
- `backend/tests/scheduler.test.ts`
- `backend/tests/supabase-object-store.test.ts`

### F.3. Mobile test files

- `mobile/test/admin_operations_screen_test.dart`
- `mobile/test/admin_repository_test.dart`
- `mobile/test/api_health_client_test.dart`
- `mobile/test/application_repository_test.dart`
- `mobile/test/application_screens_test.dart`
- `mobile/test/application_snapshot_pdf_test.dart`
- `mobile/test/auth_model_test.dart`
- `mobile/test/auth_repository_test.dart`
- `mobile/test/auth_route_policy_test.dart`
- `mobile/test/auth_screens_test.dart`
- `mobile/test/build_environment_test.dart`
- `mobile/test/candidate_jobs_screen_test.dart`
- `mobile/test/chat_models_test.dart`
- `mobile/test/cloud_cold_start_test.dart`
- `mobile/test/company_image_controls_test.dart`
- `mobile/test/company_management_screen_test.dart`
- `mobile/test/company_repository_test.dart`
- `mobile/test/generate_all_screenshots_test.dart`
- `mobile/test/interview_repository_test.dart`
- `mobile/test/interview_screens_test.dart`
- `mobile/test/job_models_test.dart`
- `mobile/test/otp_screens_test.dart`
- `mobile/test/private_file_client_test.dart`
- `mobile/test/real_world_ats_models_test.dart`
- `mobile/test/report_models_test.dart`
- `mobile/test/snapshot_pdf_page_controls_test.dart`
- `mobile/test/snapshot_pdf_renderer_test.dart`
- `mobile/test/theme_and_skeletons_test.dart`
- `mobile/test/widget_test.dart`

## Phụ lục G. Prompt gợi ý chuyển tài liệu này sang Word

> Hãy biên soạn một báo cáo Word tiếng Việt hoàn chỉnh từ file Markdown này. Giữ nguyên các giới hạn bằng chứng, bảng GAP và policy OPEN. Viết thành các chương có liên kết lập luận, không chỉ chép checklist. Render Mermaid thành hình rõ nét có caption và diễn giải. Dùng bảng phù hợp, đưa API/từ điển dữ liệu dài vào phụ lục. Không bịa thông tin cá nhân, khảo sát, hiệu năng, số test pass hoặc cloud acceptance. Thông tin chưa có dùng placeholder rõ ràng. File Markdown không chứa binary ảnh; nếu thiếu ảnh, để vị trí bổ sung thay vì dựng ảnh giả. Sau khi tạo DOCX, render kiểm tra font tiếng Việt, ngắt trang, bảng tràn lề, caption và mục lục. Báo cáo phải nêu cloud Jobs còn lỗi tại mốc tổng hợp và nguyên nhân chưa xác nhận.

**Kết thúc hồ sơ tổng hợp.** Mọi kết quả xác minh mới phải ghi rõ ngày, môi trường và nguồn, không xóa âm thầm giới hạn cũ mà không có bằng chứng thay thế.
