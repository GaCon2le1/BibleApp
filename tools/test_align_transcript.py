import pathlib, sys, unittest

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from align_transcript import (align_episode, align_script, chunks_from_silences,
                              paragraph_chunks, script_pieces, validate_export)


def seg(start, end, text):
    return {"start": start, "end": end, "text": text}


class ScriptPiecesTests(unittest.TestCase):
    def test_splits_paragraphs_into_sentences_and_drops_breaks(self):
        text = 'Welcome.\n\nOne two. Three four five.\n<break time="3s" />\nBye.'
        self.assertEqual(script_pieces(text), ["Welcome.", "One two.", "Three four five.", "Bye."])

    def test_long_sentences_are_wrapped(self):
        pieces = script_pieces("word " * 40, max_chars=40)
        self.assertTrue(all(len(p) <= 40 for p in pieces))
        self.assertEqual(" ".join(pieces).split(), ["word"] * 40)


class AlignScriptTests(unittest.TestCase):
    SCRIPT = "Hello there. We sit with one word. Peace be with you."

    def test_keeps_script_text_and_takes_times_from_whisper(self):
        whisper = [seg(0.0, 1.0, "Hello there."), seg(5.0, 8.0, "We sit with one word."),
                   seg(12.0, 14.0, "Peace be with you.")]
        lines = align_script(self.SCRIPT, whisper)
        self.assertEqual([l["text"] for l in lines],
                         ["Hello there.", "We sit with one word.", "Peace be with you."])
        self.assertEqual([l["start"] for l in lines], [0.0, 5.0, 12.0])
        self.assertEqual(lines[-1]["end"], 14.0)

    def test_misheard_and_looped_whisper_text_does_not_change_the_result(self):
        whisper = [seg(0.0, 1.0, "Hello there."),
                   seg(5.0, 8.0, "We sat with one world, with one world, with one world."),
                   seg(12.0, 14.0, "Peace be with you.")]
        lines = align_script(self.SCRIPT, whisper)
        self.assertEqual([l["text"] for l in lines][1], "We sit with one word.")
        self.assertAlmostEqual(lines[1]["start"], 5.0, delta=0.5)
        self.assertEqual(lines[2]["start"], 12.0)

    def test_start_times_never_go_backwards(self):
        whisper = [seg(0.0, 1.0, "Hello there."), seg(1.0, 2.0, "totally different words here"),
                   seg(2.0, 3.0, "Peace be with you.")]
        starts = [l["start"] for l in align_script(self.SCRIPT, whisper)]
        self.assertEqual(starts, sorted(starts))

    def test_nothing_matched_still_returns_every_script_line(self):
        lines = align_script(self.SCRIPT, [seg(0.0, 9.0, "zzz yyy xxx")])
        self.assertEqual(len(lines), 3)
        self.assertEqual([l["start"] for l in lines], sorted(l["start"] for l in lines))

    def test_unheard_middle_line_does_not_replace_its_predecessor(self):
        lines = align_script("First. Middle. Last.", [seg(1, 2, "First"), seg(5, 6, "Last")])
        self.assertEqual([l["start"] for l in lines], [1, 3, 5])
        validate_export(lines, 6)

    def test_export_clips_padding_but_rejects_overruns_and_tied_starts(self):
        lines = [seg(0, 2.05, "Ending")]
        validate_export(lines, 1.997)
        self.assertEqual(lines[0]["end"], 1.997)
        for invalid in ([], [seg(1, 1, "Lost"), seg(1, 2, "Next")],
                        [seg(0, 1.2, "First"), seg(1, 2, "Overlap")], [seg(0, 2.5, "Too late")]):
            with self.assertRaises(ValueError):
                validate_export(invalid, 2)


class ChunksFromSilencesTests(unittest.TestCase):
    def test_speech_is_what_lies_between_silences(self):
        chunks = chunks_from_silences([(5.0, 15.0), (20.0, 22.0)], duration=30.0)
        self.assertEqual(chunks, [(0.0, 5.0), (15.0, 20.0), (22.0, 30.0)])

    def test_silence_at_the_start_and_end_adds_no_chunk(self):
        chunks = chunks_from_silences([(0.0, 2.0), (8.0, 10.0)], duration=10.0)
        self.assertEqual(chunks, [(2.0, 8.0)])


class ParagraphChunksTests(unittest.TestCase):
    def test_the_longest_silences_are_the_paragraph_boundaries(self):
        silences = [(3.0, 4.2), (10.0, 20.0), (30.0, 31.0), (40.0, 50.0)]
        self.assertEqual(paragraph_chunks(silences, duration=60.0, count=3),
                         [(0.0, 10.0), (20.0, 40.0), (50.0, 60.0)])

    def test_silence_at_the_very_start_or_end_is_never_a_boundary(self):
        silences = [(0.0, 9.0), (10.0, 12.5), (55.0, 60.0)]
        self.assertEqual(paragraph_chunks(silences, duration=60.0, count=2),
                         [(0.0, 10.0), (12.5, 60.0)])


class AlignEpisodeTests(unittest.TestCase):
    SCRIPT = "Peace be with you. Go in peace.\n\n<break time=\"8s\" />\n\nPeace be with you."

    def test_each_paragraph_starts_where_its_speech_chunk_starts(self):
        chunks = [(1.0, 6.0), (20.0, 23.0)]
        words = [seg(1.0, 1.5, "Peace"), seg(1.5, 2.0, "be"), seg(2.0, 2.5, "with"),
                 seg(2.5, 3.0, "you"), seg(3.5, 4.0, "Go"), seg(4.0, 4.5, "in"),
                 seg(4.5, 5.0, "peace"), seg(20.0, 20.5, "Peace"), seg(20.5, 21.0, "be"),
                 seg(21.0, 21.5, "with"), seg(21.5, 22.0, "you")]
        lines = align_episode(self.SCRIPT, chunks, words)
        self.assertEqual([l["text"] for l in lines],
                         ["Peace be with you.", "Go in peace.", "Peace be with you."])
        self.assertEqual([l["start"] for l in lines], [1.0, 3.5, 20.0])
        self.assertEqual(lines[-1]["end"], 23.0)

    def test_repeated_text_in_another_paragraph_cannot_pull_a_line_across(self):
        chunks = [(1.0, 6.0), (20.0, 23.0)]
        words = [seg(20.0, 20.5, "Peace"), seg(20.5, 21.0, "be"), seg(21.0, 21.5, "with"),
                 seg(21.5, 22.0, "you")]  # whisper heard nothing in the first chunk
        lines = align_episode(self.SCRIPT, chunks, words)
        self.assertEqual(lines[0]["start"], 1.0)
        self.assertTrue(1.0 <= lines[1]["start"] < 6.0)
        self.assertEqual(lines[2]["start"], 20.0)

    def test_chunk_count_mismatch_falls_back_to_matching_the_whole_episode(self):
        words = [seg(0.0, 1.0, "Peace be with you."), seg(2.0, 3.0, "Go in peace."),
                 seg(30.0, 31.0, "Peace be with you.")]
        lines = align_episode(self.SCRIPT, [(0.0, 31.0)], words)
        self.assertEqual([l["start"] for l in lines], [0.0, 2.0, 30.0])


if __name__ == "__main__":
    unittest.main()
