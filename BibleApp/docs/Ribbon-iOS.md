# Ribbon cho iPhone

Mở `BibleApp/BibleApp.xcodeproj` từ thư mục gốc của kho mã. Chọn scheme `BibleApp` và iPhone Simulator chạy iOS 18.0 trở lên. Xcode dùng gói cục bộ `packages/BibleFeedKit` và ba bản dịch trong `data/source`. Giữ nguyên cấu trúc thư mục khi chuyển dự án sang máy khác.

## Chạy thử

1. Chọn 3–5 chủ đề hoặc bấm **Skip for now**. Các chủ đề được ưu tiên khi xếp lịch câu Kinh Thánh và khi gợi ý trong **Today → Settings → More verses & reflection**.
2. Trong **Today**, chọn **Anxious** và thử đổi câu bằng nút mũi tên xoay. Lưu câu, mở lời cầu nguyện và bấm **Amen**. Mở lại để kiểm tra trạng thái hoàn thành, rồi chạm biểu tượng mặt trăng hoặc mặt trời để đổi buổi.
3. Bấm **Read chapter** để mở đúng câu. Chạm một câu để chọn, rồi dùng **Highlight** hoặc **Note**. Trong **Bible**, tìm một địa chỉ như `John 3:16`, một từ khóa hoặc chọn sách và chương trên kệ.
4. Trong **Personalize**, đổi hình nền hoặc chọn ảnh trong Photos. **Save to Photos** lưu ảnh 1206 × 2622. Người dùng đặt ảnh làm hình nền bằng iOS. Ảnh tự chọn chỉ tồn tại trong phiên đang mở. Mục **Widgets** có hướng dẫn thêm widget.
5. Trong **My Faith**, đối chiếu câu đã lưu, ghi chú, lịch và lịch sử đọc. Hoàn thành ngày đầu của **Finding Peace** rồi mở lại hành trình để kiểm tra ngày tiếp theo.

## Dữ liệu và mã nguồn

- `BibleApp/ContentView.swift` quản lý bốn tab và các liên kết mở trực tiếp như `bibleapp://verse/PSA.23.2`. Các thư mục `Views/Today`, `Views/Bible`, `Views/Personalize` và `Views/Faith` chứa từng nhóm màn hình.
- `State/UserState.swift` lưu dữ liệu đọc cá nhân bằng SwiftData. `ScriptureLibrary.swift` trong BibleFeedKit đọc dữ liệu ngoại tuyến. BSB và KJV có 66 sách mỗi bản. CPDV có 73 sách.
- Một số chương và câu được đánh số khác nhau giữa CPDV và hai bản còn lại. Ứng dụng dùng bảng đối chiếu `data/curation/cpdv_verse_map.json` cho 3.000 câu đã tuyển chọn. Các câu CPDV ngoài bảng có mã riêng. Trình đọc báo khi không có bản đối chiếu. Thư viện cá nhân hiển thị ký hiệu bản dịch của đoạn thực sự mở được.
- `Content/VerseWidgetUpdater.swift` chuẩn bị câu hôm nay và 30 ngày tiếp theo cho WidgetKit. Khi người dùng mở lại app, lịch được cập nhật. App và widget dùng chung App Group `group.com.trailbyte.bible.widget`.

## Dữ liệu Today

- Lịch mặc định gồm 128 câu cấp 1 và 237 câu chọn từ `Resources/json/daily_candidates.json` theo sở thích. Với cùng bộ chủ đề, lịch lặp sau 365 ngày. Widget dùng chung lịch và nhận lựa chọn thủ công của ngày hiện tại.
- Khi chọn cảm xúc hoặc đổi câu, app loại các câu đã chọn trong ngày và 30 ngày trước, ưu tiên câu chưa xem. Nếu người dùng đã xem hết cả nhóm trong thời gian này, nút đổi câu tiếp tục từ vị trí hiện tại. **All 12 → Just the daily verse** khôi phục câu theo lịch.
- Buổi sáng bắt đầu lúc 05:00, buổi tối lúc 18:00 theo giờ thiết bị. Chuyển tay có hiệu lực đến mốc đổi buổi hoặc ngày tiếp theo. Trạng thái **Amen** của hai buổi được lưu riêng.
- `Resources/json/daily_prayers.json` chứa 15 lời mỗi buổi cho từng chủ đề và 30 lời mỗi buổi cho nhóm chung. Nội dung thay đổi theo ngày địa phương. Các tệp và quy tắc này được kiểm tra bằng `swift test --package-path packages/BibleFeedKit`.

## Nghe cầu nguyện trên Today

- **Pray now** phát riêng lời cầu nguyện cuối bài. **Guided reflection** phát bài đầy đủ. Nếu còn vị trí nghe dở, nút chuyển thành **Resume**. **Read** mở lời cầu nguyện dạng chữ của buổi hiện tại. Hai chế độ nghe dùng cùng bản thu trong app, độc lập với lịch sử nghe trong Audio library và API KJV.
- Chọn một trong 12 cảm xúc để đổi bài. Nếu chưa chọn, gợi ý luân phiên theo ngày và buổi. Dòng địa chỉ trên thẻ cầu nguyện lấy từ bản thu. Câu Kinh Thánh bên dưới vẫn theo lịch đọc riêng. **Prayer library** cho phép nghe một chủ đề khác mà không thay đổi cảm xúc trong ngày.
- Trong bài dài, chọn **Reflect** để đến phần suy ngẫm hoặc **Jump to prayer** để đến lời cầu nguyện. Khoảng lặng từ 5 giây có tùy chọn **Stay in silence**, **Repeat** và **Continue**. Mũi tên thu nhỏ giữ phiên đang nghe. **End session** đóng phiên. Chỉ nút **Amen** ghi nhận bước cầu nguyện theo ngày và buổi lúc bắt đầu phiên.
- Mỗi tệp trong `Resources/audio/*.transcript.json` có nhóm `prayer` với mã câu đầu tiên, mốc bắt đầu phần Kinh Thánh và phần suy ngẫm, cùng hai mốc cắt tính bằng giây trong bản thu gốc. Khi thay audio hoặc chạy lại công cụ tạo transcript, cần kiểm tra lại và gắn các mốc cho bản thu mới. Chạy `PrayerTimelineTests` và `PrayerPlayerTests` để kiểm tra.

## Hành trình cầu nguyện, yêu thích và nghe tiếp

- Vào **Today → 7-day prayer journeys** hoặc **Prayer library → Journeys**. Ba hành trình **From worry to peace**, **Courage to begin** và **Love after loss** sử dụng 12 bản thu có sẵn. Mỗi hành trình có bảy chủ đề khác nhau. Một bản thu có thể xuất hiện trong nhiều hành trình.
- Chọn bài của ngày và nghe bản ngắn hoặc bản hướng dẫn. **Amen** ở cuối phiên ghi nhận ngày vừa nghe và bước cầu nguyện của Daily Journey. **End session** không đánh dấu hoàn thành. Tiến độ theo ngày địa phương lúc bắt đầu phiên. Bài kế tiếp mở từ nửa đêm. Bỏ qua một ngày vẫn giữ nguyên tiến độ. Có thể nghe lại ngày đã hoàn thành. Mỗi hành trình lưu tiến độ riêng và không thay đổi hành trình đọc trong My Faith.
- Chạm trái tim trên Today, trong trình phát hoặc thư viện. Mở **Prayer library → Favorites** để xem các bài đã lưu, bài mới lưu nằm trên cùng. Một trái tim áp dụng cho cả hai phiên bản của cùng bài. Bỏ yêu thích vẫn giữ vị trí nghe.
- **Continue listening** hiển thị bài hướng dẫn gần đây nhất khi trình phát cầu nguyện đã đóng. Từng bài trong thư viện có **Resume** và **Start guided reflection over** khi có vị trí nghe dở. Khi nghe tiếp, trình phát tìm đúng vị trí trước khi phát giọng đọc và âm nền. Bài ngắn và phần chỉ còn âm nền không ghi đè vị trí của bài hướng dẫn.
- Thư viện lưu trên thiết bị với khóa `prayer.library.v1`. Mỗi bản thu giữ một vị trí cùng hành trình xuất phát. Trình phát cập nhật khoảng 5 giây một lần, khi tua, tạm dừng, chuyển bài, vào nền và kết thúc phiên. Không giữ vị trí trong 5 giây đầu hoặc 5 giây cuối. Hẹn giờ chỉ áp dụng trong phiên đang phát. Không đồng bộ tài khoản hoặc gọi API mới.
- `PrayerLibraryTests` trong BibleFeedKit kiểm tra dữ liệu, mốc đổi ngày và tiến độ. Bộ kiểm thử giao diện cùng tên trong RibbonUITests sử dụng một kho tùy chọn riêng theo UUID để kiểm tra qua nhiều lần mở app.

## Âm thanh và hẹn giờ khi ngủ

- Trong trình phát cầu nguyện, chạm biểu tượng chỉnh âm bên cạnh hình trăng để mở **Prayer sounds**. Chọn **Voice only**, **Gentle rain**, **Ocean waves**, **Forest** hoặc **Fireplace**. Hai thanh chỉnh độc lập tác động lên âm thanh trong app. Lựa chọn nền và âm lượng được lưu trên thiết bị. Nền âm chỉ áp dụng cho các phiên cầu nguyện.
- **Sleep timer** chuyển trình phát sang giao diện đêm. Chọn 10, 20, 30 hoặc 60 phút. Khi có âm nền, bài cầu nguyện phát một lần rồi chỉ còn âm nền. Chế độ chỉ giọng đọc lặp bài khi còn hơn 15 giây. Khi bật Fade out, âm lượng giảm dần trong 30 giây cuối. Chọn lại thời lượng để đặt lại giờ. **Cancel timer** hủy hẹn giờ khi còn lời đọc. **End sounds** kết thúc phần âm nền sau lời đọc.
- Đồng hồ tính thời gian nghe, dừng khi tạm dừng hoặc có cuộc gọi và tiếp tục khi phát lại. Khi thu nhỏ, thời gian còn lại hiện trên Mini Player. Đổi sang bài khác sẽ bỏ hẹn giờ. Chỉ bấm **Amen** mới ghi nhận bước cầu nguyện.
- Bốn tệp âm nền được tạo riêng bằng Sound và cân âm, ghép vòng rồi mã hóa CAF stereo 32 kHz IMA4. Mỗi tệp dài 24 hoặc 27 giây. Trình phát dùng tài nguyên có sẵn trong app. Hiệu ứng mây, ánh sáng, sao và gợn nước dừng khi app vào nền hoặc người dùng chọn Giảm chuyển động hay Chế độ nguồn điện thấp.
- Để kiểm tra hẹn giờ trong UI test, đối số Debug riêng cho bộ kiểm thử rút thời lượng xuống 8 giây. Các mốc thực được kiểm tra trong SleepCountdownTests bằng cách truyền thời điểm vào đồng hồ.

## Nghe khi khóa màn hình trên iOS 18

- Bắt đầu **Pray now** hoặc **Guided reflection** trên Today. Khi iOS hỏi, chọn **Allow** để giữ Live Activities của Ribbon. Mở Trung tâm thông báo hoặc nhấn giữ Dynamic Island trên máy có hỗ trợ. Chạm vào nội dung thẻ để mở lại đúng phiên, kể cả khi đã thu nhỏ trình phát.
- Thẻ hiển thị giai đoạn, câu đang đọc và thời gian còn lại. Khi bật Sleep timer, biểu tượng trăng báo đồng hồ đang đếm đến lúc tắt âm thanh. Tạm dừng sẽ giữ nguyên đồng hồ. Điều khiển mặc định của iOS vẫn dùng được khi Live Activities bị tắt. Các nút tua của phiên cầu nguyện nhảy 5 giây. Các nội dung khác giữ mức lùi 15 giây và tiến 30 giây.
- **Pray** chuyển đến lời cầu nguyện cuối bài. **Continue** đi qua khoảng lặng. **Replay** phát lại lời cầu nguyện. Trong phần chỉ còn âm nền, chọn **+ 10 min** để gia hạn khi còn tối đa 50 phút hoặc **End** để dừng âm nền. Tất cả thao tác này đều giữ nguyên tiến độ Daily Journey cho đến khi bấm **Amen** trong app.
- Vào **Prayer sounds → Lock Screen** để dùng thử các nút. Tắt **Show prayer words** nếu muốn ẩn lời, tên bài và địa chỉ câu trên thẻ và thông tin phát của hệ thống. Mặc định bật như phiên bản trước. Lựa chọn được lưu trên thiết bị, không thay đổi phần chữ trong app.
- App và widget dùng chung `PrayerActivityView` và `PrayerPlaybackIntent`. Nút chỉ tác động tới phiên có cùng mã. Đường dẫn `bibleapp://prayer/<UUID>` chỉ mở trình phát của phiên đang tồn tại. Không khởi động lại audio từ đường dẫn. Thẻ hoạt động bằng ActivityKit cục bộ, không gửi nội dung lên máy chủ.
- Chạy `PrayerPlayerTests` với `TEST_RUNNER_RIBBON_LIVE_ACTIVITY=1` đặt trước lệnh `xcodebuild test` trên simulator iPhone 16 Pro iOS 18.0 ở chiều dọc để thử cả Trung tâm thông báo và Dynamic Island. Các bài này cần Live Activities khả dụng. Trước khi phát hành, thử khóa máy thật, đổi tai nghe, nhận cuộc gọi, tắt quyền Live Activities và nghe qua mốc kết thúc hẹn giờ.

## Daily Journey

Chạm **Daily journey** dưới ngày tháng để đến thẻ **Your daily journey** sau phần suy ngẫm. Các bước thực hiện theo thứ tự tùy chọn.

- **Read today’s verse** được ghi nhận khi người dùng mở chương từ Today, nghe hết câu, chuyển sang nghe tiếp chương hoặc bấm **Mark read** nếu đã đọc trực tiếp trên thẻ. Chọn cảm xúc, đổi câu hoặc bắt đầu phát chưa tính là hoàn thành.
- **Take a moment to pray** mở lời cầu nguyện của buổi hiện tại. Bấm **Amen** buổi sáng hoặc buổi tối là đủ cho bước này. Trạng thái của từng buổi vẫn được lưu riêng.
- **Reflect on your day** mở cùng trình ghi nhật ký với Daily Reflection. Một mục đã lưu cho ngày đó là đủ, kể cả khi đổi câu hoặc bản dịch. Xóa mục cuối cùng của ngày sẽ bỏ dấu hoàn thành bước suy ngẫm.

**Last 7 days** gồm hôm nay và sáu ngày trước theo lịch địa phương. Một phần ba vòng tròn tương ứng một bước, dấu tích biểu thị ngày hoàn tất. Mỗi ngày mới bắt đầu lại, độc lập với hành trình đọc nhiều ngày trong My Faith. App dùng lại nhật ký và lịch cầu nguyện có sẵn. Trước phiên bản này, app chưa ghi riêng ngày đọc câu Today nên không suy ra bước đọc từ lịch hoạt động chung.

## Nghe câu trong Today

- **Listen · KJV** phát bản thu KJV của câu đang xem. Trong lúc nghe, thẻ dùng lời và số câu của KJV, kể cả khi người dùng đang chọn CPDV. Bấm dấu đóng để về bản dịch đang đọc. Đổi câu hoặc rời Today sẽ dừng đoạn nghe ngắn.
- App tải tệp MP3 và mốc đọc của chương song song. Đoạn nghe chỉ phát khi số mốc khớp với số câu KJV và thao tác tua hoàn tất. Điểm dừng là đầu câu kế tiếp hoặc cuối tệp nếu nghe câu cuối. Thiếu mốc hoặc lỗi mạng sẽ hiện **Retry**. Nghe riêng một câu không ghi đè tiến độ chương.
- **Continue chapter** chuyển sang trình đọc KJV, giữ vị trí hiện tại và dùng cài đặt Focus Mode của người dùng. Sau câu cuối, nút **Play chapter** phát lại từ đầu chương. **Replay** dùng lại bản thu và các mốc đã tải.

## Daily Reflection và Journal

- Cuộn xuống dưới lời cầu nguyện để đọc câu hỏi gợi ý. Chọn **Maybe later** để thu gọn, **Show** để mở lại. **Write a reflection** mở trình soạn. **Save** lưu một mục cho mỗi câu trong ngày theo ngày địa phương. Đổi bản dịch giữ nguyên nội dung đã lưu. Câu hỏi dựa trên đoạn Kinh Thánh, cảm xúc đã chọn hoặc chủ đề của câu.
- **My Faith → My library → Journal** hiển thị mục mới nhất trước. Tìm theo nội dung, câu hỏi, cảm xúc, lời hoặc địa chỉ câu Kinh Thánh. Chạm mục để sửa hoặc xóa có xác nhận. Chạm địa chỉ để mở chương theo bản dịch đã lưu.
- Nhật ký dùng SwiftData trên thiết bị, tách khỏi Notes và không gửi nội dung đến API audio. Chỉ nội dung đã bấm **Save** mới được lưu.

## Nghe Kinh Thánh

1. Trong **Bible**, nhấn tên bản dịch ở góc trên và chọn **King James Version**. Nhấn Play trên thẻ **Continue Reading** hoặc mở một chương rồi nhấn biểu tượng tai nghe. Lần đầu phát từ đầu chương. Khi mở lại, app tiếp tục từ vị trí nghe gần nhất nếu đã nghe được ít nhất 2 giây và còn hơn 2 giây.
2. Chạm hoặc kéo trên sóng âm để tua. Hai nút cạnh Play lùi và tiến 15 giây. Hai nút ngoài cùng chuyển từng câu. Khi đang phát trong Read Along, vuốt ngang để chuyển chương. Nhấn tiêu đề chương và bật **Autoplay next chapter** nếu muốn tự chuyển khi nghe hết. Tùy chọn này mặc định tắt.
3. Nhấn mũi tên xuống để thu nhỏ. Trên cả bốn tab, chạm ảnh hoặc tên chương trong Mini Player để mở lại đúng chế độ và vị trí nghe. Chạm dấu × để dừng hẳn. Nếu không tải được bản thu, chọn **Retry** hoặc **Use iOS voice**.
4. **Focus Mode** mặc định bật. Sau 7 giây phát mà không có thao tác, các nút điều khiển tự ẩn. Chạm màn hình để hiện lại. Có thể tắt trong menu tiêu đề chương. VoiceOver và Giảm chuyển động ngăn việc tự ẩn.
5. Nhấn **Sleep** hoặc biểu tượng trăng trong Mini Player để chọn 5, 15, 30 hoặc 60 phút. App tính thời gian nghe thực tế, tự sang chương kế tiếp, giảm dần giọng đọc và âm nền trong 15 giây cuối rồi tạm dừng tại vị trí đang nghe. Khi tạm dừng, chờ tải hoặc nghỉ giữa các lượt lặp, đồng hồ cũng dừng.
6. **End of chapter** dừng ở cuối chương ngay cả khi đã bật Autoplay. Chế độ này và lặp câu thay thế nhau. Chọn **Turn off timer** để hủy hẹn giờ mà vẫn nghe tiếp.

App tải MP3 và mốc từng câu song song từ [API KJV](../../workers/kjv-audio/README.md). Khi giọng đọc bắt đầu câu mới, app tô nền câu đó, hiện vạch đỏ bên lề và cuộn đến câu. Dấu tô vàng đã lưu vẫn được giữ nguyên. Khi tạm dừng, câu hiện tại giữ nguyên cho đến khi tua hoặc chọn câu khác. Khi bật Giảm chuyển động, trình đọc chuyển thẳng đến câu.

Mốc thời gian về muộn sẽ khớp với vị trí phát hiện tại. Nếu không tải được mốc, bản thu vẫn phát và người dùng có thể cuộn thủ công. Phần chữ vẫn đọc được ngoại tuyến. Để dùng giọng iOS, chọn câu rồi mở menu tiêu đề → **Read from verse … with iOS voice**. BSB và CPDV tiếp tục dùng giọng iOS. Thư viện suy niệm giữ danh mục riêng.

Thanh sóng âm và năm cột trên nút Sound dùng dữ liệu biên độ tính trước từ MP3, không cần gọi thêm API hoặc dùng micro. Khi thay bản thu, tạo lại `Resources/json/kjv_waveforms.json` bằng `python3 tools/build_kjv_waveforms.py /path/to/kjv` từ thư mục gốc với numpy và soundfile. Mỗi chương gồm 80 cột tổng quan và một mẫu âm lượng mỗi 200 ms. Khi bật Giảm chuyển động hoặc Chế độ nguồn điện thấp, các cột đứng yên và nút phát không có quầng sáng.

## Tải ngoại tuyến và hàng đợi KJV

1. Chọn **Bible → KJV → Downloads → Books**, tìm tên sách. Nhấn mũi tên xuống để tải một chương hoặc **Download book** để tải cả sách. Khi đang nghe, bạn cũng có thể nhấn tên chương rồi chọn **Download chapter**.
2. Mỗi chương gồm MP3 và dữ liệu tô sáng theo câu. App tải tối đa hai chương cùng lúc. Nếu iOS tạm ngưng app, hãy mở lại để tiếp tục các chương đang chờ. Tệp chưa hoàn tất sẽ tải lại từ đầu. Mục **Downloads** hiển thị dung lượng, cho phép hủy, thử lại hoặc xóa từng chương bằng dấu tích xanh sau khi đóng trình phát.
3. Mở lại chương đã tải để thấy **KJV · OFFLINE**. App ưu tiên bản trên máy cho cả đoạn nghe từ Today và chương trong hàng đợi.
4. Trong **Queue**, nhấn **+** cạnh chương muốn nghe sau. Chọn biểu tượng hàng đợi để đưa chương lên đầu hoặc bỏ khỏi danh sách. Chọn **Edit** để kéo đổi thứ tự. **Download queue** tải các chương đang chờ.
5. Hàng đợi được lưu qua các lần mở app, phát trước các chương tự động và hoạt động cả khi tắt Autoplay. **End of chapter** và hẹn giờ đã hết sẽ giữ chương tiếp theo trong hàng đợi. Khi xóa bản tải, chương vẫn còn trong hàng đợi và sẽ cần mạng để phát.

## Daily Listening Sessions và Listening History

Mở **Today**, chọn cảm xúc nếu muốn và nhấn nút phát trên thẻ ngay dưới phần cảm xúc. Chạm tên buổi để đổi thời lượng. Theo giờ địa phương, phiên sáng (5–12 giờ) kéo dài 5 phút, buổi trưa (12–18 giờ) 3 phút, buổi tối (18–21 giờ) 7 phút và trước khi ngủ (21–5 giờ) 20 phút. Khi không chọn cảm xúc, app luân phiên chủ đề theo ngày và buổi.

- **Breathe → Scripture → Reflect → Pray → Rest** phát liên tục. Nhấn một đoạn trên thanh tiến trình để chuyển bước. Nút chuyển tiếp ở bước cuối đưa đến **Amen**. Chỉ bấm Amen mới ghi nhận cầu nguyện vào Daily Journey theo ngày và buổi bắt đầu phiên.
- Các phiên dùng 12 bản thu đã có trong app với mốc đọc Kinh Thánh, suy ngẫm, lời cầu nguyện và 4 âm nền. Mỗi chủ đề có một đoạn Kinh Thánh khớp với lời dẫn trong bản thu. Phiên trước khi ngủ dành phần thời gian còn lại cho âm nền sau lời nguyện. Tất cả phát ngoại tuyến, không cần tải thêm chương KJV. Hàng đợi chương độc lập.
- Bấm trái tim để lưu tổ hợp buổi và chủ đề. Dùng mũi tên xuống để nghe tiếp qua Mini Player. Có thể tạm dừng, phát tiếp và tua từ Now Playing.
- Mở **My Faith → Listening history** để xem 7 hoặc 30 ngày gần nhất, các phiên đã lưu và lịch sử phát lại. Bản ghi bắt đầu từ khi cài bản P11. Thời gian được tính bằng đồng hồ đơn điệu khi trình phát thực sự chạy, bao gồm các đoạn tĩnh lặng của phiên. Tua không cộng thời gian nhảy qua. Tạm dừng, chờ tải và âm nền chạy riêng sau một bài cầu nguyện thông thường không được tính. Phiên đi qua nửa đêm được chia theo ngày địa phương. Dữ liệu lưu trên máy bằng SwiftData. **Listening insights** vẫn dành riêng cho trình phát cầu nguyện trước đây.
- Kiểm tra bằng DailyListeningTests trong BibleFeedKit và testDailyListeningSession, testDailySessionInBackground, testChapterAndPrayerHistory trong RibbonUITests. Bài cuối cần TEST_RUNNER_RIBBON_LIVE_AUDIO=1 để phát trực tuyến Psalm 23.

## Playlist cá nhân và bộ sưu tập theo chủ đề

Mở **My Faith → Playlists** hoặc **Today → Playlists** dưới Prayer library. App có tám bộ sưu tập cho lúc lo lắng, bắt đầu ngày mới, trước khi ngủ, gia đình, mất mát, sau một cuộc trò chuyện khó khăn, lòng biết ơn và lúc mệt mỏi.

- **New → Add audio** cho phép chọn nhiều lời nguyện ngắn, bài suy ngẫm, Thánh Vịnh, phiên nghe và chương KJV. Bấm **Add** ở cuối màn hình để lưu theo thứ tự đã chọn. Cùng một bản thu có thể có cả phiên bản ngắn và đầy đủ. Mỗi phiên bản chỉ xuất hiện một lần trong danh sách.
- Trong bộ sưu tập, bấm **Save as playlist** để lưu bản sao. Dùng **Edit** để kéo đổi thứ tự hoặc xóa từng mục. Menu trên thanh điều hướng có **Rename** và **Delete playlist**. Thay đổi chỉ áp dụng khi phát danh sách lần sau.
- **Play all** phát từ đầu. **Shuffle** tạo thứ tự ngẫu nhiên cho lượt nghe. Chạm tên bài để bắt đầu từ vị trí đó. Mini Player cho phép đổi tab và mở lại danh sách đang phát. Khi hết danh sách, bấm phát lại để bắt đầu từ bài đầu tiên. Khi bản thu không tải được, thử lại hoặc chuyển sang bài tiếp theo.
- Nhấn giữ tiêu đề trên Mini Player hoặc một mục trong **Listening history** để chọn **Add to playlist**. Bạn cũng có thể thêm chương từ menu tiêu đề KJV, hoặc chọn **Queue → Save queue to playlist**. Phát playlist không lấy mất các chương trong hàng đợi KJV. Thời gian nghe tiếp tục được ghi trong lịch sử. Tự chuyển bài không tự đánh dấu Amen.
- **Download for offline** tải các chương KJV còn thiếu cùng mốc thời gian. Các câu KJV dùng chung bản tải của chương chứa câu đó. Những bản thu đã có trong app có thể nghe ngay. Quản lý tệp trong **Bible → KJV → Downloads**. Xóa playlist không xóa bản tải hoặc lịch sử.
- Playlist được lưu cục bộ bằng SwiftData, không đồng bộ giữa các thiết bị. Nội dung trong **Collections** được đóng gói cùng ứng dụng. Không có yêu cầu API mới để lấy danh sách.

Kiểm tra bằng **AudioPlaylistTests** của BibleFeedKit và **testPersonalPlaylist**, **testThemedCollection**, **testPlaylistKeepsOfflineBibleQueue** của RibbonUITests. Bài kiểm tra tải Psalm 23 cần TEST_RUNNER_RIBBON_LIVE_AUDIO=1.

## P13 · Smart Listening

- Trong **Today**, ngay dưới Daily Session, mở **Bedtime Mode** để nghe Peace Before Sleep. Nhấn tên danh sách để chuyển bài hoặc về trình phát thường. Playlist cá nhân và các bộ sưu tập trước đây cũng có nút **Bedtime Mode**. Thu nhỏ bằng mũi tên xuống để tiếp tục nghe qua các tab.
- Phần lời theo mốc đọc của từng câu. Nút trái tim dùng chung mục yêu thích với thư viện cầu nguyện. **Sound** cho chọn giọng đọc riêng hoặc tiếng mưa, biển, rừng, lửa. **Mix** chỉnh riêng hai mức âm lượng. Khi phát, các nút mờ đi sau 9 giây và sáng lại khi chạm màn hình. Reduce Motion, VoiceOver và chế độ nguồn điện thấp tắt tự làm mờ. Khi thay đổi bản thu, chạy `python3 tools/build_listening_waveforms.py` với ffmpeg để tạo lại các cột dạng sóng từ bản thu gốc.
- Đóng Mini Player khi đang nghe dở hoặc mở lại app. **Continue Listening** xuất hiện ở đầu Today. **Resume** khôi phục đúng bài, thời điểm tương đối trong bài và thứ tự phát kể cả Shuffle. **Restart** phát lại bài hiện tại từ đầu. Bản lưu cục bộ được cập nhật định kỳ, khi tua, tạm dừng và khi app vào nền. Việc sửa playlist gốc không thay đổi bản lưu của lượt đang nghe. Khi nghe hết bài cuối, thẻ biến mất.
- Đặt **Sleep Timer** trên màn phát hoặc Mini Player. Chọn 5, 10, 15, 20, 30, 45, 60 phút, **Custom** từ 1 đến 180 phút, **End of current track** hoặc **End of playlist** nếu đang phát danh sách. Trình phát KJV và cầu nguyện riêng vẫn có các lựa chọn nhanh cùng nút mở thêm tùy chọn. Thời gian tạm dừng và chờ chuyển bài không tính vào đồng hồ của playlist. Khi hết danh sách trước giờ hẹn, âm nền đã chọn tiếp tục đến hết giờ. Nếu chỉ chọn giọng đọc, danh sách kết thúc sau bài cuối.
- **Made for You → See all** cho đổi buổi và cảm xúc để thử gợi ý. Lựa chọn trên màn này chỉ dùng cho lượt xem hiện tại. Ứng dụng ưu tiên cảm xúc, sau đó là khung giờ, bài yêu thích và thời lượng nghe trong 7 ngày gần đây. Bảy bộ mới dùng bản thu đóng gói, không gọi dịch vụ đề xuất.
- **Today → My routine** hoặc **My Faith → My Listening Routine** cho thêm, sửa, xóa lịch theo giờ địa phương và thứ trong tuần. Ba lịch mẫu mặc định tắt. Khi bật lịch, iOS xin quyền thông báo nếu cần. Chạm thông báo để phát bộ sưu tập. **Preview reminder** xem thử ngay cả khi chưa cấp quyền. Lịch và tiến độ chỉ lưu trên thiết bị. Lịch nghe tách riêng với nhắc cầu nguyện hằng ngày.
- Kiểm tra bằng `SmartListeningTests`, `testBedtimeListening`, `testBedtimeBoundaries` và `testPicksAndRoutine`. UI test dùng kho riêng và bỏ qua gửi thông báo thật. Trước phát hành cần thử mở từ thông báo iOS khi khóa máy và khi tắt hẳn app.

## Chuyển động trên iOS 18

`Views/Ribbon/RibbonMotion.swift` chọn mức chuyển động qua môi trường SwiftUI. Khi iPhone bật Giảm chuyển động hoặc Chế độ nguồn điện thấp, app dùng phản hồi tĩnh hoặc đổi độ mờ trong 140 ms. Khi app vào nền, các hiệu ứng tùy chỉnh tắt. Các chuyển cảnh do iOS quản lý vẫn theo cài đặt hệ thống.

- **Today** có hiệu ứng xuất hiện lần đầu, đổi ánh sáng sáng/tối, kéo dải ruy băng khi lưu và xác nhận sau khi bấm Amen. Hiệu ứng ánh sáng chạy một lượt.
- **Bible** dùng chuyển cảnh zoom từ gáy sách đến bộ chọn chương. Khi vuốt, chỉ vùng đọc trượt sang chương mới. Chữ giữ nguyên vị trí trong lúc nền tô sáng trải theo từng dòng.
- **Personalize** cho phép kéo ngang các mẫu hình nền. Ảnh lưu không chứa hiệu ứng xem trước. Dấu tích chỉ xuất hiện khi Photos xác nhận đã lưu.
- **My Faith** lưu tiến độ trước khi vẽ dấu tích, sau đó cập nhật thanh tiến độ ở màn hình chính. Việc ghi nhận ngày hoàn thành không phụ thuộc vào thời gian chạy hiệu ứng.

## Kiểm thử và phát hành

Từ thư mục gốc, chạy `swift test --package-path packages/BibleFeedKit`. Trong Xcode, dùng **Product → Test** với scheme `BibleApp` để chạy `RibbonUITests`. Bộ kiểm thử giao diện chạy với SwiftData trong bộ nhớ, bỏ qua quảng cáo và yêu cầu theo dõi. Các ảnh được đính kèm trong báo cáo kiểm thử.

`testMissingRecordingOffersVoiceAndRetry` dùng đường dẫn không tồn tại trong bản Debug để thử nút tải lại và giọng iOS. `JournalTests` kiểm tra nhật ký. `TodayAudioTests/testLiveVerseAndHandoff` và `testLiveKJVPlayback` chỉ chạy khi bật `RIBBON_LIVE_AUDIO=1` trong môi trường kiểm thử. Bài này cần Internet và có thể phát âm thanh. Từ thư mục gốc, chạy lệnh sau nếu máy có iPhone 16 Pro Simulator với iOS 18.0.

```sh
TEST_RUNNER_RIBBON_LIVE_AUDIO=1 xcodebuild test \
  -project BibleApp/BibleApp.xcodeproj -scheme BibleApp \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.0' \
  -only-testing:RibbonUITests/TodayAudioTests -only-testing:RibbonUITests/JournalTests \
  -only-testing:RibbonUITests/RibbonUITests/testLiveKJVPlayback \
  -only-testing:RibbonUITests/RibbonUITests/testLiveAudioFocusMode \
  -only-testing:RibbonUITests/RibbonUITests/testLiveLongKJVChapter
```

Hai bài kiểm thử `testMotionAcrossTabs` và `testReducedMotionActions` kiểm tra kết quả thao tác khi chuyển động đầy đủ và khi giảm chuyển động. Bài thứ hai ép app dùng chế độ giảm chuyển động bằng đối số Debug riêng của UI test, giữ nguyên thiết lập trợ năng của máy. Trên iPhone thật, có thể đối chiếu bằng **Cài đặt → Trợ năng → Chuyển động → Giảm chuyển động**.

Trước khi phát hành, kiểm tra ký số và App Group cho cả hai target, kiểm tra lưu ảnh, đọc thành tiếng và widget trên iPhone thật. Dự án đang giữ mã quảng cáo thử nghiệm trong `Info.plist` và `Ads/AdsConfig.swift`.
