# Ribbon 1.0 · iOS 18+

Cấu hình trong [FeatureFlags.swift](../BibleApp/BibleApp/FeatureFlags.swift) áp dụng cho cả Debug và Release. Riêng Ads và ATT mặc định bật ở Debug và tắt ở Release. Đổi giá trị của từng cờ rồi build lại. Không có menu bí mật hoặc cấu hình từ xa. Dữ liệu SwiftData, ghi chú, danh sách phát, lần nghe trước và sở thích dịch thuật được giữ nguyên. Người dùng mới bắt đầu với KJV.

## Bố cục mặc định

- **Today** có thẻ cầu nguyện, tâm trạng, nghe tiếp khi có bài dở, câu trong ngày và Explore. Chọn Timed để nghe đúng chủ đề đang xem trong 3, 5, 7 hoặc 20 phút. Mở suy ngẫm từ câu trong ngày hoặc sau khi cầu nguyện.
- **Explore** mở Prayer library hoặc Sleep prayer. Prayer library giữ Journeys, Psalms, Favorites và Themed collections. Gợi ý theo tâm trạng và lịch sử nằm trong Themed collections.
- **Bible** vẫn có tải offline. Đổi Shelf/List từ Display options. Mở More trong player để dùng Audio queue hoặc Verse loop. Nhấn giữ một câu để lặp nhanh.
- **My Faith** tập trung lịch hoạt động, thư viện cá nhân, lời cầu nguyện yêu thích, lịch sử nghe, Downloads, Wallpapers & widgets và Prayer reminder.
- Player cầu nguyện có Scene, Sound, Timer và More. Chọn **Eyes closed** ngay dưới bộ điều khiển hoặc trong More. Bài sẽ tạm dừng khi mở hướng dẫn. Chọn Start eyes closed mode để tiếp tục, hoặc đóng hướng dẫn rồi bấm Play. Khi nghe hết, màn hình hiện Prayer complete, Amen và Listen again.
- Màn đọc KJV có nút tải xuống. Khi nghe, chọn **Save** để tải chương kèm mốc từng câu. Nút hiển thị tiến độ rồi chuyển thành Saved để quản lý bản tải. Với nguồn trực tuyến, app báo mạng chậm sau 3 giây. Sau 20 giây chờ liên tục hoặc khi trình phát báo lỗi, app thử kết nối lại tối đa hai lần rồi hiện Retry. Có thể chọn giọng đọc iOS khi không tải được chương.

### Giờ cầu nguyện

Today và widget dùng giờ địa phương. Chào buổi sáng từ 05:00, buổi chiều từ 12:00, buổi tối từ 17:00, ban đêm từ 22:00. Mốc nửa đêm đổi ngày và câu trong ngày. Nút mặt trời hoặc mặt trăng tạm đổi nhóm đến mốc kế tiếp. Buổi sáng và chiều dùng chung nhóm ban ngày, buổi tối và ban đêm dùng nhóm tối để giữ bản thu, lựa chọn tâm trạng và tiến trình cũ.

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

- iOS dùng màu LaunchCream cho Launch Screen. Khi khởi động từ trạng thái đã tắt, màn Splash hiện dải đánh dấu với thánh giá trên nền bình minh trong 1,5 giây khi chưa hoàn tất onboarding, 0,7 giây khi mở lại và 0,5 giây khi dùng VoiceOver. Dữ liệu tải song song. Mở từ liên kết bibleapp, nhắc cầu nguyện hoặc trở lại từ nền không chờ hiệu ứng. Hiệu ứng bung dải đánh dấu, quầng sáng, chim bay và mặt hồ bắt đầu theo nhịp hiển thị đầu tiên. Với Reduce Motion, chế độ nguồn điện thấp hoặc VoiceOver, Splash dùng bố cục tĩnh.
- Cờ firstPrayerOnboarding bật mặc định trong bố cục 1.0. Ứng dụng đọc hasCompletedOnboarding của hồ sơ hiện có. Người đã hoàn tất hoặc bỏ qua sẽ vào thẳng app. Edit topics vẫn mở bộ chọn chủ đề riêng.
- Người mới có thể nghe A grateful heart ngay, chọn Anxious, Thankful, Weary hoặc Restless, hoặc bỏ qua. Lựa chọn tâm trạng chỉ áp dụng cho Today trong ngày. Không tự thay đổi chủ đề dài hạn.
- Trình phát dùng bản thu trong bundle và khoảng quick của PrayerTimeline. Back dừng bản thu và quay lại chọn bài. Done vào Today. Hết bài hoặc Finish prayer mở bước Amen. Chỉ Set daily reminder mới gọi yêu cầu quyền thông báo và đặt lịch lặp hằng ngày. Maybe later bỏ qua lịch.
- Dùng RibbonIcon làm icon chính cho iPhone và iPad. Có thể tạo lại ba biến thể bằng lệnh swift tools/render_ribbon_icon.swift tại thư mục gốc. Bộ AppIcon cũ được giữ làm bản tham chiếu.
- RibbonUITests/FirstPrayerTests kiểm tra luồng mới trên dữ liệu riêng. Trong UI test, PrayerReminder mô phỏng lịch mà không yêu cầu quyền hệ thống.

## Trợ năng, dữ liệu và phát lại

- Từ cỡ chữ XX Large, tiêu đề và nút dùng các hàng riêng. Lịch tuần và tháng chuyển thành danh sách. Ở cỡ trợ năng, Bible mặc định hiển thị danh sách sách. Người dùng vẫn có thể chọn lại Shelf mà không ảnh hưởng tùy chọn ở cỡ chữ thường.
- Khi không thể mở kho SwiftData hoặc lưu hồ sơ đầu tiên, chọn Try again sau khi kiểm tra dung lượng. App dùng lại kho cũ. Không gỡ app khi chưa sao lưu dữ liệu.
- Bản tải KJV được kiểm tra trên tác vụ nền. Lỗi đọc giữ lại bản ghi âm. Chỉ thay bản cũ sau khi kiểm tra thành công tệp mới cùng mốc từng câu.
- App luôn nạp KJV và bản dịch đang chọn. Nếu có dấu trang, lịch sử, ghi chú hoặc đánh dấu chỉ có ở CPDV, app nạp thêm CPDV để mở được các câu đó. Khi đổi bản dịch lần đầu hoặc mở một trang nhật ký ở bản khác, app nạp thêm dữ liệu trong nền. Sau đó bản dịch được giữ trong bộ nhớ đến khi thoát app.
- Khi app xuống nền, nhịp cập nhật tiến trình từ AVPlayer chuyển từ 0,1 sang 0,5 giây. Mốc kết thúc câu vẫn do AVPlayer xử lý. Khi cuộc gọi kết thúc, chỉ tiếp tục nếu hệ thống cho phép và ý định phát vẫn còn. Dừng, đổi bài hoặc ngắt tai nghe sẽ hủy yêu cầu phát lại.
- Chạy thêm RibbonUITests/ListeningPolishTests để kiểm tra đổi bản dịch, chọn chương, mạng lỗi, nghe lại và Eyes closed. Dùng TEST_RUNNER_RIBBON_LIVE_AUDIO=1 để kiểm tra tải chương, khởi động lại với nguồn mạng bị vô hiệu hóa và phát bằng tệp cục bộ. Trên iPhone thật, cần thử khóa màn hình, cuộc gọi đến, tháo tai nghe và chuyển Bluetooth khi đang nghe.
- Khi đo bằng Instruments, lọc nhóm Playback trong Points of Interest hoặc os_signpost. Theo dõi Reader chapter, Playback startup, Replace player item, Activate audio session, Item ready và Playing. Một khoảng khởi phát có thể kết thúc sớm do tạm dừng, lỗi hoặc đổi chương. Chỉ tính phát thành công khi có Playing.
- Chạy RibbonUITests/ReleaseReadinessTests trên simulator iOS 18.0 để kiểm tra vùng chạm, chữ lớn và thử lại khi ghi dữ liệu lỗi. Các lỗi được mô phỏng riêng trong UI test Debug.

### Kiểm tra độ ổn định của trình nghe

- Chương KJV và đoạn trích trực tuyến giữ vị trí khi thay tệp đang phát. Khi cần thử lại, ứng dụng đợi lần lượt 2 giây và 5 giây. Sau mỗi khoảng chờ, nếu thiết bị chưa có đường mạng, app theo dõi kết nối tối đa 45 giây. Khi hết thời gian này, người nghe có thể chọn Retry. Sau khi tiến thêm 10 giây, trình phát có thể tự phục hồi cho đợt lỗi mới.
- Pause, rút tai nghe hoặc đổi bài hủy yêu cầu kết nối đang chờ. Tốc độ, hàng đợi và hẹn giờ vẫn thuộc phiên nghe khi tự phục hồi. Chọn nghe thử âm nền hoặc giọng đọc iOS sẽ dừng nguồn đang phát. Đổi về trình nghe chính sẽ dừng nguồn thử.
- Vị trí chương lưu cục bộ theo mốc khoảng 5 giây, khi tua, tạm dừng và xuống nền. Nếu hệ điều hành kết thúc đột ngột, vài giây cuối có thể chưa được ghi. Mở lại chương để tiếp tục. Chương nghe gần hết sẽ bắt đầu lại.
- Chạy `swift test --package-path packages/BibleFeedKit`. Trong Xcode chọn `RibbonUITests/PlaybackReliabilityTests`, tắt chạy song song khi đo. Với `xcodebuild`, đặt các biến dưới đây trước lệnh. Khi đặt trực tiếp trong môi trường của tiến trình test, bỏ tiền tố `TEST_RUNNER_`.

| Biến có giá trị 1 | Phạm vi |
| --- | --- |
| `TEST_RUNNER_RIBBON_LIVE_AUDIO` | Phát Psalm 23 từ API, mô phỏng lỗi ở trình phát, hủy, phục hồi, Retry, mở lại chương và kiểm tra chữ lớn |
| `TEST_RUNNER_RIBBON_PROFILE_AUDIO` | Mười vòng mở bài hướng dẫn, thu nhỏ, mở lại và đóng. Có thể gắn Instruments vào tiến trình app |
| `TEST_RUNNER_RIBBON_LONG_AUDIO` | Bài ngắn chuyển sang tiếng mưa. Hẹn giờ thật 30 phút, kiểm tra trạng thái nền đến phút 29 rồi mở lại và đợi kết thúc |

Bản Debug chỉ chèn lỗi khi có cả cờ UI test và cờ mô phỏng tương ứng. Thử tiếp trên iPhone thật với Wi-Fi chuyển sang di động, chế độ máy bay, tai nghe Bluetooth, cuộc gọi, nút khóa màn hình và đo pin. Phân biệt CPU của tiến trình Simulator với mức tiêu thụ điện trên máy thật.

## Quyền riêng tư và hỗ trợ

- Vào **Today → Settings → Privacy & Support** để đọc chính sách ngoại tuyến, mở ứng dụng email hoặc sao chép địa chỉ hỗ trợ. Ribbon không tự gửi thư.
- **Share usage data** mặc định tắt. Ribbon chỉ khởi tạo Firebase khi người dùng đồng ý. Khi tắt, ứng dụng dừng Analytics và đặt lại dữ liệu Analytics cục bộ. Thao tác này không xóa dữ liệu Google đã xử lý. Crashlytics không tự động gửi báo cáo.
- **Share crash reports** mặc định tắt và có hiệu lực từ lần khởi động kế tiếp. Analytics và Crashlytics dùng hai công tắc loại trừ nhau vì SDK tích hợp có thể đưa sự kiện Analytics vào báo cáo lỗi. Có thể tắt cả hai. Khi tắt chia sẻ sự cố, app hủy quyền gửi đang chờ. Báo cáo đã gửi không thể thu hồi.
- Crashlytics có thể lưu dữ liệu kỹ thuật cục bộ khi Firebase hoạt động. App chỉ yêu cầu gửi nếu quyền được duy trì từ phiên trước, phiên hiện tại vẫn đủ điều kiện và Analytics tắt. Nếu phát hiện báo cáo cũ chưa được cho phép, app yêu cầu xóa và chờ một lần khởi động sạch. Không thêm ID người dùng, nhật ký thao tác, nội dung cầu nguyện hay dữ liệu đọc vào báo cáo. SDK có thể kèm mã cài đặt, phiên bản app, thông tin máy và ngăn xếp lỗi.
- Chạy `PrivacySettingsTests` để kiểm tra mặc định, thu hồi, mở lại và chuyển giữa hai tùy chọn. Các bài UI test không khởi tạo Firebase. Cần kiểm tra gửi báo cáo và giải mã dSYM riêng trên bản ký với môi trường Firebase thử nghiệm.
- Sửa email và nội dung chính sách trong [RibbonPrivacy.json](../BibleApp/BibleApp/Resources/RibbonPrivacy.json). Chạy `python3 tools/build_ribbon_pages.py /private/tmp/RibbonSite` từ thư mục gốc để tạo lại hai trang HTML trên máy. Giữ hai tệp cùng thư mục để các liên kết hoạt động.
- Chạy `python3 tools/verify_ribbon_privacy.py /path/to/Ribbon.xcarchive` để kiểm tra manifest của app và widget, chính sách và cấu hình Firebase trong bản build.
- Trước khi gửi App Store, đối chiếu thời hạn lưu dữ liệu trên Google Analytics và Cloudflare, kiểm tra báo cáo quyền riêng tư của bản đã ký, rồi cập nhật khai báo dữ liệu và URL công khai trong App Store Connect.

### Sự kiện nghe và sử dụng

Ribbon chỉ gửi tên cố định qua Firebase Analytics khi đã đồng ý chia sẻ sử dụng, không kèm tham số tùy chỉnh. Các sự kiện mới hoặc đổi tên gồm

| Tên | Thời điểm |
| --- | --- |
| `onboarding_completed` | Lưu thành công lần hoàn tất đầu tiên. Người mới thường chưa bật Analytics lúc này, nên không thể dùng để đếm toàn bộ lượt hoàn tất |
| `prayer_started` | Bản thu cầu nguyện thực sự bắt đầu phát |
| `prayer_completed` | Phiên có sự kiện bắt đầu đã đến cuối phần lời, kể cả khi tiếp tục nghe âm nền |
| `bible_audio_started` | Phát chương hoặc đoạn trích KJV |
| `audio_playback_failed` | Trình phát báo lỗi cuối cùng, bỏ qua các lần đang thử lại |
| `offline_download_completed` | Đã lưu thành công chương và dữ liệu đồng bộ |
| `sleep_timer_started` | Đặt thời lượng dương cho bộ hẹn giờ |

Mỗi bản thu chỉ ghi lần bắt đầu và hoàn tất đầu tiên. Tạm dừng, kết nối lại và vòng lặp trong cùng bản thu không tạo lượt mới. App không ghi bù sự kiện đã xảy ra khi chưa có quyền. Sự kiện hoàn tất phản ánh việc đến cuối phần lời, không chứng minh đã nghe đủ từng giây.

## Quảng cáo và quyền theo dõi

- Debug dùng ID thử nghiệm của Google. Release tắt quảng cáo và ATT khi chưa cấu hình ID thật. Trước khi phát hành có Ads, kiểm tra ID ứng dụng trong Info.plist, hai ad unit ở AdsConfig.swift, phần khai báo quyền riêng tư và các lựa chọn đồng ý cần thiết của người dùng.
- Khi đã đến các tab chính, app ở trạng thái active, không có lời nhắc đang xin quyền và không mở trình phát, Ribbon gọi ATT nếu iOS chưa có quyết định. Cả người dùng cũ và mới đều đi qua cùng một bước kiểm tra. Người dùng có thể sử dụng app dù chọn từ chối.
- Đợi kết quả ATT trước khi khởi tạo và tải quảng cáo. Với trạng thái denied hoặc restricted, đặt cấu hình quảng cáo không cá nhân hóa và tắt publisher first-party ID. Không dùng tâm trạng, lịch sử cầu nguyện hay nội dung nhật ký để cấu hình yêu cầu quảng cáo.
- UI test thông thường không bật SDK hoặc hỏi quyền. Trên simulator riêng chưa chọn ATT, có thể chạy FirstPrayerTests/testTrackingPromptAfterOnboarding với TEST_RUNNER_RIBBON_PREVIEW_ATT=1 để chụp hộp thoại thật. Bài kiểm thử thoát app mà không chọn thay người dùng.
