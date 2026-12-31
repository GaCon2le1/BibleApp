"""Verify the deployed KJV catalog and optionally seek into actual recordings."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from http.client import HTTPSConnection, HTTPException
from pathlib import Path
from urllib.parse import urlsplit
import hashlib
import json
import threading
import time
import urllib.request as http

parser = ArgumentParser(description=__doc__)
parser.add_argument("origin")
parser.add_argument("--audio", action="store_true", help="Verify sample chapter responses")
parser.add_argument("--all-timings", action="store_true", help="Compare every timestamp to the deployment data")
parser.add_argument("--compare", type=Path, help="Local folder containing kjv/")
parser.add_argument("--all-head", action="store_true",
                    help="Check every recording's metadata. With --compare, verify single-part R2 ETags.")
args = parser.parse_args()
if not __debug__:
    parser.error("Run without -O so validation is enabled")
base = args.origin.rstrip("/")
origin = urlsplit(base)
if origin.scheme != "https" or not origin.hostname or origin.path or origin.query or origin.fragment:
    parser.error("Supply only the HTTPS origin, without an API path")
source = Path(__file__).resolve().parents[2] / "BibleApp/BibleApp/Resources/json/bible_books.json"
books = [b for b in json.loads(source.read_text())["books"] if b["canon"] == "protestant"]

def fetch(path, **kwargs):
    request = http.Request(base + path, **kwargs)
    request.add_header("User-Agent", "RibbonBible/1.0 (KJV deployment verification)")
    return http.urlopen(request, timeout=25)

def read(path):
    with fetch(path) as response:
        assert response.status == 200
        return json.load(response)

def verify_book(pair):
    i, entry = pair
    book = books[i]
    assert (entry["id"], entry["name"], entry["chapters"]) == (book["id"], book["name"], book["chapters"])
    assert entry["href"] == "/v1/kjv/" + book["id"]
    data = read(entry["href"])
    assert data["translation"] == "KJV" and data["id"] == book["id"]
    assert len(data["chapters"]) == book["chapters"]
    for number, chapter in enumerate(data["chapters"], 1):
        path = entry["href"] + f"/{number}"
        assert chapter == {"chapter": number, "audio": path + ".mp3", "timings": path + ".verses.json"}, (path, chapter)
    return len(data["chapters"])

catalog = read("/v1/kjv/books")
assert catalog["translation"] == "KJV" and len(catalog["books"]) == len(books) == 66
with ThreadPoolExecutor(max_workers=4) as pool:
    total = sum(pool.map(verify_book, enumerate(catalog["books"])))
assert total == catalog["chapters"] == 1189
print(f"KJV: {len(books)} books, {total} chapter routes verified")

def original(i, chapter):
    name = books[i]["name"].replace(" ", "")
    return args.compare / "kjv" / f"{i+1:02}-{name}" / f"{name}-{chapter:03}.mp3"

connections = threading.local()

def verify_recording(pair):
    i, number = pair
    path = f"/v1/kjv/{books[i]['id']}/{number}.mp3"
    if not hasattr(connections, "client"):
        connections.client = HTTPSConnection(origin.hostname, origin.port, timeout=18)
    client = connections.client
    for attempt in range(3):
        try:
            client.request("HEAD", path, headers={"User-Agent": "RibbonBible/1.0 (KJV deployment verification)"})
            response = client.getresponse()
            response.read()
            if response.status >= 500:
                raise HTTPException(f"{path}: HTTP {response.status}")
            break
        except (OSError, HTTPException):
            client.close()
            if attempt == 2:
                raise
            time.sleep(1 + attempt)
    assert response.status == 200, (path, response.status)
    assert response.headers.get_content_type() == "audio/mpeg", path
    assert response.headers["Accept-Ranges"] == "bytes", path
    size = int(response.headers["Content-Length"])
    assert size > 0, path
    if args.compare:
        file = original(i, number)
        assert file.stat().st_size == size, path
        # These R2 objects were uploaded individually, not via multipart upload.
        digest = hashlib.md5(file.read_bytes(), usedforsecurity=False).hexdigest()
        assert response.headers["ETag"] == f'"{digest}"', path
    return size

if args.all_head:
    recordings = [(i, n) for i, b in enumerate(books) for n in range(1, b["chapters"] + 1)]
    verified_bytes = 0
    with ThreadPoolExecutor(max_workers=6) as pool:
        for count, size in enumerate(pool.map(verify_recording, recordings), 1):
            verified_bytes += size
            if count % 200 == 0 or count == total:
                print(f"{count}/{total} recordings verified, {verified_bytes} bytes", flush=True)

if args.all_timings or args.audio or args.compare:
    starts = json.loads(Path(__file__).with_name("verse-starts.json").read_text())
    samples = [("GEN",1),("PSA",23),("JHN",3),("REV",22)]

    def verify_timing(pair):
        code, chapter = pair
        path = f"/v1/kjv/{code}/{chapter}.verses.json"
        for attempt in range(3):
            try:
                payload = read(path)
                break
            except (OSError, HTTPException):
                if attempt == 2:
                    raise
                time.sleep(1 + attempt)
        assert payload == {"translation": "KJV", "book": code, "chapter": chapter,
                           "startsMs": starts[f"{code}.{chapter}"]}, path
        return len(payload["startsMs"])

    pairs = ([(b["id"], n) for b in books for n in range(1, b["chapters"] + 1)]
             if args.all_timings else samples)
    with ThreadPoolExecutor(max_workers=5) as pool:
        verses = sum(pool.map(verify_timing, pairs))
    print(f"Verified {verses} verse starts across {len(pairs)} chapters")

if args.audio or args.compare:
    for code, chapter in samples:
        path = f"/v1/kjv/{code}/{chapter}.mp3"
        with fetch(path, method="HEAD") as response:
            assert response.status == 200
            assert response.headers.get_content_type() == "audio/mpeg"
            assert response.headers["Accept-Ranges"] == "bytes"
            size = int(response.headers["Content-Length"])
        for start in (0, size//2, size-512):
            interval = f"{start}-{start+511}"
            with fetch(path, headers={"Range":"bytes="+interval}) as response:
                assert response.status == 206
                assert response.headers["Content-Range"] == f"bytes {interval}/{size}"
                chunk=response.read()
                assert len(chunk)==512
                if args.compare:
                    i = next(i for i,b in enumerate(books) if b["id"]==code)
                    p = original(i, chapter)
                    assert p.stat().st_size == size
                    with p.open("rb") as f:
                        f.seek(start)
                        assert chunk == f.read(512)
        print(path, size, "HEAD + 3 byte ranges verified")
