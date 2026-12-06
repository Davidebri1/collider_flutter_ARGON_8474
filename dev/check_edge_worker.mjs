import worker from "../tools/cloudflare_worker.js";

const env = {
  ASSETS: { fetch: async () => new Response("not found", { status: 404 }) },
};

const res = await worker.fetch(new Request("https://collider-8474.pages.dev/api/themes"), env, { waitUntil() {} });
const list = await res.json();
console.log("status", res.status, "type", res.headers.get("content-type"));
console.log("themes", list.length);
console.log("all have video:", list.every(t => typeof t.video === "string"));
console.log("all have poster:", list.every(t => typeof t.poster === "string" && t.poster));
console.log("all have 5 tracks:", list.every(t => (t.tracks || []).length === 5));
console.log("ids numeric:", list.every(t => /^\d{3}$/.test(t.id)));
console.log("on the media edge:", list.every(t => t.video.startsWith("https://collider-media.ebridavid.workers.dev/")));
console.log("tracks on the media edge:", list.every(t => t.tracks.every(s => s.url.startsWith("https://collider-media.ebridavid.workers.dev/"))));
console.log("product ids:", list.every(t => t.productId === "collider.theme." + t.id));
console.log("sample:", JSON.stringify(list[0], null, 1));
const names = list.map(t => t.name);
console.log("unique names:", new Set(names).size, "of", names.length);
const versions = new Set(list.map(t => (t.video.match(/\(v(\d+)\)/) || [])[1] || "1"));
console.log("versions in use:", [...versions].join(","));