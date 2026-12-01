# Changelog

Ghi theo ngày, mới nhất ở trên. Tài liệu sản phẩm nằm ở `docs/product/`

## 2026-12-02

### Đã làm

- Hạ deployment target từ iOS 26.4 xuống iOS 17 (app, widget, BibleFeedKit). Mini-player audio dùng `tabViewBottomAccessory` trên iOS 26.1+, dải `.bar` trên tab bar cho bản cũ (`Views/MiniPlayerAccessory.swift`)
- Thêm tài liệu sản phẩm: nghiên cứu đối thủ (`docs/product/research/`), danh sách tính năng + checklist triển khai (`docs/product/tinh-nang-va-checklist.md`)
- Chốt design system v1.1 (`docs/product/design-system.md`): nền giấy, màu nhấn Ribbon #7E2F2B (tối #E39C8F), New York + SF Pro theo Dynamic Type, SF Symbols, Liquid Glass chỉ cho lớp điều khiển, widget thuần chữ với 6 theme
- Thêm tab **Today** (Home), đứng đầu tab bar và mở mặc định:
  - `NavigationStack` large title, toolbar có streak và nút Cài đặt
  - Thẻ câu hôm nay (`VerseHeroCard`): Save · Share · Context
  - "How are you today?": 6 chip tâm trạng + sheet "More" đủ 12 tâm trạng, map sang 12 chủ đề có sẵn (`Content/Mood.swift`)
  - Chọn tâm trạng: câu đổi tại chỗ, nút ↻ lấy câu khác, widget đổi theo trong ngày
  - Thẻ gợi ý thêm widget màn khoá, chỉ hiện khi chưa có widget
  - Sheet ngữ cảnh câu, sheet hướng dẫn thêm widget, màn Settings tối thiểu (bản dịch, chủ đề)
- Token thiết kế trong `Shared/Theme.swift` (dùng chung app + widget), `AccentColor` = Ribbon
- Component dùng chung trong `Views/Components/`: VerseHeroCard, VerseActionBar, MoodChip, PressableStyle, SectionHeader, StreakPill, PromptCard, PrimaryButton, FlowLayout
- `UserState` thêm `moodRaw`, `moodVerseID`, `moodDate`, `hasDismissedWidgetPrompt`
- `VerseWidgetUpdater` dùng câu theo tâm trạng nếu người dùng đã chọn trong ngày, không thì câu của ngày

### Chưa kiểm tra

- Build simulator pass, chưa chạy thử trên máy hoặc simulator
- Chưa test trên iOS 17 (máy hiện chỉ có simulator iOS 26.4, 27.0)
- Chưa kiểm tra Dynamic Type cỡ lớn, chế độ tối, Liquid Glass trên iOS 26

### Việc tiếp theo

- Xem giao diện Today thật, chỉnh theo ảnh chụp
- Màn đọc cả chương (thay nút Context bằng Read)
- Onboarding + paywall theo mockup đã duyệt
