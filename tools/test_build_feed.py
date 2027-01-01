import json, pathlib, re, sys, unittest

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from build_feed import (kjv_display_text_for, KJV_SUPERSCRIPTIONS,
                         KJV_TRAILING_MARKERS, KJV_HEADING_HINT,
                         bsb_display_text_for, BSB_SUPERSCRIPTIONS, BSB_HEADING_HINT,
                         cpdv_display_text_for, CPDV_SUPERSCRIPTIONS, CPDV_HEADING_HINT,
                         shard_verses)
from bible_source import load_source_by_index, load_source_by_name

REPO = pathlib.Path(__file__).resolve().parents[1]
KJV_SOURCE = REPO / "data" / "source" / "KJV.json"
BSB_SOURCE = REPO / "data" / "source" / "BSB.json"
CPDV_SOURCE = REPO / "data" / "source" / "CPDV.json"
CPDV_MAP = REPO / "data" / "curation" / "cpdv_verse_map.json"
BIBLE_BOOKS = REPO / "BibleApp" / "BibleApp" / "Resources" / "json" / "bible_books.json"


def _load_cpdv_source():
    """Real CPDV per-book chapter data + the curated verse map, loaded the
    same way build_feed.py's main() loads them."""
    cpdv_by_book = load_source_by_name(CPDV_SOURCE)
    cpdv_map = json.loads(CPDV_MAP.read_text())
    return cpdv_by_book, cpdv_map


def _cpdv_real_text_for(vid, cpdv_by_book, cpdv_map):
    """The real, whitespace-collapsed CPDV verse text for `vid`, resolved
    through cpdv_verse_map.json the same way build_feed.py's cpdv_text_for
    (nested in main()) resolves it."""
    book = vid.split(".")[0]
    ref = cpdv_map[vid]
    chapters = cpdv_by_book[book]["chapters"]
    chapter = next(c for c in chapters if c["chapter"] == ref["chapter"])
    verse = next(v for v in chapter["verses"] if v["verse"] == ref["verse"])
    return re.sub(r"\s+", " ", verse["text"]).strip()


def _load_kjv_text():
    """Map "BOOK.CHAPTER.VERSE" id -> the real, whitespace-collapsed verse
    text from the vendored KJV source, using the same book-index pairing and
    whitespace normalization build_feed.py itself applies (see
    ShippedSelectionIdsResolveTests in test_check_selection.py for the
    precedent this follows)."""
    books_meta = json.loads(BIBLE_BOOKS.read_text())["books"]
    protestant = [b for b in books_meta if b["canon"] == "protestant"]
    kjv_books = json.loads(KJV_SOURCE.read_text())["books"]
    assert len(protestant) == len(kjv_books) == 66, (
        "expected 66 protestant-canon books lined up with 66 KJV books, "
        "got %d and %d" % (len(protestant), len(kjv_books)))

    text = {}
    for meta, book in zip(protestant, kjv_books):
        for chapter in book["chapters"]:
            for verse in chapter["verses"]:
                vid = "%s.%d.%d" % (meta["id"], chapter["chapter"], verse["verse"])
                text[vid] = re.sub(r"\s+", " ", verse["text"]).strip()
    return text


class LeadingSuperscriptionTests(unittest.TestCase):
    def test_strips_known_leading_superscription(self):
        # PSA.23.1 is a real KJV_SUPERSCRIPTIONS entry: "A Psalm of David. The
        # Lord is my shepherd; I shall not want."
        prefix = KJV_SUPERSCRIPTIONS["PSA.23.1"]
        text = prefix + "The Lord is my shepherd; I shall not want."
        self.assertEqual(
            kjv_display_text_for("PSA.23.1", text),
            "The Lord is my shepherd; I shall not want.")

    def test_strips_all_known_leading_superscriptions_against_real_text(self):
        kjv_text = _load_kjv_text()
        for vid, prefix in KJV_SUPERSCRIPTIONS.items():
            real_text = kjv_text[vid]
            self.assertTrue(
                real_text.startswith(prefix),
                f"{vid}: real KJV text does not start with recorded prefix "
                f"{prefix!r}; real text is {real_text!r}")
            stripped = kjv_display_text_for(vid, real_text)
            self.assertEqual(stripped, real_text[len(prefix):].strip())
            self.assertFalse(stripped.startswith(prefix))


class TrailingMarkerTests(unittest.TestCase):
    def test_strips_known_trailing_marker(self):
        # HAB.3.19 is a real KJV_TRAILING_MARKERS entry.
        suffix = KJV_TRAILING_MARKERS["HAB.3.19"]
        text = "The Lord God is my strength, and he will make my feet like hinds' feet." + suffix
        self.assertEqual(
            kjv_display_text_for("HAB.3.19", text),
            "The Lord God is my strength, and he will make my feet like hinds' feet.")

    def test_strips_all_known_trailing_markers_against_real_text(self):
        kjv_text = _load_kjv_text()
        for vid, suffix in KJV_TRAILING_MARKERS.items():
            real_text = kjv_text[vid]
            self.assertTrue(
                real_text.endswith(suffix),
                f"{vid}: real KJV text does not end with recorded suffix "
                f"{suffix!r}; real text is {real_text!r}")
            stripped = kjv_display_text_for(vid, real_text)
            self.assertEqual(stripped, real_text[: -len(suffix)].strip())
            self.assertFalse(stripped.endswith(suffix.strip()))


class PassThroughTests(unittest.TestCase):
    def test_ordinary_verse_returns_text_unchanged(self):
        # JHN.3.16 carries no superscription or trailing marker.
        text = "For God so loved the world, that he gave his only begotten Son."
        self.assertEqual(kjv_display_text_for("JHN.3.16", text), text)


class HeadingHintGuardTests(unittest.TestCase):
    def test_unlisted_heading_like_text_raises(self):
        # Looks like a psalm superscription (matches KJV_HEADING_HINT) but the id
        # is not in KJV_SUPERSCRIPTIONS -- must fail loudly rather than ship the
        # heading onto a card.
        text = "A Psalm of Asaph. Give ear, O my people, to my law."
        self.assertTrue(KJV_HEADING_HINT.match(text))
        with self.assertRaises(SystemExit):
            kjv_display_text_for("PSA.999.1", text)

    def test_heading_hint_does_not_false_positive_on_ordinary_text(self):
        text = "For God so loved the world, that he gave his only begotten Son."
        self.assertIsNone(KJV_HEADING_HINT.match(text))


class TableDriftGuardTests(unittest.TestCase):
    def test_superscription_prefix_mismatch_raises(self):
        # A KJV_SUPERSCRIPTIONS id whose actual text does not start with the
        # table's recorded prefix must fail loudly (the table has drifted out
        # of sync with the source), not silently strip nothing / the wrong
        # thing. Constructed directly, not by editing the real table.
        with self.assertRaises(SystemExit):
            kjv_display_text_for("PSA.23.1", "The Lord is my shepherd; I shall not want.")

    def test_trailing_marker_suffix_mismatch_raises(self):
        with self.assertRaises(SystemExit):
            kjv_display_text_for(
                "HAB.3.19",
                "The Lord God is my strength, and he will make my feet like hinds' feet.")

    def test_stripping_superscription_to_empty_raises(self):
        prefix = KJV_SUPERSCRIPTIONS["PSA.23.1"]
        with self.assertRaises(SystemExit):
            kjv_display_text_for("PSA.23.1", prefix)

    def test_unlisted_trailing_selah_raises(self):
        # "Selah." at the end is a liturgical marker; any id carrying it that
        # is not explicitly in KJV_TRAILING_MARKERS must fail loudly.
        with self.assertRaises(SystemExit):
            kjv_display_text_for("PSA.999.1", "Some verse text. Selah.")


class BSBDisplayTextTests(unittest.TestCase):
    def test_strips_known_leading_superscription_against_real_text(self):
        # PSA.23.1 is a real BSB_SUPERSCRIPTIONS entry -- confirm the real
        # vendored BSB text starts with the recorded prefix and that
        # bsb_display_text_for strips exactly it.
        bsb_text = load_source_by_index(BSB_SOURCE)
        vid = "PSA.23.1"
        prefix = BSB_SUPERSCRIPTIONS[vid]
        real_text = bsb_text[("PSA", 23, 1)]
        self.assertTrue(
            real_text.startswith(prefix),
            f"{vid}: real BSB text does not start with recorded prefix "
            f"{prefix!r}; real text is {real_text!r}")
        stripped = bsb_display_text_for(vid, real_text)
        self.assertEqual(stripped, real_text[len(prefix):].strip())
        self.assertFalse(stripped.startswith(prefix))


class CPDVDisplayTextTests(unittest.TestCase):
    def test_strips_known_leading_superscription_against_real_text(self):
        # PSA.23.1 is a real CPDV_SUPERSCRIPTIONS entry -- confirm the real
        # vendored CPDV text (resolved through cpdv_verse_map.json) starts
        # with the recorded prefix and that cpdv_display_text_for strips
        # exactly it.
        cpdv_by_book, cpdv_map = _load_cpdv_source()
        vid = "PSA.23.1"
        prefix = CPDV_SUPERSCRIPTIONS[vid]
        real_text = _cpdv_real_text_for(vid, cpdv_by_book, cpdv_map)
        self.assertTrue(
            real_text.startswith(prefix),
            f"{vid}: real CPDV text does not start with recorded prefix "
            f"{prefix!r}; real text is {real_text!r}")
        stripped = cpdv_display_text_for(vid, real_text)
        self.assertEqual(stripped, real_text[len(prefix):].strip())
        self.assertFalse(stripped.startswith(prefix))


class HeadingHintInvariantTests(unittest.TestCase):
    """The permanent guard for the Task 11 class of bug: every id in a
    translation's own *_SUPERSCRIPTIONS table must be caught by that same
    translation's *_HEADING_HINT when run against the REAL vendored text --
    otherwise the hint would not have caught that heading if it were ever
    accidentally missing from the table."""

    def test_every_superscription_entry_matches_its_own_heading_hint(self):
        kjv_text = _load_kjv_text()
        bsb_text = load_source_by_index(BSB_SOURCE)
        cpdv_by_book, cpdv_map = _load_cpdv_source()

        def kjv_real_text_for(vid):
            return kjv_text[vid]

        def bsb_real_text_for(vid):
            book, chapter, verse = vid.split(".")
            return bsb_text[(book, int(chapter), int(verse))]

        def cpdv_real_text_for(vid):
            return _cpdv_real_text_for(vid, cpdv_by_book, cpdv_map)

        cases = [
            ("KJV", KJV_SUPERSCRIPTIONS, KJV_HEADING_HINT, kjv_real_text_for),
            ("BSB", BSB_SUPERSCRIPTIONS, BSB_HEADING_HINT, bsb_real_text_for),
            ("CPDV", CPDV_SUPERSCRIPTIONS, CPDV_HEADING_HINT, cpdv_real_text_for),
        ]
        for name, table, hint, real_text_for in cases:
            for vid in table:
                text = real_text_for(vid)
                self.assertTrue(
                    hint.match(text),
                    f"{name}_HEADING_HINT would not catch {vid} if it were "
                    f"missing from {name}_SUPERSCRIPTIONS (real text: {text[:80]!r})")


def _fake_verse(i):
    """A minimal synthetic verse dict carrying every field shard_verses
    reads, so sharding arithmetic can be tested without the real content
    pipeline."""
    return {
        "id": f"FAKE.1.{i}", "reference": f"Fake {i}", "book": "FAKE",
        "chapter": 1, "verse": i, "topics": ["hope"], "tier": 1,
        "translations": {"KJV": {"text": "t", "displayText": "t"}},
        "context": "c",
    }


class ShardVersesTests(unittest.TestCase):
    """Finding 4: build_feed.py's sharding logic (shard = i // SHARD_SIZE,
    the feed_shard_{shard:04d}.json filename format, and chunk boundaries)
    previously had no unit coverage. shard_verses() was pulled out of
    main() specifically so these can be exercised directly."""

    def test_empty_verses_produces_no_entries_or_shards(self):
        index_entries, shard_files = shard_verses([], shard_size=100)
        self.assertEqual(index_entries, [])
        self.assertEqual(shard_files, [])

    def test_exact_multiple_of_shard_size_produces_no_remainder_shard(self):
        verses = [_fake_verse(i) for i in range(6)]
        index_entries, shard_files = shard_verses(verses, shard_size=3)
        self.assertEqual(len(shard_files), 2)
        self.assertEqual([f[0] for f in shard_files],
                          ["feed_shard_0000.json", "feed_shard_0001.json"])
        self.assertEqual([e["shard"] for e in index_entries], [0, 0, 0, 1, 1, 1])
        self.assertEqual(len(shard_files[0][1]["verses"]), 3)
        self.assertEqual(len(shard_files[1][1]["verses"]), 3)

    def test_remainder_shard_is_smaller_and_still_emitted(self):
        verses = [_fake_verse(i) for i in range(7)]
        index_entries, shard_files = shard_verses(verses, shard_size=3)
        self.assertEqual(len(shard_files), 3)
        self.assertEqual([f[0] for f in shard_files],
                          ["feed_shard_0000.json", "feed_shard_0001.json",
                           "feed_shard_0002.json"])
        self.assertEqual([e["shard"] for e in index_entries],
                          [0, 0, 0, 1, 1, 1, 2])
        self.assertEqual(len(shard_files[2][1]["verses"]), 1)
        self.assertEqual(shard_files[2][1]["verses"][0]["id"], "FAKE.1.6")

    def test_shard_field_matches_floor_division_by_shard_size(self):
        verses = [_fake_verse(i) for i in range(10)]
        index_entries, _ = shard_verses(verses, shard_size=4)
        for i, entry in enumerate(index_entries):
            self.assertEqual(entry["shard"], i // 4)

    def test_index_entries_omit_content_fields(self):
        verses = [_fake_verse(0)]
        index_entries, shard_files = shard_verses(verses, shard_size=100)
        self.assertNotIn("translations", index_entries[0])
        self.assertNotIn("context", index_entries[0])
        content = shard_files[0][1]["verses"][0]
        self.assertEqual(content["id"], "FAKE.1.0")
        self.assertIn("translations", content)
        self.assertIn("context", content)

    def test_shard_docs_carry_given_schema_and_content_version(self):
        verses = [_fake_verse(0)]
        _, shard_files = shard_verses(
            verses, shard_size=100, schema_version=3, content_version="v-test")
        doc = shard_files[0][1]
        self.assertEqual(doc["schemaVersion"], 3)
        self.assertEqual(doc["contentVersion"], "v-test")


class CPDVLamentationsAcrosticHeadingHintTests(unittest.TestCase):
    """LAM.3.8 shipped with its CPDV acrostic marker ("GHIMEL. ") still on
    the card because CPDV_HEADING_HINT's Hebrew-letter-name alternative only
    listed GIMEL and TAU, not the CPDV spellings GHIMEL and THAU -- so the
    heading-hint safety net never fired for any GHIMEL/THAU verse. This
    guards every CPDV Lamentations verse whose real text carries a leading
    all-caps acrostic marker, so a missing spelling variant is caught
    immediately rather than shipping silently onto a card."""

    def test_every_capitalized_leading_marker_in_cpdv_lamentations_matches_heading_hint(self):
        cpdv_by_book, _ = _load_cpdv_source()
        chapters = cpdv_by_book["LAM"]["chapters"]
        leading_marker = re.compile(r"^[A-Z]{2,}\.\s")
        texts = []
        for chapter in chapters:
            for verse in chapter["verses"]:
                text = re.sub(r"\s+", " ", verse["text"]).strip()
                if leading_marker.match(text):
                    texts.append(("LAM.%d.%d" % (chapter["chapter"], verse["verse"]), text))
        # Sanity check: Lamentations 1-4 are Hebrew acrostics, so this should
        # never come back empty (which would make the test below vacuous).
        self.assertTrue(texts)
        for vid, text in texts:
            self.assertTrue(
                CPDV_HEADING_HINT.match(text),
                f"{vid}: CPDV_HEADING_HINT would not catch this acrostic "
                f"marker: {text[:40]!r}")


if __name__ == "__main__":
    unittest.main()
