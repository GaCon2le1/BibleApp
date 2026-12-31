import pathlib, sys, unittest

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from build_episode_catalog import build_catalog

META = [
    {"id": "hope-en", "title": "Hope", "subtitle": "Romans 15:13"},
    {"id": "peace-en", "title": "Peace", "subtitle": "John 14:27"},
]


class BuildCatalogTests(unittest.TestCase):
    def test_lists_episodes_in_meta_order_with_files(self):
        catalog = build_catalog(META, {"peace-en": 400.0, "hope-en": 450.1234}, set())
        self.assertEqual([e["id"] for e in catalog["episodes"]], ["hope-en", "peace-en"])
        self.assertEqual(catalog["episodes"][0], {
            "id": "hope-en", "title": "Hope", "subtitle": "Romans 15:13",
            "file": "hope-en.m4a", "durationSeconds": 450.123})

    def test_skips_episodes_without_audio(self):
        catalog = build_catalog(META, {"peace-en": 400.0}, set())
        self.assertEqual([e["id"] for e in catalog["episodes"]], ["peace-en"])

    def test_adds_transcript_only_where_one_exists(self):
        catalog = build_catalog(META, {"hope-en": 1.0, "peace-en": 1.0}, {"hope-en"})
        self.assertEqual(catalog["episodes"][0]["transcript"], "hope-en.transcript.json")
        self.assertNotIn("transcript", catalog["episodes"][1])


if __name__ == "__main__":
    unittest.main()
