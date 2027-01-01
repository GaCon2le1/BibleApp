import json, pathlib, sys, unittest

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from check_selection import check_selection, TOPICS, TOTAL

REPO = pathlib.Path(__file__).resolve().parents[1]
SELECTION = REPO / "data" / "curation" / "selection.json"
KJV_SOURCE = REPO / "data" / "source" / "KJV.json"
BSB_SOURCE = REPO / "data" / "source" / "BSB.json"
CPDV_SOURCE = REPO / "data" / "source" / "CPDV.json"
CPDV_MAP = REPO / "data" / "curation" / "cpdv_verse_map.json"
BIBLE_BOOKS = REPO / "BibleApp" / "BibleApp" / "Resources" / "json" / "bible_books.json"


def _load_kjv_verse_ids():
    """Build the set of every "BOOK.CHAPTER.VERSE" id that actually exists in
    the vendored KJV text.

    data/source/KJV.json pairs by index with the 66 canon == "protestant"
    entries of bible_books.json (that file also lists deuterocanonical
    books, which KJV.json does not carry) -- see the module docstring
    contract check_selection.py's callers rely on. This lives in the test
    file, not in check_selection.py, so the checker itself stays free of a
    hard dependency on the 8 MB KJV file.
    """
    books_meta = json.loads(BIBLE_BOOKS.read_text())["books"]
    protestant = [b for b in books_meta if b["canon"] == "protestant"]
    kjv_books = json.loads(KJV_SOURCE.read_text())["books"]
    assert len(protestant) == len(kjv_books) == 66, (
        "expected 66 protestant-canon books lined up with 66 KJV books, "
        "got %d and %d" % (len(protestant), len(kjv_books)))

    ids = set()
    for meta, book in zip(protestant, kjv_books):
        for chapter in book["chapters"]:
            for verse in chapter["verses"]:
                ids.add("%s.%d.%d" % (meta["id"], chapter["chapter"], verse["verse"]))
    return ids

# Real book ids with their real chapter counts, so every fixture id below is a
# verse that actually exists in the KJV (chapter N verse 1-3 of a real chapter).
# Psalms has 150 chapters -- fixtures must never invent PSA.151.1 and beyond.
# All 66 protestant-canon books are listed (1,189 chapters total). Every
# real chapter has at least 3 verses except the ones in TWO_VERSE_CHAPTERS,
# so verses 1-3 of each chapter give 3,566 fixture ids -- enough to cover
# TOTAL=3000 with margin.
REAL_BOOKS = [
    ("GEN", 50), ("EXO", 40), ("LEV", 27), ("NUM", 36), ("DEU", 34),
    ("JOS", 24), ("JDG", 21), ("RUT", 4), ("1SA", 31), ("2SA", 24),
    ("1KI", 22), ("2KI", 25), ("1CH", 29), ("2CH", 36), ("EZR", 10),
    ("NEH", 13), ("EST", 10), ("JOB", 42), ("PSA", 150), ("PRO", 31),
    ("ECC", 12), ("SNG", 8), ("ISA", 66), ("JER", 52), ("LAM", 5),
    ("EZK", 48), ("DAN", 12), ("HOS", 14), ("JOL", 3), ("AMO", 9),
    ("OBA", 1), ("JON", 4), ("MIC", 7), ("NAM", 3), ("HAB", 3),
    ("ZEP", 3), ("HAG", 2), ("ZEC", 14), ("MAL", 4), ("MAT", 28),
    ("MRK", 16), ("LUK", 24), ("JHN", 21), ("ACT", 28), ("ROM", 16),
    ("1CO", 16), ("2CO", 13), ("GAL", 6), ("EPH", 6), ("PHP", 4),
    ("COL", 4), ("1TH", 5), ("2TH", 3), ("1TI", 6), ("2TI", 4),
    ("TIT", 3), ("PHM", 1), ("HEB", 13), ("JAS", 5), ("1PE", 5),
    ("2PE", 3), ("1JN", 5), ("2JN", 1), ("3JN", 1), ("JUD", 1),
    ("REV", 22),
]

# The only KJV chapter with fewer than 3 verses.
TWO_VERSE_CHAPTERS = {("PSA", 117)}

SORTED_TOPICS = sorted(TOPICS)


def real_ids(count):
    """Return `count` distinct ids that resolve against the real KJV."""
    out = []
    for verse in (1, 2, 3):
        for book, chapters in REAL_BOOKS:
            for chapter in range(1, chapters + 1):
                if verse == 3 and (book, chapter) in TWO_VERSE_CHAPTERS:
                    continue
                out.append("%s.%d.%d" % (book, chapter, verse))
                if len(out) == count:
                    return out
    raise AssertionError("not enough real ids for %d entries" % count)


def valid_selection():
    """A well-formed selection: TOTAL entries, legal tiers, every topic well
    over the floor of 20."""
    ids = real_ids(TOTAL)
    # 150 / 1950 / 900 sits inside the current TIER_BOUNDS and sums to TOTAL.
    tiers = [1] * 150 + [2] * 1950 + [3] * 900
    selected = []
    for index, (vid, tier) in enumerate(zip(ids, tiers)):
        # Two topics per entry, rotating: every topic lands ~500 times.
        a = SORTED_TOPICS[index % len(SORTED_TOPICS)]
        b = SORTED_TOPICS[(index + 5) % len(SORTED_TOPICS)]
        selected.append({"id": vid, "tier": tier, "topics": [a, b]})
    return {"selected": selected}


class ValidSelectionTests(unittest.TestCase):
    def test_well_formed_selection_has_no_errors(self):
        self.assertEqual(check_selection(valid_selection()), [])

    def test_fixture_ids_are_real(self):
        ids = real_ids(TOTAL)
        self.assertEqual(len(set(ids)), TOTAL)
        limits = dict(REAL_BOOKS)
        for vid in ids:
            book, chapter, _verse = vid.split(".")
            self.assertLessEqual(int(chapter), limits[book], vid)

    def test_fixture_has_room_beyond_total(self):
        # The fixture must outgrow TOTAL so the next expansion never has to
        # touch it first. Every id must be a verse that really exists.
        ids = real_ids(TOTAL + 500)
        self.assertEqual(len(set(ids)), TOTAL + 500)
        self.assertEqual(set(ids) - _load_kjv_verse_ids(), set())


class ShippedSelectionTests(unittest.TestCase):
    def test_repository_selection_is_clean(self):
        doc = json.loads(SELECTION.read_text())
        self.assertEqual(check_selection(doc), [])


class ShippedSelectionIdsResolveTests(unittest.TestCase):
    """check_selection.py only checks an id's shape (BOOK.CHAPTER.VERSE), not
    whether it names a real verse -- it would happily accept "ZZZ.0.0". This
    is the permanent guard against that: every id in the real selection.json
    must resolve against the vendored KJV text."""

    def test_every_selected_id_resolves_against_kjv(self):
        valid_ids = _load_kjv_verse_ids()
        doc = json.loads(SELECTION.read_text())
        bad = [e["id"] for e in doc["selected"] if e.get("id") not in valid_ids]
        self.assertEqual(bad, [], "ids not found in data/source/KJV.json: %s" % bad)


def _load_kjv_text_by_id():
    """Map every "BOOK.CHAPTER.VERSE" id to its real, whitespace-normalized
    KJV text -- the same index tools/validate_feed.py and tools/build_feed.py
    build, reconstructed here so this test has no import-time dependency on
    either."""
    import re as _re
    books_meta = json.loads(BIBLE_BOOKS.read_text())["books"]
    protestant = [b for b in books_meta if b["canon"] == "protestant"]
    kjv_books = json.loads(KJV_SOURCE.read_text())["books"]
    text_by_id = {}
    for meta, book in zip(protestant, kjv_books):
        for chapter in book["chapters"]:
            for verse in chapter["verses"]:
                vid = "%s.%d.%d" % (meta["id"], chapter["chapter"], verse["verse"])
                text_by_id[vid] = _re.sub(r"\s+", " ", verse["text"]).strip()
    return text_by_id


def _load_bsb_text_by_id():
    """Map every "BOOK.CHAPTER.VERSE" id to its real, whitespace-normalized
    BSB text. data/source/BSB.json pairs by array index with the 66
    protestant-canon books exactly like KJV.json does, so this reuses
    tools/bible_source.py's load_source_by_index -- the same loader
    tools/build_feed.py and tools/validate_feed.py use for BSB -- rather
    than reimplementing that pairing a second time."""
    from bible_source import load_source_by_index
    index = load_source_by_index(BSB_SOURCE)
    return {"%s.%d.%d" % key: text for key, text in index.items()}


def _load_cpdv_text_by_id(ids, cpdv_map=None):
    """Map each of `ids` to its real, whitespace-normalized CPDV text,
    resolved through data/curation/cpdv_verse_map.json the same way
    tools/build_feed.py's cpdv_text_for does (a book's own CPDV chapters,
    looked up by the (chapter, verse) the map records for that id). An id
    with no map entry, or whose mapped (chapter, verse) does not exist in
    the CPDV source, is omitted rather than raising -- already reported
    elsewhere (tools/test_cpdv_verse_map.py). `cpdv_map` defaults to the
    real shipped map but accepts an override so tests can exercise this
    resolution against a synthetic map without touching the real file."""
    import re as _re
    from bible_source import load_source_by_name
    if cpdv_map is None:
        cpdv_map = json.loads(CPDV_MAP.read_text())
    by_book = load_source_by_name(CPDV_SOURCE)
    text_by_id = {}
    for vid in ids:
        ref = cpdv_map.get(vid)
        if ref is None:
            continue
        book = vid.split(".")[0]
        chapters = by_book.get(book, {}).get("chapters", [])
        chapter = next((c for c in chapters if c["chapter"] == ref["chapter"]), None)
        if chapter is None:
            continue
        verse = next((v for v in chapter["verses"] if v["verse"] == ref["verse"]), None)
        if verse is None:
            continue
        text_by_id[vid] = _re.sub(r"\s+", " ", verse["text"]).strip()
    return text_by_id


def _duplicate_groups(ids, text_by_id):
    """Group `ids` by their mapped text; return only the groups with more
    than one id. Shared grouping logic for the synthetic-fixture guard
    demonstrations below (the real shipped-selection checks each inline
    their own copy of this loop, unchanged, to keep those checks exactly as
    they were before this class grew BSB/CPDV siblings)."""
    by_text = {}
    for vid in ids:
        text = text_by_id.get(vid)
        if text is None:
            continue
        by_text.setdefault(text, []).append(vid)
    return {text: v for text, v in by_text.items() if len(v) > 1}


class ShippedSelectionTextsAreUniqueTests(unittest.TestCase):
    """Two different ids can carry the identical text in one shipped
    translation (synoptic parallels, or a psalm quoted verbatim elsewhere)
    -- id-uniqueness alone does not catch that, and a duplicate reads as a
    repeated card in the feed. This is the permanent guard: no two selected
    verses' real text may be identical IN ANY ONE of the three shipped
    translations (KJV, BSB, CPDV) -- a duplicate in even one shipped
    translation is a real user-visible repeat, so this does not require all
    three to match. (Case is not folded and whitespace is normalized the
    same way the id-resolution index above does, matching how a user would
    actually perceive two cards as "the same sentence.")

    This guard was originally KJV-only, and missed exactly this class of
    bug: MAT.4.19 and MRK.1.17 (both Jesus calling fishermen to follow him)
    read differently in KJV but rendered byte-identical BSB text -- see
    DuplicateTextGuardCatchesCrossTranslationDuplicateTests below, which
    demonstrates the BSB and CPDV checks actually fire."""

    def test_no_two_selected_verses_share_identical_text(self):
        text_by_id = _load_kjv_text_by_id()
        doc = json.loads(SELECTION.read_text())
        by_text = {}
        for entry in doc["selected"]:
            vid = entry.get("id")
            text = text_by_id.get(vid)
            if text is None:
                continue  # already reported by ShippedSelectionIdsResolveTests
            by_text.setdefault(text, []).append(vid)
        dupes = {text: ids for text, ids in by_text.items() if len(ids) > 1}
        self.assertEqual(
            dupes, {},
            "duplicate KJV text shared by multiple selected ids: %s" % dupes)

    def test_no_two_selected_verses_share_identical_bsb_text(self):
        text_by_id = _load_bsb_text_by_id()
        doc = json.loads(SELECTION.read_text())
        by_text = {}
        for entry in doc["selected"]:
            vid = entry.get("id")
            text = text_by_id.get(vid)
            if text is None:
                continue  # already reported by ShippedSelectionIdsResolveTests
            by_text.setdefault(text, []).append(vid)
        dupes = {text: ids for text, ids in by_text.items() if len(ids) > 1}
        self.assertEqual(
            dupes, {},
            "duplicate BSB text shared by multiple selected ids: %s" % dupes)

    def test_no_two_selected_verses_share_identical_cpdv_text(self):
        doc = json.loads(SELECTION.read_text())
        ids = [e["id"] for e in doc["selected"] if isinstance(e.get("id"), str)]
        text_by_id = _load_cpdv_text_by_id(ids)
        by_text = {}
        for vid in ids:
            text = text_by_id.get(vid)
            if text is None:
                continue  # already reported by test_cpdv_verse_map.py
            by_text.setdefault(text, []).append(vid)
        dupes = {text: ids2 for text, ids2 in by_text.items() if len(ids2) > 1}
        self.assertEqual(
            dupes, {},
            "duplicate CPDV text shared by multiple selected ids: %s" % dupes)


class DuplicateTextGuardCatchesCrossTranslationDuplicateTests(unittest.TestCase):
    """Proves, with test-local fixtures that never touch the real
    selection.json, that the guard above actually fires -- for BSB and
    CPDV, not only KJV.

    The BSB case reuses the exact real bug this class exists to catch:
    MAT.4.19 and MRK.1.17 are two real, distinct verse ids whose real BSB
    text is byte-identical ("Come, follow Me," Jesus said, "and I will make
    you fishers of men.") even though their real KJV text differs -- which
    is exactly why a KJV-only guard missed it and MAT.4.19 had to be
    replaced in the real selection.json. The CPDV case cannot reuse that
    same pair (MAT.4.19 no longer has a cpdv_verse_map.json entry now that
    it has been removed from the selection), so it instead fabricates a
    verse-map fixture that deliberately mispoints a second id at the same
    real CPDV (chapter, verse) as MRK.1.17, to prove the CPDV
    loading/resolution path used by the real guard flags an
    identical-CPDV-text pair when one exists."""

    def test_kjv_text_differs_for_the_real_bug_pair(self):
        text_by_id = _load_kjv_text_by_id()
        self.assertNotEqual(text_by_id["MAT.4.19"], text_by_id["MRK.1.17"])

    def test_bsb_guard_catches_the_real_bug_pairs_identical_text(self):
        ids = ["MAT.4.19", "MRK.1.17"]
        text_by_id = _load_bsb_text_by_id()
        self.assertEqual(text_by_id["MAT.4.19"], text_by_id["MRK.1.17"])
        dupes = _duplicate_groups(ids, text_by_id)
        self.assertEqual(dupes, {text_by_id["MRK.1.17"]: ids})

    def test_cpdv_guard_catches_a_synthetic_duplicate(self):
        fixture_map = {
            "MRK.1.17": {"chapter": 1, "verse": 17},
            # Deliberately mispointed at MRK.1.17's own real (chapter,
            # verse) rather than its own correct one, purely to prove the
            # resolution + grouping logic fires on a genuine identical-text
            # pair -- not a claim that this is MRK.1.18's real CPDV verse.
            "MRK.1.18": {"chapter": 1, "verse": 17},
        }
        ids = list(fixture_map)
        text_by_id = _load_cpdv_text_by_id(ids, cpdv_map=fixture_map)
        self.assertEqual(text_by_id["MRK.1.17"], text_by_id["MRK.1.18"])
        dupes = _duplicate_groups(ids, text_by_id)
        self.assertEqual(dupes, {text_by_id["MRK.1.17"]: ids})


class CountAndDistributionTests(unittest.TestCase):
    def test_flags_wrong_count(self):
        errs = check_selection(
            {"selected": [{"id": "JHN.3.16", "tier": 1, "topics": ["love"]}]})
        self.assertTrue(any("expected %d" % TOTAL in e for e in errs), errs)

    def test_flags_topic_below_floor(self):
        doc = valid_selection()
        for entry in doc["selected"]:
            entry["topics"] = ["hope"]
        errs = check_selection(doc)
        self.assertTrue(any("topic 'anxiety' has 0" in e for e in errs), errs)

    def test_flags_tier_distribution(self):
        doc = valid_selection()
        for entry in doc["selected"]:
            entry["tier"] = 1
        errs = check_selection(doc)
        self.assertTrue(any("tier 1 count %d" % TOTAL in e for e in errs), errs)

    def test_flags_duplicate_ids(self):
        doc = valid_selection()
        doc["selected"][7]["id"] = doc["selected"][3]["id"]
        errs = check_selection(doc)
        self.assertTrue(any("duplicate ids in selection" in e for e in errs), errs)
        self.assertTrue(any(doc["selected"][3]["id"] in e for e in errs), errs)

    def test_duplicate_ids_is_the_only_complaint(self):
        """The duplicate branch fires on an otherwise clean document."""
        doc = valid_selection()
        doc["selected"][7]["id"] = doc["selected"][3]["id"]
        self.assertEqual(len(check_selection(doc)), 1)


class EntryValidationTests(unittest.TestCase):
    def one_bad(self, mutate):
        """Apply `mutate` to a single entry of an otherwise clean selection and
        return the errors."""
        doc = valid_selection()
        mutate(doc["selected"][0])
        return check_selection(doc)

    def test_flags_misspelled_and_unknown_topics(self):
        errs = self.one_bad(lambda e: e.update(topics=["anxeity", "joy"]))
        self.assertTrue(any("unknown topic 'anxeity'" in e for e in errs), errs)
        self.assertTrue(any("unknown topic 'joy'" in e for e in errs), errs)

    def test_flags_empty_topics(self):
        errs = self.one_bad(lambda e: e.update(topics=[]))
        self.assertTrue(any("has no topics" in e for e in errs), errs)

    def test_flags_too_many_topics(self):
        errs = self.one_bad(
            lambda e: e.update(topics=["hope", "love", "peace", "grief"]))
        self.assertTrue(any("has 4 topics" in e for e in errs), errs)

    def test_flags_repeated_topic_within_entry(self):
        errs = self.one_bad(lambda e: e.update(topics=["hope", "hope"]))
        self.assertTrue(any("repeats topic 'hope'" in e for e in errs), errs)

    def test_flags_non_list_topics(self):
        errs = self.one_bad(lambda e: e.update(topics="hope"))
        self.assertTrue(any("'topics' is str" in e for e in errs), errs)

    def test_flags_missing_topics(self):
        errs = self.one_bad(lambda e: e.pop("topics"))
        self.assertTrue(any("missing 'topics'" in e for e in errs), errs)

    def test_flags_out_of_range_tier(self):
        errs = self.one_bad(lambda e: e.update(tier=7))
        self.assertTrue(any("tier 7 is not 1, 2 or 3" in e for e in errs), errs)

    def test_flags_boolean_tier(self):
        errs = self.one_bad(lambda e: e.update(tier=True))
        self.assertTrue(any("tier True is not 1, 2 or 3" in e for e in errs), errs)

    def test_flags_float_tier(self):
        errs = self.one_bad(lambda e: e.update(tier=1.0))
        self.assertTrue(any("tier 1.0 is not 1, 2 or 3" in e for e in errs), errs)

    def test_flags_missing_tier(self):
        errs = self.one_bad(lambda e: e.pop("tier"))
        self.assertTrue(any("missing 'tier'" in e for e in errs), errs)

    def test_missing_id_is_reported_not_raised(self):
        errs = self.one_bad(lambda e: e.pop("id"))
        self.assertTrue(any("missing 'id'" in e for e in errs), errs)

    def test_flags_non_string_id(self):
        errs = self.one_bad(lambda e: e.update(id=316))
        self.assertTrue(any("'id' is int" in e for e in errs), errs)

    def test_flags_malformed_id(self):
        errs = self.one_bad(lambda e: e.update(id="John 3:16"))
        self.assertTrue(
            any("is not BOOK.CHAPTER.VERSE" in e for e in errs), errs)

    def test_flags_unexpected_keys(self):
        errs = self.one_bad(lambda e: e.update(note="tweak later"))
        self.assertTrue(any("unexpected key(s): note" in e for e in errs), errs)

    def test_flags_non_object_entry(self):
        doc = valid_selection()
        doc["selected"][0] = "JHN.3.16"
        errs = check_selection(doc)
        self.assertTrue(any("entry 0 is str" in e for e in errs), errs)


class MalformedDocumentTests(unittest.TestCase):
    def test_non_object_document(self):
        self.assertTrue(
            any("expected an object" in e for e in check_selection([])))

    def test_non_list_selected(self):
        errs = check_selection({"selected": {"id": "JHN.3.16"}})
        self.assertTrue(any("'selected' is dict" in e for e in errs), errs)

    def test_missing_selected(self):
        errs = check_selection({})
        self.assertTrue(any("found 0" in e for e in errs), errs)


if __name__ == "__main__":
    unittest.main()
