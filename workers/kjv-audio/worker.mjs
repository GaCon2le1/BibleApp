import verseStarts from "./verse-starts.json" with {type: "json"};

// Ordered like the 66 folders in the KJV recording. IDs match BibleFeedKit.
/** @type {[string, string, number][]} */
const entries = [
  ["GEN", "Genesis", 50],
  ["EXO", "Exodus", 40],
  ["LEV", "Leviticus", 27],
  ["NUM", "Numbers", 36],
  ["DEU", "Deuteronomy", 34],
  ["JOS", "Joshua", 24],
  ["JDG", "Judges", 21],
  ["RUT", "Ruth", 4],
  ["1SA", "1 Samuel", 31],
  ["2SA", "2 Samuel", 24],
  ["1KI", "1 Kings", 22],
  ["2KI", "2 Kings", 25],
  ["1CH", "1 Chronicles", 29],
  ["2CH", "2 Chronicles", 36],
  ["EZR", "Ezra", 10],
  ["NEH", "Nehemiah", 13],
  ["EST", "Esther", 10],
  ["JOB", "Job", 42],
  ["PSA", "Psalms", 150],
  ["PRO", "Proverbs", 31],
  ["ECC", "Ecclesiastes", 12],
  ["SNG", "Song of Solomon", 8],
  ["ISA", "Isaiah", 66],
  ["JER", "Jeremiah", 52],
  ["LAM", "Lamentations", 5],
  ["EZK", "Ezekiel", 48],
  ["DAN", "Daniel", 12],
  ["HOS", "Hosea", 14],
  ["JOL", "Joel", 3],
  ["AMO", "Amos", 9],
  ["OBA", "Obadiah", 1],
  ["JON", "Jonah", 4],
  ["MIC", "Micah", 7],
  ["NAM", "Nahum", 3],
  ["HAB", "Habakkuk", 3],
  ["ZEP", "Zephaniah", 3],
  ["HAG", "Haggai", 2],
  ["ZEC", "Zechariah", 14],
  ["MAL", "Malachi", 4],
  ["MAT", "Matthew", 28],
  ["MRK", "Mark", 16],
  ["LUK", "Luke", 24],
  ["JHN", "John", 21],
  ["ACT", "Acts", 28],
  ["ROM", "Romans", 16],
  ["1CO", "1 Corinthians", 16],
  ["2CO", "2 Corinthians", 13],
  ["GAL", "Galatians", 6],
  ["EPH", "Ephesians", 6],
  ["PHP", "Philippians", 4],
  ["COL", "Colossians", 4],
  ["1TH", "1 Thessalonians", 5],
  ["2TH", "2 Thessalonians", 3],
  ["1TI", "1 Timothy", 6],
  ["2TI", "2 Timothy", 4],
  ["TIT", "Titus", 3],
  ["PHM", "Philemon", 1],
  ["HEB", "Hebrews", 13],
  ["JAS", "James", 5],
  ["1PE", "1 Peter", 5],
  ["2PE", "2 Peter", 3],
  ["1JN", "1 John", 5],
  ["2JN", "2 John", 1],
  ["3JN", "3 John", 1],
  ["JUD", "Jude", 1],
  ["REV", "Revelation", 22],
];
const books = entries.map(([id, name, chapters], index) => ({ id, name, chapters, number: index + 1 }));

const base = "/v1/kjv";
const catalog = books.map(({id, name, chapters}) => ({
  id, name, chapters, href: base + "/" + id,
}));

function chapterPath(book, chapter, extension) {
  return base + "/" + book.id + "/" + chapter + "." + extension;
}

// No user-controlled path component is passed through to R2.
function storageKey(book, chapter) {
  const slug = book.name.replaceAll(" ", "");
  const prefix = String(book.number).padStart(2, "0") + "-" + slug;
  return "kjv/" + prefix + "/" + slug + "-" + String(chapter).padStart(3, "0") + ".mp3";
}

function byteRange(value, size) {
  const parts = /^bytes=(\d*)-(\d*)$/i.exec(value.trim());
  if (!parts || (!parts[1] && !parts[2])) return null;
  const start = parts[1] ? Number(parts[1]) : Math.max(0, size - Number(parts[2]));
  const end = parts[1] && parts[2] ? Math.min(size - 1, Number(parts[2])) : size - 1;
  if (start > end || start >= size) return null;
  return {offset: start, length: end - start + 1};
}

async function handle(request, env) {
  const head = request.method === "HEAD";
  const json = (data, status = 200, extra = {}) => new Response(
    head ? null : JSON.stringify(data), {
      status,
      headers: {
        "Content-Type": "application/json; charset=utf-8",
        "Cache-Control": status === 200 ? "public, max-age=3600" : "no-store",
        ...extra,
      },
    });
  const missing = () => json({error: "not_found"}, 404);
  if (!head && request.method !== "GET") {
    return json({error: "method_not_allowed"}, 405, {Allow: "GET, HEAD"});
  }
  const path = new URL(request.url).pathname;
  if (path === "/" || path === base || path === base + "/books") {
    return json({translation: "KJV", chapters: books.reduce((n, b) => n + b.chapters, 0), books: catalog});
  }
  const match = /^\/v1\/kjv\/([A-Za-z0-9]{3})(?:\/(\d{1,3})\.(mp3|verses\.json))?$/.exec(path);
  if (!match) return missing();
  const book = books.find(b => b.id === match[1].toUpperCase());
  if (!book) return missing();
  if (!match[2]) {
    return json({
      translation: "KJV", id: book.id, name: book.name,
      chapters: Array.from({length: book.chapters}, (_, i) => ({
        chapter: i + 1, audio: chapterPath(book, i + 1, "mp3"),
        timings: chapterPath(book, i + 1, "verses.json"),
      })),
    });
  }
  const chapter = Number(match[2]);
  if (chapter < 1 || chapter > book.chapters) return missing();
  if (match[3] === "verses.json") {
    const startsMs = verseStarts[book.id + "." + chapter];
    if (!startsMs) return missing();
    return json({translation: "KJV", book: book.id, chapter, startsMs});
  }
  if (!env.AUDIO) return json({error: "storage_unavailable"}, 503);
  const key = storageKey(book, chapter);
  const rangeHeader = head ? null : request.headers.get("Range");
  const needsMeta = head || rangeHeader !== null || request.headers.has("If-None-Match");
  const meta = await (needsMeta ? env.AUDIO.head(key) : env.AUDIO.get(key));
  if (!meta) return missing();
  const headers = new Headers({
    "Content-Type": "audio/mpeg",
    "Cache-Control": "public, max-age=86400, no-transform",
    "Accept-Ranges": "bytes",
    "X-Content-Type-Options": "nosniff",
    "ETag": meta.httpEtag,
    "Content-Length": String(meta.size),
  });
  const tag = request.headers.get("If-None-Match");
  if (tag === meta.httpEtag || tag === "*") {
    headers.delete("Content-Length");
    return new Response(null, {status: 304, headers});
  }
  if (head) return new Response(null, {headers});
  let range;
  const validator = request.headers.get("If-Range");
  if (rangeHeader !== null && (!validator || validator === meta.httpEtag)) {
    range = byteRange(rangeHeader, meta.size);
    if (!range) {
      return new Response(null, {status: 416, headers: {
        "Content-Range": "bytes */" + meta.size, "Accept-Ranges": "bytes",
      }});
    }
    const end = range.offset + range.length - 1;
    headers.set("Content-Range", "bytes " + range.offset + "-" + end + "/" + meta.size);
    headers.set("Content-Length", String(range.length));
  }
  const file = needsMeta ? await env.AUDIO.get(key, {
    onlyIf: {etagMatches: meta.etag}, ...(range ? {range} : {}),
  }) : meta;
  if (!file) return missing();
  if (!file.body) return json({error: "retry_read"}, 503);
  return new Response(file.body, {status: range ? 206 : 200, headers});
}

export default {
  async fetch(request, env) {
    try {
      return await handle(request, env);
    } catch {
      return new Response(null, {status: 503, headers: {"Retry-After": "5"}});
    }
  },
};
