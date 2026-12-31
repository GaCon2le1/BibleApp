# Ribbon · API audio KJV

Worker phục vụ danh mục KJV và đọc MP3 từ Cloudflare R2. Địa chỉ gốc là [ribbon-bible-audio.viet6990072.workers.dev](https://ribbon-bible-audio.viet6990072.workers.dev/). Người dùng có thể [nghe Thánh Vịnh 23](https://ribbon-bible-audio.viet6990072.workers.dev/v1/kjv/PSA/23.mp3) trực tiếp.

## Giao diện HTTP

| Phương thức | Đường dẫn | Kết quả |
| --- | --- | --- |
| GET | `/v1/kjv/books` | Danh sách 66 sách, mã sách và số chương |
| GET | `/v1/kjv/PSA` | Danh sách 150 chương Thánh Vịnh và đường dẫn tương đối |
| GET | `/v1/kjv/PSA/23.mp3` | Audio MP3 của Thánh Vịnh 23 |
| GET | [`/v1/kjv/PSA/23.verses.json`](https://ribbon-bible-audio.viet6990072.workers.dev/v1/kjv/PSA/23.verses.json) | Mốc bắt đầu từng câu, tính bằng mili giây từ đầu MP3 |
| HEAD | `/v1/kjv/PSA/23.mp3` | Độ dài file, ETag, hỗ trợ tua |

Mã sách trùng với `ScriptureBook.id` trong BibleFeedKit. Dùng hai URL tương đối `audio` và `timings` trong danh sách chương để tải song song. Worker đóng gói bảng `verse-starts.json` và chỉ trả dữ liệu của chương được yêu cầu. Truy vấn mốc không cần đọc thêm từ R2.

```json
{"translation":"KJV","book":"PSA","chapter":23,"startsMs":[2690,5860,11790,17665,27280,35830]}
```

Giá trị thứ nhất trong `startsMs` là mốc câu 1. Trước mốc đầu tiên là lời giới thiệu. Mỗi câu kết thúc khi câu kế tiếp bắt đầu hoặc khi hết bản thu. Mốc chỉ áp dụng cho phiên bản MP3 KJV này.

## Tạo lại mốc khi thay bản thu

Chạy `align.py` trên Mac Apple Silicon với Python 3.11, torch và torchaudio 2.8, mlx-whisper, numpy, numba, soxr và soundfile. Chuẩn bị `config.json` và `weights.npz` của `mlx-community/whisper-tiny.en-mlx` cùng `generation_config.json` của `openai/whisper-tiny.en` trong một thư mục. Torchaudio dùng mô hình `WAV2VEC2_ASR_BASE_960H` từ bộ nhớ đệm hoặc tải ở lần chạy đầu.

```sh
python3 workers/kjv-audio/align.py /path/to/kjv /path/to/whisper-tiny.en /tmp/sample.json --only PSA.23
```

Công cụ dùng nhận dạng CTC để chia chương dài thành các đoạn có ngữ cảnh, sau đó dùng Whisper để khớp từng từ với văn bản trong `data/source/KJV.json`. Mốc đầu câu được chỉnh theo khoảng nghỉ của giọng đọc. Kiểm tra các dòng cảnh báo và nghe lại đoạn liên quan. Bỏ `--only` để xử lý toàn bộ, so sánh kết quả với bảng hiện tại trước khi thay và triển khai Worker. Mốc được tạo tự động nên có thể cần chỉnh tay khi bản thu thiếu câu hoặc đọc tiêu đề khác văn bản.

Worker hỗ trợ một khoảng byte cho mỗi yêu cầu, kể cả khoảng mở và phần cuối file. Kết quả hợp lệ trả HTTP 206 cùng Content-Range. Khoảng không hợp lệ trả 416, chương ngoài danh mục trả 404 và phương thức ghi trả 405. Không có liên kết R2 hoặc lỗi dịch vụ lưu trữ trả 503.

## Kiểm tra

Chạy từ thư mục gốc của kho mã với Node 22 trở lên và Python 3.9 trở lên.

```sh
node --test workers/kjv-audio/worker.test.mjs
ORIGIN=https://ribbon-bible-audio.viet6990072.workers.dev
python3 workers/kjv-audio/verify.py "$ORIGIN"
```

Dùng các lệnh sau để thử tua ở đầu, giữa và cuối bốn chương mẫu.

```sh
python3 workers/kjv-audio/verify.py "$ORIGIN" --audio --all-timings
curl -sSI "$ORIGIN/v1/kjv/PSA/23.mp3"
curl -sS -D - -o /dev/null --range 0-1023 "$ORIGIN/v1/kjv/PSA/23.mp3"
```

Tham số `--all-timings` so sánh cả 1.189 phản hồi với bảng mốc trong kho mã. Có thể thay `--audio` bằng `--compare /duong/dan/thu-muc-cha` để so sánh byte với bản gốc trong thư mục con `kjv/`.

Thêm `--all-head` để kiểm tra phản hồi của cả 1.189 file. Khi dùng cùng `--compare`, công cụ kiểm tra cả kích thước và ETag của các file đã tải lên R2 nguyên khối. Không áp dụng cách đối chiếu ETag này với bản thu tải lên theo nhiều phần (multipart).

## Quyền truy cập

R2 dùng bucket riêng tư `ribbon-bible-audio`. Không cần bật r2.dev hay đưa khóa Cloudflare vào app. Ví dụ `PSA/23.mp3` tương ứng với `kjv/19-Psalms/Psalms-023.mp3`. Worker tự tạo khóa từ danh sách cố định, không nhận đường dẫn R2 tùy ý.

Worker production đã gắn biến `AUDIO` với bucket `ribbon-bible-audio`. Bất kỳ ai có URL đều có thể nghe và tải bản thu. API chỉ nhận GET và HEAD, không cung cấp chức năng tải lên, sửa hoặc xóa. Muốn dừng phân phối audio mới, gỡ liên kết `AUDIO` và triển khai lại. Các bản đã tải về hoặc còn trong bộ nhớ đệm của thiết bị vẫn có thể phát.
