// The premium theme market's catalogue: the files in the bucket, as the app reads them.
// Made by mavis (2026-12-05).
//
// The bucket is the market. Every picture and every clip in it is a wallpaper: drop a file in and
// it is for sale. Nothing has to be numbered, nothing has to bring a poster, nothing has to bring
// songs, and nothing has to be re-encoded.
//
// One setting shapes it, and it lives in the worker's own settings rather than in this code:
//   HIDDEN_PREFIXES  folders that are not part of the market (default: none)
// A file can also say so itself, in its own metadata: price, productId, tags. Nothing is priced
// that does not say so.
//
// /raw is the whole bucket exactly as it is, for the tooling that counts and replaces files.

const PUBLIC_BASE = "https://pub-6263d41408f145baa5b058378744d787.r2.dev/";

const KIND_BY_EXT = {
  mp4: "video",
  mov: "video",
  m4v: "video",
  webm: "video",
  jpg: "image",
  jpeg: "image",
  png: "image",
  webp: "image",
  gif: "image",
  avif: "image",
  m4a: "audio",
  mp3: "audio",
  aac: "audio",
  wav: "audio",
  ogg: "audio",
};

export function kindOf(key) {
  const ext = key.slice(key.lastIndexOf(".") + 1).toLowerCase();
  return KIND_BY_EXT[ext] || "file";
}

export function tagsOf(meta) {
  if (!meta) return [];
  const raw = meta.tags != null ? meta.tags : meta.tag;
  if (!raw) return [];
  if (Array.isArray(raw)) return raw;
  const text = String(raw).trim();
  if (!text) return [];
  if (text[0] === "[") {
    try {
      const parsed = JSON.parse(text);
      if (Array.isArray(parsed)) return parsed;
    } catch (e) {
      // fall through to the comma form
    }
  }
  return text.split(",").map((t) => t.trim()).filter(Boolean);
}

function prefixList(value, fallback) {
  const text = value == null || String(value).trim() === "" ? fallback : String(value);
  return text
    .split(",")
    .map((p) => p.trim())
    .filter(Boolean)
    .map((p) => (p.endsWith("/") ? p : p + "/"));
}

export function buildListing(listing, config = {}) {
  const hiddenPrefixes = prefixList(config.hiddenPrefixes, "");
  const out = [];
  for (const item of listing) {
    if (!item || typeof item.name !== "string") continue;
    if (item.kind === "file") continue;
    if (hiddenPrefixes.some((p) => item.name.startsWith(p))) continue;
    // A folder is filing, not a category: the market never shows one.
    const tags = Array.from(new Set(Array.isArray(item.tags) ? item.tags : []));
    const entry = { name: item.name, kind: item.kind, url: item.url, size: item.size, tags };
    if (item.productId) entry.productId = String(item.productId);
    if (item.price) entry.price = String(item.price);
    out.push(entry);
  }
  // A market with nothing in it is a broken market: the app would open on a black screen.
  // If the filters took everything out while the bucket still holds files, the bucket wins.
  if (out.length === 0 && listing.length > 0) return listing;
  return out;
}

async function listAll(bucket) {
  const objects = [];
  let cursor = undefined;
  do {
    const page = await bucket.list(
      cursor
        ? { cursor, limit: 1000, include: ["customMetadata", "httpMetadata"] }
        : { limit: 1000, include: ["customMetadata", "httpMetadata"] }
    );
    for (const obj of page.objects) objects.push(obj);
    cursor = page.truncated ? page.cursor : undefined;
  } while (cursor);
  return objects;
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const objects = await listAll(env.BUCKET);
    const listing = objects.map((obj) => {
      const meta = obj.customMetadata || {};
      const entry = {
        name: obj.key,
        kind: kindOf(obj.key),
        url: PUBLIC_BASE + encodeURIComponent(obj.key),
        size: obj.size,
        tags: tagsOf(meta),
      };
      if (meta.productId) entry.productId = String(meta.productId);
      if (meta.price) entry.price = String(meta.price);
      return entry;
    });
    const body = url.pathname === "/raw" ? listing : buildListing(listing, {
      freePrefixes: env.FREE_PREFIXES,
      hiddenPrefixes: env.HIDDEN_PREFIXES,
    });
    return new Response(JSON.stringify(body), {
      headers: {
        "content-type": "application/json; charset=utf-8",
        // Not cached: the market changes when a file is dropped in, and a copy that sits in a
        // cache is a market that shows the customer a wallpaper that is no longer there.
        "cache-control": "no-store",
        "access-control-allow-origin": "*",
      },
    });
  },
};
