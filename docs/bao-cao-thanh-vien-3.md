# Báo cáo chi tiết công việc Thành viên 3

- **Dự án:** InternGo
- **Phân hệ theo phân công 4 thành viên:** Tuyển dụng, nộp đơn và phỏng vấn
- **Ngày đối chiếu mã nguồn:** 17/10/2026

## 1. Căn cứ và phạm vi báo cáo

Báo cáo dựa trên bảng phân công 4 thành viên, danh mục ảnh trong gói baocaolan2.rar, mã nguồn hiện tại và các ghi nhận có ngày trong docs/progress.md. Báo cáo xác định phạm vi chức năng trong repository, không khẳng định cá nhân nào là tác giả từng dòng code khi chưa đối chiếu commit/Pull Request.

## 2. Tóm tắt phân hệ

Thành viên 3 phụ trách vòng đời tuyển dụng từ lúc ứng viên gửi đơn tới khi nhà tuyển dụng xử lý hồ sơ và phỏng vấn:

- Ứng viên nộp đơn, xem danh sách/chi tiết, theo dõi lịch sử và bản snapshot hồ sơ.
- Nhà tuyển dụng quản lý công ty và tin tuyển dụng, tiếp nhận hồ sơ, cập nhật trạng thái.
- Hai bên xem và quản lý lịch phỏng vấn; ứng viên xác nhận hoặc đề nghị đổi lịch, nhà tuyển dụng ghi nhận kết quả và đánh giá.
- Tác vụ nền hỗ trợ đóng tin/lịch đã đến hạn theo các quy tắc hiện hành.

## 3. Phần Mobile

### 3.1. Ứng tuyển và theo dõi đơn

Các màn hình nằm trong mobile/lib/features/applications/application_screens.dart; phần tải và hiển thị PDF nằm trong application_pdf_viewer.dart.

- Màn hình Apply tải thông tin cần thiết, cho ứng viên chọn nguồn hồ sơ và gửi đơn.
- Ứng viên xem danh sách đơn và mở chi tiết để theo dõi trạng thái, lịch sử xử lý.
- Có luồng rút đơn với lý do theo các trạng thái được backend cho phép.
- Màn hình snapshot tải PDF qua API được kiểm soát quyền, sau đó hiển thị trong ứng dụng.
- Nhà tuyển dụng xem hộp hồ sơ, mở đơn và gửi quyết định xử lý.

### 3.2. Quản lý công ty và tin tuyển dụng

- mobile/lib/features/company/company_screens.dart quản lý thông tin công ty, ảnh công ty và thông báo kiểm duyệt.
- mobile/lib/features/jobs/recruiter_job_screens.dart liệt kê, tạo/sửa và quản lý trạng thái tin tuyển dụng.
- Giao diện nhà tuyển dụng là đầu vào cho luồng tạo tin; tin chỉ xuất hiện công khai khi thỏa quy tắc trạng thái/kiểm duyệt của backend.

### 3.3. Phỏng vấn

mobile/lib/features/interviews/interview_screens.dart cung cấp danh sách, tạo lịch và chi tiết phỏng vấn cho ứng viên/nhà tuyển dụng:

- Nhà tuyển dụng tạo lịch gắn với đơn ứng tuyển.
- Ứng viên xem và xác nhận lịch; có thể gửi đề nghị đổi lịch hoặc hủy theo chính sách.
- Nhà tuyển dụng ghi nhận tình trạng buổi phỏng vấn, nhập đánh giá và ghi chú nội bộ.
- Kết quả phỏng vấn liên kết với trạng thái xử lý đơn ứng tuyển.

## 4. Phần Backend và dữ liệu

Các module chính:

- backend/src/applications/router.ts: tạo đơn, chống nộp trùng, xem danh sách/chi tiết/snapshot, mở đơn phía nhà tuyển dụng, rút đơn và quyết định xử lý.
- backend/src/applications/profile-snapshot.ts: đóng băng dữ liệu hồ sơ và kết xuất PDF khi nộp đơn bằng hồ sơ điện tử.
- backend/src/companies/router.ts: tạo, đọc, cập nhật thông tin công ty và thông báo kiểm duyệt.
- backend/src/interviews/router.ts: lịch phỏng vấn, xác nhận, đổi lịch, hủy lịch, điểm danh, đánh giá và ghi chú.
- backend/src/worker/scheduler.ts: xử lý các chuyển trạng thái đến hạn; tiến trình nền được điều phối trong module worker.

Các model Prisma hiện có liên quan: Company, RecruiterCompany, Job, JobStatusHistory, Application, ApplicationSnapshot, ApplicationConsentRecord, ApplicationStatusHistory, Interview, InterviewHistory, InterviewEvaluation và InterviewInternalNote.

Một ranh giới quan trọng giữa Thành viên 2 và 3: Thành viên 2 cung cấp hồ sơ/CV đầu vào; mã tạo PDF snapshot hiện đặt trong module applications và được gọi khi gửi đơn. Vì vậy, có thể mô tả đây là tích hợp giữa hồ sơ ứng viên và luồng ứng tuyển, nhưng không nên gán riêng phần tạo PDF cho màn hình hồ sơ.

## 5. Quy tắc nghiệp vụ đáng trình bày

- Đơn ứng tuyển chỉ được tạo khi người dùng đã xác thực và tin đáp ứng điều kiện nhận hồ sơ.
- Backend ngăn đơn trùng và ghi lịch sử thay đổi trạng thái.
- Khi nhà tuyển dụng chủ động mở chi tiết đơn, đơn SUBMITTED có thể chuyển sang REVIEWING theo luồng hiện tại.
- Lịch phỏng vấn phải đáp ứng điều kiện thời gian và không được xung đột với lịch bị giữ chỗ.
- Đề nghị đổi lịch cần đi qua trạng thái chờ xử lý; lịch hiện tại không bị thay thế trước khi đề nghị được chấp nhận.
- Đánh giá gắn với buổi phỏng vấn đã hoàn tất và được lưu theo chính sách hiện hành.
- PDF snapshot giữ thông tin tại thời điểm nộp đơn, độc lập với những chỉnh sửa hồ sơ về sau.

## 6. Màn hình trong bộ ảnh

Danh mục ảnh gán cho phân hệ Thành viên 3:

- 08: nộp đơn.
- 10–13: danh sách/chi tiết đơn và danh sách/chi tiết phỏng vấn của ứng viên.
- 19–28: dashboard nhà tuyển dụng, quản lý công ty, thông báo kiểm duyệt, quản lý tin, hộp hồ sơ, chi tiết đơn, đặt lịch và đánh giá phỏng vấn.

Các ảnh thể hiện mục tiêu giao diện và trạng thái mẫu; riêng luồng thay đổi dữ liệu nên trình bày dựa trên code và kết quả nghiệm thu có ngày.

## 7. Kiểm thử và trạng thái nghiệm thu

Các tệp kiểm thử liên quan hiện có:

- Backend: backend/tests/applications-router.test.ts, backend/tests/companies-router.test.ts, backend/tests/interviews-router.test.ts, backend/tests/scheduler.test.ts.
- Mobile: mobile/test/application_screens_test.dart, mobile/test/company_management_screen_test.dart, mobile/test/interview_screens_test.dart, mobile/test/interview_repository_test.dart.

docs/progress.md ghi nhận nghiệm thu cục bộ ngày 10/10/2026 cho nộp đơn, chặn nộp trùng, lịch sử trạng thái, PDF snapshot, các nhánh đổi lịch/phỏng vấn, đánh giá và quyết định tuyển/từ chối. Các luồng đó dùng dịch vụ local và dữ liệu tổng hợp. Cùng tài liệu nêu rõ toàn bộ thao tác chỉnh sửa công ty và mọi cập nhật hồ sơ/tệp chưa được nghiệm thu đầy đủ trên Android. README ngày 16/10/2026 cũng nói các luồng apply và private file vẫn cần kiểm tra trên môi trường cloud. Vì vậy, cần phân biệt nghiệm thu local đã ghi nhận với staging/production chưa xác nhận.

## 8. Khác biệt tài liệu và chính sách còn mở

- Bảng phân công cũ ghi backend/src/scheduler.ts; đường dẫn hiện tại là backend/src/worker/scheduler.ts.
- Tài liệu phân công mô tả các tên model như ApplicationHistory, InterviewSchedule và Evaluation; schema hiện dùng ApplicationStatusHistory, Interview, InterviewHistory và InterviewEvaluation.
- Bản tạo snapshot trong tài liệu cũ được đặt dưới profile; mã hiện tại nằm ở backend/src/applications/profile-snapshot.ts.
- docs/open-items.md và docs/decisions/conflicts.md ghi nhận một số chính sách/điều khoản vẫn cần chủ dự án chốt. Không nên nói các cấu hình đồng ý chia sẻ dữ liệu hoặc cách phân loại phỏng vấn đã được phê duyệt production nếu chưa kiểm tra cấu hình bàn giao.

## 9. Lời trình bày ngắn

> “Em phụ trách phần ứng tuyển, nhà tuyển dụng và phỏng vấn. Ứng viên gửi hồ sơ và theo dõi trạng thái; nhà tuyển dụng tiếp nhận, xem bản hồ sơ snapshot tại thời điểm ứng tuyển rồi cập nhật tiến độ hoặc lên lịch phỏng vấn. Backend quản lý các chuyển trạng thái và lịch sử để hai phía nhìn thấy cùng một tiến trình.”

## 10. Tệp đối chiếu

- [Phân công công việc](phan-chia-cong-viec.md)
- [Tiến độ và nghiệm thu](progress.md)
- [Luồng ứng tuyển Mobile](../mobile/lib/features/applications/application_screens.dart)
- [API ứng tuyển](../backend/src/applications/router.ts)
- [API phỏng vấn](../backend/src/interviews/router.ts)
- [Báo cáo chung các thành viên](bao-cao-thanh-vien.md)
