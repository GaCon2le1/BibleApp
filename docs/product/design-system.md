# Design system – Bible Widget iOS

Phiên bản 1.2 · Đã chốt 02/12/2026 · Áp dụng cho app iOS (SwiftUI, iOS 17+) và widget

Thay đổi 1.2 (theo mockup `Bible /mockups/home-v6.html`): nền gradient, Today dùng bảng màu Trời sớm, Settings dùng Thiên quang nhạt (không có chọn theme), thẻ câu có dải ruy băng và số câu, Home đưa streak tuần lên đầu (ô ngày hiện icon tâm trạng), tâm trạng thành hàng nút tròn cuộn ngang, hiệu ứng vào Home mỗi ngày

Đã kiểm tra với SDK iOS 27 trong Xcode 27: mọi API SwiftUI/WidgetKit và tên SF Symbol trong file đều có thật, chạy từ iOS 17 (Liquid Glass từ iOS 26). Muốn đổi token hay quy tắc thì sửa file này trước, rồi mới sửa code

Một câu: **trang Kinh Thánh in đặt dưới bầu trời buổi sớm** — nền gradient trời sáng có ánh vàng, thẻ câu như tờ giấy có dải ruy băng đánh dấu trang, chữ serif New York, còn lại theo đúng chuẩn Apple

---

## 1. Đối thủ đang làm gì

Đã xem ảnh App Store (US, 02/12/2026) của 11 app. Ảnh lưu ở `Desktop/Vụn vặt/App/App Development/Bible /research-ui/`

| App | Tông màu | Chữ | Home | Widget |
| --- | --- | --- | --- | --- |
| YouVersion (13.9M) | Trắng, accent đỏ san hô | Serif cho Kinh Thánh, sans cho UI | Lời chào + streak + thẻ câu nền ảnh + danh sách hướng dẫn | Nền ảnh |
| Bible Chat (379K) | Kem + xanh xô thơm, gradient nhẹ | Serif hiển thị lớn | Dải tuần + thanh tiến độ + xếp chồng 5 việc mỗi ngày nhiều màu | Màn khoá nền xanh đậm |
| Hallow (386K) | Minh hoạ cổ điển, đỏ cam theo mùa | Serif in đậm kiểu poster | Thẻ nội dung theo mùa, nhiều ảnh | — |
| Bible Widgets (134K) | Be/đào, gradient hoàng hôn | Serif | Danh sách chủ đề | Ô nền ảnh lúa, núi, chữ serif |
| Haven (151K) | Tranh sơn dầu + kem | Serif | Thẻ câu + dải tuần streak + nút Begin | Màn khoá trắng, nút nâu |
| Abide (122K) | Xanh mòng két + ảnh | Serif nghiêng làm điểm nhấn | Lời chào + thẻ thiền + chip "Anxiety, Sleep…" | — |
| Bible Widget (28K) | Ảnh phong cảnh kiểu AI | Serif | — | Ảnh núi hồ + chữ trắng |
| #Bible VOTD (394K) | Ảnh hoàng hôn tím cam | Serif | — | Ô kính mờ trên ảnh |
| Scroll The Bible (22K) | Trắng tinh, chữ đỏ | Serif | Feed vuốt, Discover có ô chủ đề | — |
| Bible Mode (13K) | Gradient trời xanh, icon 3D, linh vật | Sans tròn | Dải tuần + số liệu + heatmap | Ô tối trên ảnh |
| Pray.com (193K) | Đen + vàng, ảnh người nổi tiếng | Sans | Trình phát audio | — |

### Điểm chung của cả ngành

- **Chữ serif cho câu Kinh Thánh**: 10/11 app. Đây là quy ước của ngành, người dùng tin nó, nên giữ
- **Nền kem/be + serif**: Bible Chat, Bible Widgets, Haven, Hallow. Đã thành "mặc định" của app trả phí
- **Câu chữ đặt trên ảnh phong cảnh**: gần như mọi app widget. Phần lớn ảnh là stock hoặc ảnh AI, nhìn giống nhau
- **Home**: lời chào, dải tuần streak, thẻ câu hôm nay, chip chủ đề/tâm trạng, thẻ kế hoạch có thanh tiến độ
- **Paywall và ảnh store**: vòng nguyệt quế "#1 App", 5 sao, số lượt tải

### Khoảng trống để khác biệt

- **Không dùng ảnh**: không app nào làm widget thuần chữ in đẹp. Widget chữ trên nền màu trơn, có số câu và tham chiếu như sách in sẽ nổi bật giữa một rừng ảnh núi
- **Màu nhấn**: đối thủ dùng xanh xô thơm, xanh mòng két, đào, nâu vàng, đỏ san hô. Chưa ai dùng **đỏ thẫm** — màu dải ruy băng đánh dấu trang của Kinh Thánh in
- **Home gọn**: Bible Chat xếp 5 thẻ màu khác nhau, Bible Mode có heatmap và linh vật. Home chỉ có 3 khối sẽ dễ đọc hơn
- **Không lời chào kiểu "Good Morning, Charles"**: app không có tài khoản, dùng ngày tháng thay lời chào

---

## 2. Nguyên tắc

1. **Chữ là hình ảnh chính**. Không dùng ảnh stock, ảnh AI, icon 3D, linh vật. Nền được dùng gradient màu (trời, ánh sáng) nhưng không ảnh, không mây vẽ, không tia sáng, không glow quanh chữ
2. **Theo Apple trước, riêng ở ba chỗ**: màu, thẻ câu, widget. Còn lại dùng control, font, icon, cử chỉ chuẩn của iOS, kể cả Liquid Glass của iOS 26 cho lớp điều khiển
3. **Mỗi màn một việc chính**, một nút chính
4. **Tĩnh và chậm**: chuyển động nhẹ, không nhấp nháy, không confetti
5. **Ai cũng đọc được**: Dynamic Type tới cỡ lớn nhất, VoiceOver, tương phản AA ở cả sáng và tối

---

## 3. Màu

Khai báo một lần trong `Shared/Theme.swift` bằng màu động (tự đổi theo sáng/tối), vì thư mục `Shared/` thuộc cả app lẫn widget extension. Trong view chỉ gọi `Color.theme.<token>`, không viết mã hex trong view. Riêng `AccentColor` trong Asset Catalog đặt bằng Ribbon để control hệ thống tự lấy

### 3.1 Token giao diện

| Token | Sáng | Tối | Dùng cho |
| --- | --- | --- | --- |
| `background` | #F5F0E7 | #121214 | Nền màn hình |
| `surface` | #FFFDF9 | #1C1C1F | Thẻ, ô danh sách |
| `surfaceSecondary` | #ECE5D8 | #2A2A2E | Chip chưa chọn, nền phụ, thanh tiến độ rỗng |
| `separator` | #DDD3C2 | #38383D | Đường kẻ trong danh sách |
| `textPrimary` | #2A241C | #ECE7DC | Chữ chính, câu Kinh Thánh |
| `textSecondary` | #6B6153 | #A39D90 | Tham chiếu, chú thích, nhãn phụ |
| `accent` (Ribbon) | #7E2F2B | #E39C8F | Nút chính, chip đang chọn, tab đang chọn, câu được lưu |
| `onAccent` | #FFFFFF | #2A100D | Chữ và icon trên nền accent |
| `accentSoft` | #F3E1DC | #3A2523 | Tô sáng câu, nền thẻ gợi ý, huy hiệu |

Đặt `accent` làm `AccentColor` của project để control hệ thống (toggle, link, tab bar) tự lấy màu này

Độ tương phản đã đo (WCAG):

- `textPrimary` trên mọi nền: ≥ 11.6:1
- `textSecondary` trên mọi nền: ≥ 4.85:1
- `accent` trên mọi nền: ≥ 6.4:1
- `onAccent` trên `accent`: 9.0:1 (sáng), 8.0:1 (tối)

### 3.2 Màu chức năng

Dùng màu hệ thống, luôn kèm icon hoặc chữ:

- Lỗi, xoá: `.red`
- Thành công: `.green`
- Streak: `.orange` cho icon lửa

Ribbon là đỏ thẫm nên dễ bị nhầm với nút xoá. Vì vậy hành động xoá luôn dùng `role: .destructive` (chữ đỏ hệ thống, sáng hơn Ribbon), kèm icon `trash` và hộp xác nhận, không bao giờ đặt trên nền accent

### 3.3 Chế độ tối

- Làm lại riêng, không đảo màu bản sáng
- Accent chuyển sang hồng đất nhạt (#E39C8F) để không chói trên nền tối
- Chữ chính #ECE7DC, không dùng trắng tinh
- Nền ba lớp: `background` #121214 → `surface` #1C1C1F → `surfaceSecondary` #2A2A2E

### 3.4 Theme widget và ảnh chia sẻ

Nền màu trơn hoặc gradient màu, không ảnh. Tên theme theo cảm giác, không theo màu

| Theme | Nền | Chữ | Gói | Tương phản |
| --- | --- | --- | --- | --- |
| Paper | #F5F0E7 | #2A241C | Free | 13.5:1 |
| Night | #16181D | #ECE7DC | Free | 14.4:1 |
| Ribbon | #7E2F2B | #FBF3EE | Free | 8.2:1 |
| Olive | #4F5A3A | #F4F1E6 | Premium | 6.5:1 |
| Dusk | #3B4560 | #EEF0F5 | Premium | 8.4:1 |
| Sand | #D9CBB0 | #2A241C | Premium | 9.6:1 |

| Dawn | Gradient giống nền Trời sớm (xem 3.5) | #2A241C | Free | ≥ 10.3:1 |
| Glory | #263B5E, chữ nhấn #E8C77A | #F4EEDF | Free | 9.7:1 |

Dawn và Glory khớp với 2 theme giao diện app ở 3.5. Gradient trong widget dùng `containerBackground(LinearGradient…)`, chế độ tinted/clear tự bỏ nền nên không ảnh hưởng

Widget màn khoá (accessory) theo màu hệ thống, không đặt theme: iOS tự tô màu cho widget màn khoá

### 3.5 Theme giao diện app

Hai bảng màu cố định theo màn, người dùng không chọn: **Trời sớm** cho Today (và các màn đọc sau này), **Thiên quang nhạt** cho Settings. Thiên quang nhạt dùng nền như cột Thiên quang nhưng sáng hơn (#D6E4F2 → #E7EEF5 → #F3F0EA → #F5F0E7), màu chính `sky` #2F4A72 (tối #8FA9D6), ô icon `skySoft` #E3EBF5 (tối #22314F), chữ trên `sky` là `onSky` #F4EEDF, tiêu đề mục `skyHeader` #5A5246. Thẻ câu xanh đêm của Thiên quang không dùng. Các token ở 3.1 (`surface`, `textPrimary`, `separator`…) giữ nguyên cho mọi màn khác. `accent` (Ribbon) vẫn là AccentColor của app ở cả 2 theme: tab bar, toggle, link, nút chính

| Token | Trời sớm (mặc định) | Thiên quang |
| --- | --- | --- |
| `backgroundGradient` | Dọc: #D7E4F2 → #E8EEF3 (35%) → #F3F0E9 (70%) → #F5F0E7. Thêm vệt vàng #FFEFC8 hình tròn mờ ở góc trên bên phải | Dọc: #BFD6EE → #DCE7F1 (32%) → #F2EEE6 (70%) → #F5F0E7. Thêm vệt vàng #FFF0C2 hình elip mờ ở giữa phía trên |
| `cardBackground` | #FFFDF9 | #263B5E |
| `cardText` | #2A241C | #F4EEDF |
| `cardSecondary` | #6B6153 | #F4EEDF 72% |
| `cardEyebrow` (eyebrow, số câu) | #7E2F2B | #E8C77A |
| `cardButton` (nền nút trong thẻ) | #F1EBE0 | #F4EEDF 14% |
| `bookmark` (dải ruy băng) | #7E2F2B | #A8433A |
| `selection` (streak đã đọc, tâm trạng đang chọn, thanh tiến độ) | #7E2F2B | #263B5E |
| `textSecondary` trên nền | #6B6153 | #5A5246 |

Chế độ tối (chưa có mockup, cần duyệt trước khi code):

| Token | Trời sớm | Thiên quang |
| --- | --- | --- |
| `backgroundGradient` | #1B2436 → #121214 (60%), vệt vàng #E8C77A 8% góc trên phải | #182640 → #101318 (60%), vệt vàng #E8C77A 10% giữa trên |
| `cardBackground` | #1C1F26 | #22314F |
| `cardText` | #ECE7DC | #ECE7DC |
| `cardEyebrow` | #E39C8F | #E8C77A |
| `bookmark` | #E39C8F | #C2564B |
| `selection` | #E39C8F, chữ trên nó #2A100D | #8FA9D6, chữ trên nó #121214 |

Độ tương phản đã đo (WCAG):

- `textPrimary` trên phần đậm nhất của gradient: ≥ 10.3:1
- `textSecondary` trên phần đậm nhất: 4.7:1 (Trời sớm), 5.15:1 (Thiên quang, vì vậy Thiên quang dùng #5A5246 thay #6B6153)
- Thẻ Thiên quang: chữ 9.7:1, eyebrow vàng 6.9:1, chữ phụ 5.9:1
- Chữ trắng trên `selection`: 9.0:1 (Ribbon), 11.2:1 (xanh đêm)
- Dải ruy băng Thiên quang trên thẻ xanh chỉ 1.9:1: chấp nhận vì là trang trí, không mang thông tin

Quy tắc nền gradient:

- Gradient chỉ đặt ở nền màn hình (Home, màn đọc chương, hành trình). Sheet, Settings, danh sách dùng `background` trơn
- Gradient đứng yên khi cuộn (`.background { … .ignoresSafeArea() }` ở ngoài `ScrollView`), không chuyển động
- Khối nằm trên gradient (streak, hành trình) dùng `surface` 72–92% độ đục, không blur. Kính chỉ dành cho lớp điều khiển (mục 6)

---

## 4. Chữ

Chỉ dùng font hệ thống của Apple, không nhúng font ngoài:

- **New York** (serif): câu Kinh Thánh, tiêu đề màn hình, tiêu đề hành trình. SwiftUI: `.fontDesign(.serif)`
- **SF Pro**: mọi chữ giao diện còn lại

Luôn dùng text style để chạy theo Dynamic Type, không đặt cỡ điểm cố định

| Token | Text style | Font | Độ đậm | Dùng cho |
| --- | --- | --- | --- | --- |
| `screenTitle` | `.largeTitle` | New York | Semibold | Today, Settings |
| `verseHero` | `.title2` | New York | Regular | Câu trên thẻ Home, sheet tâm trạng |
| `verseBody` | `.body` | New York | Regular | Màn đọc chương, đoạn đọc hành trình |
| `verseList` | `.callout` | New York | Regular | Câu trong Saved |
| `sectionTitle` | `.headline` | SF Pro | Semibold | Tiêu đề mục trên Home |
| `body` | `.body` | SF Pro | Regular | Nội dung giao diện |
| `reference` | `.subheadline` | SF Pro | Semibold | Matthew 11:28 · BSB |
| `eyebrow` | `.caption` | SF Pro | Semibold, viết hoa, giãn chữ 0.08em | VERSE OF THE DAY |
| `caption` | `.footnote` | SF Pro | Regular | Chú thích, nhãn phụ |

Quy tắc:

- Câu Kinh Thánh: `lineSpacing(4)` ở `verseHero`, `lineSpacing(6)` ở `verseBody`
- Số câu trong màn đọc: `.caption2` SF Pro Semibold, màu `textSecondary`, viết dạng superscript
- Không cắt câu Kinh Thánh bằng "…" ở Home: cho xuống dòng. Chỉ cắt trong danh sách và widget nhỏ
- Không dùng chữ nghiêng cho câu Kinh Thánh
- Kiểm tra ở cỡ Accessibility XXXL: thẻ câu vẫn đọc được, nút không chồng lên nhau

---

## 5. Khoảng cách, bo góc, bố cục

- Lưới 4pt: 4 · 8 · 12 · 16 · 20 · 24 · 32 · 40
- Lề ngang màn hình: 20
- Đệm trong thẻ: 16 cho thẻ thường, 20 cho thẻ câu lớn
- Khoảng giữa các khối trên Home: 24. Giữa tiêu đề mục và nội dung: 8
- Bo góc continuous: 12 chip, 16 ô nhỏ, 20 thẻ, 28 thẻ câu lớn. Nút chính dùng `Capsule`
- Vùng chạm tối thiểu 44×44pt, khoảng cách giữa hai vùng chạm ≥ 8
- Màn đọc chương: chiều ngang chữ tối đa 600pt trên iPad

---

## 6. Bề mặt và Liquid Glass

App chia hai lớp theo đúng cách Apple mô tả Liquid Glass (iOS 26):

- **Lớp nội dung**: câu Kinh Thánh, thẻ, danh sách. Nền đặc (`background`, `surface`), không kính, không viền, không thẻ lồng thẻ. Không đổ bóng, trừ thẻ câu trên Home: bóng mềm `y 8, blur 24, 12%` để thẻ nổi khỏi nền gradient
- **Lớp điều hướng và điều khiển** nổi phía trên nội dung: tab bar, thanh điều hướng, toolbar, sheet, mini-player, thanh công cụ màn đọc. Lớp này dùng Liquid Glass

Cách làm theo phiên bản iOS:

| Thành phần | iOS 26+ | iOS 17–25 |
| --- | --- | --- |
| Tab bar, thanh điều hướng, toolbar, sheet | Dùng component chuẩn, hệ thống tự vẽ Liquid Glass khi build bằng SDK mới | Hệ thống tự vẽ kiểu cũ |
| Mini-player audio | `tabViewBottomAccessory` (đã có trong code) | Dải `.bar` trên tab bar (đã có trong code) |
| Thanh công cụ màn đọc chương | `.glassEffect(.regular, in: .capsule)` | `.background(.regularMaterial, in: .capsule)` |
| Nút nổi trên nội dung (nút đóng paywall, nút cài đặt trên Home) | `.buttonStyle(.glass)` | `.background(.thinMaterial, in: .circle)` |
| Nút chính (Continue, Start free trial) | `.buttonStyle(.glassProminent)` tô `accent` | `PrimaryButton` nền `accent` đặc |

Quy tắc:

- Gói mọi chỗ dùng kính vào một modifier chung (`.chromeGlass()`), bên trong kiểm tra `#available(iOS 26, *)`, view không tự gọi `glassEffect`
- Không đặt kính lên thẻ câu, chip tâm trạng, ô danh sách: Apple khuyên kính chỉ cho lớp điều khiển, kính trên nội dung làm chữ khó đọc
- Không chồng kính lên kính. Nhiều nút kính đứng cạnh nhau thì đặt chung trong `GlassEffectContainer`
- Sheet chuẩn iOS: `presentationDetents([.medium, .large])`, có thanh kéo, kéo xuống để đóng
- Khi bật Reduce Transparency: hệ thống tự thay kính bằng nền đặc, phải kiểm tra chữ vẫn đọc được

---

## 7. Icon

- Chỉ dùng SF Symbols, không emoji, không icon tự vẽ trong giao diện
- Tab bar: bản outline, hệ thống tự đổi sang fill khi chọn
- Nút trong thẻ: bản outline, đổi sang fill khi bật (ví dụ đã lưu)
- Cỡ icon đi theo text style bên cạnh (`.imageScale(.medium)`)

| Việc | SF Symbol |
| --- | --- |
| Tab Today | `sun.horizon` |
| Tab Feed | `book` |
| Tab Saved | `bookmark` |
| Tab Listen | `headphones` |
| Lưu câu | `bookmark` / `bookmark.fill` |
| Chia sẻ | `square.and.arrow.up` |
| Đọc cả chương | `text.book.closed` |
| Câu khác | `arrow.clockwise` |
| Cài đặt | `gearshape` |
| Hành trình | `point.topleft.down.to.point.bottomright.curvepath` |
| Streak | `flame.fill` |
| Cỡ chữ | `textformat.size` |

Icon "Lưu" là dải ruy băng (bookmark), trùng với màu Ribbon: đây là ký hiệu nhận diện của app

---

## 8. Chuyển động và rung

| Việc | Chuyển động | Rung |
| --- | --- | --- |
| Đổi trạng thái thường | `.smooth` 0.3s | — |
| Câu đổi khi chọn tâm trạng | crossfade `.opacity` 0.25s | `.selection` |
| Lưu câu | icon đổi bằng `.symbolEffect(.bounce)` | `.success` |
| Xong một ngày hành trình | thanh tiến độ chạy tới ô mới | `.success` |
| Nhấn nút, thẻ | co 0.97 | — |
| Mở sheet, push màn | mặc định của hệ thống | — |

Khi bật Reduce Motion: bỏ co giãn và bounce, chỉ giữ crossfade

### Hiệu ứng vào Home (lần mở đầu tiên trong ngày)

Chuỗi khoảng 2.5 giây, lưu ngày đã chạy để các lần mở sau trong ngày hiện ngay. Không chạy khi bật Reduce Motion

1. Các khối (ngày, streak, thẻ câu, tâm trạng) mờ dần lên và nhích lên 14pt, cách nhau 50–80ms
2. Dải ruy băng thả xuống từ mép trên thẻ (scale dọc 0 → 1, spring có nảy nhẹ)
3. Câu Kinh Thánh hiện từng chữ, mỗi chữ rõ dần từ mờ (`TextRenderer`, iOS 18+). iOS 17: cả câu mờ dần lên
4. Nếu hôm nay chưa tính streak: vòng của ô hôm nay tự vẽ kín, ô tô đặc kèm icon, số streak tăng (`numericText`), lửa nảy, rung `.success`

---

## 9. Thành phần dùng chung

Nằm trong `BibleApp/Views/Components/`, mỗi thành phần một file

- **VerseHeroCard** (tên `VerseCard` đã dùng cho thẻ Feed): nền `cardBackground`, bo 28, đệm 24 (phải 52 để chừa ruy băng). Dải ruy băng `bookmark` rộng 22, cao 72, đuôi khuyết chữ V, treo ở góc trên phải, nhô lên 6 so với mép thẻ. Eyebrow `cardEyebrow` + câu `verseHero` (cỡ 24 ở cỡ chữ mặc định) có số câu nhỏ đầu câu (`.caption` Semibold, màu `cardEyebrow`, như sách in) + tham chiếu. Hàng nút: Save · Share · (Another, chỉ khi đang chọn tâm trạng) · Read chapter, nút tròn 44 nền `cardButton`, Read chapter là capsule có chữ. Read chapter mở sheet ngữ cảnh cho tới khi có màn đọc chương. Một view dùng cho Home, ảnh chia sẻ (`ImageRenderer`) và preview widget. Nhận theme
- **VerseActionBar**: 3 nút cách đều, mỗi nút cao 44, có `accessibilityLabel`
- **MoodBubble**: nút tròn 50 nền `surface` 90%, icon SF Symbol `.title3` màu `accent`, tên tâm trạng `.caption` bên dưới. Khi chọn: nền `selection`, icon trắng, tên đậm màu `selection`. Xếp thành hàng cuộn ngang, cuối hàng là nút "More" (viền mảnh, icon `ellipsis`) mở đủ 12 tâm trạng. Rung `.selection`
- **PrimaryButton**: `Capsule`, cao 50, nền `accent`, chữ `.headline` `onAccent`. Đang chạy: thay chữ bằng `ProgressView`, giữ nguyên kích thước
- **SectionHeader**: `sectionTitle` + nút phụ bên phải (chữ `accent`, `.subheadline`)
- **JourneyCard**: eyebrow "Journey · Day 4 of 30", tên hành trình serif, thanh tiến độ cao 4 màu `selection`, chevron bên phải
- **PromptCard**: nền `accentSoft`, tiêu đề + một câu + nút nhỏ + nút đóng ✕. Dùng cho gợi ý một lần: thêm widget, bật thông báo
- **CheckInCard** (thay StreakWeek + hàng tâm trạng rời, theo mockup `home-v8.html` bản C1): khối `surface` 72%, bo 20, đệm 16. Dòng đầu: "How are you today?" (New York `.title3` Semibold) + bên phải lửa `.orange` và "6-day streak" (`.footnote` Semibold). Hàng MoodBubble cuộn ngang. Nhãn "MOODBOARD" (`.caption2` Semibold, viết hoa). 7 ngày trong tuần, vòng 30: đã đọc tô `accent` + icon tâm trạng của ngày (dấu tích nếu không chọn), hôm nay chưa đọc là vòng viền, ngày chưa tới hiện số. Chọn tâm trạng: icon bay theo `matchedGeometryEffect` từ nút xuống ô hôm nay (0.55s), ô nảy + toả vòng (`keyframeAnimator`), rồi thẻ câu đổi và hiện lại từng chữ. Reduce Motion: không bay

---

## 10. Điều hướng và Home

### Tab bar

Today · Feed · Saved · Listen. Thanh mini-player audio nằm trên tab bar khi đang phát

### Home (tab Today)

Nền `backgroundGradient` của theme đang chọn. Từ trên xuống:

1. Tiêu đề tự vẽ trong nội dung (ẩn thanh điều hướng): "Today" `screenTitle` New York + ngày `eyebrow` bên dưới, thẳng lề 20 với nội dung. Large title hệ thống bị bỏ vì lề 16 và chỉ vẽ SF Pro. Nút Cài đặt tròn 44 bên phải, kính (`chromeGlassCircle`)
2. CheckInCard: câu hỏi tâm trạng + streak + Moodboard trong một khối. Đặt trên thẻ câu vì tâm trạng quyết định câu và icon trong Moodboard
3. VerseHeroCard: câu đang hiện trên widget
4. JourneyCard nếu đang có hành trình, nếu không thì PromptCard gợi ý thêm widget

Chọn tâm trạng: câu trên thẻ crossfade tại chỗ, eyebrow đổi thành "For when you feel anxious", hiện thêm nút Another, widget đổi theo. Không hiện dòng thông báo "đã đổi", thẻ đổi là đủ

Hôm nay tính là "đã đọc" (streak tăng) khi mở app thấy thẻ câu hoặc chọn tâm trạng, theo logic streak hiện có

### Settings

Push từ nút bánh răng. Nền Thiên quang nhạt, danh sách insetGrouped với ô `surface` 92%. Đầu trang: thẻ `sky` có lửa, streak hiện tại, chuỗi dài nhất và số câu đã lưu. Các mục:

- Reading: Translation, Topics, Text size
- Daily verse: New verse at (giờ), Daily reminder (toggle `sky`), Add the widget (mở sheet hướng dẫn)
- Appearance: Light / Dark / Auto (segmented)
- Support: Rate the app. Send feedback và Privacy & Terms thêm khi có email và URL
- Chân trang: số phiên bản

Mỗi dòng có icon SF Symbol `sky` trong ô bo 8 nền `skySoft`

### Đi từ Home

- Đọc cả chương, Một ngày hành trình, Cài đặt: push trong `NavigationStack`, có Back
- Chia sẻ, Hướng dẫn thêm widget, Chọn tất cả tâm trạng: sheet

---

## 11. Widget

- Chữ là chính: câu + tham chiếu, không ảnh
- Small: chỉ câu ngắn (cắt 4 dòng) + tham chiếu
- Medium: câu đầy đủ + tham chiếu + nút lưu
- Large: câu + tham chiếu + hàng chip tâm trạng chạm được
- Màn khoá: rectangular (câu 2–3 dòng + tham chiếu), inline (tham chiếu + vài chữ đầu), circular (icon ruy băng, mở app)
- StandBy (Premium): câu cỡ lớn trên nền tối, chữ `Night`
- Dùng `containerBackground` theo theme, `.widgetAccentable()` cho tham chiếu ở màn khoá

Widget phải hiển thị đúng ở mọi chế độ người dùng chọn cho màn hình chính. Đọc `@Environment(\.widgetRenderingMode)`:

- `.fullColor`: vẽ theo theme (Paper, Night, Ribbon…)
- `.accented` (chế độ Tinted, và Clear/kính trên iOS 26): iOS bỏ màu nền và tô một màu. Chữ câu để màu chính, tham chiếu và icon gắn `.widgetAccentable()`. Không dựa vào màu nền để phân biệt thông tin
- `.vibrant` (màn khoá, StandBy ban đêm): chỉ còn độ sáng tối, chữ phải đủ đậm

Kiểm tra mỗi widget ở cả ba chế độ trước khi coi là xong

---

## 12. Trạng thái bắt buộc

- **Đang tải**: skeleton đúng hình thẻ (`.redacted(reason: .placeholder)`), không vòng xoay toàn màn
- **Trống**: icon SF Symbol + tiêu đề + một câu + nút hành động. Ví dụ Saved trống: "Nothing saved yet" / "Tap the ribbon on any verse to keep it here" / "Browse the feed"
- **Lỗi**: nói lỗi gì + nút thử lại (giữ cách ContentView đang làm)
- **Chưa có quyền thông báo**: PromptCard giải thích + nút mở Settings, không chặn màn

---

## 13. Code SwiftUI

```
Shared/
  Theme.swift            // Color.theme.*, Font.*, Spacing, Radius — dùng chung app + widget
  WidgetTheme.swift      // 8 theme widget
BibleApp/
  Views/Components/
    VerseHeroCard.swift
    VerseActionBar.swift
    MoodBubble.swift
    CheckInCard.swift
    ChromeGlass.swift
    AppBackground.swift    // nền gradient .dawn (Today) và .sky (Settings)
    TextReveal.swift       // hiện chữ từng glyph
    PrimaryButton.swift
    SectionHeader.swift
    JourneyCard.swift
    PromptCard.swift
```

- `Shared/` đã thuộc cả hai target nên không cần thêm membership
- Không viết số khoảng cách lẻ trong view: dùng `Spacing.m` (16), `Spacing.l` (24)…

---

## 14. Kiểm tra trước khi coi là xong

- [ ] Sáng và tối, cả Today (Trời sớm) lẫn Settings (Thiên quang nhạt)
- [ ] Dynamic Type: cỡ nhỏ nhất và Accessibility XXXL
- [ ] VoiceOver đọc đúng thứ tự, nút icon có `accessibilityLabel`
- [ ] Reduce Motion và Reduce Transparency
- [ ] Chạy trên iOS 17 (nền đặc) và iOS 26+ (Liquid Glass)
- [ ] Widget ở ba chế độ: full color, tinted/clear, màn khoá
- [ ] iPhone SE và iPhone Pro Max
- [ ] Không có mã hex, cỡ chữ cố định, khoảng cách lẻ trong view
- [ ] Mỗi màn có trạng thái tải, trống, lỗi
