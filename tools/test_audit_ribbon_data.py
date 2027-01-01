import base64
import hashlib
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from audit_ribbon_data import check_lines, check_sequence, reviewed_onset, valid_starts, waveform


class AuditTests(unittest.TestCase):
    def test_review_is_bound_to_recording_verse_and_both_timings(self):
        entry = dict(id="GEN.1.1", deployed=2000, whisper=2600)
        row = dict(verse="GEN.1.1", deployedMs="2000", whisperMs="2600", speechOnsetMs="2005",
                   recordingSHA256=hashlib.sha256(b"original").hexdigest())
        with tempfile.TemporaryDirectory() as folder:
            recording = Path(folder) / "chapter.mp3"
            self.assertIsNone(reviewed_onset(entry, row, recording))
            recording.write_bytes(b"original")
            self.assertEqual(reviewed_onset(entry, row, recording), 2005)
            for change in (dict(id="GEN.1.2"), dict(deployed=2010), dict(whisper=2610)):
                self.assertIsNone(reviewed_onset({**entry, **change}, row, recording))
            recording.write_bytes(b"new edition")
            self.assertIsNone(reviewed_onset(entry, row, recording))

    def test_sequence(self):
        for numbers in ([], [2], [1, 3], [1, 2, 2], [2, 1], [1, 2, 3]):
            with self.subTest(numbers=numbers):
                errors = []
                check_sequence("chapter", numbers, errors)
                self.assertEqual(not errors, numbers == [1, 2, 3])

    def test_timestamp_boundaries(self):
        for marks in ([0], [-1, 200], [100, 100], [500, 200], [0, 1000], [False, 1], [0, 12.5]):
            self.assertFalse(valid_starts(marks, 2, 1))
        self.assertTrue(valid_starts([0, 999], 2, 1))
        self.assertTrue(valid_starts([20, 1000], 2, None))

    def test_caption_classification(self):
        errors, findings = [], []
        lines = [dict(start=1, end=1, text="Lost"), dict(start=1, end=2.05, text="Tail")]
        check_lines("test", lines, 2, errors, findings)
        self.assertEqual(errors, ["test#1: zero"])
        self.assertEqual([f["kind"] for f in findings], ["zero", "tail"])

    def test_invalid_captions(self):
        for line in [dict(start=0, end=2.2, text="Late"), dict(start=0, end=1, text=" "),
                     dict(start=0.9, end=1.5, text="Overlap")]:
            errors = []
            check_lines("test", [dict(start=0, end=1, text="First"), line], 2, errors, [])
            self.assertTrue(errors)
        errors = []
        check_lines("test", [dict(start=0, end=2.2, text="Late")], 2, errors, [])
        self.assertEqual(errors, ["test#1: overrun"])

    def test_waveform_payload(self):
        sample = base64.b64encode(bytes([1] * 80))
        self.assertTrue(waveform(sample, 80))
        self.assertFalse(waveform(sample, 81))
        self.assertFalse(waveform(base64.b64encode(bytes(80)), 80))
        self.assertFalse(waveform("!invalid", 80))
