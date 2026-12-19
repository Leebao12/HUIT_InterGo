# Báo cáo công việc theo phân công 4 thành viên — InternGo

## Danh sách báo cáo

- [Thành viên 1 — Xác thực, phân quyền và quản trị](bao-cao-thanh-vien-1.md)
- [Thành viên 2 — Khám phá việc làm và hồ sơ ứng viên](bao-cao-thanh-vien-2.md)
- [Thành viên 3 — Tuyển dụng, nộp đơn và phỏng vấn](bao-cao-thanh-vien-3.md)
- [Thành viên 4 — Chat realtime, thông báo và CI/CD](bao-cao-thanh-vien-4.md)

## Phạm vi đối chiếu

Các báo cáo được lập từ:

- Bảng phân công trong docs/phan-chia-cong-viec.md và file phân công trong baocaolan2.rar.
- 36 ảnh màn hình được liệt kê trong gói báo cáo.
- Mã nguồn Flutter, backend và Prisma hiện tại.
- Ghi nhận tiến độ/nghiệm thu có ngày trong docs/progress.md và thông tin môi trường ở README.md.

## Cách diễn giải kết quả

- “Có trong mã nguồn” xác nhận repository có màn hình/module/luồng tương ứng; không tự chứng minh mọi tương tác đã chạy được trên môi trường cloud.
- “Đã nghiệm thu local” chỉ dùng khi docs/progress.md ghi rõ kết quả và ngày chạy. Đây là dữ liệu tổng hợp trên môi trường phát triển, không đồng nghĩa staging/production đã được nghiệm thu.
- Checklist đánh dấu hoàn thành trong tài liệu phân công không được dùng thay cho kết quả test/CI mới.
- Tài liệu và ảnh thể hiện phạm vi/ý định giao diện; chúng không xác nhận ai là tác giả của code. Để kết luận đóng góp cá nhân cần xem commit và Pull Request theo người thực hiện.

## Các điểm cần thống nhất trước khi nộp báo cáo

1. **Số thành viên:** yêu cầu hiện tại và file phân công người dùng cung cấp chia 4 thành viên. Tuy nhiên docs/decisions/conflicts.md ghi nhận bối cảnh baseline 3 thành viên. Các báo cáo này theo yêu cầu 4 thành viên hiện tại; nhóm nên xác nhận với giảng viên/bảng phân công chính thức trước khi nộp.
2. **Tên model:** một số tài liệu phân công cũ dùng tên mô hình không khớp schema hiện tại. Báo cáo chi tiết ưu tiên tên model trong backend/prisma/schema.prisma.
3. **Đường dẫn snapshot:** code tạo PDF hồ sơ ứng tuyển nằm tại backend/src/applications/profile-snapshot.ts, không phải backend/src/profile/snapshot-pdf.ts.
4. **Đường dẫn tác vụ nền:** scheduler hiện nằm trong backend/src/worker/scheduler.ts.
5. **Thông báo:** source dispatcher hiện nằm trong backend/src/notifications/outbox.ts; test có tên notification-dispatcher.test.ts.
6. **Cloud storage/database:** README.md hiện mô tả Supabase PostgreSQL và Supabase Storage private; một số tài liệu kiến trúc cũ ghi Neon/Firebase. Cần thống nhất slide theo môi trường đang triển khai và README/runbook đang dùng.
7. **Trạng thái nghiệm thu:** docs/progress.md ghi nhận nhiều luồng được kiểm tra local vào 10/10/2026. README.md ghi một số tích hợp cloud còn cần nghiệm thu vào 16/10/2026, gồm xác thực/login trong APK release, OTP email, private files, apply/chat và nhiều thiết bị. Không gộp hai trạng thái này thành tuyên bố “đã nghiệm thu hoàn toàn”.

## Kết luận chung

InternGo đã có các phân hệ chính trong mã nguồn: khám phá việc làm và hồ sơ ứng viên; xác thực và quản trị; ứng tuyển, tuyển dụng và phỏng vấn; chat, thông báo và vận hành. Các báo cáo cá nhân liên kết phạm vi phân công với các module, màn hình, dữ liệu và bằng chứng nghiệm thu có sẵn, đồng thời nêu các điểm cần xác nhận trước khi báo cáo như kết quả staging, trạng thái CI mới nhất và tên thành viên được phân công chính thức.
