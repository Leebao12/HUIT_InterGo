# BÁO CÁO CHI TIẾT CÔNG VIỆC THÀNH VIÊN 2

**Dự án:** InternGo

**Phân hệ:** Khám phá việc làm và Hồ sơ ứng viên (CV số)

**Ngày đối chiếu:** 17/10/2026

## 1. Căn cứ và phạm vi báo cáo

Theo [tài liệu phân chia công việc chi tiết](phan-chia-cong-viec.md#L74), Thành viên 2 phụ trách phân hệ tìm kiếm việc thực tập, xem tin, lưu việc làm và quản lý năng lực/CV ứng viên. Báo cáo này đối chiếu phạm vi đó với mã nguồn Flutter, API backend, Prisma schema và các tệp kiểm thử hiện có.

Các tệp nguồn chứng minh chức năng đang có trong dự án; riêng chúng không chứng minh ai là người viết từng dòng. Vì vậy, phần dưới đây ghi nhận **phạm vi được phân công và phần hiện diện trong mã nguồn**, không kết luận quyền tác giả cá nhân nếu chưa đối chiếu lịch sử commit hoặc Pull Request của từng thành viên.

## 2. Tóm tắt kết quả

Phân hệ TV2 hiện có các phần chính sau:

- Ứng dụng Flutter cho phép khách xem danh sách việc làm công khai; người dùng đã đăng nhập có thêm gợi ý, lưu/bỏ lưu tin và xem danh sách đã lưu.
- Bộ tìm kiếm và lọc theo từ khóa, lĩnh vực, địa điểm, loại công việc và hình thức làm việc; có trang chi tiết tin tuyển dụng.
- Hồ sơ ứng viên gồm thông tin liên hệ, mục tiêu công việc, học vấn, kinh nghiệm, kỹ năng, liên kết cá nhân, ảnh đại diện và CV PDF chính.
- API backend xử lý tìm kiếm, phân trang, gợi ý, lưu tin, danh mục, cập nhật hồ sơ, upload/xóa/tải tệp riêng tư.
- Có mã tạo PDF hồ sơ snapshot và màn hình xem PDF. Tuy nhiên, phần này hiện được triển khai trong module **Ứng tuyển** và chạy khi ứng viên nộp đơn; không nằm tại đường dẫn `backend/src/profile/snapshot-pdf.ts` được ghi trong tài liệu phân công.

## 3. Công việc phía Mobile (Flutter)

### 3.1. Khám phá và tìm kiếm việc làm

Màn hình chính của phân hệ là [`candidate_jobs_screen.dart`](../mobile/lib/features/jobs/candidate_jobs_screen.dart#L28). Màn hình tải danh sách theo trạng thái hiện tại và gọi các luồng dữ liệu khác nhau cho khám phá, gợi ý hoặc việc đã lưu. Khi ở chế độ khám phá, ứng dụng gửi từ khóa cùng lĩnh vực, địa điểm, loại công việc và hình thức làm việc xuống repository; khách chưa đăng nhập vẫn có thể xem danh sách công khai. (Các phần tải/lọc: [dòng 64–87](../mobile/lib/features/jobs/candidate_jobs_screen.dart#L64), giao diện danh sách: [dòng 309–418](../mobile/lib/features/jobs/candidate_jobs_screen.dart#L309)).

Các thao tác lọc gồm:

- Tìm theo vị trí, kỹ năng hoặc tên công ty; tìm kiếm được kích hoạt bằng nút hoặc phím Search trên bàn phím.
- Chọn lĩnh vực từ danh mục backend.
- Nhập địa điểm/tỉnh thành.
- Chọn loại công việc từ danh mục và chọn hình thức làm việc trong BottomSheet.

Các thành phần giao diện tìm kiếm và header nằm tại [`candidate_browse_components.dart`](../mobile/lib/features/jobs/candidate_browse_components.dart#L26), còn thao tác áp dụng bộ lọc ở màn hình danh sách nằm tại [`candidate_jobs_screen.dart`](../mobile/lib/features/jobs/candidate_jobs_screen.dart#L113).

### 3.2. Carousel/banner quảng bá

Màn hình đã có vùng carousel dùng `PageView`, ba slide mẫu, màu xanh theo theme, biểu tượng và chấm báo trang. Đây vẫn là **placeholder**; nội dung mẫu ghi rõ sẽ thay bằng ảnh chiến dịch khi có tài nguyên hình ảnh. ( [`JobPromoCarouselPlaceholder`](../mobile/lib/features/jobs/candidate_browse_components.dart#L223), nội dung mẫu ở [dòng 236–255](../mobile/lib/features/jobs/candidate_browse_components.dart#L236)).

### 3.3. Gợi ý, danh sách đã lưu và chi tiết việc làm

- Với ứng viên đã đăng nhập, màn hình có chuyển đổi Khám phá/Gợi ý. Chế độ danh sách đã lưu cũng được hỗ trợ qua trạng thái `_JobTab.saved` và thuộc tính `showSavedOnly`.
- Thẻ việc làm mở màn hình chi tiết. Chi tiết trình bày mô tả, yêu cầu, địa điểm, hạn ứng tuyển, kỹ năng và lý do phù hợp nếu API trả về.
- Ứng viên có thể lưu hoặc bỏ lưu tin. Khách vẫn xem được chi tiết; nút ứng tuyển hiển thị lời nhắc đăng nhập.

Các luồng này được thể hiện ở [các tab và danh sách](../mobile/lib/features/jobs/candidate_jobs_screen.dart#L342), [nội dung chi tiết](../mobile/lib/features/jobs/candidate_jobs_screen.dart#L538) và [nút ứng tuyển](../mobile/lib/features/jobs/candidate_jobs_screen.dart#L594).

### 3.4. Hồ sơ ứng viên và CV

[`candidate_profile_screen.dart`](../mobile/lib/features/profile/candidate_profile_screen.dart#L15) hiện có biểu mẫu quản lý:

- Họ tên, email, số điện thoại và phần giới thiệu.
- Địa điểm, lĩnh vực mong muốn, trình độ học vấn mong muốn và loại công việc mong muốn.
- Nhiều mục học vấn, kinh nghiệm, kỹ năng và liên kết cá nhân.
- Ảnh đại diện và CV PDF chính.

Màn hình tải hồ sơ, danh mục và kỹ năng cùng lúc rồi điền vào biểu mẫu ([dòng 75–119](../mobile/lib/features/profile/candidate_profile_screen.dart#L75)). Khi lưu, ứng dụng gửi thông tin cơ bản, học vấn, kinh nghiệm, kỹ năng và liên kết tới các API tương ứng; có trạng thái đang lưu và thông báo lỗi/thành công ([dòng 138–195](../mobile/lib/features/profile/candidate_profile_screen.dart#L138)).

Người dùng có thể chọn ảnh đại diện và PDF CV để tải lên; giao diện kiểm tra giới hạn kích thước trước khi gửi, hỗ trợ thay hoặc xóa CV ([upload ảnh](../mobile/lib/features/profile/candidate_profile_screen.dart#L197), [upload CV](../mobile/lib/features/profile/candidate_profile_screen.dart#L232), [khu vực CV](../mobile/lib/features/profile/candidate_profile_screen.dart#L488)). Các lời gọi API được gom trong [`profile_repository.dart`](../mobile/lib/features/profile/profile_repository.dart#L10).

**Lưu ý dữ liệu:** thao tác lưu toàn bộ hồ sơ hiện gửi nhiều request nối tiếp thay vì một request nguyên tử. Mã giao diện đã thông báo rằng một số phần có thể đã được lưu nếu một bước sau thất bại; đây là điểm cần lưu ý khi trình bày luồng lưu hồ sơ ([`_save`](../mobile/lib/features/profile/candidate_profile_screen.dart#L138)).

## 4. Công việc phía Backend và API

### 4.1. Danh sách việc làm, tìm kiếm và gợi ý

Trong [`backend/src/jobs/router.ts`](../backend/src/jobs/router.ts#L243), API danh sách việc làm công khai:

- Tìm từ khóa trên tiêu đề, mô tả và tên công ty.
- Lọc theo địa điểm, lĩnh vực công ty, loại công việc, hình thức làm việc và kỹ năng.
- Phân trang bằng `page`/`pageSize`; kích thước trang tối đa 100.
- Chỉ trả về các tin thỏa điều kiện công khai và trả kèm metadata phân trang.

API `/v1/jobs/recommendations` yêu cầu ứng viên đăng nhập. API đọc kỹ năng và tiêu chí mong muốn từ hồ sơ, lọc tin theo kỹ năng, lĩnh vực, học vấn, loại công việc và địa điểm khi được cấu hình; đồng thời loại các tin ứng viên đã nộp đơn và trả về lý do phù hợp ([dòng 293–360](../backend/src/jobs/router.ts#L293)).

API lưu tin yêu cầu vai trò Candidate, hỗ trợ tạo/xóa lưu tin và trả danh sách đã lưu có phân trang ([dòng 563–608](../backend/src/jobs/router.ts#L563)).

### 4.2. Danh mục bộ lọc

[`backend/src/catalogs/router.ts`](../backend/src/catalogs/router.ts#L11) cung cấp danh mục công khai cho lĩnh vực, loại công việc và hình thức làm việc; endpoint có xác thực trả danh mục cấu hình đầy đủ cho Candidate/Recruiter. Flutter sử dụng các danh mục này để dựng bộ lọc và các lựa chọn trong hồ sơ.

### 4.3. Hồ sơ, kỹ năng và xác thực dữ liệu

[`backend/src/profile/router.ts`](../backend/src/profile/router.ts#L162) có API đọc/cập nhật hồ sơ và các API riêng để thay danh sách học vấn, kinh nghiệm, kỹ năng, liên kết cá nhân. Các route hồ sơ được giới hạn cho Candidate. Backend kiểm tra các khóa danh mục có hợp lệ không, giới hạn/kiểm tra dữ liệu đầu vào, kiểm tra kỹ năng có tồn tại và lưu các nhóm bản ghi liên quan bằng transaction ([cập nhật và kiểm tra danh mục](../backend/src/profile/router.ts#L172), [học vấn/kinh nghiệm/kỹ năng/liên kết](../backend/src/profile/router.ts#L210)).

### 4.4. Upload CV và lưu trữ tệp riêng tư

[`backend/src/files/router.ts`](../backend/src/files/router.ts#L68) tiếp nhận CV PDF cho Candidate. Backend kiểm tra có tệp, giới hạn dung lượng, phần mở rộng/tên MIME và chữ ký nội dung PDF; sau đó lưu vào object store riêng tư, ghi metadata và liên kết CV chính với hồ sơ. API xóa CV cũng xóa metadata/object theo transaction và có xử lý khôi phục object nếu cập nhật dữ liệu thất bại ([dòng 108–141](../backend/src/files/router.ts#L108)).

API đọc tệp kiểm tra quyền theo chủ sở hữu hoặc quan hệ ứng tuyển tương ứng, không trả đường dẫn object riêng tư ra client và đặt cache `private, no-store` ([dòng 204–298](../backend/src/files/router.ts#L204)).

## 5. Cơ sở dữ liệu và mô hình dữ liệu

Các model Prisma liên quan trực tiếp đến phần việc này gồm:

| Nhóm dữ liệu | Model hiện có trong Prisma | Vai trò |
|---|---|---|
| Việc làm | `Job`, `JobSkill`, `JobStatusHistory`, `SavedJob` | Tin tuyển dụng, kỹ năng yêu cầu, lịch sử trạng thái, tin ứng viên lưu |
| Hồ sơ | `CandidateProfile`, `Education`, `Experience`, `Skill`, `CandidateSkill`, `PersonalLink` | Thông tin ứng viên, học vấn, kinh nghiệm, kỹ năng và liên kết |
| Tệp | `StoredFile` | Metadata tệp và liên kết CV/ảnh với người sở hữu |
| Snapshot ứng tuyển | `ApplicationSnapshot` | Snapshot PDF gắn với đơn ứng tuyển |

Định nghĩa nằm trong [`backend/prisma/schema.prisma`](../backend/prisma/schema.prisma#L171), gồm hồ sơ/học vấn/kinh nghiệm/kỹ năng/tệp ở [dòng 171–258](../backend/prisma/schema.prisma#L171), việc làm/lịch sử/kỹ năng/lưu tin ở [dòng 296–373](../backend/prisma/schema.prisma#L296), và snapshot ứng tuyển ở [dòng 398–408](../backend/prisma/schema.prisma#L398).

Danh mục hiện được cung cấp từ cấu hình backend qua `options.catalogs`; trong Prisma schema hiện không có model `Catalog`.

## 6. PDF snapshot: chức năng có thật và vị trí triển khai

Backend có hàm tạo dữ liệu snapshot bất biến và sinh PDF tiếng Việt bằng PDFKit tại [`backend/src/applications/profile-snapshot.ts`](../backend/src/applications/profile-snapshot.ts#L69). Luồng nộp đơn gọi hàm này khi chọn nguồn hồ sơ điện tử; nếu chọn CV chính thì sao chép tệp CV vào khu vực snapshot của đơn ([`applications/router.ts`](../backend/src/applications/router.ts#L310)). Ứng dụng Flutter có màn hình tải và xem PDF snapshot trong [`application_pdf_viewer.dart`](../mobile/lib/features/applications/application_pdf_viewer.dart#L91).

Do vậy, có thể báo cáo chức năng PDF snapshot là phần năng lực/CV số được tích hợp với nộp đơn. Tuy nhiên, theo cấu trúc code hiện tại, không nên ghi rằng nó nằm trong `backend/src/profile/snapshot-pdf.ts` hoặc thuộc riêng màn hình hồ sơ; đường dẫn thực tế nằm trong module `applications`.

## 7. Tệp kiểm thử hiện diện

Các tệp kiểm thử liên quan hiện có:

- Backend: [`jobs-router.test.ts`](../backend/tests/jobs-router.test.ts), [`catalogs.test.ts`](../backend/tests/catalogs.test.ts), [`profile-router.test.ts`](../backend/tests/profile-router.test.ts), [`files-router.test.ts`](../backend/tests/files-router.test.ts), [`profile-snapshot.test.ts`](../backend/tests/profile-snapshot.test.ts).
- Mobile: [`candidate_jobs_screen_test.dart`](../mobile/test/candidate_jobs_screen_test.dart), [`snapshot_pdf_page_controls_test.dart`](../mobile/test/snapshot_pdf_page_controls_test.dart).

Nhìn theo nội dung test, backend có kiểm tra danh sách tin công khai, lọc lĩnh vực, chi tiết tin, quyền đọc hồ sơ, kiểm tra ngày học vấn, xác thực nội dung PDF, lưu/tải/xóa tệp riêng tư và sinh PDF snapshot. Widget test cho màn hình việc làm kiểm tra khả năng đọc tiêu đề ở màn hình hẹp và khách có thể duyệt tin; test PDF kiểm tra nút chuyển trang. [Tài liệu phân công](phan-chia-cong-viec.md#L103) đánh dấu các test chính là hoàn thành, nhưng báo cáo này **không chạy lại test**, do đó không khẳng định trạng thái pass hiện tại.

## 8. Khác biệt cần chỉnh trong tài liệu phân công

Để tài liệu khớp với code hiện tại, nên sửa các mục sau:

1. Đổi đường dẫn `backend/src/profile/snapshot-pdf.ts` thành `backend/src/applications/profile-snapshot.ts`, đồng thời ghi rõ PDF được tạo trong luồng nộp đơn.
2. Cập nhật tên model/tables theo Prisma hiện tại: `Education` thay cho `EducationHistory`, `JobStatusHistory` thay cho `JobHistory`, `StoredFile` thay cho `FileAttachment`; danh mục là cấu hình API chứ không phải model Prisma `Catalog`.
3. Ghi banner/carousel là vùng placeholder chờ bổ sung ảnh, không phải carousel dùng bộ ảnh chiến dịch hoàn chỉnh.
4. Phân biệt checkbox trong checklist tài liệu với kết quả chạy test gần nhất; cần CI hoặc log chạy test để kết luận pass.

## 9. Kết luận dùng cho báo cáo/thuyết trình

Thành viên 2 phụ trách phân hệ giúp sinh viên tìm và chọn cơ hội thực tập, đồng thời xây dựng hồ sơ năng lực để ứng tuyển. Phần việc bao trùm giao diện Flutter, API tìm kiếm/lọc/gợi ý/lưu tin, API hồ sơ và kỹ năng, danh mục dữ liệu, cùng upload CV PDF riêng tư. Dữ liệu hồ sơ được dùng để cá nhân hóa gợi ý; khi ứng viên nộp đơn, hệ thống có thể tạo PDF snapshot từ hồ sơ điện tử hoặc lưu bản sao CV chính cho đơn đó. Phần snapshot đã hiện diện trong dự án nhưng được tổ chức trong module ứng tuyển.
