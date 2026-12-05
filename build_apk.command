#!/bin/bash
# Bấm đúp file này trên Mac (hoặc chạy: bash build_apk.command) để build APK.
set -e
cd "$(dirname "$0")"

if ! command -v flutter >/dev/null 2>&1; then
  echo "Chưa có Flutter. Cài bằng: brew install --cask flutter  (rồi chạy lại file này)"
  exit 1
fi

echo "== 1/4 Tạo khung Android + iOS (không ghi đè code trong lib/) =="
flutter create --org com.kan --project-name hoc_trung_anh --platforms android,ios .

echo "== 2/4 Thêm quyền micro cho iOS =="
PLIST=ios/Runner/Info.plist
if [ -f "$PLIST" ] && [ -x /usr/libexec/PlistBuddy ]; then
  /usr/libexec/PlistBuddy -c "Add :NSMicrophoneUsageDescription string 'Dùng micro để luyện nói và chấm phát âm.'" "$PLIST" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Add :NSSpeechRecognitionUsageDescription string 'Nhận dạng giọng nói để chấm phát âm tiếng Trung / tiếng Anh.'" "$PLIST" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Add :NSCameraUsageDescription string 'Chụp ảnh chữ để AI đọc và dịch.'" "$PLIST" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Add :NSPhotoLibraryUsageDescription string 'Chọn ảnh chữ để AI đọc và dịch.'" "$PLIST" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName 'Học Trung Anh AI'" "$PLIST" 2>/dev/null || true
fi

echo "== 3/4 Tải thư viện =="
flutter pub get

echo "== 4/4 Build APK =="
flutter build apk --release

cp build/app/outputs/flutter-apk/app-release.apk ./HocTrungAnh.apk
echo ""
echo "XONG! File APK: $(pwd)/HocTrungAnh.apk"
echo "Gửi file này qua Zalo / Google Drive sang điện thoại Android rồi mở để cài."
open . 2>/dev/null || true
