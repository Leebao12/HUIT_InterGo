# Báo cáo chi tiết công việc Thành viên 1

- **Dự án:** InternGo
- **Phân hệ theo phân công 4 thành viên:** Xác thực, phân quyền và quản trị hệ thống
- **Ngày đối chiếu mã nguồn:** 17/10/2026

## 1. Căn cứ và phạm vi báo cáo

Báo cáo đối chiếu bảng phân công 4 thành viên, danh mục ảnh trong gói baocaolan2.rar, mã nguồn hiện có và ghi nhận nghiệm thu trong docs/progress.md. Nội dung mô tả phạm vi chức năng và phần hiện diện trong repository; mã nguồn tự nó không chứng minh cá nhân nào đã viết từng thay đổi. Muốn xác nhận tác giả cần đối chiếu commit hoặc Pull Request.

## 2. Tóm tắt phân hệ

Thành viên 1 phụ trách hai nhóm chức năng:

- Xác thực và điều hướng theo trạng thái đăng nhập/vai trò: đăng nhập, đăng ký, đặt lại mật khẩu bằng OTP, tiếp tục xem việc làm với tư cách khách và trở về đích ban đầu sau khi đăng nhập.
- Tiếp nhận báo cáo và công cụ quản trị: hàng đợi báo cáo, xem chi tiết/chứng cứ, xử lý kiểm duyệt, xem hội thoại vụ việc có kiểm soát, nhật ký kiểm toán, chuyển giao công ty và quản lý quyền tạo Admin.

## 3. Phần Mobile

### 3.1. Đăng nhập và điều hướng

Các màn hình xác thực nằm trong mobile/lib/features/auth/auth_screens.dart; chính sách điều hướng nằm trong mobile/lib/features/auth/auth_route_policy.dart.

- Đăng nhập bằng Firebase Auth và đăng ký ứng viên/nhà tuyển dụng.
- Khôi phục mật khẩu qua luồng yêu cầu OTP và hoàn tất đổi mật khẩu.
- Khách chưa đăng nhập có thể tiếp tục vào luồng xem tin công khai. Khách là trạng thái chưa xác thực, không phải vai trò tài khoản trong cơ sở dữ liệu.
- Sau đăng nhập, ứng dụng điều hướng tới khu vực phù hợp với Candidate, Recruiter hoặc Admin.
- Khi người dùng chưa đăng nhập bấm vào một hành động cần tài khoản, chính sách có thể giữ đường dẫn đích để tiếp tục sau khi xác thực.
- Có màn hình phản hồi lỗi xác thực/phiên để hướng người dùng xử lý thay vì để lỗi không rõ nguyên nhân.

### 3.2. Báo cáo và giao diện Admin

Giao diện gửi báo cáo và theo dõi báo cáo của ứng viên nằm trong mobile/lib/features/reports/report_screens.dart. Các màn hình Admin nằm trong mobile/lib/features/admin/admin_operations_screen.dart, mobile/lib/features/admin/admin_audit_screen.dart và các màn hình vụ việc trong phân hệ reports.

- Ứng viên gửi báo cáo tin tuyển dụng, mô tả lý do và đính kèm chứng cứ nếu có.
- Ứng viên xem lại danh sách và trạng thái các báo cáo đã gửi.
- Admin xem hàng đợi, mở chi tiết, đọc chứng cứ, bắt đầu xem xét, giải quyết hoặc bác bỏ báo cáo.
- Admin có thể xem hội thoại vụ việc ở chế độ chỉ đọc khi có quyền và cung cấp lý do nghiệp vụ.
- Các màn hình khác hỗ trợ điều chuyển công ty, xem audit log, tạo/quản lý Admin và cấp/thu hồi năng lực CAN_CREATE_ADMIN.

## 4. Phần Backend và dữ liệu

Các phần liên quan nằm trong:

- backend/src/auth/router.ts: đăng ký tài khoản, thông tin người dùng hiện tại, yêu cầu và hoàn tất đặt lại mật khẩu.
- backend/src/auth/identity-middleware.ts: xác minh Firebase ID token, đối chiếu người dùng và trạng thái tài khoản.
- backend/src/auth/password-reset-service.ts và backend/src/auth/prisma-otp-store.ts: nghiệp vụ OTP và lưu vòng đời thử thách đặt lại mật khẩu.
- backend/src/reports/router.ts: gửi báo cáo, danh sách của ứng viên và truy vấn hàng đợi/chi tiết phía Admin.
- backend/src/admin/router.ts: kiểm duyệt tin, xử lý báo cáo, khóa tài khoản, chuyển giao công ty, đọc chat vụ việc và audit log.

Các model Prisma hiện hành có liên quan gồm User, OtpChallenge, AdminPermission, AuditLog, JobReport, JobReportHistory, ReportEvidence, ModerationAction và AccountStatusHistory. Các model/permission này là nguồn dữ liệu cho trạng thái tài khoản, báo cáo, chứng cứ, quyền Admin và lịch sử thao tác.

## 5. Luồng nghiệp vụ có thể trình bày

1. Người dùng mở ứng dụng và có thể xem việc làm công khai mà chưa đăng nhập.
2. Khi cần chức năng riêng tư, người dùng đăng nhập hoặc đăng ký; Firebase xác nhận danh tính, backend xác minh ID token và kiểm tra vai trò/trạng thái tài khoản.
3. Ứng viên gửi báo cáo tin vi phạm; backend lưu báo cáo và lịch sử ban đầu.
4. Admin chuyển báo cáo sang xem xét, kiểm tra thông tin/chứng cứ và đưa ra quyết định.
5. Nếu vụ việc cần đọc chat, Admin phải có năng lực phù hợp và lý do truy cập; phần chat trả về ở chế độ chỉ đọc và hành động được ghi nhận.
6. Các hành động quản trị quan trọng được lưu trong AuditLog để truy vết.

## 6. Màn hình trong bộ ảnh

Theo danh mục 36 ảnh, phạm vi liên quan tới Thành viên 1 gồm:

- 01–04: đăng nhập, đăng ký, quên mật khẩu/OTP và lỗi xác thực.
- 14–15: gửi báo cáo và xem báo cáo của ứng viên.
- 29–35: dashboard Admin, hàng đợi/chi tiết báo cáo, chat vụ việc, audit log, chuyển giao công ty và phân quyền Admin.

Ảnh minh họa giao diện; không nên dùng riêng ảnh làm bằng chứng rằng mọi thao tác với backend đã được nghiệm thu.

## 7. Kiểm thử và trạng thái nghiệm thu

Các tệp kiểm thử liên quan hiện có:

- Backend: backend/tests/auth-router.test.ts, backend/tests/admin-router.test.ts, backend/tests/reports-router.test.ts.
- Mobile: mobile/test/auth_route_policy_test.dart, mobile/test/admin_operations_screen_test.dart, mobile/test/admin_repository_test.dart.

docs/progress.md ghi nhận nghiệm thu cục bộ ngày 10/10/2026 cho đăng nhập theo các vai trò, hàng đợi/chi tiết báo cáo, audit log, xử lý kiểm duyệt, khóa tài khoản, chat vụ việc chỉ đọc, chuyển giao công ty và cấp/thu hồi CAN_CREATE_ADMIN. Đây là kết quả được ghi lại cho môi trường local với dữ liệu tổng hợp, không đồng nghĩa đã nghiệm thu staging/production. README hiện tại vẫn yêu cầu xác nhận lại các tích hợp bên ngoài như Firebase/Brevo trước phát hành.

## 8. Khác biệt tài liệu cần lưu ý

- Bảng phân công cũ gọi middleware là auth/middleware.ts; đường dẫn hiện tại là backend/src/auth/identity-middleware.ts.
- Tài liệu gọi các model là Account, AccountPermission và Report. Schema hiện dùng AdminPermission, JobReport, JobReportHistory cùng các model chứng cứ/lịch sử; không nên trình bày tên cũ như tên bảng đang chạy.
- Tài liệu phân công dùng khái niệm Guest như một vai trò. Trong schema, vai trò tài khoản là Candidate, Recruiter và Admin; khách là trạng thái chưa đăng nhập.
- Gói báo cáo dùng phân công 4 người, trong khi docs/decisions/conflicts.md có ghi bối cảnh baseline 3 thành viên. Báo cáo này theo yêu cầu hiện tại và bảng phân công 4 thành viên người dùng cung cấp.

## 9. Lời trình bày ngắn

> “Em phụ trách luồng xác thực và quản trị. Người dùng có thể duyệt tin công khai trước khi đăng nhập; khi dùng chức năng cần tài khoản, backend xác thực danh tính và kiểm tra vai trò. Ở phía quản trị, hệ thống tiếp nhận báo cáo, giới hạn quyền xem dữ liệu vụ việc, hỗ trợ xử lý kiểm duyệt và lưu nhật ký các thao tác nhạy cảm để có thể truy vết.”

## 10. Tệp đối chiếu

- [Phân công công việc](phan-chia-cong-viec.md)
- [Tiến độ và nghiệm thu](progress.md)
- [Auth mobile](../mobile/lib/features/auth/auth_screens.dart)
- [Auth backend](../backend/src/auth/router.ts)
- [Reports backend](../backend/src/reports/router.ts)
- [Admin backend](../backend/src/admin/router.ts)
- [Báo cáo chung các thành viên](bao-cao-thanh-vien.md)
