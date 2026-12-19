# BÁO CÁO GIAI ĐOẠN 2: DỰ ÁN INTERNGO
## HỌC PHẦN: PHÁT TRIỂN ỨNG DỤNG TRÊN THIẾT BỊ DI ĐỘNG (PTUDDD)

> **Tên đề tài:** Xây dựng ứng dụng di động tuyển dụng thực tập sinh và cơ hội việc làm đầu đời InternGo  
> **Nền tảng:** Android-first Mobile App (Flutter) & Backend API Server (Node.js/Express 5/TypeScript)  
> **Cơ sở dữ liệu & Đám mây:** PostgreSQL (Prisma ORM), Socket.IO Realtime, Firebase Auth & Storage  
> **Thư mục báo cáo tập trung:** `docs/baocaolan2/`

---

## 📑 MỤC LỤC BỘ TÀI LIỆU BÁO CÁO LẦN 2

Toàn bộ kết quả thực hiện của 5 yêu cầu đã được biên soạn chi tiết và lưu trữ tập trung tại thư mục này theo cấu trúc khoa học:

1. 🏛️ **[Tài liệu 1: Tổng Quan Kiến Trúc & Phân Tích Toàn Bộ Source Code](01_TONG_QUAN_KIEN_TRUC_VA_SOURCE_CODE.md)**  
   - Báo cáo chi tiết kiến trúc phân tầng (Clean Architecture & Feature-First trên Mobile; Layered Modular trên Backend).
   - Danh mục mã nguồn Backend (45+ REST APIs, middleware xác thực, worker lập lịch ngầm, 28 test suites với 123 bài test).
   - Danh mục mã nguồn Mobile (30+ màn hình Flutter, Riverpod state management, GoRouter declarative routing, 23 test files với 66 bài test).
   - Sơ đồ thực thể cơ sở dữ liệu PostgreSQL với hơn 25 bảng thực thể và cơ chế bất biến dữ liệu (Immutable Snapshots).

2. 📜 **[Tài liệu 2: Báo Cáo Toàn Diện Nghiệp Vụ Hệ Thống (Full Business Specification)](02_BAO_CAO_FULL_NGHIEP_VU_HE_THONG.md)**  
   - Phân tích chi tiết 4 vai trò người dùng: Khách vãng lai (`GUEST`), Ứng viên (`CANDIDATE`), Nhà tuyển dụng (`RECRUITER`), Quản trị viên (`ADMIN`).
   - Đặc tả nghiệp vụ xác thực & đặt lại mật khẩu OTP 6 số qua email Brevo (hạn mức 5 phút, tối đa 5 lần nhập sai, tối đa 3 lần/giờ).
   - Đặc tả nghiệp vụ tìm kiếm, bộ lọc đa tiêu chí, lưu tin và thuật toán gợi ý việc làm (Rule-Based Recommendation Engine).
   - Đặc tả nghiệp vụ hồ sơ năng lực số của ứng viên, tự động sinh bản in PDF Snapshot bằng thư viện `PDFKit`.
   - Máy trạng thái đơn ứng tuyển (`SUBMITTED` ➡️ `REVIEWING` ➡️ `INTERVIEW` ➡️ `HIRED` / `REJECTED` / `WITHDRAWN`).
   - Nghiệp vụ phỏng vấn, ràng buộc thời gian tương lai, chống trùng lịch (half-open intervals), hạn mức dời lịch 2 lần, bảng chấm điểm 5 tiêu chí năng lực (1-5 sao).
   - Nghiệp vụ nhắn tin Realtime 1-1 qua WebSocket Socket.IO và trung tâm thông báo đẩy FCM.
   - Nghiệp vụ điều hành Quản trị viên: Hàng đợi xử lý vi phạm, chế tài cảnh báo/ẩn tin/khóa tài khoản, xem chat vụ việc chỉ đọc, chuyển giao công ty trong 1 transaction và nhật ký kiểm toán toàn hệ thống (`AuditLog`).

3. 👥 **[Tài liệu 3: Kế Hoạch Phân Chia Nhiệm Vụ 4 Thành Viên (Feature Ownership)](03_PHAN_CONG_NGHIEP_VU_4_THANH_VIEN.md)**  
   - Phân chia công việc theo mô hình **Feature-Based Ownership** (Mỗi thành viên làm chủ trọn vẹn 1 chức năng từ Mobile ➡️ Backend ➡️ Database ➡️ Tests).
   - **Thành viên 1**: Xác thực, Phân quyền & Quản trị Hệ thống (`feature/auth-and-admin`).
   - **Thành viên 2**: Khám phá Việc làm & Hồ sơ Ứng viên (CV Số) (`feature/jobs-and-profile`).
   - **Thành viên 3**: Tuyển dụng, Nộp đơn & Phỏng vấn (`feature/recruitment-and-interview`).
   - **Thành viên 4**: Giao tiếp Realtime (Chat), Thông báo & Vận hành CI/CD (`feature/chat-realtime-devops`).
   - Bảng ma trận trách nhiệm RACI và checklist kiểm soát chất lượng 2 bước (Pre-PR Checklist) trước khi hợp nhất code vào nhánh `develop`.

4. 🖼️ **[Tài liệu 4: Danh Mục Hình Ảnh Giao Diện Ứng Dụng (36 Màn Hình)](04_DANH_MUC_HINH_ANH_MAN_HINH.md)**  
   - Tổng hợp danh mục và hiển thị toàn bộ **36 ảnh chụp màn hình ứng dụng** với độ phân giải cao (780 x 1688 px, 2x Pixel Ratio).
   - Được kết xuất trực tiếp từ mã nguồn Flutter với bộ font chuẩn `BeVietnamPro` và hệ thống Material 3 Design System của InternGo.
   - Kèm chú giải chức năng chi tiết cho từng màn hình để các thành viên và giảng viên dễ dàng tra cứu.

5. 📁 **[Thư mục Hình ảnh Màn hình: `screenshots/`](screenshots/)**  
   - Chứa toàn bộ 36 tệp hình ảnh định dạng PNG được đánh số thứ tự từ `01_dang_nhap.png` đến `36_chan_doan_ket_noi.png`.

---

## 🛠️ CÔNG NGHỆ & CÔNG CỤ SỬ DỤNG TRONG DỰ ÁN

| Phân tầng | Công nghệ / Thư viện chính | Vai trò kỹ thuật |
| :--- | :--- | :--- |
| **Mobile Frontend** | Flutter 3.x, Dart 3 | Đa nền tảng (Android-first, Windows, Web) |
| **State Management** | Flutter Riverpod 2/3 | Quản lý trạng thái phân tầng, Dependency Injection |
| **Mobile Routing** | GoRouter 18 | Điều hướng khai báo (Declarative Routing) & RBAC Guard |
| **Typography & Theme** | Google Font BeVietnamPro | Font tiếng Việt chuẩn thẩm mỹ theo Material 3 |
| **Backend Runtime** | Node.js 22 LTS, TypeScript 5 | Nền tảng thực thi server hiệu năng cao |
| **Backend Framework** | Express 5 | Định tuyến và xử lý các yêu cầu HTTP RESTful |
| **Cơ sở dữ liệu** | PostgreSQL 16 | Hệ quản trị cơ sở dữ liệu quan hệ mạnh mẽ |
| **ORM / Database Client**| Prisma ORM 6 | Schema-driven migrations, type-safe database queries |
| **Realtime Engine** | Socket.IO 4 | WebSocket 2 chiều phục vụ chat và thông báo tức thì |
| **Authentication** | Firebase Admin SDK, Firebase Auth | Định danh người dùng, cấp phát và xác thực JWT token |
| **Tài liệu PDF** | PDFKit | Sinh tệp Snapshot CV số tự động tại backend |
| **Email Gateway** | Brevo API | Gửi mã OTP khôi phục mật khẩu qua email |
| **DevOps & CI/CD** | GitHub Actions, Docker, Render | Tự động hóa build, test và phát hành bản build APK |

---

## ✅ TRẠNG THÁI KIỂM THỬ DỰ ÁN HIỆN TẠI

- **Nhánh Git hiện tại:** `main` (trạng thái sạch sẽ, đồng bộ 100% với `origin/main`).
- **Backend Test Suites:** 28/28 test files passed (123 tests).
- **Mobile Test Suites:** 23/23 test files passed (66 tests).
- **Trạng thái biên dịch:** `flutter analyze` 0 warnings/0 errors; `npm run build` không có lỗi cú pháp.
