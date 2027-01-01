# Ribbon 1.0 · Kiểm tra dữ liệu trước TestFlight

Chạy từ thư mục gốc trên Mac có Python 3.9+, Swift 6 và ffmpeg. Công cụ biên dịch BibleFeedKit cùng RibbonMood trong thư mục tạm. Không cần iPhone hay thông tin đăng nhập Cloudflare.

## Chạy từ bản sao repo

```sh
python3 -B tools/audit_ribbon_data.py --output /tmp/ribbon-local
```

Lệnh này kiểm tra dữ liệu chữ, lịch Today, lời cầu nguyện, file âm thanh kèm app, waveform và các mốc tô sáng KJV. Các trường số chương MP3 đã giải mã, số khoảng phát và số mốc Whisper đã so sánh bằng 0 khi thiếu đầu vào tương ứng.

## Chạy với bộ audio gốc

```sh
python3 -B tools/audit_ribbon_data.py \
  --recordings /path/to/upload \
  --whisper /path/to/timing/whisper \
  --origin https://ribbon-bible-audio.viet6990072.workers.dev \
  --output /tmp/ribbon-full
```

- Thư mục upload chứa `kjv/01-Genesis/Genesis-001.mp3` và các chương tiếp theo. ffmpeg giải mã toàn bộ từng file, đo thời lượng từ số mẫu PCM và bỏ mẫu sau khi kiểm tra.
- Thư mục Whisper chứa từng mảng mili giây như `GEN.1.json`. Báo cáo xếp các câu chênh trên 500 ms theo độ lệch tuyệt đối. Đây là ngưỡng chọn mẫu để nghe lại. Bộ kiểm tra không tự thay đổi timestamp.
- Bỏ `--origin` để chạy hoàn toàn ngoại tuyến. Nếu có tham số này, công cụ gọi verify.py qua GET và HEAD cho danh mục, MP3 và mốc câu, thử ba khoảng byte ở bốn chương. Khi có bộ gốc, công cụ so cả kích thước và ETag của từng MP3 với file đã upload dạng một phần. Mỗi lần kiểm tra đầy đủ tạo khoảng 2.500 yêu cầu đọc.
- Mỗi tùy chọn trên có thể dùng riêng. Chỉ sử dụng thư mục đầu ra dành cho báo cáo. Chạy lại sẽ ghi đè các tệp báo cáo cùng tên.

## Đọc kết quả

Mở `index.html` bằng trình duyệt trên Mac. Nút nghe phụ đề dùng file M4A trong repo. Nút nghe KJV chỉ xuất hiện khi đã kiểm tra Cloudflare và sẽ yêu cầu audio từ API khi bấm. Nếu di chuyển repo, tạo lại báo cáo để cập nhật đường dẫn.

- `audit.json` lưu số liệu, lỗi, vị trí trống từng bản dịch, các mục cần nghe lại và nhật ký Cloudflare khi có.
- `captions.csv` ghi số dòng tính từ 1 và kết quả tra cứu bằng PrayerTimeline.captions. Dòng có thời lượng bằng 0 là lỗi. Dòng cuối vượt thời lượng khai báo tối đa 100 ms được tách thành cảnh báo.
- `today.csv` ghi lịch năm 2027 theo giờ Việt Nam cho mặc định, từng chủ đề và tất cả chủ đề. Kiểm tra cầu nguyện chạy cả hai buổi với lịch sử nghe trống.
- `chapters.csv` ghi thời lượng giải mã và biên mốc câu. `review.csv` ghi mốc triển khai trừ mốc Whisper, theo mili giây. Cột `reviewedOnsetMs` để trống nếu chưa xác nhận với đúng MP3.

Mã thoát 0 khi các kiểm tra đã chạy không có lỗi. Mã 1 kèm báo cáo chỉ ra lỗi dữ liệu. Khi biên dịch, đọc JSON hoặc mạng thất bại, kiểm tra nhật ký lỗi và chạy lại ở thư mục đầu ra mới. Chỉ dùng kết quả sau khi có dòng tổng kết của lần chạy hiện tại.

Các mốc được thử ngay tại thời điểm bắt đầu và trước đó 1 ms bằng VerseTimeline. Khoảng phát cuối dùng thời lượng thực nếu có MP3 gốc. Cần nghe để xác nhận độ khớp với lời đọc. CPDV dùng danh mục 73 sách cùng bảng quy đổi của feed. Trình đọc bỏ qua vị trí trống trong từng bản dịch. Không tự chèn nội dung từ bản khác.

## P4.2 · Đối chiếu âm thanh

Đợt đầu có 39 mốc chênh Whisper trên 500 ms. Đã nghe từ đầu câu, đối chiếu với nhận dạng từ và đo điểm bắt đầu tiếng sau khoảng nghỉ trên MP3 gốc. Mốc đang phát sớm hơn điểm đo 5–20 ms nên được giữ nguyên. Số đo là ước lượng theo tín hiệu, không bao gồm độ trễ của thiết bị phát.

[Bảng đối chiếu](../data/curation/kjv_timing_review.csv) gắn từng kết quả với địa chỉ câu, mốc Whisper, mốc triển khai và SHA-256 của MP3. Nếu một trong các giá trị đổi hoặc không có file gốc để so sánh, mốc chênh trên 500 ms sẽ xuất hiện lại trong nhóm cần nghe. Không dùng bảng này để ghi đè mốc phát.

Đối với lời cầu nguyện, giữ nguyên các trường trong `prayer` cùng những khoảng lặng từ 5 giây trở lên. Khi tạo lại phụ đề, `align_transcript.py` ghi bản ứng viên riêng nếu đã có mốc cầu nguyện được duyệt. Nghe đối chiếu trước khi thay các dòng trong `lines`. Riêng bản thu Strength bỏ qua từ “Run.” sau “Soar.” ở khoảng giây 137. Kịch bản gốc vẫn giữ từ này để thu lại sau.

Chạy `swift test --package-path packages/BibleFeedKit --filter PrayerTimelineTests` để kiểm tra tua đến đầu và cuối mỗi dòng, các câu từng bị mất, chuyển phân đoạn, lặp câu hỏi và khoảng lặng.
