# Đưa bản thu Kinh Thánh của Ribbon lên Cloudflare R2

Hướng dẫn này dành cho bản thu mà bạn được phép phân phối công khai. Người biết địa chỉ file có thể nghe và tải về. Nếu nội dung dành riêng cho thuê bao, giữ bucket ở chế độ private, tắt cả URL công khai và dùng máy chủ xác thực để cấp [URL có thời hạn](https://developers.cloudflare.com/r2/api/s3/presigned-urls/). Đừng lưu khóa R2 vào app.

## 1. Chọn một sách để thử

Ví dụ dùng Sáng Thế Ký bản BSB, định dạng M4A. Thay BSB, GEN và phần mở rộng theo bộ thu thật. Giữ nguyên file gốc. Trên Mac, tạo một thư mục riêng chỉ chứa những file sẽ công khai. Chọn một trong hai cấu trúc sau.

**Nếu mỗi chương là một file**, nên giữ cách chia này để phát từng chương và tải ngoại tuyến.

```text
RibbonAudio/
└── v1/
    └── BSB/
        ├── GEN/
        │   ├── 001.m4a
        │   ├── 001.verses.json
        │   └── 002.m4a
        └── PSA/
            └── 023.m4a
```

**Nếu mỗi sách là một file dài**, có thể giữ nguyên file, kèm mốc bắt đầu từng chương. Khi người nghe chọn chương, app sẽ tua đến mốc tương ứng. Nếu chưa có mốc, bạn vẫn kiểm tra được việc phát và tua cả sách.

```text
RibbonAudio/
└── v1/
    └── BSB/
        ├── GEN.m4a
        └── GEN.chapters.json
```

Quy ước đề xuất cho `GEN.chapters.json` bên dưới dùng số giây từ đầu file. Các số chỉ để minh họa.

```json
[
  { "chapter": 1, "start": 0.0 },
  { "chapter": 2, "start": 256.45 }
]
```

Muốn tô sáng đúng từng câu, cần thêm mốc câu. Ví dụ `001.verses.json` cho file riêng của chương 1 dùng thời gian từ đầu file chương. Nếu dùng một file cho cả sách, dùng thời gian từ đầu file sách và thêm trường `chapter` vào từng dòng.

```json
[
  { "verse": 1, "start": 0.7, "end": 6.25 },
  { "verse": 2, "start": 6.25, "end": 14.8 }
]
```

Các file JSON này là đề xuất cho bước tích hợp iOS. Cloudflare chỉ cần file audio để phát thử. Nếu bộ thu đã có mốc thời gian hoặc tên khác, có thể dùng bảng ánh xạ để giữ tên gốc. Dùng đúng bản dịch và số chương của bản thu. Ribbon có BSB, KJV và CPDV. Riêng CPDV có cách đánh số khác ở một số Thánh Vịnh.

## 2. Tạo nơi lưu trữ

1. Mở [Cloudflare Dashboard](https://dash.cloudflare.com/) → **Storage & databases → R2 → Overview**. Nếu dùng R2 lần đầu, xem điều khoản và kích hoạt R2. [Hướng dẫn bắt đầu](https://developers.cloudflare.com/r2/get-started/)
2. Chọn **Create bucket**. Đặt tên `ribbon-bible-audio`, chọn **Standard**, giữ vị trí tự động nếu không có yêu cầu lưu trữ theo khu vực.
3. Mở bucket → **Objects → Upload**, thử với một file. Nếu tải thẳng vào gốc, URL kết thúc bằng tên file, chẳng hạn `/GEN.m4a`. Nếu dùng thư mục, lấy đúng đường dẫn trong mục thông tin của file. [Hướng dẫn tải lên](https://developers.cloudflare.com/r2/objects/upload-objects/)
4. Để thử công khai, vào **Settings → Public Development URL → Enable** và chép địa chỉ dạng `https://pub-….r2.dev`. Chỉ bật khi toàn bộ nội dung trong bucket có thể công khai. Địa chỉ này có giới hạn lưu lượng.
5. Khi phát hành, dùng tên miền thuộc cùng tài khoản Cloudflare. Mở **Settings → Custom Domains → Add**, nhập ví dụ `audio.example.com`, xác nhận DNS và chờ trạng thái **Active**. Thử lại file trên tên miền mới rồi tắt **Public Development URL**. [Tên miền và truy cập công khai](https://developers.cloudflare.com/r2/buckets/public-buckets/)

## 3. Kiểm tra phát và tua

Dán URL đầy đủ của file vào Safari và thử phát ở đầu, giữa và gần cuối. Trong Terminal, thay URL mẫu bằng URL của file thật.

```bash
URL="https://audio.example.com/v1/BSB/GEN/001.m4a"
curl -fsSI "$URL"
curl -fsS -D - -o /dev/null --range 0-1023 --max-filesize 1048576 "$URL"
```

Với file audio lớn hơn 1 KB, mong đợi yêu cầu đầu trả `200`, yêu cầu sau trả `206` và `Content-Range: bytes 0-1023/…`. Kiểm tra `Content-Type` phù hợp, thường là `audio/mp4` cho M4A hoặc `audio/mpeg` cho MP3. [Cách Cloudflare xử lý Range](https://developers.cloudflare.com/cache/concepts/default-cache-behavior/)

| Hiện tượng | Kiểm tra |
| --- | --- |
| 403 | Quyền công khai, tên miền và quy tắc truy cập. Đừng dùng endpoint S3 để phát công khai. |
| 404 | Đường dẫn, chữ hoa/thường, đuôi file và số 001 so với 1. |
| Yêu cầu Range trả 200 | Xem phản hồi có đúng file audio hay là trang HTML. Thử lại URL trực tiếp và kiểm tra quy tắc cache hoặc proxy trước khi kiểm thử tua. |
| Phát đúng sách nhưng sai đoạn | So khớp bản dịch, phiên bản file, mốc giây và điểm bắt đầu của chương. |

## 4. Tải cả bộ từ Mac

Tại **R2 → Overview → Account Details → API Tokens → Manage**, tạo token với quyền **Object Read & Write** giới hạn vào bucket vừa tạo. Giữ **Access Key ID**, **Secret Access Key** trong trình quản lý mật khẩu và lấy **S3 API endpoint** mà Cloudflare hiển thị. Chỉ nhập khóa trong công cụ trên máy. [Quyền truy cập R2](https://developers.cloudflare.com/r2/api/tokens/)

```bash
brew install rclone
rclone config
```

Chọn **New remote**, đặt tên `r2`, chọn **S3 → Cloudflare**, nhập khóa theo lời nhắc, dùng region `auto` và dán endpoint S3 của bucket, thường dạng `https://<ACCOUNT_ID>.r2.cloudflarestorage.com`. Giữ các tùy chọn khác mặc định và lưu. Endpoint này dành riêng cho tải lên và quản trị. [Cấu hình rclone](https://developers.cloudflare.com/r2/examples/rclone/)

Ví dụ dưới đây giả sử đường dẫn trên Mac là `~/Desktop/RibbonAudio/v1`. Đổi biến SRC cho khớp thư mục đã chuẩn bị. Các lệnh chỉ chọn M4A, MP3 và hai dạng mốc thời gian ở trên. Nếu tên file khác, điều chỉnh bộ lọc trước khi chạy.

```bash
SRC="$HOME/Desktop/RibbonAudio/v1"
DEST="r2:ribbon-bible-audio/v1"
FILTERS=(--include '*.m4a' --include '*.mp3' --include '*.verses.json' --include '*.chapters.json')
rclone size "$SRC" "${FILTERS[@]}"
rclone copy "$SRC" "$DEST" "${FILTERS[@]}" --s3-no-check-bucket --immutable --dry-run -v
```

Xem số file, dung lượng và danh sách dự kiến. Chỉ chạy tiếp trong cùng cửa sổ Terminal khi đã kiểm tra danh sách. Lệnh `copy` giữ lại file khác trên R2. Cờ `--immutable` báo lỗi khi cần thay nội dung đã có. Khi đổi bản thu, nên đổi phiên bản đường dẫn để tránh thiết bị dùng lại bản cũ.

```bash
rclone copy "$SRC" "$DEST" "${FILTERS[@]}" --s3-no-check-bucket --immutable --transfers 4 --progress
rclone check "$SRC" "$DEST" "${FILTERS[@]}" --s3-no-check-bucket --one-way
```

Đối chiếu số file đã kiểm tra, không chỉ số lỗi. [rclone check](https://rclone.org/commands/rclone_check/) dùng kích thước và mã kiểm tra nếu khả dụng. Để xác minh nội dung đầy đủ khi thiếu mã kiểm tra, thêm `--download` vào lệnh check, lưu ý máy sẽ tải lại dữ liệu. Kiểm tra vài file đầu, giữa và cuối trên tên miền phát hành. Nếu app sử dụng danh mục file, chỉ công bố danh mục sau khi các file liên quan đã có.

## 5. Kết nối Ribbon trên iOS 18

Trong mã hiện tại, [ChapterNarrator.swift](../BibleApp/Views/Bible/ChapterNarrator.swift) đọc câu bằng giọng iOS. [AudioConfig.swift](../BibleApp/Audio/AudioConfig.swift) cùng `episodes.json` phục vụ các bài suy niệm. Cần bổ sung luồng phát chương để dùng bản thu.

- Đưa URL HTTPS công khai vào cấu hình riêng cho bản thu. Tra file theo bản dịch, mã sách và số chương. Dùng AVPlayer để phát, tua và dừng khi hết chương.
- Dùng thời gian phát để cập nhật `speakingID` theo mốc câu cho [RibbonReader.swift](../BibleApp/Views/Bible/RibbonReader.swift). Nếu thiếu mốc, cho nghe mà không tô sáng sai câu. Khi thiếu bản thu đúng bản dịch, có thể dùng giọng iOS hiện tại.
- Thử trên iOS 18.0 với một chương ngắn, một chương dài, thao tác tua, đổi chương, đổi bản dịch và mất mạng.

## Chi phí cần theo dõi

[Bảng giá Cloudflare R2](https://developers.cloudflare.com/r2/pricing/) nêu hạn mức miễn phí mỗi tháng cho Standard gồm 10 GB-tháng, 1 triệu thao tác loại A và 10 triệu thao tác loại B. R2 không tính phí truyền dữ liệu ra. Vượt hạn mức lưu trữ hoặc thao tác vẫn có thể phát sinh phí. Một lần nghe có thể tạo nhiều yêu cầu khi tua hoặc tải lại.
