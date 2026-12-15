#!/usr/bin/env python3
"""Split data/source/<TR>.json into one compact file per book for the reader.

Output: BibleApp/BibleApp/Resources/bible/bible_<TR>_<BOOKID>.json, a JSON array
of chapters, each an array of verse strings (verse n is index n-1). Books
outside bible_books.json (CPDV's Prayer of Manasses, Esdras, ...) are skipped.
Run from the repo root: python3 tools/build_bible_text.py
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
CATALOG = ROOT / "BibleApp/BibleApp/Resources/json/bible_books.json"
OUT = ROOT / "BibleApp/BibleApp/Resources/bible"
TRANSLATIONS = ["KJV", "BSB", "CPDV"]


def normalize(name):
    name = re.sub(r"^III ", "3 ", name)
    name = re.sub(r"^II ", "2 ", name)
    name = re.sub(r"^I ", "1 ", name)
    return {"Revelation of John": "Revelation"}.get(name, name)


def main():
    ids = {b["name"]: b["id"] for b in json.loads(CATALOG.read_text())["books"]}
    OUT.mkdir(parents=True, exist_ok=True)
    for translation in TRANSLATIONS:
        source = json.loads((ROOT / f"data/source/{translation}.json").read_text())
        written = 0
        for book in source["books"]:
            book_id = ids.get(normalize(book["name"]))
            if book_id is None:
                continue
            chapters = [[" ".join(v["text"].split()) for v in c["verses"]] for c in book["chapters"]]
            path = OUT / f"bible_{translation}_{book_id}.json"
            path.write_text(json.dumps(chapters, ensure_ascii=False, separators=(",", ":")))
            written += 1
        print(translation, written, "books")


if __name__ == "__main__":
    main()
