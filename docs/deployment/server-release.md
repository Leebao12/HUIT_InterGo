# Backend thật và mobile release

## Chuyển API sang Northflank — đã triển khai (Free tier)

Northflank là host hiện tại của backend API/Socket.IO (`interngo-api`, Free tier `nf-compute-10`, region `Europe - West (London)`, auto-deploy từ nhánh `main` của `gibor06/HUIT_InterGo`). PostgreSQL và private Storage (`interngo-private`) đặt tại Supabase (`eygzquplvajtwiiezilo`, region `eu-west-2`). Endpoint public đang chạy: `https://p01--interngo-api--mljgq86n9fcx.code.run/api`. Render (`https://interngo-development.onrender.com/api`) chỉ còn là hồ sơ lịch sử/rollback. Xem [hướng dẫn Northflank](../../deployment/northflank.md).

## Hồ sơ deploy đã ghi nhận ngày 16/10/2026

Tại thời điểm ghi nhận 16/10/2026, sau khi merge PR #3, owner chọn `main` làm nhánh phát hành production. Render service đã đổi source sang `main`; manifest `deployment/render-free.yaml` cũng theo `main`. Auto-deploy giữ tắt, phát hành bằng Manual Deploy sau khi kiểm tra CI. Tên service và URL hiện hữu được giữ để không đổi endpoint trong APK. Trạng thái chuyển đổi mới nhất nằm ở mục đầu trang.

Deploy `dep-db95ef2jnfac73al2q7g` từ commit main `7f749d690a9c4d59617f317baf9ae5307bced6b5` đã **Live / Deploy succeeded**, thời gian deploy 1m15s. CI của commit main đã pass cả Backend và Mobile. Script verify cloud sau deploy xác nhận bốn endpoint health/readiness/catalogs/jobs thành công; không có token người dùng trong lượt kiểm tra này. Các bullet bên dưới giữ lại lịch sử triển khai refactor trước khi chuyển main.

`NODE_ENV=production` vẫn được giữ. `APP_STAGE=development` và consent version `DEVELOPMENT_UNAPPROVED` là trạng thái policy nghiệp vụ còn chờ duyệt, độc lập với tên nhánh phát hành. Không đổi stage hoặc đặt tên consent giả để vượt kiểm tra production. Khi policy đã được chốt, cập nhật environment theo `docs/open-items.md` và nghiệm thu lại.

Owner đã đổi lựa chọn về **miễn phí, cho phép server ngủ** trong lượt implementation. Yêu cầu 24/7 trước đó được thay thế; mục tiêu còn lại là backend thật dùng chung, mobile release trỏ HTTPS, không Auth Emulator, không startup seed demo.

Lịch sử: bản refactor ban đầu triển khai trên nhánh `refactor/production-server`, dựa trên main `d34dc1b`, sau đó merge vào `main` qua PR #3. Giữ nguyên UI/UX và public Job browsing đã merge trên main. Chọn Render Free + Supabase Free PostgreSQL/private Storage + Firebase Spark Auth/FCM thật; không tạo worker trả phí hoặc bật Firebase Blaze.

## Hiện trạng đã quan sát

- Render service đã tồn tại: `interngo-development`, ID `srv-db7shhon74is73dvqdl0`, region Singapore, Free.
- URL service do Render hiển thị: `https://interngo-development.onrender.com`; client API base là `https://interngo-development.onrender.com/api`.
- Deployment cũ `dep-db7shign74is73dvqgj0` từ nhánh deploy / commit `f229eb8` đã FAIL khi startup. Log báo thiếu `DATABASE_URL`, `SUPABASE_STORAGE_KEY`, `BREVO_API_KEY`, `BREVO_SENDER_EMAIL`, `OTP_HMAC_SECRET`. Đây không phải một backend đang healthy.
- Ngày 2026-10-16, owner xác nhận đã đổi database password và cập nhật Render. Đã tải lại dashboard và thấy đủ tên biến database/storage/OTP/Brevo cùng Secret Files `firebase-admin.json`; chỉ sự hiện diện của biến chưa chứng minh giá trị đúng.
- Đã đổi source branch của service sang `refactor/production-server`. Deployment `dep-db8gj3u89jmc73dn7ol0` / `7fc3c64` được hủy để đồng bộ cổng; image, manifest và Render Environment hiện dùng `PORT=10000`, health path `/api/v1/health/ready`. Deployment tiếp theo `dep-db8glb8473hc73et6uqg` / `a0cd922` đã start process nhưng readiness trả 503; log dịch vụ xác nhận Prisma `P1011`, self-signed certificate in certificate chain. Không coi process start là Live.
- Bản sửa TLS đóng gói public CA tải từ Supabase Database Settings và bổ sung `sslrootcert` cùng `sslmode=verify-full` cho hostname PostgreSQL/pooler của Supabase. Không vô hiệu CA/hostname verification. CA và nguồn/fingerprint nằm trong `backend/assets/certificates/`.
- Deployment `dep-db8gqeeq1p3s73db4qk0`, source `13cff994afa4282cf8193cf0bb2e299a2f3a7ca5`, đã **Deploy succeeded / Live** lúc khoảng 00:30 ngày 2026-10-16 (GMT+7). `/api/health`, `/api/v1/health/ready`, `/api/v1/public/catalogs`, `/api/v1/jobs` đều trả 200. Readiness thực thi truy vấn PostgreSQL và kiểm tra runner; startup cũng đã kiểm tra bucket private bằng storage credential runtime.
- Supabase `_prisma_migrations` có hai bản ghi đã finished, không rollback: `20261007130000_foundation` và `20261014160000_realtime_adapter`. SHA-256 của hai file trong nhánh refactor khớp checksum trên cloud. Đã khôi phục nguyên migration transport từ nhánh deploy để giữ lịch sử; runtime vẫn dùng một API instance, không bật PostgreSQL Socket.IO adapter. Chưa chạy schema diff đầy đủ hay nghiệm thu runtime DB role.
- Dashboard Supabase cảnh báo bảng public chưa bật RLS. Đã tắt và lưu **Enable Data API** trong Integrations → Data API; app dùng kết nối PostgreSQL trực tiếp và Storage API, không dùng PostgREST. Không bật lại Data API trước khi khóa grants/RLS cho bảng nghiệp vụ. Cấu hình này không thay thế việc giới hạn quyền runtime DB role.
- Bucket `interngo-private` tồn tại; trong Bucket settings, **Public bucket** tắt, giới hạn 5 MB, MIME `application/pdf`, `image/jpeg`, `image/png`, không có Storage policy. Đây là kiểm chứng cấu hình dashboard; chưa thử upload/download bằng credential runtime.
- Firebase Authentication ban đầu chưa khởi tạo (`CONFIGURATION_NOT_FOUND`). Đã khởi tạo và bật Email/Password trên project `interngo-c0ff3`; console xác nhận **Enabled**, vẫn ở gói Spark. Chưa nghiệm thu đăng ký/login bằng identity thật từ APK. Sau sự cố URL chứa password xuất hiện trong đầu ra kiểm tra giao diện, owner đã xác nhận đổi password/cập nhật Render; không lưu URL đó vào tài liệu/Git.
- Admin đầu tiên đã được owner tạo identity trực tiếp trong Firebase Console rồi bootstrap vào PostgreSQL bằng script có xác minh UID/email. Đối chiếu cloud xác nhận role `ADMIN`, trạng thái `ACTIVE`, một audit `ADMIN_BOOTSTRAPPED`, không có capability được tự động cấp. Firebase ID token từ phiên custom-token tạm đã được API thật chấp nhận: `/api/v1/me` trả 200 và role `ADMIN`. Không đọc/đổi mật khẩu; chưa thao tác login bằng email/password trên APK.
- Firebase Android config production trên máy có client cho `vn.interngo.interngo_mobile`, project `interngo-c0ff3`. File này và config client thực tế được Git ignore.
- Không import các user/file demo trong `.local/migration`; dữ liệu local cũ được giữ nguyên.
- APK production release đã cài trên AVD `Pixel_8` / Android API 35, `emulator-5554`. Luồng xem việc làm công khai tải được từ HTTPS server và hiển thị 0 việc làm, khớp database cloud hiện tại. Đây là kiểm chứng một máy ảo, chưa phải hai thiết bị khác mạng.

## Quy trình Render hiện tại và rollback

Các bước bên dưới ghi lại service Render đang giữ traffic và cách khôi phục cho tới khi Northflank được xác minh. Quy trình tạo service mới nằm ở [deployment/northflank.md](../../deployment/northflank.md).

1. Dùng service Render Free hiện có; kiểm tra source branch là `main`, Dockerfile `backend/Dockerfile`, build context repo root. Manifest ở `deployment/render-free.yaml`. Một API instance phục vụ nhiều điện thoại; không thêm cross-instance adapter hoặc Redis.
2. Điền credentials trực tiếp vào Render Environment/Secret Files; không paste vào Git hoặc chat. Cần DB DSN có TLS, Supabase server storage key, Brevo key/sender và OTP HMAC secret ngẫu nhiên tối thiểu 32 ký tự. Firebase service account JSON đặt trong Secret Files với `GOOGLE_APPLICATION_CREDENTIALS=/etc/secrets/firebase-admin.json`; project phải khớp Firebase client thật.
3. Supabase bucket `interngo-private` phải tồn tại và là private. Runtime từ chối public bucket. Tắt Data API nếu không dùng hoặc khóa grants/RLS của bảng nghiệp vụ để client không bypass quyền backend. Runtime DB role chỉ có quyền cần thiết; dùng role migration riêng cho DDL. Không đưa service role/storage key vào mobile.
4. Kiểm tra schema target và backup trước migration. Cloud hiện đã có cả hai migrations trong nhánh, không chạy lại SQL foundation hoặc reset database. Với migrations mới, dùng `prisma migrate deploy` qua admin image/job có credential riêng hoặc máy operator đã cấu hình cloud DSN; Render Free không có paid pre-deploy/shell. Không migrate trong startup/build. Không chạy seed. Admin đầu tiên được tạo qua `db:bootstrap-admin` với identity thật và xác nhận target, không mật khẩu demo.
5. Runtime dùng `NODE_ENV=production`, `APP_STAGE=development`, `RUN_SCHEDULER=true`, `DB_POOL_MAX=3`, `STORAGE_PROVIDER=supabase`. APP_STAGE chỉ phân biệt shared development, không làm process bật mailer log OTP. Mọi setting policy trong manifest là config development/demo của hệ thống, không phải phê duyệt chính sách production công khai.
6. Deploy commit đã kiểm tra; xác minh `/api/health` và `/api/v1/health/ready`. Readiness gồm PostgreSQL và background runner khi bật. Health process 200 không chứng minh credentials auth/storage/email đúng.
7. Từ máy client chạy `node scripts/verify-cloud.mjs https://interngo-development.onrender.com/api`, rồi nghiệm thu auth, upload/private download, apply/snapshot, chat hai máy khác mạng và restart. Script chỉ đọc dữ liệu, không seed, không tạo/xóa user. Có thể truyền `FIREBASE_ID_TOKEN` qua environment để kiểm tra `/me`; token không được in.

Bootstrap Admin dùng cấu hình operator riêng, xác nhận đúng Firebase project và database cloud, không tải cấu hình emulator vào quá trình cấp tài khoản thật. Script cast kết quả khóa PostgreSQL sang `text` để Prisma pg đọc được kiểu trả về; cho phép tối đa 10 giây để lấy kết nối trước transaction. Khóa transaction và giới hạn chỉ tạo Admin đầu tiên vẫn được giữ nguyên. Cấu hình kết nối tạm đã được xóa sau bootstrap; không lưu service account, DSN hoặc token vào bằng chứng/Git.

Nếu Supabase project pause, resume từ dashboard. Khi Render ngủ, scheduler/FCM cũng dừng; khi thức runner chạy lại theo dữ liệu đến hạn, giữ lease/retry/transaction hiện có. Không ping giả để tuyên bố có uptime 24/7. Không lưu file lâu dài trên Render filesystem.

## Lấy credentials và điền Render (hiện tại/rollback)

Mở [Render Environment của service](https://dashboard.render.com/web/srv-db7shhon74is73dvqdl0/env). Không gửi secrets vào chat.

| Setting | Lấy ở đâu | Lưu ý |
| --- | --- | --- |
| `DATABASE_URL` | Supabase project → Connect → Session pooler, port 5432 | Thay password bằng database password thật, percent-encode ký tự đặc biệt; dùng TLS. Đây là DSN server, không phải Supabase Project URL. Tách role runtime ít quyền sau khi apply migration bằng role DDL riêng. |
| `SUPABASE_STORAGE_KEY` | Supabase Project Settings → API Keys → Legacy keys → `service_role` | Không dùng `anon`/publishable key. Adapter hiện gửi JWT service-role trong Authorization; giữ key ở server. |
| `BREVO_API_KEY` | Brevo → SMTP & API → API Keys → tạo key | Dùng HTTP API key, không dùng SMTP password/key. |
| `BREVO_SENDER_EMAIL` | Brevo → Senders, domains & dedicated IPs → thêm/xác minh sender | Dùng địa chỉ đã được xác minh và còn quota gửi email. |
| `OTP_HMAC_SECRET` | File `.local/secrets/otp-hmac-secret.txt` đã được tạo ngẫu nhiên trên máy | Copy nguyên nội dung vào Render; không đổi secret sau mỗi restart. File được Git ignore, không in giá trị vào log. |
| Firebase Admin JSON | Firebase → Project settings → Service accounts → Generate new private key | Upload vào Render Secret Files tên `firebase-admin.json`; không commit. `GOOGLE_APPLICATION_CREDENTIALS=/etc/secrets/firebase-admin.json` phải trỏ đúng file. |

Ngoài keys, bật Email/Password trong Firebase Authentication và tạo private bucket `interngo-private` trong Supabase Storage nếu chưa có. Điền đủ chưa có nghĩa dữ liệu/schema đã sẵn sàng: kiểm tra target, apply migration, deploy và nghiệm thu API như các bước trên.

Hướng dẫn chính thức: [Supabase connection strings](https://supabase.com/docs/guides/database/connecting-to-postgres), [Supabase API keys](https://supabase.com/docs/guides/getting-started/api-keys), [Firebase Admin setup](https://firebase.google.com/docs/admin/setup), [Brevo API setup](https://developers.brevo.com/docs/getting-started).

## Build release

Config `config/mobile.production.json` hiện dùng Firebase Android options thật và endpoint Render đã quan sát. Sau khi Northflank được xác minh, cập nhật API URL rồi build release mới. Preflight kiểm tra HTTPS/public hostname, không URL credentials/query, không emulator/demo và native options đúng app ID. Chưa có endpoint/config hợp lệ thì không thay bằng localhost.

```powershell
.\scripts\build-release.ps1 -CheckOnly
.\scripts\build-release.ps1
# Hoặc AAB:
.\scripts\build-release.ps1 -Format appbundle
# Chạy trên điện thoại bằng cấu hình cloud:
.\scripts\run-android.ps1 -DeviceId SERIAL
```

- Flavor `production`, mode release, signing riêng; Gradle từ chối release thiếu key.properties/keystore. Không dùng debug signing.
- `mobile/android/key.properties` và `.local/release/interngo-upload.jks` là private artifacts trên máy; chủ dự án cần backup chúng ngoài Git để giữ khả năng cập nhật cùng ứng dụng. Không in password vào log.
- `CHAY_DU_AN.bat` chỉ chạy mobile; không khởi động DB/Node/Firebase Emulator hoặc seed. `TAT_DU_AN.bat` chỉ đóng app trên thiết bị; không tắt server cloud.
- APK nằm trong `mobile/build/app/outputs/flutter-apk/` sau khi build thành công. Có APK chưa chứng minh server đã ready; cả hai phải được nghiệm thu độc lập.

## Bằng chứng bắt buộc trước khi hoàn tất

### Kết quả kiểm tra của nhánh refactor

- Backend build PASS; 27 test files / 149 tests PASS; migration foundation trên PGlite PASS (39 bảng). Đây chưa phải migration lên Supabase.
- Bản sửa TLS ngày 2026-10-16: backend build PASS, 28 test files / 153 tests PASS. Driver pg thực tế tải đúng CA, giữ hostname verification cả khi bật libpq compatibility; password có ký tự được encode vẫn được bảo toàn. Deployment Live và readiness 200 sau bản sửa xác nhận kết nối TLS từ Render hoạt động.
- Sau khi đối chiếu lịch sử cloud, verifier đã được đổi sang áp dụng toàn bộ thư mục migrations theo thứ tự: 2 migrations PASS trên PGlite (40 bảng, gồm bảng transport lịch sử). Hai checksum đã đối chiếu từ bảng `_prisma_migrations` trên dashboard: foundation `c6efb77502e95a28ffda97043a40d8fa5cb375adae37a1a884bb2b00e7c7224c`, realtime `56605379fa8598f30a82f933eb2b38acd8b54a13128d1da8b1a6ab2440b26a85`. Không apply hay import dữ liệu trong lần đối chiếu này.
- Flutter analyze PASS, 67 tests PASS. Build signed APK production release PASS cho ARM32 (18,988,198 bytes), ARM64 (21,333,724 bytes), x86_64 (22,899,419 bytes).
- ARM32 APK qua `apksigner verify`: cert `CN=InternGo, OU=Mobile, O=HUIT, C=VN`, SHA-256 fingerprint `7b193529ac20c8d17bbea7a00732baa018c80156442f0ecfb15960d4eaa57883`; không debug certificate. Package `vn.interngo.interngo_mobile`, minSdk 24, targetSdk 36; không có flag application-debuggable trong badging.
- Đã mở `lib/armeabi-v7a/libapp.so` trong APK và xác minh có URL `https://interngo-development.onrender.com/api` trong compiled Dart artifact.
- Bản APK đã rebuild sau sửa timeout ngày 2026-10-16; SHA-256 hiện tại: ARM32 `5511B87F283E1074FB6F91D74AA2B4DC8B9B902334802C170D4BE2DD290B88A2`, ARM64 `46DC0E93B1BDA2BA9FFB2F8A4DC0942D0FCBDCF67F946FFA4AC12DC78EA4315B`, x86_64 `216085E735B64C6F28C9848080BC56703D34C3679FAF303CDE20836F1E183F54`. ARM64 qua `apksigner verify` với cùng release certificate; x86_64 đã cài lại bằng `adb install -r` và tải được danh mục/jobs từ server thật.
- Lần build đầu crash do JVM thiếu native memory với Gradle heap 8 GiB/metaspace 4 GiB; sau khi giảm heap 2 GiB, metaspace 768 MiB và workers=2, build lại thành công. Không vô hiệu shrinker hoặc chuyển sang debug để vượt gate.
- Flutter analyze PASS và 68 tests PASS sau khi tăng receive timeout API/health lên 90 giây để chờ Render Free thức dậy. Test dùng HTTP server trì hoãn phản hồi 16 giây, vượt ngưỡng timeout cũ; không tự retry các thao tác ghi. Debug manifest bỏ override cleartext cũ gây lỗi manifest merger và kế thừa HTTPS policy từ main.
- Kiểm tra cloud 8/8 PASS: bốn endpoint công khai/readiness trả 200; `/me`, catalogs có bảo vệ và tạo job thiếu auth trả 401; token giả cũng bị từ chối. Public catalogs có 11 lĩnh vực, jobs có 0 bản ghi. Kết quả không chứng minh ghi dữ liệu hoặc xác thực identity thật thành công.
- Source đã push lên `refactor/production-server`; Render dùng source refactor. GitHub Actions đã xác nhận workflow Checks pass cho commit `b94b84b`. Workflow hợp nhất `CI` tiếp tục kiểm tra backend build/tests/migrations, Docker runtime, Flutter analyze/tests và compile APK development bằng placeholder chỉ dùng lúc build. Kết quả theo từng commit được theo dõi trên PR; bản compile kiểm tra không được phát hành thay cho APK production đã ký.
- Backend runtime trên Render giữ SHA `13cff99`; các sửa timeout/manifest mobile và tài liệu sau đó không đổi backend image, không cần redeploy server.
- Bằng chứng cục bộ được Git ignore trong `.local/verification/`: `render-live-13cff99.png`, `firebase-email-password-enabled.png`, `android-release-cloud.png`, `cloud-acceptance.json`. Không lưu credential hoặc token trong các kết quả này.
- Nghiệm thu cloud còn lại: đăng ký/login bằng email/password trên APK, email OTP/reset, upload/download file private, chat/apply và hai thiết bị khác mạng; chưa tuyên bố các luồng này pass. Xác minh Firebase identity và bearer token tới `/me` đã pass cho Admin đầu tiên.

### Các gate còn lại

- Backend build/tests và migration verifier pass; Flutter analyze/tests pass; signed release build pass.
- Deployed source SHA/branch đúng bản refactor, readiness và business endpoints cloud pass.
- Đăng ký/login/reset password, file private, chat/apply, scheduler/outbox thật pass; không seed demo.
- App trên ít nhất hai thiết bị khác mạng dùng cùng dữ liệu khi máy chạy backend local đã tắt; file/dữ liệu vẫn còn sau redeploy.

Nguồn giới hạn gói: [Render Free](https://render.com/docs/free), [Supabase pricing](https://supabase.com/pricing), [Firebase Storage yêu cầu Blaze](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024). Gói miễn phí không cung cấp cam kết vận hành 24/7.
