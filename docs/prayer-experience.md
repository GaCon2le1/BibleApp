# Prayer listening on iOS 18

## Today

The sliders beside the heart open Personalize prayer. The main button still starts a short prayer immediately. An explicit mood takes precedence over recommendations. Without a mood, the morning and evening selections rotate through the least recently heard themes during the preceding six local days.

Breathing is optional. Two four-second inhales and four-second exhales run before the spoken track. Skip starts playback immediately. Leaving the foreground during preparation cancels the countdown. Reduce Motion keeps the visual cue still.

Amen completes a session and saves the optional check-in. Writing a reflection is independent of completion. Each session has its own journal key, using the local-day prefix recognized by Daily Journey.

## My Faith

Listening insights aggregates the last seven local days. The player times active AVPlayer playback with a monotonic clock. Seeking does not add the skipped time. The sleep ambience and preparation countdown are excluded. History retains up to 30 active dates locally. No journal text or mood goes to the widget.

The prayer reminder offers the hour heard on the most days in the last week once two days each include at least ten seconds in that hour. The user picks a time and explicitly enables one repeating calendar notification. Editing replaces that notification. Tapping opens Today silently.

The small and medium Daily prayer widgets read the App Group snapshot. Their primary links are `bibleapp://daily-prayer` and `bibleapp://resume-prayer`. An active player takes priority over starting another session.

## Offline Psalms

The Prayer library has eight short KJV readings in four groups. These use the same narration and verse offsets as the chapter API. The prayer displayed after each reading is separate from the KJV transcript. Psalm favorites use recording IDs independent of the guided prayer favorites.

To rebuild the selections with the matching KJV MP3 masters and FFmpeg installed, run the following from the repository root. This replaces the eight generated clips and their JSON catalog.

```sh
python3 tools/build_prayer_psalms.py /path/to/kjv/19-Psalms
swift test --package-path packages/BibleFeedKit
```

After replacing masters, review starts, ends and captions against the new recordings. The source of verse times is `workers/kjv-audio/verse-starts.json`.

## Checks on a device

Run the PrayerExperienceTests UI tests on iOS 18. They isolate the prayer store and skip system permission requests. Verify notification authorization, actual delivery and widget refresh with a signed app and extension sharing the configured App Group.
