# Bible Widget iOS – Danh sách tính năng

Cập nhật 02/12/2026 · Bản online: https://claude.ai/artifact/5VG6neQvWGuWvF2kPfUVUq

Nghiên cứu đối thủ và thị trường nằm trong `research/`:

- `research/thi-truong-de-xuat.html` — bản tóm tắt thị trường và hai hướng triển khai
- `research/market-segmentation.html` — bản đồ 9 phân khúc
- `research/competitor-research.html` — số liệu từng đối thủ

App widget câu Kinh Thánh cho iOS: phần đọc miễn phí mãi, đổi câu theo tâm trạng, chỉ thu tiền cho phần thêm. Bản v1.0 gồm 17 tính năng, ra thị trường Mỹ, tiếng Anh

## Code base hiện có

Repo đã có app Kinh Thánh dạng feed vuốt, viết bằng SwiftUI, commit mới nhất 3b9ce8c ngày 01/10/2026

- Feed vuốt câu Kinh Thánh, 3.000 câu đã chọn lọc, mỗi câu có đoạn ngữ cảnh ngắn
- 12 chủ đề gắn sẵn cho 3.000 câu (khoảng 380–550 câu mỗi chủ đề): anxiety, hope, love, forgiveness, strength, guidance, peace, doubt, purpose, gratitude, grief, worth
- 3 bản dịch: KJV, BSB, CPDV (Công giáo)
- Onboarding chọn 3–5 chủ đề
- Tab Saved (yêu thích), streak theo ngày
- Tab Listen: nghe audio chạy nền, chữ chạy theo lời (karaoke), Live Activity lời bài
- Live Activity phiên đọc trên màn khoá: Next, Save, End
- Widget Verse of the Day: small, medium, rectangular, inline, có nút bookmark, mở app tới đúng câu
- Quảng cáo AdMob: App Open + Interstitial, đang dùng ID test
- Package `BibleFeedKit` có unit test, thư mục `tools/` có script chọn lọc và kiểm tra nội dung

Ba điểm lệch với kế hoạch, đã chốt 02/12:

- Deployment target iOS 26.4 → chốt hạ xuống iOS 17
- Quảng cáo AdMob → chốt giữ cho người dùng Free, Premium không quảng cáo
- Feed vuốt → chốt giữ, widget và tâm trạng là điểm bán chính

## Nguyên tắc

Ba luật này rút từ review của đối thủ, dùng để quyết khi có tính năng mới

1. Câu Kinh Thánh luôn miễn phí: widget mỗi ngày, chọn bản dịch, đọc cả chương không bao giờ khoá
2. Giá minh bạch: chỉ gói năm và trọn đời, không gói tuần, nhắc trước 1 ngày khi trial sắp hết
3. Kinh Thánh là chính: không AI viết lời giải thích, mọi câu theo tâm trạng do người chọn và kiểm tra

## Tính năng v1.0

17 tính năng, 11 cái miễn phí hoàn toàn. Chỉ số chính của bản này là tỉ lệ người dùng thêm widget, không phải doanh thu

| # | Nhóm | Tính năng | Gói | Ghi chú | Hiện trạng |
| --- | --- | --- | --- | --- | --- |
| 1 | Onboarding | 3–4 màn: chọn bản dịch, chọn tâm trạng hay gặp, chọn giờ nhận câu, hướng dẫn thêm widget từng bước bằng ảnh động | Free | Kết thúc onboarding bằng paywall | Một phần: có chọn chủ đề, chưa có chọn bản dịch, giờ nhận câu, hướng dẫn widget, paywall |
| 2 | Câu mỗi ngày | Mỗi ngày 1 câu, đổi đúng giờ đã chọn, không lặp lại trong 60 ngày | Free | Lên lịch timeline WidgetKit nhiều ngày để tránh lỗi “câu đứng yên” của đối thủ | Một phần: VerseOfTheDay không lặp tới khi hết vòng, nhưng đổi lúc 0h chứ chưa theo giờ chọn |
| 3 | Widget màn khoá | Inline, rectangular, circular | Free | | Một phần: có rectangular, inline; thiếu circular |
| 4 | Widget màn chính | Small, medium, large, 3 theme mặc định | Free | | Một phần: có small, medium; thiếu large và theme |
| 5 | Widget tương tác | Chạm chọn tâm trạng, chạm “đã đọc”, chạm “câu khác” | Free | Cần AppIntents, nên tối thiểu iOS 17 | Một phần: có nút bookmark; thiếu tâm trạng, đã đọc, câu khác |
| 6 | Tâm trạng | Khoảng 10 tâm trạng: lo âu, buồn, cô đơn, sợ hãi, mệt mỏi, mất người thân, chờ đợi, cám dỗ, biết ơn, vui. Chọn trong app hoặc trên widget, câu đổi ngay | Free | Lịch sử tâm trạng 7 ngày trong app | Một phần: có 12 chủ đề × 3.000 câu; chưa có chọn tâm trạng theo ngày, trên widget, lịch sử |
| 7 | Đọc ngữ cảnh | Chạm câu để mở cả chương, câu đó được tô sáng. Chọn sách/chương, cỡ chữ, chế độ tối | Free | Reader cơ bản, không highlight nhiều màu hay ghi chú | Một phần: có đoạn ngữ cảnh ngắn; chưa có màn đọc cả chương |
| 8 | Yêu thích | Lưu câu, xem lại danh sách | Free | Không giới hạn số câu | Đã có: tab Saved |
| 9 | Chia sẻ | Xuất câu thành ảnh story 9:16 hoặc vuông, có tên app nhỏ ở góc | Free | Kênh tăng trưởng tự nhiên | Chưa có |
| 10 | Thông báo | 1 thông báo mỗi ngày với câu hôm nay, giờ tuỳ chọn | Free | | Chưa có |
| 11 | Hành trình 30 ngày | Mỗi ngày 1 đoạn đọc + 1 câu hỏi suy ngẫm, widget hiện câu của hành trình. 3 hành trình lúc ra mắt | Hành trình đầu Free, còn lại Premium | Gợi ý: mất người thân, lo âu, mùa chờ đợi | Chưa có |
| 12 | Giao diện | Thêm theme, font, ảnh nền lấy từ thư viện ảnh | Premium | Bản Free có 3 theme | Chưa có |
| 13 | StandBy + nhiều widget | Widget riêng cho StandBy ban đêm. Đặt nhiều widget với cấu hình khác nhau (bản dịch, tâm trạng) | Premium | | Chưa có |
| 14 | Mua hàng | Mua Premium để bỏ quảng cáo và mở khoá phần thêm. Gói năm, gói trọn đời, trial có thông báo nhắc trước 1 ngày, khôi phục mua, link quản lý gói | — | RevenueCat, đã dùng ở AirTag | Chưa có (đang dùng quảng cáo AdMob) |
| 15 | Cài đặt | Bản dịch, giờ đổi câu, giờ thông báo, sáng/tối, gửi phản hồi | Free | | Một phần: chọn bản dịch nằm trong Library |
| 16 | Đo lường | Firebase, 1 event cho 1 hành động: từng bước onboarding, widget_added, mood_selected, journey_day_done, paywall_view, purchase | — | widget_added đọc từ WidgetCenter khi mở app | Chưa có |
| 17 | Xin đánh giá | Hỏi rating sau lần thứ 3 chọn tâm trạng hoặc lưu câu | — | Không hỏi trong lần mở đầu tiên | Chưa có |

## Nội dung cần chuẩn bị

Phần tốn công nhất không phải code mà là thư viện câu theo tâm trạng, nên làm song song ngay từ đầu

- [x] Văn bản Kinh Thánh offline: đã có KJV, BSB, CPDV trong `data/source/`. WEB chưa có, cân nhắc bỏ vì đã đủ 3 bản
- [ ] Kiểm tra lại giấy phép BSB và CPDV trước khi phát hành
- [x] Thư viện câu theo tâm trạng: đã có 12 chủ đề × 3.000 câu, mã dạng GEN.1.1 dùng chung cho các bản dịch
- [ ] Rà lại 12 chủ đề có khớp danh sách tâm trạng không (đang thiếu cô đơn, mệt mỏi, chờ đợi, cám dỗ, vui)
- [x] Danh sách câu mỗi ngày: lấy từ nhóm tier 1 trong 3.000 câu, không lặp tới khi hết vòng
- [ ] 3 hành trình 30 ngày: đoạn đọc mỗi ngày + 1 câu hỏi suy ngẫm do người viết, nhờ một mục sư hoặc người có chuyên môn đọc lại
- [ ] Bộ theme: 3 theme Free + khoảng 10 theme Premium, ảnh nền có bản quyền rõ ràng
- [ ] Ảnh động hướng dẫn thêm widget màn khoá và màn chính

## Sau v1.0

Chỉ làm khi số liệu v1.0 cho thấy người dùng giữ widget qua tuần đầu

- Thêm hành trình mới theo mùa: Mùa Vọng, Mùa Chay, đầu năm mới — lý do để mở lại app và để làm In-App Event
- Complication cho Apple Watch
- Siri và Shortcuts: “câu Kinh Thánh hôm nay”
- Đồng bộ iCloud cho yêu thích và tiến độ hành trình
- Đọc câu thành tiếng bằng giọng máy của iOS
- Tiếng Tây Ban Nha: review đối thủ có nhiều người dùng nói tiếng Tây Ban Nha, cần tìm bản dịch public domain
- Bản Android dùng chung thư viện nội dung

## Không làm

- AI chat hoặc AI viết lời giải thích: bão hoà, tốn chi phí API, người dùng sợ AI trích sai
- Reader đầy đủ kiểu YouVersion: kế hoạch đọc cả năm, highlight, ghi chú, bài học
- Cộng đồng, bạn bè, bảng xếp hạng
- Gói tuần
- Chặn app kiểu Screen Time: thị trường iOS đã kín
- Bản dịch có bản quyền (NIV, ESV) ở v1.0

## Câu hỏi còn mở

- [x] Công nghệ: SwiftUI native (chốt 02/12), UIKit chỉ khi cần cho màn đọc chương
- [ ] Paywall sau onboarding có nút đóng hay không
- [ ] Giá gói năm và trọn đời: cần so giá đối thủ trước khi chốt
- [ ] Trial: có hay không, dài bao nhiêu ngày
- [ ] Tên app: cần có “Bible Verse Widget” hoặc “Lock Screen” trong title
- [ ] 3 hành trình đầu tiên là chủ đề nào, ai viết và ai đọc lại
- [x] iOS tối thiểu: iOS 17 (chốt 02/12)
- [x] Quảng cáo: giữ AdMob cho người dùng Free, Premium không có quảng cáo (chốt 02/12). Cách hiện, tần suất, ID thật để sau
- [x] Feed vuốt: giữ (chốt 02/12)

## Checklist triển khai

Làm theo thứ tự từ trên xuống. Giai đoạn 2 (nội dung) chạy song song với giai đoạn 3–5 vì tốn thời gian nhất

### 0. Chuẩn bị

- [x] Bundle ID: com.trailbyte.bible.widget
- [ ] Chốt tên tạm
- [x] Project Xcode: app SwiftUI + Widget Extension (BibleAppWidgets)
- [x] Hạ deployment target từ iOS 26.4 xuống iOS 17 (build pass, chưa test trên máy iOS 17)
- [x] App Group cho app và widget
- [ ] Tạo app trên App Store Connect
- [ ] Tạo project Firebase (Analytics, Crashlytics)
- [ ] Tạo project RevenueCat, nối với App Store Connect
- [x] Văn bản gốc BSB, KJV, CPDV trong `data/source/`
- [ ] Lưu file license kèm văn bản gốc

### 1. Mockup HTML — duyệt trước khi code

- [ ] Onboarding 3–4 màn + paywall cuối onboarding
- [ ] Widget màn khoá: inline, rectangular, circular
- [ ] Widget màn chính: small, medium, large, 3 theme Free
- [ ] Home trong app + chọn tâm trạng
- [ ] Màn đọc chương, yêu thích, ảnh chia sẻ
- [ ] Hành trình 30 ngày + cài đặt
- [ ] Bạn duyệt và chốt UI

### 2. Nội dung

- [x] Nội dung đã chia shard JSON trong app, khoá chung sách.chương.câu
- [x] Danh sách câu mỗi ngày
- [x] Thư viện tâm trạng: 12 chủ đề × 3.000 câu
- [ ] Viết 3 hành trình 30 ngày (đoạn đọc + câu hỏi suy ngẫm)
- [ ] Người có chuyên môn đọc lại hành trình và thư viện tâm trạng
- [ ] 3 theme Free + khoảng 10 theme Premium, ảnh nền có bản quyền
- [ ] Ảnh động hướng dẫn thêm widget

### 3. Nền tảng code

- [x] Tầng dữ liệu: ContentStore đọc shard JSON, snapshot widget dùng chung qua App Group
- [ ] Bộ chọn câu mỗi ngày: đã có VerseOfTheDay, cần thêm đổi theo giờ người dùng chọn
- [ ] Design system: màu, font, theme, view thẻ câu dùng chung cho app, widget và ảnh chia sẻ
- [x] SwiftData: UserState đã lưu đã xem, yêu thích, chủ đề, ngày hoạt động, bản dịch
- [ ] Thêm tiến độ hành trình và lịch sử tâm trạng vào SwiftData
- [ ] Lớp analytics bọc Firebase

### 4. Widget

- [ ] 3 widget màn khoá: đã có rectangular, inline; thêm circular
- [ ] 3 widget màn chính: đã có small, medium; thêm large
- [ ] Timeline lên lịch trước nhiều ngày
- [ ] AppIntents: đã có bookmark; thêm chọn tâm trạng, đánh dấu đã đọc, câu khác
- [ ] Cấu hình widget: bản dịch, tâm trạng, theme
- [ ] Widget StandBy (Premium)
- [ ] Khoá cấu hình nhiều widget cho Premium

### 5. Màn hình trong app

- [ ] Onboarding: đã có chọn chủ đề, thêm các màn còn lại
- [ ] Home: câu hôm nay + chọn tâm trạng + lịch sử 7 ngày
- [ ] Màn đọc chương, tô sáng câu đang xem (feed hiện chỉ có đoạn ngữ cảnh ngắn)
- [x] Yêu thích (tab Saved)
- [ ] Xuất ảnh chia sẻ 9:16 và vuông
- [ ] Hành trình 30 ngày, hành trình đầu Free
- [ ] Cài đặt
- [ ] Thông báo câu mỗi ngày

### 6. Mua hàng

- [ ] Tắt quảng cáo khi người dùng là Premium
- [ ] Tạo sản phẩm gói năm và trọn đời trên App Store Connect + RevenueCat
- [ ] Paywall cuối onboarding
- [ ] Khoá tính năng Premium: hành trình 2–3, theme, StandBy, nhiều widget
- [ ] Khôi phục mua + link quản lý gói
- [ ] Thông báo nhắc trước 1 ngày khi trial sắp hết
- [ ] Test mua bằng sandbox

### 7. Đo lường

- [ ] Event từng bước onboarding, widget_added, mood_selected, journey_day_done, paywall_view, purchase
- [ ] Viết tài liệu event cho từng tính năng
- [ ] Xin đánh giá sau lần thứ 3 chọn tâm trạng hoặc lưu câu
- [ ] Kiểm tra event trên Firebase DebugView

### 8. Phát hành

- [ ] Test trên máy thật: iOS 17, iOS 18, máy nhỏ và máy lớn
- [ ] Privacy Policy, Terms of Use
- [ ] Listing: title, subtitle, keyword, mô tả
- [ ] Screenshot App Store
- [ ] TestFlight
- [ ] Nộp duyệt
