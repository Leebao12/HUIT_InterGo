# BÁO CÁO TOÀN DIỆN NGHIỆP VỤ HỆ THỐNG INTERNGO (FULL BUSINESS SPECIFICATION)
> **Học phần:** Phát triển ứng dụng trên thiết bị di động (PTUDDD)  
> **Giai đoạn báo cáo:** Báo cáo lần 2  
> **Dự án:** Ứng dụng tuyển dụng thực tập sinh InternGo  

---

## 🎯 I. TỔNG QUAN HỆ THỐNG VÀ 4 VAI TRÒ NGƯỜI DÙNG (ROLES)

InternGo là nền tảng tuyển dụng thực tập sinh thiết kế theo chuẩn bảo mật đa tầng, chia làm 4 vai trò với không gian nghiệp vụ độc lập:

```
                  ┌───────────────────────────────┐
                  │       NGƯỜI DÙNG HỆ THỐNG     │
                  └───────────────┬───────────────┘
                                  │
         ┌────────────────────────┼────────────────────────┐
         ▼                        ▼                        ▼
┌──────────────────┐    ┌──────────────────┐    ┌──────────────────┐
│   KHÁCH VÃNG LAI │    │     ỨNG VIÊN     │    │  NHÀ TUYỂN DỤNG  │
│      (GUEST)     │    │   (CANDIDATE)    │    │   (RECRUITER)    │
└──────────────────┘    └──────────────────┘    └──────────────────┘
                                                           ▲
                                                           │ (Khiếu nại/Duyệt)
                                                ┌──────────┴───────┐
                                                │  QUẢN TRỊ VIÊN   │
                                                │     (ADMIN)      │
                                                └──────────────────┘
```

1. **Khách vãng lai (Guest)**:
   - Được phép xem danh sách tin tuyển dụng công khai, tìm kiếm theo từ khóa, lọc theo ngành nghề / địa điểm / hình thức làm việc.
   - Khi thực hiện các hành động bảo vệ (Lưu tin, Nộp đơn ứng tuyển, Nhắn tin, Tạo hồ sơ), hệ thống tự động lưu vị trí đích (`returnTo`) và yêu cầu Đăng nhập/Đăng ký.
2. **Ứng viên (Candidate)**:
   - Sinh viên hoặc người tìm việc thực tập.
   - Quản lý hồ sơ năng lực số (học vấn, kinh nghiệm, kỹ năng, liên kết cá nhân, tải lên CV PDF).
   - Nộp đơn ứng tuyển thực tập, theo dõi trạng thái hồ sơ, nhận lời mời phỏng vấn, yêu cầu dời lịch hẹn, gửi báo cáo tố cáo vi phạm tin đăng, chat 1-1 với nhà tuyển dụng.
3. **Nhà tuyển dụng (Recruiter)**:
   - Đại diện doanh nghiệp tiếp nhận hồ sơ.
   - Quản lý hồ sơ công ty (thông tin pháp lý, logo, ảnh bìa).
   - Đăng tin và quản lý vòng đời tin tuyển dụng (`DRAFT`, `ACTIVE`, `PAUSED`, `CLOSED`).
   - Tiếp nhận đơn ứng tuyển, xem tệp Snapshot PDF bất biến của ứng viên, chuyển trạng thái duyệt đơn (`SUBMITTED` ➡️ `REVIEWING` ➡️ `INTERVIEW` ➡️ `HIRED` / `REJECTED`).
   - Lên lịch phỏng vấn, theo dõi điểm danh, chấm điểm đánh giá 5 tiêu chí năng lực sau phỏng vấn, ghi chú nội bộ.
4. **Quản trị viên (Admin)**:
   - Vận hành trực tiếp trên cùng ứng dụng Mobile (không tách app web).
   - Kiểm duyệt tin đăng tuyển dụng, xử lý báo cáo vi phạm (`Job Reports`) từ ứng viên với các chế tài: Cảnh báo (`WARNING`), Ẩn tin (`HIDE_JOB`), Khóa tài khoản nhà tuyển dụng (`LOCK_RECRUITER`).
   - Kiểm tra bằng chứng vi phạm và đọc hội thoại chat liên quan vụ việc ở chế độ chỉ xem (`Read-only Case Chat`).
   - Điều chuyển quyền sở hữu doanh nghiệp (`Company Transfer`) bảo lưu toàn bộ lịch sử tuyển dụng và chat.
   - Tra cứu nhật ký kiểm toán hệ thống (`Audit Logs`).
   - Cấp/thu hồi quyền tạo tài khoản Admin (`CAN_CREATE_ADMIN`).

---

## 🛡️ II. CHI TIẾT CÁC PHÂN HỆ NGHIỆP VỤ TRỌNG YẾU

---

### 1. Phân hệ Xác thực, Phân quyền & Quản lý Phiên (Auth & RBAC)

#### A. Đăng ký & Đăng nhập
- Xác thực danh tính thông qua **Firebase Authentication** (Email & Mật khẩu).
- Backend kiểm soát phân quyền (`Role-based Access Control - RBAC`), trạng thái tài khoản (`ACTIVE`, `LOCKED`, `DISABLED`) và dữ liệu nghiệp vụ trong PostgreSQL.
- Mật khẩu yêu cầu độ dài tối thiểu 8 ký tự.
- Khi đăng ký, người dùng bắt buộc chọn vai trò duy nhất: `CANDIDATE` hoặc `RECRUITER`. Vai trò này là **bất biến**, không thể tự ý thay đổi sau khi đăng ký.
- Tài khoản `ADMIN` không thể tự đăng ký từ giao diện công khai mà chỉ được khởi tạo qua script nội bộ an toàn hoặc do một Admin có quyền `CAN_CREATE_ADMIN` cấp phát.

#### B. Quên mật khẩu & Xác thực mã OTP qua Email
- Sử dụng mã OTP 6 chữ số sinh ngẫu nhiên từ Backend, gửi qua dịch vụ email Brevo.
- **Quy tắc an toàn chống tấn công Brute-force & Spam**:
  - Mã OTP có hiệu lực chính xác trong **5 phút**.
  - Tối đa **5 lần nhập sai**; vượt quá số lần mã sẽ bị hủy lập tức.
  - Khoảng cách giữa 2 lần bấm gửi lại mã tối thiểu là **60 giây**.
  - Giới hạn tối đa **3 yêu cầu gửi OTP / 1 giờ / 1 email**.
  - Việc tạo mã OTP mới sẽ tự động vô hiệu hóa mã OTP cũ trước đó.
- Sau khi đặt lại mật khẩu thành công:
  - Cập nhật mật khẩu trên Firebase Auth.
  - Vô hiệu hóa toàn bộ refresh token và phiên làm việc cũ.
  - Yêu cầu người dùng đăng nhập lại từ đầu.

#### C. Khóa tài khoản (Lock Account)
- Khi tài khoản bị Admin khóa (`LOCKED`):
  - Hủy toàn bộ phiên làm việc, từ chối mọi yêu cầu gọi API có token cũ.
  - Ngắt kết nối WebSocket Socket.IO lập tức.
  - Dừng gửi thông báo đẩy (Push Notifications) tới thiết bị.
  - Mở khóa (`ACTIVE`) yêu cầu người dùng phải đăng nhập lại để nhận phiên hợp lệ mới.

---

### 2. Phân hệ Khám phá Việc làm & Bộ lọc Chuyên sâu (Job Discovery)

#### A. Tìm kiếm & Hiển thị tin tuyển dụng
- Tìm kiếm từ khóa theo tiêu đề công việc, tên công ty, mô tả.
- Bộ lọc đa tiêu chí dạng BottomSheet:
  - **Ngành nghề (`industries`)**: Công nghệ thông tin, Thiết kế UI/UX, Marketing, Tài chính...
  - **Hình thức làm việc (`workModes`)**: Trực tiếp (`ONSITE`), Từ xa (`REMOTE`), Linh hoạt (`HYBRID`).
  - **Loại hợp đồng (`jobTypes`)**: Thực tập sinh (`INTERNSHIP`), Fresher.
  - **Địa điểm làm việc**: Lọc theo tỉnh/thành phố.
- Danh mục bộ lọc được nạp động từ endpoint `/api/v1/catalogs/public-browse`.

#### B. Quy tắc hiển thị tin công khai (`Public Job Policy`)
Một tin tuyển dụng chỉ được hiển thị cho Ứng viên khi thỏa mãn **tất cả 4 điều kiện**:
1. Vòng đời tin tuyển dụng: Trạng thái phải là `ACTIVE`.
2. Hạn nộp hồ sơ (`applicationDeadline`): Phải ở thời điểm tương lai.
3. Kiểm duyệt Admin: Trạng thái kiểm duyệt phải là `NORMAL` (không bị ẩn `HIDDEN`).
4. Nhà tuyển dụng quản lý: Tài khoản không bị khóa (`ACTIVE`) và hồ sơ công ty hợp lệ.

#### C. Lưu tin tuyển dụng (Saved Jobs)
- Ứng viên đã đăng nhập có thể đánh dấu lưu/bỏ lưu tin tuyển dụng để xem lại sau.
- Ràng buộc tính duy nhất: 1 Ứng viên + 1 Tin tuyển dụng chỉ có 1 bản ghi lưu tin.

#### D. Thuật toán Gợi ý việc làm (Recommendation Engine)
- Gợi ý hoàn toàn theo **luật tất định (Rule-Based)**, minh bạch, không dùng AI hộp đen.
- Điều kiện khớp tin:
  - Khớp tối thiểu **1 kỹ năng chuyên môn** giữa hồ sơ ứng viên và tin tuyển dụng.
  - Khớp các tiêu chí ưu tiên (ngành nghề, hình thức làm việc, địa điểm) theo toán tử logic **AND**.
  - Tự động loại trừ các tin mà ứng viên **đã nộp đơn**.
  - Sắp xếp theo thứ tự tin mới đăng nhất lên đầu.

---

### 3. Phân hệ Hồ sơ Ứng viên & Sinh CV Số Bất biến (Candidate Profile & Snapshot)

#### A. Hồ sơ ứng viên (Profile)
- Tiêu chí đầy đủ của hồ sơ:
  - Bắt buộc: Thông tin liên hệ (Họ tên, Email, Số điện thoại) + Tối thiểu **1 mục Học vấn** (`Education`) + Tối thiểu **1 Kỹ năng chuyên môn** (`Skill`).
  - Tùy chọn: Kinh nghiệm thực tập, giới thiệu bản thân, địa điểm mong muốn, ảnh đại diện, liên kết cá nhân (GitHub, Portfolio, LinkedIn).
- Mỗi ứng viên quản lý tối đa **1 tệp CV chính (Primary CV)** định dạng PDF, dung lượng tối đa 5MB, lưu trữ bảo mật riêng tư (`Private Object Store`).

#### B. Cơ chế Snapshot hồ sơ bất biến khi nộp đơn (`Application Snapshot`)
- Khi nộp đơn ứng tuyển, ứng viên được chọn:
  1. **Nộp bằng CV PDF tải lên**: Hệ thống sao chép nguyên vẹn luồng byte sang đối tượng Snapshot độc lập.
  2. **Nộp bằng Hồ sơ số điện tử**: Hệ thống tự động kích hoạt thư viện `PDFKit` tại Backend để kết xuất toàn bộ học vấn, kinh nghiệm, kỹ năng thành một bản in PDF Snapshot hoàn chỉnh.
- **Tính bất biến (Immutability)**:
  - Bản ghi Snapshot lưu trữ chính xác thông tin ứng viên và tệp PDF tại thời điểm bấm nút nộp đơn.
  - Mọi chỉnh sửa, cập nhật hoặc xóa hồ sơ/CV của ứng viên sau này hoàn toàn **không ảnh hưởng** đến hồ sơ đã gửi tới nhà tuyển dụng.
  - Bản ghi Snapshot loại trừ các thông tin bảo mật (mật khẩu, Firebase tokens).
- Quyền truy cập tệp snapshot được Backend bảo vệ: chỉ ứng viên sở hữu đơn và nhà tuyển dụng quản lý tin đó mới có quyền tải byte tệp.

---

### 4. Phân hệ Vòng đời Ứng tuyển (Applications State Machine)

Hệ thống quản lý trạng thái đơn ứng tuyển bằng máy trạng thái hữu hạn với 6 trạng thái:

```mermaid
stateDiagram-v2
    [*] --> SUBMITTED : Ứng viên nộp đơn
    SUBMITTED --> REVIEWING : NTD mở xem chi tiết đơn
    SUBMITTED --> WITHDRAWN : Ứng viên rút đơn
    REVIEWING --> WITHDRAWN : Ứng viên rút đơn
    REVIEWING --> INTERVIEW : NTD đặt lịch phỏng vấn
    REVIEWING --> HIRED : NTD tiếp nhận trực tiếp
    REVIEWING --> REJECTED : NTD từ chối
    INTERVIEW --> REVIEWING : Phỏng vấn xong / Hủy hẹn
    REVIEWING --> HIRED : Đạt (Bắt buộc đã chấm điểm)
    REVIEWING --> REJECTED : Không đạt
    HIRED --> [*] : Kết thúc
    REJECTED --> [*] : Kết thúc
    WITHDRAWN --> [*] : Kết thúc
```

#### A. Các quy tắc chuyển đổi trạng thái:
1. **Chống nộp trùng lặp**: Một ứng viên chỉ được có tối đa **1 đơn ứng tuyển đang hoạt động** cho 1 tin tuyển dụng.
2. **Chuyển `SUBMITTED` ➡️ `REVIEWING`**:
   - Chỉ diễn ra khi Nhà tuyển dụng **chủ động bấm mở xem màn hình chi tiết đơn ứng tuyển**.
   - Việc hiển thị danh sách, thông báo hay tải ngầm dữ liệu không làm đổi trạng thái.
3. **Rút đơn ứng tuyển (`WITHDRAWN`)**:
   - Ứng viên chỉ được phép rút đơn khi đang ở trạng thái `SUBMITTED` hoặc `REVIEWING`.
   - Bắt buộc phải chọn mã lý do rút đơn (`reasonCode`). Nếu chọn `OTHER`, bắt buộc phải nhập mô tả chi tiết.
   - Khi đã rút đơn, ứng viên không được phép nộp lại vào chính tin đó.
4. **Điều kiện hoàn tất tuyển dụng (`HIRED` / `REJECTED`)**:
   - Nếu đơn ứng tuyển đã trải qua phỏng vấn và buổi phỏng vấn đã hoàn tất (`COMPLETED`), nhà tuyển dụng **bắt buộc phải gửi Bảng điểm đánh giá (Evaluation)** trước khi được phép bấm Duyệt trúng tuyển (`HIRED`) hoặc Từ chối (`REJECTED`).
5. **Ghi vết lịch sử chuyển đổi**:
   - Mọi thay đổi trạng thái đều được lưu vào bảng `ApplicationStatusHistory` kèm thời gian và ID người thao tác trong một giao dịch cơ sở dữ liệu (`transaction`).

---

### 5. Phân hệ Lịch phỏng vấn & Bảng chấm điểm Đánh giá (Interviews & Evaluation)

#### A. Máy trạng thái Phỏng vấn (Interview State Machine)
Các trạng thái: `PENDING_CONFIRMATION` ➡️ `CONFIRMED` ➡️ `RESCHEDULE_REQUESTED` ➡️ `COMPLETED` / `NOT_HELD` / `CANCELLED`.

#### B. Các ràng buộc nghiệp vụ phỏng vấn:
1. **Ràng buộc thời gian tương lai**:
   - Thời gian bắt đầu phỏng vấn mới hoặc đề xuất dời lịch hẹn bắt buộc phải nằm ở thời điểm tương lai so với giờ hiện tại của hệ thống.
2. **Chống trùng lịch (Non-overlapping Schedules)**:
   - Một đơn ứng tuyển tại một thời điểm chỉ có tối đa 1 lịch phỏng vấn đang hoạt động.
   - Khung giờ phỏng vấn của ứng viên và nhà tuyển dụng được kiểm tra chống xung đột theo khoảng nửa mở `[start, end)`.
3. **Giới hạn dời lịch hẹn**:
   - Ứng viên được gửi tối đa **2 yêu cầu xin dời lịch hẹn** cho mỗi vòng phỏng vấn.
   - Trong thời gian chờ nhà tuyển dụng phản hồi yêu cầu dời lịch, khung giờ phỏng vấn gốc vẫn được giữ chỗ.
4. **Tự động hủy lịch quá hạn (Auto-cancel)**:
   - Nếu lịch phỏng vấn ở trạng thái `PENDING_CONFIRMATION` hoặc `RESCHEDULE_REQUESTED` mà đến giờ bắt đầu ứng viên chưa xác nhận, Scheduler ngầm sẽ tự động chuyển sang `CANCELLED`.
5. **Hoàn tất phỏng vấn (`COMPLETED`)**:
   - Nhà tuyển dụng chỉ được bấm hoàn tất từ thời điểm giờ bắt đầu phỏng vấn trở đi.
   - Sau khi hoàn tất phỏng vấn, đơn ứng tuyển tự động quay lại trạng thái `REVIEWING` để tiếp tục quy trình đánh giá.
6. **Bảng điểm đánh giá 5 tiêu chí năng lực (`Interview Evaluation`)**:
   - Chỉ được tạo sau khi buổi phỏng vấn đạt trạng thái `COMPLETED`.
   - Bắt buộc chấm điểm nguyên từ **1 đến 5 sao** cho đúng **5 tiêu chí chuẩn hóa**:
     1. Kiến thức & Kỹ năng chuyên môn (`technicalScore`)
     2. Kỹ năng giao tiếp (`communicationScore`)
     3. Kỹ năng giải quyết vấn đề (`problemSolvingScore`)
     4. Thái độ & Tác phong làm việc (`attitudeScore`)
     5. Độ phù hợp với vị trí thực tập (`fitScore`)
   - Điểm trung bình được tính bằng trung bình cộng số học.
   - **Tính bảo mật & Bất biến**: Bảng đánh giá sau khi gửi là bất biến. Ứng viên **không có quyền xem** bảng điểm này; chỉ nhà tuyển dụng phụ trách và Admin mới có quyền tra cứu.

---

### 6. Phân hệ Doanh nghiệp & Vòng đời Tin tuyển dụng (Company & Jobs Lifecycle)

#### A. Quản lý doanh nghiệp
- Một nhà tuyển dụng có thể tạo và quản lý nhiều doanh nghiệp; mỗi doanh nghiệp tại một thời điểm có đúng một nhà tuyển dụng sở hữu chính.
- Thông tin doanh nghiệp gồm: Tên pháp lý, ngành nghề, địa chỉ, mô tả, email liên hệ, số điện thoại, mã số thuế, website, ảnh logo và ảnh bìa.

#### B. Vòng đời tin tuyển dụng
Tin tuyển dụng có 5 trạng thái vòng đời độc lập với trạng thái kiểm duyệt:
- `DRAFT`: Bản nháp, đang soạn thảo, chưa công khai.
- `ACTIVE`: Đang tuyển dụng, công khai trên bảng tin, nhận hồ sơ ứng tuyển.
- `PAUSED`: Tạm dừng nhận hồ sơ mới (các hồ sơ đã nộp trước đó vẫn được xử lý bình thường).
- `CLOSED`: Đóng tin vĩnh viễn, không nhận hồ sơ mới.
- `EXPIRED`: Hết hạn nộp hồ sơ. Tác vụ ngầm tự động chuyển các tin có `applicationDeadline < NOW()` sang `EXPIRED`. Tin đã hết hạn không thể mở lại mà phải tạo tin mới.

---

### 7. Phân hệ Giao tiếp Realtime (Chat) & Trung tâm Thông báo (Notifications)

#### A. Chat Realtime 1-1 qua WebSocket Socket.IO
- Mỗi cặp Ứng viên + Tin tuyển dụng có tối đa **1 phòng trò chuyện (Conversation)** duy nhất.
- Cuộc trò chuyện được khởi tạo ngay khi tin nhắn đầu tiên được gửi (có thể nhắn tin trao đổi trước khi nộp đơn).
- Xác thực bảo mật: Socket.IO handshake kiểm tra token Firebase. Server tự động gia nhập đúng phòng chat `conversation_<id>`.
- **Chế độ chỉ đọc (Read-only)**:
  - Phòng chat tự động chuyển sang chế độ chỉ đọc (khóa không cho gửi tin nhắn mới) khi:
    - Đơn ứng tuyển chuyển sang trạng thái kết thúc (`HIRED`, `REJECTED`, `WITHDRAWN`).
    - Tin tuyển dụng bị chuyển sang `PAUSED`, `CLOSED`, `EXPIRED` hoặc bị Admin ẩn (`HIDDEN`).
    - Tài khoản Nhà tuyển dụng bị khóa (`LOCKED`).

#### B. Trung tâm thông báo hệ thống (Notification Center)
- Thông báo In-App: Lưu trữ trong cơ sở dữ liệu, hiển thị danh sách kèm huy hiệu chưa đọc, hỗ trợ lọc theo danh mục (`APPLICATION`, `INTERVIEW`, `CHAT`, `SYSTEM`).
- Đẩy thông báo Cloud Messaging (FCM): Đẩy tức thì đến thiết bị khi có sự kiện quan trọng. Người dùng có thể bật/tắt nhận push theo từng danh mục riêng biệt.

---

### 8. Phân hệ Báo cáo Vi phạm & Điều hành Quản trị viên (Admin Operations)

#### A. Báo cáo vi phạm (Job Reports)
- Ứng viên có thể gửi báo cáo sai phạm cho bất kỳ tin tuyển dụng nào có dấu hiệu bất thường.
- Danh mục lý do: Tin giả mạo (`FAKE_JOB`), Thông tin sai lệch (`MISLEADING_INFO`), Nội dung không phù hợp (`INAPPROPRIATE_CONTENT`), Lý do khác (`OTHER`).
- Ứng viên bắt buộc nhập mô tả chi tiết và có thể đính kèm ảnh bằng chứng vi phạm.

#### B. Xử lý vi phạm của Quản trị viên
- Admin tiếp nhận báo cáo qua hàng đợi (`Admin Queue`), chuyển sang trạng thái xem xét (`REVIEWING`).
- Admin có quyền xem tệp bằng chứng riêng tư và đọc nội dung đoạn chat giữa 2 bên ở chế độ chỉ xem (`Read-only Case Chat`) với lý do hỗ trợ hợp lệ.
- **Các biện pháp chế tài**:
  - `WARNING`: Gửi cảnh báo vi phạm tới nhà tuyển dụng.
  - `HIDE_JOB`: Tạm ẩn tin tuyển dụng khỏi bảng tin công khai.
  - `LOCK_RECRUITER`: Khóa tài khoản nhà tuyển dụng vi phạm.
- Nhà tuyển dụng chỉ nhìn thấy lý do công khai (`publishedReason`), tuyệt đối không được thấy danh tính ứng viên tố cáo hay tệp chứng cứ nội bộ.

#### C. Chuyển quyền sở hữu doanh nghiệp (Company Transfer)
- Khi nhà tuyển dụng nghỉ việc hoặc chuyển giao công tác, Admin có thể thực hiện nghiệp vụ chuyển giao doanh nghiệp sang một nhà tuyển dụng mới.
- Nghiệp vụ thực thi trong **1 giao dịch cơ sở dữ liệu duy nhất**:
  - Chuyển giao toàn bộ tin tuyển dụng, đơn ứng tuyển, lịch phỏng vấn và các cuộc hội thoại chat.
  - Nhà tuyển dụng cũ mất quyền truy cập ngay lập tức; Socket.IO ngắt kết nối phòng chat của người cũ.
  - Nhà tuyển dụng mới được cấp quyền quản lý toàn bộ dữ liệu lịch sử.

#### D. Nhật ký kiểm toán hệ thống (Audit Trail)
- Mọi thao tác nhạy cảm của Admin (Duyệt tin, Ẩn tin, Khóa tài khoản, Mở tài khoản, Xem chat vụ việc, Chuyển quyền công ty, Cấp quyền Admin) đều bắt buộc ghi vào bảng `AuditLog` kèm ID người thực hiện, hành động, ID đối tượng, lý do thao tác và thời gian chính xác.
