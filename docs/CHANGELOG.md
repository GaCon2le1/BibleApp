# Changelog

Ghi theo ngày, mới nhất ở trên. Tài liệu sản phẩm nằm ở `docs/product/`

## 2026-12-17

- **Gửi UI sang Android** (repo `vanvu09/android-bible-app`, đã push 97e7943): `reference/ios/` chụp lại code iOS ở a8b669d (bản trước 783f196). Mới thêm: tủ sách gỗ (`Bookcase`, `ShelfSpine`, `ShelfTextures`), sheet chương B, màn đọc có drop cap + chương tiếp, `ShareVerseSheet`, `DailyReminder`, `Track` (Android dùng cùng tên event). README ở đó chỉ màn nào ở file nào; `CLAUDE.md` bên Android ghi những gì mới so với a86df9c (bản Compose đang theo). Crashlytics + `widget_added` chưa commit nên chưa gửi

## 2026-12-16

### Đã làm (chưa commit, build OK, chưa xem trên máy)

- **Đo lường thêm (16/12 tối):**
  - Event `widget_added{family}`: mỗi lần mở app so các cỡ widget đang đặt (WidgetCenter) với lần trước, cỡ mới → 1 event (`Content/WidgetPresence.swift`); user property `has_widget` yes/no để tách phễu. Today dùng chung hàm đọc widget
  - Crashlytics: thêm FirebaseCrashlytics vào app + bước build "Upload Crashlytics Symbols" (bỏ qua bản Debug), tắt script sandbox cho target app để script đọc được dSYM. Chưa thử bản Release/TestFlight
- **Doc danh sách tính năng** (https://claude.ai/artifact/5VG6neQvWGuWvF2kPfUVUq): tick lại checklist theo code a8b669d, "Kế hoạch làm tiếp" viết lại theo 6 giai đoạn, bỏ dòng "Quảng cáo trên iOS" ở Không làm. AdMob ID thật: Will tự làm
- **Mockup chờ chọn** `bible-standby-custom.html`: StandBy S1 câu to + đồng hồ Apple / S2 câu + widget tâm trạng·streak / S3 ánh nến; màn chỉnh widget (theme, 5 font, ảnh nền + làm tối) C1 3 tab / C2 xem trước dính trên / C3 như màn chính thật. Đề xuất chỗ mở: Settings nhóm Widget, cuối màn hướng dẫn thêm widget. Onboarding + paywall tạm bỏ theo ý Will

- **Giai đoạn 4 · Hoàn thiện (16/12, đang làm):**
  - Thông báo hằng ngày (`Content/DailyReminder.swift`): lên lịch 7 ngày tới đúng giờ "New verse at", nội dung là câu của ngày đó (tham chiếu + chữ), làm lại mỗi lần refresh widget. Tắt toggle hoặc iOS chặn thông báo thì xoá lịch. Bật toggle trong Settings mới xin quyền; bị chặn thì Settings hiện dòng giải thích + "Turn on in iOS Settings"
  - Xin đánh giá 1 lần sau lần thứ 3 chọn tâm trạng hoặc lưu câu (`ReviewPrompt`), chờ 1.2 giây cho xong thao tác rồi mới hiện
  - Firebase Analytics: gói `firebase-ios-sdk` 13.3 (FirebaseAnalytics), `GoogleService-Info.plist` của project `bible-ios-ced01`, `FirebaseApp.configure()` lúc mở app. Mọi event nằm trong `Content/Track.swift`, tên cố định, thứ thay đổi để ở tham số: onboarding_complete, mood_select{mood}, verse_save{saved}, chapter_open{book,chapter}, chapter_complete{book,chapter}, translation_change, share_open{source}, share_image{format,theme}, verse_copy{source}, reminder_toggle{on}, widget_guide_open{source}, review_prompt. Event lưu/đọc/tâm trạng gọi trong `UserState` nên tính cả thao tác từ widget
  - Ảnh chia sẻ S1 (mockup `bible-share.html`): nút Share ở thẻ câu Today và thanh câu ở màn đọc mở `ShareVerseSheet`: Story 9:16 hoặc Square, 8 theme widget (chưa khoá Premium tới giai đoạn 3), ảnh rộng 1080 px, ruy băng đỏ thò từ mép trên, tên app tạm "Bible Verse Widget"; nút Copy text + Share image. Theme và khổ được nhớ

- **Tab Bible · tủ sách gáy thật** (mockup `bible-library-v4-spines.html` R1 + `bible-library-v6.html` N2):
  - Thứ tự: tiêu đề → thẻ Continue → thanh Old Testament / New Testament → tủ sách (mở sẵn Ước của sách đang đọc)
  - Tủ gỗ sồi (tối = óc chó): vách sau có bóng, ván kệ có mặt trên + cạnh trước vân gỗ + biển đồng tên nhóm, "N books ›" ở kệ trên 6 cuốn (mở lưới See all), kệ ngắn có chặn sách đồng hoặc vài cuốn nằm chồng
  - Gáy sách `ShelfSpine`: dày theo số chương, cao lệch theo tên, bo tròn + vân da, 3 kiểu bìa (da có gân + khung tối / vải viền vàng / nhãn giấy), tên in dọc mạ vàng, số chương ở chân, ruy băng đỏ ở sách đang đọc; bấm → sách rút lên rồi mở sheet chương
  - Sửa đơ khi mở tab Bible: mỗi kệ là một dòng riêng của danh sách lười (chỉ vẽ kệ đang thấy), gáy trong kệ cũng vẽ lười, mỗi gáy gộp bóng + ruy băng vào một lớp; bóng ván kệ vẽ bằng dải mờ thay vì bóng động
  - Chỉnh cho hài hoà: tủ thẳng mép 20pt với thẻ Continue; Old/New thành 2 tab gỗ trên nóc tủ (tab đang chọn liền với thanh nóc); See all màu nâu gỗ, chữ nhỏ hơn (chỉ nút ▶ còn đỏ); Continue chưa đọc chương nào thì hiện "Verse X of Y" thay thanh tiến độ 0%; thêm khoảng trống đáy để tab bar không che kệ cuối
  - Continue kiểu M2b (mockup `bible-library-v9.html`): bỏ thẻ trắng; cuốn đang đọc (gáy cỡ thật) đứng trên một tấm ván gỗ nổi, chữ + nút ▶ nằm thẳng trên nền trời; dòng TODAY’S VERSE (chữ hoa nhỏ + tên câu serif, ruy băng vàng đồng) nằm dưới tấm ván, có gạch ngang mảnh ngăn với tab; tủ bắt đầu từ tab Old / New
  - Màn đọc (mockup `bible-reader-v2.html`): đầu chương có gáy sách nhỏ + tên nhóm (THE LAW) + tên sách + Chapter N, đường kẻ vàng có hình thoi; vạch tiến độ mảnh dưới thanh trên; cuối chương có hoa văn ❦ + "You've read X", chương sau đứng trên tấm ván (gáy + UP NEXT + câu mở đầu + ▶), dưới là "‹ chương trước" và "All chapters". Chữ đầu chương to màu đỏ cao 2 dòng: đo chữ bằng UIFont để lấy đúng số từ vừa 2 dòng bên cạnh (`DropCap.split`), phần còn lại chạy full width bên dưới
  - Màn tìm sách: nền trời sớm, chia OLD / NEW TESTAMENT, dùng chung dòng gáy sách với See all (`BookList`)
  - Màn See all (mockup `bible-seeall.html` V2): nền trời sớm, tiêu đề serif + "N books", danh sách mỗi dòng gáy sách nhỏ (ô cố định cho tên thẳng hàng), tên serif, câu giới thiệu sách, số chương · đã đọc; thay lưới bìa cũ
  - Làm mượt kệ: tên nhóm giữ biển đồng ở hàng đầu kệ; chồng sách nằm tự thu nhỏ theo chỗ trống của kệ (không bị cắt mép); bóng mờ hai mép kệ để sách vuốt ngang khuất vào tủ; gáy cao thấp chênh ít hơn; tab chưa chọn màu gỗ; đổi Old/New: kệ cũ biến ngay, kệ mới trượt vào từ phía tab (hết nháy)
  - Tủ màu sồi nhạt hơn (vách #F2EADD, gỗ #D6BD98) cho hợp nền trời sớm
  - Thẻ Continue (mockup `bible-library-v7.html` A): gáy nhỏ, chương, câu, tiến độ = số chương đã đọc ("3 of 24 read", %), nút ▶; câu hôm nay gộp vào thẻ: chương khác → dòng "Today's verse · ref ›" ở đáy thẻ, cùng chương → nhãn vàng "Today's verse" cạnh tên chương; bỏ thẻ riêng Today's verse in context
  - Kệ ngắn: 3 cuốn nằm chồng có gân vàng + mép giấy (F1), bỏ chặn sách đồng; hàng đầu mỗi kệ: biển đồng tên nhóm bên trái + See all bên phải (mọi kệ), ván kệ để trơn
- **Sheet chương bản B** (mockup `chapter-picker-v3.html` B): cuộn → phần màu bìa thu thành thanh nhỏ (bìa, tên, nút Start/Continue), cuộn tiếp hết lưới số (sách dài như Psalms), rồi lưới nở thành danh sách câu mở đầu, cuộn ngược gom lại; dừng cuộn luôn rơi vào đầu/cuối mỗi đoạn; bỏ dải số + nút lưới của v2, bỏ chia Book I–V của Psalms

## 2026-12-15

### Đã làm

- **Giai đoạn 2a · Tab Bible đọc cả chương** (mockup `bible-library-v2.html` L1 + `bible-reader.html` B1):
  - Màn chính: thẻ Continue reading (cuốn sách nhỏ, câu đang dừng, tiến độ; chưa đọc gì thì gợi ý chương của câu hôm nay), dòng "Today's verse in context", Cựu Ước / Tân Ước chia kệ theo nhóm; gáy sách bìa cứng (viền ép kim, mép giấy, bóng gáy, sách dày cao hơn, tên dài ngắt có gạch nối), dải hồng ở sách đang đọc, vạch vàng tiến độ; See all (lưới 3 cột), tìm sách, menu đổi bản dịch; CPDV thêm kệ Deuterocanon
  - Sheet chọn chương: bìa lớn, nhóm, câu giới thiệu từng sách (73 câu), "N of M read", lưới chương đỏ/hồng/ruy băng vàng chương có câu hôm nay
  - Màn đọc B1: chữ serif liền đoạn theo cỡ chữ Settings, số câu nhỏ đỏ, câu mở từ Today tô vàng + ruy băng lề và tự cuộn tới; bấm câu → thanh Save (câu có trong thư viện, không CPDV) / Copy / Share; nút chương trước/sau (qua sách kế); đọc tới cuối chương → đánh dấu đã đọc + tính streak; nút tiêu đề mở sheet chương + đổi KJV/BSB/CPDV
  - Sheet chương (mockup `chapter-picker-v2.html`): mở ra là lưới số chia Book I–V (đang đọc = tròn đỏ, hôm nay = ruy băng vàng, đã đọc = số đỏ + chấm); bấm số → dải số + danh sách câu mở đầu, cuộn tới chương đó (tô hồng + vạch đỏ, vẫn thấy chương trước); nút lưới quay lại; dải số mờ ở hai mép
  - Sheet chương bản cuối = phần trên C1 (bìa, câu giới thiệu, read / to go / done, nút Continue) + phần dưới C3 (dải số chương cuộn ngang để nhảy, danh sách mỗi chương một dòng số serif + câu mở đầu, Today, chương đang đọc tô hồng); thay cho bản chia Book I–V bên dưới
  - Sheet chương làm lại = C1 + C3 (mockup `chapter-picker.html`): nửa trên màu bìa sách (bìa nhỏ, nhóm, tiến độ, nút kem Continue at N · verse / Read chapter N · today's verse / Start at chapter 1), dưới là trang giấy mỗi chương một dòng số serif + câu mở đầu (bỏ đề tựa Thi thiên, KJV/BSB đúng cả 150, CPDV còn Ps 51), chia Book I–V cho Psalms hoặc nhóm 10 chương, tiêu đề nhóm ghim khi cuộn, tự cuộn tới chương đang đọc; mở 72% màn hình
  - Tăng tốc: kệ lười dựng, màu bìa/kệ tính sẵn, gáy sách vẽ một lớp, màn đọc chỉ lưu vị trí khi rời chương
  - Today: sheet Context có nút "Read the whole chapter" → nhảy sang tab Bible đúng câu
  - Dữ liệu: `tools/build_bible_text.py` tách `data/source` thành `Resources/bible/bible_<TR>_<BOOK>.json` (205 file, 13 MB chưa nén); `cpdv_verse_map.json` để tô đúng câu khi CPDV đánh số khác; `UserState` thêm readChapters/lastRead*
  - Chưa thử trên máy; kiểm tra bằng render trên Mac (kệ, gáy sách, đoạn văn)
- **Mặt tâm trạng R3** (mockup `mood-faces-v3.html`): vẫn phẳng, nền đậm hơn 10% theo màu nét, nét mặt to hơn 14% quanh tâm mặt, má hồng nhẹ mọi mặt (trừ Thankful vốn có); chi tiết phụ (? z … giọt, bóng tròn) giữ cỡ cũ
- **Sheet hướng dẫn thêm widget làm lại theo G1** (mockup `widget-guide.html`): điện thoại nhỏ diễn từng bước (chạm giữ → Customize → ô dưới giờ → danh sách widget → widget hiện câu hôm nay), bước đang diễn nổi thành thẻ, bấm bước để nhảy tới, lặp 2,2 giây; gạt Lock Screen / Home Screen (3 bước Home Screen mới); nút Done; Reduce Motion chỉ hiện ảnh cuối. `RibbonShape` chuyển vào `Shared` dùng chung app, widget và sheet
- **Giai đoạn 1 · Widget** (mockup `widget-phase1.html`):
  - Thêm cỡ large (câu + 6 mặt tâm trạng bấm được + "Mark as read" + lưu + câu khác) và circular màn khoá (ruy băng + số ngày streak, chưa có streak thì chỉ ruy băng)
  - Medium: lưu + câu khác (nút câu khác chỉ hiện khi đã chọn tâm trạng). Small/medium/large có eyebrow, ruy băng góc phải, tham chiếu kèm bản dịch
  - 8 theme chọn trong Edit Widget (`WidgetTheme`, `AppIntentConfiguration`): Dawn, Paper, Night Free; Ribbon, Glory, Olive, Dusk, Sand Premium (chưa khoá, chờ giai đoạn 3)
  - Câu mỗi ngày đổi đúng giờ "New verse at" trong Settings (`VerseDay`), cả trong app lẫn widget khi app đóng: app ghi trước câu của 3 ngày, timeline đổi đúng giờ. 128 câu tier 1 xáo hoán vị nên không lặp trong 128 ngày
  - Dữ liệu widget v2 (`VerseWidgetPayload`): 12 tâm trạng × 5 câu, streak, câu đã lưu. Chọn tâm trạng / câu khác / đã đọc trên widget ghi `WidgetSelection`, app áp vào `UserState` khi mở lại và Today đi theo
  - Mặt tâm trạng chuyển sang `Shared/SharedAssets.xcassets` để widget dùng chung; chế độ Tinted/Clear iOS 18+ giữ mặt ở dạng xám
  - Kiểm tra bằng render code widget thật trên Mac (Dawn/Paper/Night, chưa đọc/đã đọc, có/không tâm trạng). Chưa thử trên máy: widget cũ đang đặt có thể cần thêm lại vì đổi sang AppIntentConfiguration
- Giai đoạn 0 (kế hoạch trong doc định hướng iOS): tab bar còn 3 tab Today · Bible · Saved. Feed và Listen bỏ khỏi tab bar (giữ code). Tab Bible tạm là màn trống `Views/Book/BookView.swift` có nút "Open today's verse", chờ giai đoạn 2
- Live Activity tắt bằng `FeatureFlags.liveActivities = false`, chặn ngay trong `start` của `ReadingSessionController` và `LyricsActivityController`
- Link `bibleapp://` từ widget giờ mở tab Today (trước mở Feed)
- Today: dải nền trời che status bar khi cuộn (`statusBarScrim(.dawn)` trong `AppBackground.swift`)
- Thẻ gợi ý thêm widget làm lại theo bản A2 của mockup `widget-phase1.html` (`WidgetPromptCard.swift`): thẻ trắng giống thẻ câu, điện thoại nhỏ bên trái ló lên từ mép thẻ, màn khoá có giờ thật và widget hiện đúng câu đang xem; widget nổi lên 1 lần khi thẻ hiện (tắt khi Reduce Motion). Điều kiện hiện và nút ✕ giữ như cũ. `PromptCard` không còn dùng, chưa xoá
- Icon tâm trạng đổi từ SF Symbols sang 12 gương mặt màu (bản F2 trong mockup `mood-faces-v2.html`): SVG vector trong `Assets.xcassets/MoodFaces`, tên `Mood.face`. Dùng ở bubble Moodboard (chọn = viền Ribbon + phóng nhẹ), ô ngày trong tuần, icon bay khi chọn, sheet More. Nút More vẫn là SF Symbol. `Mood.symbol` giữ lại, chưa xoá

## 2026-12-02

### Đã làm

- Sheet "More" làm lại theo mockup `more-sheet-v2.html` bản T1: nền Trời sớm, tiêu đề serif + dòng phụ, nút đóng ✕ kính, 12 tâm trạng thành thẻ ngang 2 cột (icon trái, tên serif + câu ngắn `Mood.hint`), sheet tự cao vừa nội dung nên không phải cuộn. Nút "More" trong thẻ check-in đổi sang nền hồng Ribbon nhạt + icon `square.grid.2x2`
- **Today vòng 2** (mockup `home-v7.html`, `home-v8.html` bản C1):
  - Tiêu đề "Today" tự vẽ bằng New York, thẳng lề 20 với nội dung (large title hệ thống lệch 4pt, chỉ vẽ SF). Nút Settings kính (`ChromeGlass.swift`)
  - Gộp tâm trạng + streak thành `CheckInCard`, đặt trên thẻ câu: câu hỏi + "N-day streak", hàng nút tròn 50pt, nhãn MOODBOARD, 7 ô ngày 30pt có icon tâm trạng
  - Hiệu ứng chọn tâm trạng: icon bay xuống ô hôm nay, ô nảy + toả vòng, câu mới hiện từng chữ. Reduce Motion: không bay
  - Xoá `StreakWeek` (gộp vào CheckInCard)
- **Làm lại Today + Settings theo mockup v6** (`Bible /mockups/home-v6.html`, ngoài repo):
  - Today nền gradient Trời sớm (`Views/Components/AppBackground.swift`)
  - Thứ tự Today: streak tuần, thẻ câu, tâm trạng, gợi ý widget
  - `StreakWeek`: 7 ngày trong tuần, ô ngày đã đọc hiện icon tâm trạng của ngày đó, chưa chọn tâm trạng thì dấu tích
  - `VerseHeroCard` làm lại: dải ruy băng treo, số câu nhỏ, nút tròn Save · Share · Another + nút Read chapter (tạm mở sheet ngữ cảnh)
  - `MoodBubble`: hàng nút tròn cuộn ngang + More
  - Hiệu ứng lần mở đầu tiên trong ngày: khối nổi lên, ruy băng thả xuống, câu hiện từng chữ (`TextReveal.swift`, iOS 18+, iOS 17 mờ dần), vòng hôm nay tự vẽ rồi tô đặc, streak tăng, rung. Tắt khi Reduce Motion
  - Mở Today là tính đã đọc hôm nay (`UserState.markActiveToday`). Chọn tâm trạng lưu vào `moodLog` theo ngày
  - Settings nền Thiên quang nhạt: thẻ streak (hiện tại, dài nhất, số câu đã lưu), Reading, Daily verse, Appearance, Support
  - Appearance Light/Dark/Auto chạy thật. Text size, giờ đổi câu, nhắc mỗi ngày mới lưu lựa chọn, chưa có tác dụng
  - `StreakCalculator.longestStreak` + 2 test (BibleFeedKit 84 test pass)
  - Xoá `StreakPill`, `VerseActionBar` (không còn dùng)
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
- Design system lên v1.2 sau khi duyệt mockup Home v5 (`Bible /mockups/home-v5.html`, ngoài repo): 2 theme giao diện nền gradient (Trời sớm mặc định, Thiên quang), thẻ câu có dải ruy băng + số câu, Home đưa streak tuần lên đầu, tâm trạng thành hàng nút tròn cuộn ngang, bỏ StreakPill trên toolbar, thêm widget theme Dawn và Glory. Chế độ tối của 2 theme mới chỉ có token, chưa có mockup

### Chưa kiểm tra

- Build simulator pass, chưa chạy thử trên máy hoặc simulator
- Chưa test trên iOS 17 (máy hiện chỉ có simulator iOS 26.4, 27.0)
- Chưa kiểm tra Dynamic Type cỡ lớn, chế độ tối, Liquid Glass trên iOS 26

### Việc tiếp theo

- Xem Today + Settings thật trên simulator/máy, chỉnh theo ảnh chụp (build pass, chưa xem giao diện, chưa xem hiệu ứng)
- Nối logic Text size, giờ đổi câu, nhắc mỗi ngày. Thêm Send feedback, Privacy & Terms khi có email/URL
- Mockup chế độ tối
- Màn đọc cả chương (thay nút Context bằng Read)
- Onboarding + paywall theo mockup đã duyệt
