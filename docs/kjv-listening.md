# Listening to the KJV on iOS 18

In Bible, select King James Version and press Play on Continue Reading, or open a chapter and tap the headphones. Today’s Verse can also hand the current recording to the reader.

## Read Along and Immersive

Read Along opens first. Tap a verse to start there. Scrolling by hand suspends automatic scrolling until you choose Back to current verse, seek, or choose a verse. Text changes the reading size and night setting.

The photo and book buttons switch modes while the same AVPlayerItem keeps playing. In Immersive, tap Scene to choose a landscape. Sound offers automatic ambience, an independent sound, or Voice only. Voice and background levels use separate KJV preferences. A manual sound stays selected when changing scenes. The prayer player has its own preferences.

Tap the focus icon to hide controls and tap the screen to show them. Automatic focus waits seven seconds during active playback. VoiceOver and reduced motion keep the controls visible. The chapter title menu includes Focus Mode, chapter navigation, and autoplay.

## Mini player

Tap the down chevron to minimize the KJV player. The same recording keeps playing above Today, Bible, Personalize and My Faith. Tap the artwork or title to return to the current chapter and listening mode. Press the play button to resume or pause, and use the X to save progress, stop the recording and dismiss the player.

The mini player also opens the existing prayer and episode players. A Today’s Verse preview stays on its card until you select Continue chapter. Starting another recording replaces the active one.

## Sleep timer

Tap the moon in either KJV player. A 5, 15, 30 or 60 minute timer counts active listening time independently of speed and seeks. Pausing, buffering and silent gaps between repeats suspend the countdown. A timed session automatically advances through the KJV, starting each following chapter at the beginning. The voice and ambience fade over the last 15 seconds. When time runs out, playback pauses at the current position.

End of chapter stops at the next chapter boundary even if autoplay is enabled. Selecting it turns off verse repeat. Starting a verse loop cancels End of chapter. Neither option changes the saved autoplay preference. Turn off timer clears the timer without stopping playback.

## Seek and repeat

Tap the verse counter for a list of verses and an option to restart. Tap or drag the waveform to seek. The outer transport buttons move by verse, and the inner buttons move by 15 seconds.

Hold a verse or tap Loop. Choose the first and last verses, three passes, five passes or unlimited playback, and a quiet interval of 0, 3, 5 or 10 seconds. The count includes the first pass. The spoken track and ambience pause together. A finite loop stops after the last pass, including at the end of the chapter with autoplay enabled. Seeking or selecting another verse cancels the loop.

## Offline downloads and Up next

Choose KJV in Bible and tap Queue or Downloads. In Books, tap a chapter’s down arrow or confirm Download book. Tap a green checkmark to remove a saved chapter after closing the player. The title shows KJV · OFFLINE during local playback. A chapter already streaming uses its local copy the next time it loads.

Tap + to queue a chapter. Use its queue icon for Play next or removal, Edit to reorder, and Download queue to save upcoming chapters. The queue survives relaunch. It takes priority over regular autoplay even if autoplay is off. End of chapter and an expired timer stop before consuming the next entry. A chapter leaves the queue when its recording becomes ready.

Transfers run two chapters at a time across tabs. iOS may suspend them in the background. Reopening the app restarts unfinished chapters. The app verifies the MP3, timing file and verse count and publishes the pair as a single directory in Application Support, excluded from backups. Today’s Verse, the reader and queued playback share the local source.

## Recording and timing data

The [Cloudflare Worker](../workers/kjv-audio/README.md) serves a chapter MP3 and a matching `.verses.json` file. The app uses local waveform data and validates the timing file against the chapter, verse count and media duration. Reading and playback can continue without timing data. Verse navigation and looping require valid offsets. AVPlayer may request audio ranges during a seek. Changes to speed, scene and sound reuse the loaded item.

## Verification

Run `swift test --package-path packages/BibleFeedKit` and `node --test workers/kjv-audio/worker.test.mjs` at the repository root. For simulator integration tests, set `TEST_RUNNER_RIBBON_LIVE_AUDIO=1` when running xcodebuild test. This opts into the deployed KJV endpoint. The chapter tests use Psalm 23 for loops and mode transitions, Psalm 24 for chapter changes, and Psalm 119 for a long seek with reduced motion.
