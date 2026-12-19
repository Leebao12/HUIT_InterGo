# Báo cáo chi tiết công việc Thành viên 4

- **Dự án:** InternGo
- **Phân hệ theo phân công 4 thành viên:** Chat realtime, thông báo và vận hành CI/CD
- **Ngày đối chiếu mã nguồn:** 17/10/2026

## 1. Căn cứ và phạm vi báo cáo

Báo cáo đối chiếu bảng phân công 4 thành viên, ảnh trong gói baocaolan2.rar, mã nguồn và ghi nhận trong docs/progress.md. Nội dung mô tả chức năng hiện có và vai trò tích hợp; không khẳng định quyền tác giả từng phần nếu chưa xem lịch sử commit/Pull Request.

## 2. Tóm tắt phân hệ

Thành viên 4 phụ trách giúp ứng viên và nhà tuyển dụng tiếp tục liên lạc sau khi kết nối tuyển dụng, nhận thông báo về sự kiện nghiệp vụ và hỗ trợ việc build/triển khai:

- Danh sách hội thoại và phòng chat 1-1.
- Hộp thư thông báo trong ứng dụng, trạng thái đọc và thiết lập nhận Push.
- Socket.IO được xác thực; lịch sử tin nhắn được lưu bền vững trước khi phát sự kiện.
- GitHub Actions kiểm tra backend/mobile và biên dịch APK development.
- Hướng dẫn chạy local, script chạy Android, script dừng dự án và manifest triển khai Render.

## 3. Phần Mobile

### 3.1. Chat

Các màn hình chat nằm trong mobile/lib/features/chat/conversation_list_screen.dart và chat_thread_screen.dart; network/realtime nằm trong chat_repository.dart và chat_socket_service.dart.

- Danh sách hội thoại hiển thị đối tác và trạng thái đọc.
- Khi mở một cuộc hội thoại, app tải thông tin/lịch sử qua REST rồi mở Socket.IO bằng ID token.
- Tin nhắn mới được hiển thị theo sự kiện realtime; khi mất kết nối, giao diện có trạng thái lỗi/kết nối và có thể tải lại lịch sử chuẩn qua API.
- Quyền truy cập được server xác minh theo thành viên hiện tại và quyền sở hữu công ty; người dùng không tự chọn một room bất kỳ để đọc.
- Một số hội thoại trở thành chỉ đọc khi quan hệ tuyển dụng không còn cho phép gửi tin.

### 3.2. Thông báo

mobile/lib/features/notifications/notifications_screen.dart và repository tương ứng cung cấp hộp thư thông báo:

- Tải thông báo của người dùng hiện tại.
- Đánh dấu thông báo đã đọc.
- Xem/cập nhật tùy chọn nhận Push và đăng ký/hủy token thiết bị.
- Thông báo trong ứng dụng và Push là hai kênh khác nhau; Push phụ thuộc cấu hình Firebase và thiết bị.

## 4. Phần Backend, dữ liệu và realtime

- backend/src/chat/router.ts xử lý danh sách hội thoại, lịch sử, gửi tin và trạng thái đã đọc qua REST.
- backend/src/chat/socket.ts xác thực kết nối Socket.IO, kiểm tra trạng thái tài khoản và cấp quyền vào sự kiện/room thuộc sở hữu máy chủ.
- Tin nhắn được lưu qua backend trước khi sự kiện realtime được phát; Socket.IO là kênh phân phối nhanh, không phải nguồn lưu bền vững duy nhất.
- backend/src/notifications/router.ts quản lý hộp thư, tùy chọn và token thiết bị.
- backend/src/notifications/outbox.ts điều phối sự kiện thông báo tồn đọng và retry theo thiết kế hiện tại.
- backend/src/notifications/firebase-push.ts tích hợp Firebase Cloud Messaging.

Các model Prisma liên quan gồm Conversation, ChatMessage, ConversationReadState, Notification, NotificationPreference, DeviceToken và OutboxEvent.

Lưu trữ tệp riêng tư là chức năng giao nhau với phân hệ hồ sơ/tệp: repository có abstraction PrivateObjectStore và adapter Supabase/Firebase. README hiện tại mô tả Supabase Storage private trong cấu hình cloud; tài liệu kiến trúc khác còn nhắc Firebase Storage/Neon. Không nên trình bày một nhà cung cấp như thể toàn bộ tài liệu hiện đã thống nhất.

## 5. Phần CI/CD và môi trường

- .github/workflows/ci.yml chạy kiểm tra migration, build và backend tests; phía mobile chạy Flutter analyze/tests rồi biên dịch APK development.
- Workflow hiện có bước biên dịch APK; cấu hình workflow được kiểm tra chưa cho thấy bước upload/publish artifact, nên không nên nói pipeline tự xuất bản APK nếu chưa có bằng chứng CI tương ứng.
- deployment/render-free.yaml mô tả dịch vụ backend Render.
- README và scripts cung cấp đường chạy local/Android. Các script CHAY_DU_AN.bat, TAT_DU_AN.bat, scripts/run-android.ps1 và scripts/stop-project.ps1 đều tồn tại trong repository.
- Tài liệu triển khai yêu cầu secret ở môi trường backend, không đưa database credential, khóa dịch vụ hoặc Brevo key vào app mobile.

## 6. Màn hình trong bộ ảnh

Danh mục ảnh gán cho Thành viên 4 gồm:

- 16–17: danh sách hội thoại và phòng chat 1-1.
- 18: trung tâm thông báo.
- 36: chẩn đoán kết nối hệ thống.

Ảnh 36 trong gói báo cáo thể hiện trạng thái thiếu API base URL. Khi trình bày cần dùng ảnh chụp mới từ cấu hình demo đã đặt đúng API URL, hoặc nói rõ đó là ảnh trạng thái cấu hình lỗi chứ không phải bằng chứng máy chủ đang chạy.

## 7. Kiểm thử và trạng thái nghiệm thu

Các tệp kiểm thử/kiểm tra liên quan hiện có:

- Backend: backend/tests/chat-router.test.ts, backend/tests/notifications-router.test.ts, backend/tests/notification-dispatcher.test.ts, backend/tests/supabase-object-store.test.ts.
- Mobile: mobile/test/chat_models_test.dart.
- Kiểm tra realtime hai vai trò: backend/scripts/verify-realtime.mjs.

docs/progress.md ghi nhận nghiệm thu cục bộ ngày 10/10/2026: ứng viên gửi tin từ Android, nhà tuyển dụng nhận/đọc tin; Socket.IO hai client và persistence được kiểm tra; hộp thư In-App hiển thị các loại sự kiện và hội thoại đã kết thúc chuyển sang chỉ đọc. Cùng tài liệu ghi rõ gửi Push FCM qua nhà cung cấp bên ngoài chưa được xác minh. Trạng thái này là nghiệm thu local, không thay thế kiểm tra staging/production.

## 8. Khác biệt tài liệu cần lưu ý

- Bảng phân công nhắc backend/src/notifications/notification-dispatcher.ts; file hiện có là backend/src/notifications/outbox.ts. Tên test notification-dispatcher.test.ts không đồng nghĩa source module có cùng tên.
- CI hiện biên dịch APK development, nhưng chưa thấy bước upload artifact trong workflow.
- Tài liệu kiến trúc và README chưa thống nhất hoàn toàn về PostgreSQL/Storage provider; README root hiện nêu Supabase cho cloud, trong khi docs/architecture/system-architecture.md còn ghi Neon/Firebase.
- Firebase Push có trong code nhưng progress doc chưa ghi nhận nghiệm thu delivery bên ngoài.

## 9. Lời trình bày ngắn

> “Em phụ trách chat, thông báo và vận hành. Tin nhắn được backend lưu trước, sau đó phát qua Socket.IO cho người đang kết nối; app tải lại lịch sử qua API khi cần. Hộp thư In-App là nơi xem các sự kiện tuyển dụng, còn Push cần cấu hình Firebase riêng. GitHub Actions kiểm tra và biên dịch bản development để nhóm phát hiện lỗi sớm.”

## 10. Tệp đối chiếu

- [Phân công công việc](phan-chia-cong-viec.md)
- [Tiến độ và nghiệm thu](progress.md)
- [Kiến trúc realtime](architecture/realtime.md)
- [Chat socket backend](../backend/src/chat/socket.ts)
- [Chat API backend](../backend/src/chat/router.ts)
- [CI workflow](../.github/workflows/ci.yml)
- [Báo cáo chung các thành viên](bao-cao-thanh-vien.md)
