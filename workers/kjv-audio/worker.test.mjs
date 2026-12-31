import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync, statSync } from "node:fs";
import worker from "./worker.mjs";

const sample = new TextEncoder().encode("0123456789");
const meta = {size: sample.length, etag: "test", httpEtag: '"test"'};
const makeRequest = (path, init = {}, env = {}) =>
  worker.fetch(new Request("https://example.test" + path, init), env);
const seen = new Set();
const AUDIO = {
  head(key) { seen.add(key); return meta; },
  get(key, options) {
    seen.add(key);
    if (options) assert.equal(options.onlyIf.etagMatches, meta.etag);
    const range = options?.range;
    return {...meta, body: range ? sample.slice(range.offset, range.offset + range.length) : sample};
  },
};
const audio = (headers = {}, method = "GET") =>
  makeRequest("/v1/kjv/PSA/23.mp3", {method, headers}, {AUDIO});

test("every KJV chapter maps to a distinct recording with the iOS book ID", async () => {
  const source = JSON.parse(readFileSync(new URL("../../BibleApp/BibleApp/Resources/json/bible_books.json",import.meta.url)));
  const canonical = source.books.filter(b => b.canon === "protestant");
  const catalog = await (await makeRequest("/v1/kjv/books")).json();
  assert.equal(catalog.books.length, 66);
  assert.equal(catalog.chapters, 1189);
  for (const [i,book] of catalog.books.entries()) {
    const expected = canonical[i];
    const detail = await (await makeRequest(book.href)).json();
    assert.equal(detail.id, expected.id);
    assert.equal(detail.chapters.length, expected.chapters);
    const name = expected.name.replaceAll(" ", "");
    for (const chapter of detail.chapters) {
      const response = await makeRequest(chapter.audio, {method:"HEAD"}, {AUDIO});
      assert.equal(response.status, 200);
      const key = "kjv/" + String(i+1).padStart(2,"0") + "-" + name + "/" + name + "-" +
        String(chapter.chapter).padStart(3,"0") + ".mp3";
      assert.ok(seen.has(key), key);
      if (process.env.KJV_ROOT) assert.ok(statSync(process.env.KJV_ROOT + "/" + key).size > 0);
    }
  }
  assert.equal(seen.size, 1189);
});

test("each chapter has one increasing timestamp per KJV verse, independent of R2", async () => {
  const source = JSON.parse(readFileSync(new URL("../../data/source/KJV.json", import.meta.url)));
  const catalog = await (await makeRequest("/v1/kjv/books")).json();
  let count = 0;
  for (const [index, book] of catalog.books.entries()) {
    const {chapters} = await (await makeRequest(book.href)).json();
    for (const {chapter, timings, audio} of chapters) {
      assert.equal(timings, audio.replace(/\.mp3$/, ".verses.json"));
      const response = await makeRequest(timings);
      assert.equal(response.status, 200, timings);
      const data = await response.json();
      assert.equal(data.translation, "KJV");
      assert.equal(data.book, book.id);
      assert.equal(data.chapter, chapter);
      const starts = data.startsMs;
      assert.equal(starts.length, source.books[index].chapters[chapter - 1].verses.length, timings);
      assert.ok(starts.every((t, i) => Number.isInteger(t) && t > (starts[i - 1] ?? 0)), timings);
      count += starts.length;
    }
  }
  assert.equal(count, 31102);
  const path = "/v1/kjv/PSA/23.verses.json";
  const {startsMs} = await (await makeRequest(path)).json();
  for (const [i, expected] of [2700, 5860, 11800, 17670, 27280, 35840].entries()) {
    assert.ok(Math.abs(startsMs[i] - expected) < 150);
  }
  assert.equal((await makeRequest(path, {method:"HEAD"})).body, null);
  assert.equal((await makeRequest("/v1/kjv/PSA/151.verses.json")).status, 404);
});

test("serve whole audio, byte ranges, HEAD and ETags", async () => {
  const full = await audio();
  assert.equal(full.headers.get("Content-Type"),"audio/mpeg");
  assert.equal(await full.text(), "0123456789");
  const head = await audio({}, "HEAD");
  assert.equal(head.headers.get("Content-Length"),"10");
  assert.equal(head.body, null);
  assert.equal((await audio({"If-None-Match":meta.httpEtag})).status, 304);
  assert.equal((await audio({Range:"bytes=2-4","If-Range":'"old"'})).status,200);
  for (const [value, body, bounds] of [["0-1","01","0-1"], ["2-4","234","2-4"],["8-","89","8-9"],["-2","89","8-9"],["8-99","89","8-9"]]) {
    const partial = await audio({Range:"bytes=" + value});
    assert.equal(partial.status,206);
    assert.equal(partial.headers.get("Content-Range"), "bytes " + bounds + "/10");
    assert.equal(await partial.text(),body);
  }
  for (const range of ["10-","-0","2-1","2-3,5-6","-"]) {
    const invalid = await audio({Range:"bytes="+range});
    assert.equal(invalid.status,416);
    assert.equal(invalid.headers.get("Content-Range"),"bytes */10");
  }
});

test("reject writes and paths outside the 66 books and return errors for missing storage",async()=>{
  for (const method of ["POST","PUT","DELETE","PATCH"]) assert.equal((await audio({},method)).status,405);
  for (const path of ["KJV/no","PSA/151.mp3","GEN/0.mp3","GEN/001.json","JHN/22.mp3","BAD/1.mp3","GEN/1.mp3/extra"]) {
    assert.equal((await makeRequest("/v1/kjv/"+path)).status,404);
  }
  assert.equal((await makeRequest("/v1/kjv/GEN/1.mp3")).status,503);
  assert.equal((await makeRequest("/v1/kjv/GEN/1.mp3",{}, {AUDIO:{get:()=>null}})).status,404);
});
