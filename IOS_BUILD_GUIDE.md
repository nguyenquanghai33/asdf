# Hướng dẫn xuất file `.ipa` cho iPhone (AzuraPhim iOS)

Dự án đã được cấu hình đầy đủ cho **iOS** (`ios/Runner/Info.plist`, `ios/Podfile`, `WKWebView` inline autoplay + chặn pop-up/redirect, `media_kit` HLS native playback).

Vì Apple yêu cầu **macOS + Xcode** để biên dịch iOS, bạn có 2 cách xuất `.ipa`:

---

## Cách 1: Tự động build miễn phí bằng GitHub Actions (Không cần máy Mac)
1. Tạo một repository mới trên GitHub (Private hoặc Public đều được).
2. Mở terminal tại thư mục `d:\Bio\azuraphim_app` và đẩy code lên GitHub:
   ```bash
   git init
   git add .
   git commit -m "AzuraPhim Android & iOS"
   git branch -M main
   git remote add origin https://github.com/<TEN_USER>/<TEN_REPO>.git
   git push -u origin main
   ```
3. Mở tab **Actions** trên GitHub -> chọn workflow **Build AzuraPhim iOS IPA** (tự động chạy khi push hoặc bấm **Run workflow**).
4. Sau khi chạy xong (~5–8 phút), tải về file **`AzuraPhim-iOS-IPA`** (chứa `AzuraPhim-iOS.ipa`).

### Cài `AzuraPhim-iOS.ipa` lên iPhone từ Windows
- **Sideloadly** (khuyên dùng trên Windows): Kết nối iPhone với PC qua cáp -> mở Sideloadly -> kéo thả `AzuraPhim-iOS.ipa` -> nhập Apple ID (tài khoản thường miễn phí, hoặc chứng chỉ developer) -> bấm **Start**.
- **AltStore / SideStore / ESign / TrollStore**: Đều hỗ trợ cài trực tiếp file `.ipa` này.

---

## Cách 2: Build trực tiếp trên máy Mac có cài Xcode
Chạy tại thư mục `azuraphim_app`:
```bash
flutter pub get
cd ios && pod install && cd ..
flutter build ipa --release
```
(Hoặc nếu chưa cấu hình Signing Profile trên Xcode: `flutter build ios --release --no-codesign` rồi nén `build/ios/iphoneos/Runner.app` vào thư mục `Payload` thành `.ipa`).
