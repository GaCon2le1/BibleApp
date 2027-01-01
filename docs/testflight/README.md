# Ribbon 1.0 · TestFlight nội bộ

Bản ứng viên 1.0 (2) hỗ trợ iOS 18.0 trở lên. Bundle ID là `com.trailbyte.bible.widget`. Bản Release giữ giao diện tinh gọn, tắt quảng cáo và ATT. Analytics và Crashlytics mặc định tắt. Hai công tắc loại trừ nhau. Không cần tài khoản Ribbon.

## Nội dung cho App Store Connect

| Trường | Nội dung |
| --- | --- |
| Beta App Description | [Bản tiếng Anh](beta-description.en-US.txt) |
| What to Test | [Các thao tác cần thử](what-to-test.en-US.txt) |
| Feedback Email | viet6990072@gmail.com |
| Beta App Review Notes | [Ghi chú cho người duyệt](review-notes.en-US.txt) |
| Sign-in required | No |

Dùng email hỗ trợ đã chọn làm địa chỉ phản hồi dự kiến. Chưa gửi thư hoặc mời người thử. Xem [hướng dẫn điền thông tin beta của Apple](https://developer.apple.com/help/app-store-connect/test-a-beta-version/provide-test-information/).

## Trước khi tải lên

1. Kiểm tra app trong App Store Connect, quyền của tài khoản, bundle ID và số build đã dùng. Build 2 dựa trên archive 1.0 (1) có trên Mac. Nếu đã có build 2 trên App Store Connect, tăng số build đồng thời cho app và widget rồi tạo lại archive.
2. Kiểm tra danh sách thử trên iPhone thật bên dưới. Khi được duyệt tải lên, dùng một trong hai đường phát hành. Có thể mở archive bằng Xcode Organizer để kiểm tra và phân phối, hoặc dùng Transporter với IPA đã ký phân phối. Không gửi cả hai.
3. Kiểm tra câu hỏi về mã hóa theo cấu hình SDK thực tế. Không tự khai miễn trừ khi chưa xác minh. Bản build cục bộ bỏ qua bước gửi dSYM đến Firebase. Nếu sử dụng Crashlytics, xác minh symbolication với đúng dSYM và một môi trường thử được phê duyệt. Không gây crash trên bản người dùng.
4. Sau khi Apple xử lý build, chọn thủ công nhóm nội bộ dự kiến **Ribbon Listening QA**. Chưa tạo nhóm trên App Store Connect. Không bật tự động phân phối trong đợt đầu. Xem [hướng dẫn của Apple](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/).
5. Website Privacy và Support hiện chỉ có trên máy. Xác minh URL công khai, khai báo quyền riêng tư và cài đặt lưu trữ trước khi phát hành công khai.

## Kịch bản trên iPhone thật

Chạy thử bản có chữ ký phát triển trên thiết bị kiểm thử đã ghép đôi. IPA ký cho App Store Connect dùng cho kênh phân phối. Giữ lại dữ liệu cũ và tránh cài đè bản người dùng trên máy chính nếu chưa kiểm tra nguồn bản cài. Dùng dữ liệu mẫu khi thử nhật ký. Ghi lại model, phiên bản iOS, build, thiết bị âm thanh và kết quả từng bước trong [phiếu kiểm thử](device-checks.csv).

- Ưu tiên một máy iOS 18.x và một máy iOS mới hơn. Thử với loa máy, tai nghe và Bluetooth. Đặt âm lượng thấp trước khi tháo tai nghe.
- Chạy bài 30 phút với màn hình khóa và ghi mức pin, nhiệt độ cảm nhận, tình trạng ngắt âm. Khi có thể, đo thêm bằng Instruments. Không suy ra mức pin từ CPU của Simulator.
- Gửi phản hồi qua TestFlight với bước tái hiện và thời điểm lỗi. Không đính kèm nhật ký, tâm trạng, lời cầu nguyện cá nhân hay thông báo khác trên màn hình khóa.
- Đợt đầu đề xuất 3–5 người nội bộ trong 48 giờ. Ưu tiên một người dùng VoiceOver và một người thường nghe khi di chuyển. Tạm dừng mở rộng nếu gặp crash, mất dữ liệu, phát âm thanh ngoài ý muốn, lỗi quyền riêng tư hoặc không thể nghe tiếp. Sau khi sửa, kiểm tra lại trên thiết bị đã gặp lỗi.

## Tạo và kiểm tra lại trên Mac

Chạy tại thư mục gốc. Các lệnh sau chỉ tạo tệp trên máy. Dùng Xcode đã đăng nhập đúng team và profile hợp lệ. Xcode có thể dùng [chứng chỉ phân phối do Apple quản lý](https://developer.apple.com/help/account/certificates/cloud-managed-certificates/). Nếu dùng thư mục gói Swift riêng, thêm `-clonedSourcePackagesDirPath` trỏ đến bộ gói đã giải quyết.

```sh
set -eu
work=$(mktemp -d /private/tmp/RibbonBeta.XXXXXXXX)
archive="$work/Ribbon.xcarchive"
xcodebuild -project BibleApp/BibleApp.xcodeproj -scheme BibleApp \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath "$archive" RIBBON_SKIP_SYMBOL_UPLOAD=YES archive
xcodebuild -exportArchive -archivePath "$archive" \
  -exportOptionsPlist BibleApp/Config/TestFlightExport.plist -exportPath "$work/export"
ditto -xk "$work/export/BibleApp.ipa" "$work/unpacked"
python3 -B tools/verify_ribbon_archive.py "$archive" --version 1.0 --build 2 \
  --exported-app "$work/unpacked/Payload/BibleApp.app"
```

Với thiết bị chuyên dùng để kiểm thử, dùng Xcode chọn đích iPhone thật và chạy các lớp `PlaybackReliabilityTests`, `PrivacySettingsTests`, `ListeningPolishTests` và `PrayerPlayerTests`. Hướng dẫn cờ môi trường và phạm vi mô phỏng nằm trong [Ribbon 1.0](../ribbon-1.0.md). Các ca Debug dùng nguồn dữ liệu thử, không gửi Firebase. Kiểm tra thủ công lại các điều kiện vật lý trên bản phát hành.
