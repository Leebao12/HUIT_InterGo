# InternGo — Flutter Android

Android client kết nối backend HTTPS dùng chung. Hướng dẫn thiết lập SDK, Firebase, khóa ký, tài khoản và xử lý lỗi nằm trong [README chính](../README.md).

## Chạy app

Từ thư mục gốc repository, sau khi đã chuẩn bị cấu hình production và khởi động thiết bị:

```powershell
.\scripts\build-release.ps1 -CheckOnly
flutter devices
.\scripts\run-android.ps1 -DeviceId SERIAL
```

Thay `SERIAL` bằng device ID. Script chạy flavor `production` ở chế độ release, đọc `config/mobile.production.json` và dùng khóa ký riêng. Máy chạy app không cần khởi động backend, PostgreSQL hoặc Firebase Emulator.

### Chạy development để duyệt việc làm công khai

Flavor `development` chỉ cần API URL HTTPS public để duyệt việc làm; Firebase vẫn cần được cấu hình riêng trước khi dùng đăng nhập hoặc ứng tuyển. Đăng nhập Google cần bật Google provider trong Firebase Authentication, thêm SHA-1/SHA-256 cho package flavor và cung cấp Web OAuth client ID bằng `--dart-define=GOOGLE_SERVER_CLIENT_ID=...`. Từ thư mục gốc repo:

```powershell
Push-Location mobile
flutter run --debug --flavor development `
  --dart-define=APP_ENV=development `
  --dart-define=API_BASE_URL=https://p01--interngo-api--mljgq86n9fcx.code.run/api `
  -d emulator-5554
Pop-Location
```

Thay `emulator-5554` bằng device ID từ `flutter devices`. Lệnh development không dùng Firebase native plugin; production vẫn yêu cầu `google-services.json` đúng package.

## Build và kiểm tra

Build từ thư mục gốc repo:

```powershell
.\scripts\build-release.ps1
.\scripts\build-release.ps1 -Format appbundle
```

APK nằm tại `mobile/build/app/outputs/flutter-apk/`. Cấu hình thật và khóa ký được Git ignore; clone repo chưa đủ để build production.

Kiểm tra mã nguồn từ thư mục `mobile`:

```powershell
flutter pub get --enforce-lockfile
flutter analyze
flutter test --concurrency=2
```

Lệnh `flutter run` không có Dart defines sẽ thiếu cấu hình kết nối thật. Bản APK development được CI compile chỉ phục vụ kiểm tra build, không dùng thay bản production đã cấu hình và ký.
