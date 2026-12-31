# Ribbon 1.0 · iOS 18+

Cấu hình trong [FeatureFlags.swift](../BibleApp/BibleApp/FeatureFlags.swift) áp dụng cho cả Debug và Release. Riêng Ads và ATT mặc định bật ở Debug và tắt ở Release. Đổi giá trị của từng cờ rồi build lại. Không có menu bí mật hoặc cấu hình từ xa. Dữ liệu SwiftData, ghi chú, danh sách phát, lần nghe trước và sở thích dịch thuật được giữ nguyên. Người dùng mới bắt đầu với KJV.

## Bố cục mặc định

- **Today** có thẻ cầu nguyện, tâm trạng, nghe tiếp khi có bài dở, câu trong ngày và Explore. Chọn Timed để nghe đúng chủ đề đang xem trong 3, 5, 7 hoặc 20 phút. Mở suy ngẫm từ câu trong ngày hoặc sau khi cầu nguyện.
- **Explore** mở Prayer library hoặc Sleep prayer. Prayer library giữ Journeys, Psalms, Favorites và Themed collections. Gợi ý theo tâm trạng và lịch sử nằm trong Themed collections.
- **Bible** vẫn có tải offline. Đổi Shelf/List từ Display options. Mở More trong player để dùng Audio queue hoặc Verse loop. Nhấn giữ một câu để lặp nhanh.
- **My Faith** tập trung lịch hoạt động, thư viện cá nhân, lời cầu nguyện yêu thích, lịch sử nghe, Downloads, Wallpapers & widgets và Prayer reminder.
- Player cầu nguyện có Scene, Sound, Timer và More. Eyes closed và Scripture ở trong More.

## Các cờ độc lập

| Cờ | Khi tắt |
| --- | --- |
| verseFeed | Ẩn feed, đưa liên kết feed cũ về Today và kết thúc Live Activity đọc cũ khi app mở lại. |
| legacyAudioLibrary | Ẩn thư viện episode cũ. Liên kết listen ưu tiên trình phát hiện tại rồi về Today. |
| dailyJourney | Ẩn tiến trình ba bước và nút cuộn đến tiến trình. |
| faithJourney | Ẩn hành trình đọc My Faith. Vẫn giữ hành trình cầu nguyện trong Prayer library. |
| personalPlaylists | Ẩn tạo, sửa, lưu và thêm bài từ tất cả màn. Giữ bộ phát, hàng đợi và bộ sưu tập có sẵn. |
| listeningRoutine | Ngừng thông báo theo lịch nghe khi app mở, giữ cấu hình để khôi phục khi bật lại. Không ảnh hưởng Prayer reminder. |
| prayerInsights | Ẩn màn thống kê nâng cao. Giữ lịch sử nghe và gợi ý giờ nhắc. |
| standaloneMadeForYou | Không hiển thị thẻ gợi ý riêng trên Today. |
| personalizeTab | Đặt Personalize trong My Faith. Liên kết personalize vẫn mở đúng màn hình. |
| advertisements | Không khởi tạo SDK hoặc tải quảng cáo. Cờ trackingAuthorization mặc định theo advertisements. |

Cờ compactLayout điều khiển bố cục rút gọn dùng chung. Để khôi phục toàn bộ giao diện cũ cho phát triển, dùng cấu hình fullLayout. Quảng cáo luôn có cờ riêng.

## Kiểm thử

Chạy RibbonUITests/CompactReleaseTests trên simulator iOS 18.0. Các bài này dùng giao diện mặc định và kho dữ liệu kiểm thử riêng. Đặt TEST_RUNNER_RIBBON_LIVE_AUDIO=1 để chạy cả kiểm thử hàng đợi với API Cloudflare. Các bài kiểm thử giao diện cũ truyền thêm -ribbonFullLayout cùng -ribbonUITest trong Debug để tiếp tục kiểm tra tính năng đang ẩn. Bản Release bỏ qua cả hai tham số.

## Lần mở đầu tiên

- iOS dùng màu LaunchCream cho Launch Screen. Khi khởi động từ trạng thái đã tắt, màn Splash hiện dải đánh dấu với thánh giá trên nền bình minh trong 1,5 giây (0,5 giây khi dùng VoiceOver). Dữ liệu tải song song. Mở từ liên kết bibleapp, nhắc cầu nguyện hoặc trở lại từ nền không chờ hiệu ứng. Hiệu ứng bung dải đánh dấu, quầng sáng, chim bay và mặt hồ bắt đầu theo nhịp hiển thị đầu tiên. Với Reduce Motion, chế độ nguồn điện thấp hoặc VoiceOver, Splash dùng bố cục tĩnh.
- Cờ firstPrayerOnboarding bật mặc định trong bố cục 1.0. Ứng dụng đọc hasCompletedOnboarding của hồ sơ hiện có. Người đã hoàn tất hoặc bỏ qua sẽ vào thẳng app. Edit topics vẫn mở bộ chọn chủ đề riêng.
- Người mới có thể nghe A grateful heart ngay, chọn Anxious, Thankful, Weary hoặc Restless, hoặc bỏ qua. Lựa chọn tâm trạng chỉ áp dụng cho Today trong ngày. Không tự thay đổi chủ đề dài hạn.
- Trình phát dùng bản thu trong bundle và khoảng quick của PrayerTimeline. Back dừng bản thu và quay lại chọn bài. Done vào Today. Hết bài hoặc Finish prayer mở bước Amen. Chỉ Set daily reminder mới gọi yêu cầu quyền thông báo và đặt lịch lặp hằng ngày. Maybe later bỏ qua lịch.
- Dùng RibbonIcon làm icon chính cho iPhone và iPad. Có thể tạo lại ba biến thể bằng lệnh swift tools/render_ribbon_icon.swift tại thư mục gốc. Bộ AppIcon cũ được giữ làm bản tham chiếu.
- RibbonUITests/FirstPrayerTests kiểm tra luồng mới trên dữ liệu riêng. Trong UI test, PrayerReminder mô phỏng lịch mà không yêu cầu quyền hệ thống.

## Quảng cáo và quyền theo dõi

- Debug dùng ID thử nghiệm của Google. Release tắt quảng cáo và ATT khi chưa cấu hình ID thật. Trước khi phát hành có Ads, kiểm tra ID ứng dụng trong Info.plist, hai ad unit ở AdsConfig.swift, phần khai báo quyền riêng tư và các lựa chọn đồng ý cần thiết của người dùng.
- Khi đã đến các tab chính, app ở trạng thái active, không có lời nhắc đang xin quyền và không mở trình phát, Ribbon gọi ATT nếu iOS chưa có quyết định. Cả người dùng cũ và mới đều đi qua cùng một bước kiểm tra. Người dùng có thể sử dụng app dù chọn từ chối.
- Đợi kết quả ATT trước khi khởi tạo và tải quảng cáo. Với trạng thái denied hoặc restricted, đặt cấu hình quảng cáo không cá nhân hóa và tắt publisher first-party ID. Không dùng tâm trạng, lịch sử cầu nguyện hay nội dung nhật ký để cấu hình yêu cầu quảng cáo.
- UI test thông thường không bật SDK hoặc hỏi quyền. Trên simulator riêng chưa chọn ATT, có thể chạy FirstPrayerTests/testTrackingPromptAfterOnboarding với TEST_RUNNER_RIBBON_PREVIEW_ATT=1 để chụp hộp thoại thật. Bài kiểm thử thoát app mà không chọn thay người dùng.
