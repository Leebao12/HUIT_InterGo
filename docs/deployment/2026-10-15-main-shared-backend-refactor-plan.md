# Plan refactor backend dùng chung từ main

- Ngày: 2026-10-15, Asia/Ho_Chi_Minh.
- Trạng thái lịch sử: DRAFT lúc lập plan. Sau đó owner đưa mục tiêu triển khai thực tế và xác nhận lại dùng miễn phí/có thể ngủ. Implementation trên `refactor/production-server`; xem [trạng thái hiện hành](server-release.md). Các giả định/approval ghi bên dưới mô tả thời điểm lập draft, không thay thế chỉ dẫn mới của owner.
- Baseline đã fetch và kiểm tra: `origin/main` tại `d34dc1bb9c9a15abd73e20cec8f051b80a2385ad` (`merge: integrate UI/UX branch into main`).
- Nhánh chứa plan: `refactor/cloud-backend-plan`, tạo từ `origin/main` ở `351b22a`, sau đó merge cập nhật main `d34dc1b` khi phát hiện remote vừa thay đổi; không force-push.
- Yêu cầu đã xác nhận: ưu tiên miễn phí, chấp nhận server ngủ/cold start; lấy main làm mốc và push lên nhánh `refactor/...` riêng.
- Giả định còn chờ xác nhận: “không dùng Firebase ảo” nghĩa là dùng Firebase Auth/FCM thật. Bỏ toàn bộ Firebase sẽ cần một spec riêng cho thay đổi identity/password reset/push.

## 1. Kết quả cần đạt

Các bản app Android trên nhiều thiết bị, kể cả khác mạng, cùng truy cập một API HTTPS và một bộ dữ liệu trên cloud. Tắt máy tính của người phát triển vẫn đăng nhập, gửi/đọc dữ liệu, upload/xem file và chat được khi dịch vụ cloud sẵn sàng. Thành viên chạy Flutter chỉ cần cấu hình client; không phải khởi động Node, PostgreSQL, Docker hoặc Firebase Emulator trên máy cá nhân.

Đây là môi trường dùng chung cho development/demo trong hạn mức miễn phí. Không cam kết uptime 24/7 hoặc thực thi lịch đúng thời điểm khi server đang ngủ. Cloud shared development vẫn chạy backend với `NODE_ENV=production` để bật kiểm tra cấu hình và tránh ghi OTP vào log.

Phạm vi là refactor cấu hình, runtime, storage adapter, kết nối mobile và quy trình deploy. Giữ hợp đồng `/api/v1`, quyền Candidate/Recruiter/Admin, giao dịch, snapshot bất biến và nghiệp vụ hiện hành. Chưa merge hoặc lấy implementation từ `deploy`, `develop`, `refactor/shared-backend-dev`; các nhánh đó có thay đổi ngoài baseline và chỉ được đánh giá riêng nếu muốn tái sử dụng sau này.

Baseline mới đã có UI/UX và luồng xem việc làm công khai: `GET /api/v1/jobs`, `GET /api/v1/public/jobs/:jobId`, `GET /api/v1/public/catalogs` không cần token; `industry` là bộ lọc mới. Refactor cloud phải giữ hành vi này, không buộc khách đăng nhập để browse, đồng thời vẫn bảo vệ mutation và dữ liệu riêng tư. Các thay đổi UI đã merge trên main được giữ nguyên trong baseline.

## 2. Hiện trạng main đã kiểm tra

| Khu vực | Bằng chứng trong source main | Khoảng thiếu cho dùng chung |
| --- | --- | --- |
| Mobile config | `mobile/lib/core/config/build_environment.dart`: mặc định API `http://10.0.2.2:4000/api`, Auth Emulator bật trong development | Cần profile cloud rõ ràng, HTTPS và Firebase project thật; lỗi cấu hình không được quay về local |
| Launcher | `scripts/run-android.ps1` luôn truyền Auth Emulator; `CHAY_DU_AN.bat` khởi động DB, emulator, API và seed | Cần launcher cloud chỉ chạy client; luồng local thành lựa chọn riêng, seed tách khỏi startup |
| API | `backend/src/server.ts`, Express + Socket.IO; đã có PORT, proxy hops, auth guard, health/readiness | Cần cấu hình deploy, xác thực dependency, lifecycle phù hợp host và cloud acceptance |
| PostgreSQL | `backend/src/db/prisma.ts`, `backend/prisma.config.ts`; Prisma 7 + pg, SQL migration đã commit | Cần DB cloud/TLS, role runtime/migration và connection budget; không đưa DB credential vào mobile |
| Auth/OTP | `backend/src/auth/firebase-admin.ts`, `create-password-reset.ts` đã có đường Firebase thật/Brevo | Cần credential thật, email sender; dùng production runtime, không dùng mailer log OTP |
| File | `backend/src/files/private-object-store.ts` đã có save/copy/stream/delete; `firebase-object-store.ts` là adapter duy nhất | Có ranh giới thay provider sẵn; cần adapter private Storage miễn phí và sửa validation không bắt Firebase bucket khi dùng Supabase |
| Worker | `backend/src/worker.ts` là entrypoint riêng; scheduler/outbox có advisory lock, batch và retry | Render Free không có background worker miễn phí; phải bổ sung chế độ chạy chung API và xử lý bù khi thức |
| Realtime | `backend/src/chat/socket.ts`, mobile `chat_socket_service.dart`; rooms theo user, REST history | Một API instance là đủ cho nhiều client; cần kiểm tra WSS, reconnect và token mới |
| Kiểm tra realtime | `backend/scripts/verify-realtime.mjs` yêu cầu Auth Emulator | Cần cloud smoke script nhận identity thật, không seed/reset ngầm |
| Android | Đã có quyền INTERNET; release đang dùng debug signing trong `mobile/android/app/build.gradle.kts` | Cần cấu hình Firebase Android đúng app ID và signing riêng cho release phân phối |
| Deployment | `docs/deployment/render.md`, `neon.md`, `firebase.md` là hướng dẫn; main chưa có `.github` hoặc deployment manifest | Cần manifest, checks, secret inventory và hướng dẫn vận hành thực thi được |

Git remote đã fetch; mốc đầu tiên là `351b22a`. Khi kiểm tra sau push, phát hiện main tiến lên `d34dc1b`; đã đọc diff API/catalogs/network/OpenAPI, cập nhật nhánh và chạy lại backend build/tests/migration verifier. Những file local không được main track (ví dụ `.local/`, cấu hình Android của các nhánh khác) không phải bằng chứng về main và không thuộc commit plan.

### Kiểm tra baseline đã thực hiện

- `npm ci --no-audit --no-fund`: thành công theo lockfile của main. Đây không phải kết quả security audit.
- `npm run build`: PASS, gồm Prisma generate, TypeScript và sửa import ESM của generated client.
- `npm test -- --reporter=dot`: PASS, 23 test files / 123 tests trên baseline `d34dc1b` (mốc ban đầu `351b22a` đã qua 118 tests).
- `npm run db:verify-migration`: PASS, foundation migration tạo 39 bảng trên PGlite.
- Chưa kiểm tra Flutter/Android hoặc dependency cloud thật trong lượt lập plan này. PGlite và test mocks không chứng minh đã triển khai PostgreSQL/Auth/Storage/FCM thật.

## 3. Kiến trúc miễn phí đề xuất

```mermaid
flowchart LR
    A[Android A - Wi-Fi] -->|HTTPS REST / WSS| API[Render Free: một API instance]
    B[Android B - 4G] -->|HTTPS REST / WSS| API
    A -->|Đăng nhập| AUTH[Firebase Auth thật]
    B -->|Đăng nhập| AUTH
    API -->|Verify token| AUTH
    API --> DB[(Supabase Free PostgreSQL)]
    API -->|Backend kiểm tra quyền| FILES[Supabase private Storage]
    API --> BG[Scheduler + outbox trong process API]
    BG --> DB
    BG --> PUSH[Firebase FCM thật]
    API --> MAIL[Brevo email API]
```

| Thành phần | Đề xuất | Lý do / giới hạn cần thể hiện |
| --- | --- | --- |
| API + Socket.IO | Một Render Free web service, Node 24 | Giữ stack Express hiện có; nhiều thiết bị không đồng nghĩa nhiều API replicas |
| Background | Runner dùng chung logic của worker, bật trong web process | Khi API ngủ thì scheduler/push outbox cũng dừng; thức lại chạy pass xử lý dữ liệu đến hạn và retry |
| Business DB | Supabase Free PostgreSQL, Prisma truy cập từ backend | DB và private files cùng một nhà cung cấp; không thay API bằng PostgREST hoặc chuyển nghiệp vụ xuống Flutter |
| File | Supabase Storage bucket private | Thay adapter qua `PrivateObjectStore`; mobile chỉ đi qua endpoint file có kiểm tra quyền |
| Identity/push | Firebase Spark Auth email/password + FCM thật, giả định chờ xác nhận | Tránh viết lại đăng nhập, token và password reset; không cần Firebase Storage trong cloud profile |
| Email reset mật khẩu | Giữ adapter Brevo qua HTTPS | Cần xác nhận quota/sender của tài khoản trước acceptance; không giả định SMTP có thể dùng trên Render Free |

Thông tin gói đã tra tài liệu chính thức ngày 2026-10-15: Render Free ngủ khi không có traffic và mất file ghi trên filesystem khi restart; chỉ dùng external DB/object storage. Supabase Free có 500 MB database, 1 GB file storage và có thể pause sau một tuần không hoạt động. Cloud Storage for Firebase yêu cầu Blaze, nên không chọn cho phương án này. Quota và điều kiện tài khoản phải được kiểm tra lại khi provision; không tự bật nâng cấp trả phí.

Nguồn: [Render Free](https://render.com/docs/free), [Supabase pricing](https://supabase.com/pricing), [Firebase Storage billing requirement](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024), [Firebase pricing](https://firebase.google.com/pricing).

### Quyết định và giả định

- P1 — Đã xác nhận: miễn phí và chấp nhận cold start. Cần review thêm hệ quả scheduler/FCM bị trễ; đây không phải cam kết được người dùng duyệt riêng.
- P2 — Đề xuất: Render Free + Supabase DB/Storage + Firebase Auth/FCM. Chưa provision tài khoản hoặc xác nhận quota còn trống.
- P3 — Giả định: giữ Firebase thật cho identity/push. Nếu yêu cầu bỏ Firebase, dừng triển khai phần identity theo plan này và đặc tả lại token, liên kết user, reset mật khẩu và push.
- P4 — Đề xuất: một API replica trong đợt này. Chưa thêm Redis hoặc Socket.IO adapter giữa nhiều replica vì không cần cho nhiều client.
- P5 — Đề xuất: môi trường cloud mới có tập dữ liệu kiểm thử riêng; dữ liệu local cũ được giữ nguyên. Chỉ chuyển dữ liệu đã kiểm kê, có manifest và phương án đối chiếu.
- P6 — Chưa chốt: tài khoản/project/region thật, sender email, endpoint và các policy production còn mở trong `docs/open-items.md`.

## 4. Acceptance criteria và cách chứng minh

| AC | Kết quả có thể nghiệm thu | Bằng chứng yêu cầu | Bước |
| --- | --- | --- | --- |
| AC-01 | Hai thiết bị khác mạng dùng cùng HTTPS endpoint khi máy lập trình đã tắt | A tạo dữ liệu; B tải lại thấy cùng ID/nội dung; không LAN IP, adb reverse hoặc local port | 1, 5, 6, 7 |
| AC-02 | Đăng ký/đăng nhập/reset mật khẩu dùng dịch vụ thật, token sai hoặc user bị khóa bị từ chối | Kiểm thử Firebase project thật, email thật, 401/403 và revoked-session | 1, 2, 5, 7 |
| AC-03 | Dữ liệu/file vẫn còn sau restart/redeploy | Ghi Job/profile/chat/file; restart; đọc lại cùng ID/hash; file không nằm trên Render disk | 3, 6, 7 |
| AC-04 | File riêng tư và snapshot không lộ sang user khác | Upload/copy/stream/delete contract tests, kiểm tra snapshot hash; truy cập trái quyền bị chặn và bucket không public | 2, 3, 7 |
| AC-05 | Chat hai chiều hoạt động; mất kết nối rồi reconnect lấy đủ history | Hai máy gửi/nhận WSS, refresh token và REST refetch; request retry không tạo message/application trùng | 4, 5, 7 |
| AC-06 | Tác vụ nền xử lý bù sau sleep/restart, không mất outbox hoặc đổi trạng thái hai lần | Seed fixture đến hạn trên test cloud có chủ đích; sleep/wake, kiểm tra history, retry/lease và backlog | 2, 4, 6, 7 |
| AC-07 | Thành viên chạy app mà không khởi động backend/emulator local | Một config client được tài liệu hóa; launcher cloud không gọi PostgreSQL, Node server, Firebase emulator hoặc seed | 5, 7 |
| AC-08 | Cloud thiếu cấu hình thiết yếu bị phát hiện; secrets không vào Git/app | Negative config tests, scan đúng diff/artifact; health không thay thế readiness; runtime role không có DDL | 2, 6, 7 |
| AC-09 | Có cách triển khai/khôi phục mà không làm mất dữ liệu đang dùng | Build/tests, migration target check, backup/restore thử, deploy đúng SHA và rollback hướng dẫn thực thi được | 1, 2, 6, 7 |

## 5. Kế hoạch thực hiện — 7 bước

### Bước 1 — Chốt spec cloud và ADR amendment trên baseline main

- Đóng băng hợp đồng API/nghiệp vụ hiện tại, gồm public browse mới của main, và liệt kê project identifiers, biến client/server, dịch vụ cần provision; ghi rõ endpoint chưa có cho đến khi kiểm tra thật.
- Chốt P2/P3, phạm vi dữ liệu cần chuyển và hệ quả tác vụ nền trễ. Vì ảnh hưởng auth integration và dữ liệu, tạo spec được duyệt trước implementation; plan này không tự duyệt spec.
- Viết amendment cho ADR-002 (thêm chế độ worker trong API), ADR-005 (mở rộng provider nhưng giữ private streaming) và ADR-019 (thêm Supabase private adapter); cập nhật docs architecture/deployment liên quan trong cùng thay đổi implementation.
- Chọn region phù hợp và phân biệt shared development với production sau này. Không suy ra policy nghiệp vụ từ default local.
- Đầu ra: spec, danh sách quyết định được duyệt, cấu hình mẫu placeholder và ma trận AC không còn xung đột.

### Bước 2 — Chuẩn hóa runtime/config và kết nối DB cloud

- Sửa `backend/src/config/env.ts`, `backend/src/db/prisma.ts`, `backend/prisma.config.ts`, `.env.example`; thêm các mẫu config client/server tách biệt trong `config/`.
- Tách deployment profile khỏi `NODE_ENV`; cloud shared dev dùng production validation. Chặn emulator host và demo project trong cloud profile, kiểm tra credential/project/bucket theo provider được chọn. Không yêu cầu Firebase Storage bucket khi chọn Supabase.
- Runtime `DATABASE_URL` dùng TLS có xác minh certificate, pool nhỏ; migration dùng `MIGRATION_DATABASE_URL` riêng nếu cần và không lọt vào client. Dùng direct hoặc session pooler cho baseline; xác minh transaction/advisory lock. Không chọn transaction pooler chỉ dựa trên tên URL.
- Tạo role runtime ít quyền và role migration riêng; khóa đường truy cập Supabase Data API tới bảng nghiệp vụ (tắt Data API nếu không dùng hoặc thu hồi grants/đặt chính sách tương đương và kiểm tra truy cập anon/authenticated). Mọi quyền nghiệp vụ vẫn do backend quyết định.
- Duy trì fail-closed cho catalog, consent, evidence limits và các policy đang OPEN. Cấu hình đúng `TRUST_PROXY_HOPS` theo đường proxy thực tế, kiểm thử IP spoofing/rate limit; không đoán hop count.
- Đầu ra: config tests thiếu/sai provider/TLS/secret/emulator, migration chạy trên test DB thật và kiểm tra transaction/unique constraints.

Tham khảo: [Prisma trên Supabase](https://supabase.com/docs/guides/database/prisma), [quyền truy cập Supabase Data API](https://supabase.com/docs/guides/api/securing-your-api).

### Bước 3 — Thêm Supabase private object store

- Thêm `backend/src/files/supabase-object-store.ts`, giữ interface `private-object-store.ts`; chọn adapter tại `backend/src/server.ts` theo cấu hình.
- Thêm dependency storage SDK phù hợp, khóa trong `package-lock.json`; server giữ secret/service credential, mobile không nhận key này.
- Triển khai đủ save/copy/openReadStream/delete; giữ object path opaque, `private, no-store`, streaming lỗi đúng hợp đồng. Snapshot copy tạo object riêng, không trỏ lại CV có thể sửa.
- Bucket private, không cấp public URL cho CV/evidence. Backend kiểm tra quyền bằng Postgres trước khi đọc byte; service credential bypass RLS nên không được dựa vào RLS thay cho quyền trong API.
- Không lưu file lâu dài trên filesystem Render; bounded memory/stream phù hợp hạn mức RAM. Test file lỗi, copy lỗi, object thiếu, cleanup sau DB rollback và truy cập trái quyền.
- Đầu ra: adapter contract tests + upload/xem CV/snapshot/evidence thật sau redeploy.

Tham khảo: [Supabase Storage access control](https://supabase.com/docs/guides/storage/security/access-control).

### Bước 4 — Đưa scheduler/outbox vào vòng đời API miễn phí

- Refactor vòng lặp từ `backend/src/worker.ts` thành runner dùng lại, ví dụ `backend/src/worker/background-runner.ts`; giữ entrypoint worker độc lập cho local hoặc host trả phí.
- API bật runner qua cấu hình, không có import side effect hoặc hai nơi cùng tự khởi động. Giữ nguyên transaction, advisory lock, bounded batch, outbox lease/retry và điều kiện chuyển trạng thái.
- Chạy pass khi DB sẵn sàng lúc startup và định kỳ khi process sống; exception được log an toàn và retry có giới hạn. SIGTERM dừng vòng lặp, chờ pass có thời hạn rồi đóng socket/HTTP/DB đúng thứ tự.
- Quan sát last successful pass, backlog và failure qua log/health không chứa secrets. Mô tả rõ lúc ngủ không có SLA scheduler hoặc FCM; khi thức phải drain backlog có giới hạn, không quét toàn DB một lần.
- Kiểm tra API vẫn từ chối thao tác đã quá deadline bằng thời gian hiện tại, kể cả scheduler chưa sửa persisted status; ghi test cho luồng bị ảnh hưởng nếu thiếu guard.
- Test timers không tạo vòng chạy chồng, lỗi/restart không mất event, retry không nhân đôi business history. Không thêm dịch vụ cron/worker trả phí hoặc ping giả để né sleep.
- Đầu ra: một service chạy API/Socket.IO/background runner, đáp ứng AC-05/06 trong giới hạn sleep đã công bố.

### Bước 5 — Mobile và launcher chuyển sang cloud mặc định

- Sửa `mobile/lib/core/config/build_environment.dart`, `mobile/lib/main.dart`, `scripts/run-android.ps1`, `CHAY_DU_AN.bat`, `scripts/stop-project.ps1`; tách launcher local có tên rõ ràng.
- Có profile cloud/local rõ ràng và config client mẫu gồm API HTTPS `/api`, Firebase client options và emulator=false. Cloud không fallback `10.0.2.2`, localhost, LAN hoặc `demo-*` khi thiếu cấu hình.
- Xác nhận Firebase Android app ID và options/Google config trùng project; kiểm tra FCM bằng cấu hình Android thực tế. Giữ credential Admin, DB password, storage key và Brevo key ở server.
- Sửa `mobile/lib/core/network/api_client.dart` và health/diagnostic UI cho cold start: hiển thị đang kết nối, có retry/cancel và timeout hữu hạn phù hợp đo thực tế. Chỉ tự retry đọc/health; mutation chỉ retry với cùng idempotency key khi hợp đồng cho phép.
- Kiểm tra `mobile/lib/features/chat/chat_socket_service.dart` reconnect dùng token còn hiệu lực, không trộn path `/api` với `/socket.io`, refetch history sau reconnect, deduplicate bằng message ID.
- Cloud launcher chỉ configure/check/run mobile; không cài hoặc start backend trên mỗi lần chạy, không seed. Local vẫn opt-in và giữ seed guard ADR-026.
- APK test có thể dùng debug signing cho thiết bị nhóm; trước release phân phối dùng signing riêng và cấm debug signing trong release, cập nhật `mobile/android/app/build.gradle.kts` cùng `.gitignore` để bảo vệ keystore/cấu hình thật.
- Đầu ra: mobile config/reconnect tests, Flutter analyze/tests và APK cài được trên hai thiết bị khác mạng.

### Bước 6 — Đóng gói deploy và đường chuyển dữ liệu có kiểm soát

- Thêm `deployment/render-free.yaml` (đường dẫn đề xuất), cấu hình Node 24, root/build/start/PORT/health phù hợp repo; không chỉ set root=backend rồi làm mất `config/` cần thiết. Chọn native build hoặc Docker sau khi kiểm tra artifact; không thêm cả hai nếu không cần.
- Build dùng lockfile và `npm run build`; start dùng compiled `node dist/server.js`, không chạy tsx từ devDependencies trên production. Assets PDF/font, generated Prisma client và migration scripts phải hiện diện trong artifact.
- Render Free không hỗ trợ paid pre-deploy command: thêm release workflow chạy migration có target check/concurrency lock trước khi kích hoạt đúng SHA, hoặc operator job có cùng kiểm tra. Không migrate trong build và không auto-migrate từ từng API startup. Tắt auto-deploy nhánh nếu nó có thể vượt qua bước migration/check.
- Thêm `.github/workflows/checks.yml` cho backend build/test/migration verification và Flutter analyze/tests; secrets chỉ cho environment triển khai, không cấp cho PR không tin cậy. Deploy bằng thao tác rõ ràng sau approval, chưa nối auto-deploy vào main trong lượt này.
- Kiểm kê Postgres, Auth identities/UID, Storage objects và metadata. Tạo backup có manifest, row counts và file hashes ngoài Git; giữ source nguyên trạng. Nếu chuyển dữ liệu cũ, chọn một cửa sổ ngừng ghi hoặc cơ chế đồng bộ delta để counts/checksums có ý nghĩa.
- Restore thử vào môi trường test, chạy migration theo đúng trạng thái schema (DB đã có migration history không bị tạo lại). Không chạy `db:seed` local lên Firebase thật hoặc cloud DB. Bootstrap admin dùng command hiện có, tài khoản riêng và xác nhận target.
- Nếu cần chuyển identities emulator: UID trong Postgres phải khớp identity thật; chỉ import khi định dạng/hash được provider hỗ trợ và đã thử. Nếu phải tạo lại/reset mật khẩu thì lập mapping UID và quy trình riêng, không giả định mật khẩu emulator sẽ chuyển được.
- Upload file đủ bytes và đối chiếu StoredFile/objectPath/hash trước cutover; cập nhật metadata có giao dịch khi cần. Dữ liệu cũ không có đủ object/identity là lỗi migration cần xử lý, không bỏ qua.
- Rollback API về SHA tương thích schema; không rollback schema bằng reset/drop. Dữ liệu đã có ghi mới cần kế hoạch reconcile/restore riêng, không đổi về bản backup cũ một cách tự động.
- Đầu ra: runbook deploy, restore/cutover, secret checklist và cloud endpoint được kiểm tra thực tế trong implementation.

Tham khảo: [Render deploy lifecycle và giới hạn pre-deploy](https://render.com/docs/deploys).

### Bước 7 — Nghiệm thu cloud từ đầu đến cuối và bàn giao

- Chạy backend `npm ci`, build, test, `db:verify-migration`; thêm tests thật cho config/provider/background/shutdown và migration qua PostgreSQL test target. Không coi PGlite là thay thế test Postgres cloud.
- Chạy Flutter analyze/test, build APK test và smoke trên hai máy khác mạng với Node/Postgres/Firebase Emulator local đã dừng; cuối cùng tắt máy host phát triển.
- Hồi quy UI/UX của main: khách xem danh sách/chi tiết việc làm và public catalogs được; mutation/private resources vẫn yêu cầu đăng nhập và đúng quyền; bộ lọc industry giữ đúng kết quả.
- Mở rộng script smoke để login Firebase thật bằng tài khoản test chỉ định, không chứa password/token trong Git/log; không tự seed, xóa hoặc reset dữ liệu dùng chung.
- Thực hiện toàn bộ AC-01..09: tạo/đọc Job, profile/CV, apply/snapshot, chat, auth/OTP, file permissions, restart và sleep/wake. Chờ cold start trong cửa sổ hữu hạn; không diễn giải timeout như “không có dữ liệu”.
- Kiểm tra backlog trong chu kỳ thức, job/interview quá hạn khi ngủ, idempotency sau request timeout, revoke token, account lock và mạng bị ngắt. Ghi rõ push/scheduler trễ trong thời gian ngủ là giới hạn gói miễn phí.
- Cập nhật README, docs deployment/testing/architecture, ADR amendments và hướng dẫn onboarding: config tối thiểu, endpoint, ai quản lý project, quota, pause/resume, backup và rollback.
- Đầu ra: bảng AC có bằng chứng/redaction, danh sách giới hạn còn lại và phiên bản APK/config đã nghiệm thu.

## 6. Phụ thuộc và ranh giới bàn giao

Đây là các gói công việc đề xuất trong một plan, chưa tạo task Knowns:

| Gói | Phụ thuộc thực tế | Lý do |
| --- | --- | --- |
| 1. Spec/quyết định | Không | Xác định provider/identity và phạm vi migration trước thay đổi contract integration |
| 2. Runtime/DB | 1 | Config phải theo quyết định đã duyệt |
| 3. Storage adapter | 1, 2 | Cần provider config và DB ownership nguyên vẹn |
| 4. Background runner | 1, 2 | Cần runtime lifecycle/config và DB cloud |
| 5. Mobile/launcher | 1, 2 | Cần config client và identity contract; không cần chờ storage/runner để bắt đầu sửa client |
| 6. Deploy/migration | 2, 3, 4 | Artifact và cutover chỉ nghiệm thu khi đủ runtime/data integrations |
| 7. E2E/bàn giao | 3, 4, 5, 6 | Cần backend thật, app kết nối và dataset thống nhất |

Nếu dùng Knowns sau này, tạo upstream task trước và ghi edge thật `Blocked by @task-<ID>{blocked-by}`; thứ tự bảng không tự tạo dependency. Không đặt ID giả. Nên tách thành các task theo các gói trên sau khi spec được duyệt, thay vì gom implementation thành một task lớn.

## 7. Kiểm tra ADR / Decision compliance

Không có spec hoặc task Knowns được cung cấp. Repository main chưa có `.knowns/`; phiên này không có Knowns MCP hoặc CLI. Vì vậy lưu plan trong `docs/deployment/`, không tự tạo managed files hoặc tuyên bố đã chạy `mcp_knowns_validate`. Các D-ID dưới đây ánh xạ ADR hiện hữu, không phải quyết định mới đã duyệt.

| Kiểm tra | Kết quả của draft | Cách giữ hoặc giải quyết |
| --- | --- | --- |
| D001 = ADR-001 | pass | Giữ Prisma/PostgreSQL/SQL migrations, không thay ORM |
| D002 = ADR-002 | conflict: ADR yêu cầu worker process riêng, đề xuất free chạy chung API | Bước 1 phải duyệt amendment thêm runtime mode; giữ entrypoint worker riêng và logic scheduler |
| D004 = ADR-004 | pass | Giữ shared DB throttle và xác minh proxy topology trước cloud acceptance |
| D005 = ADR-005 | conflict: ADR ghi cụ thể Firebase Storage, cloud đề xuất Supabase | Bước 1 phải duyệt amendment provider; giữ nguyên private streaming và kiểm tra quyền hiện tại qua API |
| D008 = ADR-008 | pass | Giữ Flutter/Riverpod/Dio/Socket.IO stack |
| D019 = ADR-019 | conflict: adapter production hiện quy định Firebase Storage | Bước 1 phải duyệt amendment thêm Supabase adapter, giữ interface/ownership/snapshot semantics |
| D021 = ADR-021 | pass | Giữ REST durable state, post-commit delivery, user rooms và outbox; một replica |
| D026 = ADR-026 | pass | Emulator chỉ dành local opt-in; không nới seed guard để seed cloud |
| D027 = ADR-027 | pass | Cloud runtime production dùng Brevo, không ghi OTP vào log |

Ba conflict trên là thay đổi kiến trúc đề xuất, chưa phải quyết định được thông qua. Chặn implementation ở các khu vực đó đến khi spec/amendment được duyệt; không sửa ADR Accepted trong commit plan.

## 8. Plan-quality review và trạng thái tiếp theo

- AC coverage: 9/9 AC ánh xạ bước triển khai và bằng chứng nghiệm thu.
- Dependencies: khai báo theo đầu ra thật, không có cycle; mobile không bị buộc chờ các phần server không cần thiết để bắt đầu.
- New dependency: Supabase Storage SDK; không thêm shared Socket.IO adapter/Redis trong scope một instance.
- Shared/core impact: runtime config, DB privileges, API startup/shutdown, private storage, mobile build config và launcher; đều có targeted tests/acceptance tương ứng.
- Risks được ghi rõ: provider quota/pause, cold start, worker trễ, Firebase project mismatch, migration identities/files, proxy spoofing và rollback khi có dữ liệu mới.
- Baseline validation trên main `d34dc1b`: build PASS, 123 tests PASS, migration verifier PASS. Plan chưa chứng minh dịch vụ cloud chạy thành công; Flutter/cloud E2E là đầu ra implementation.
- Plan validation bằng đọc source/kiểm tra refs và đối chiếu AC/ADR; Knowns entity validator không khả dụng như nêu ở mục 7.
- Approval: đang chờ review provider/identity, delayed background work và ba ADR amendments. Push tài liệu lên nhánh riêng chỉ chia sẻ plan, không phê duyệt implementation, deploy hoặc merge main.

Bước tiếp theo: review bản draft này và chốt spec cloud theo `kn-spec`; sau khi spec/quyết định được duyệt mới tạo task và triển khai trên nhánh `refactor/...` từ main.
