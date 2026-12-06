// Serves the web build the way Cloudflare Pages does: the static files, and every /api route through the
// same edge worker that is deployed.   node dev/mavis_serve_web.mjs [port]
import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import worker from "../tools/cloudflare_worker.js";

const ROOT = path.resolve("build/web");
const PORT = Number(process.argv[2] || 8756);

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript",
  ".mjs": "text/javascript",
  ".json": "application/json",
  ".css": "text/css",
  ".png": "image/png",
  ".jpg": "image/jpeg",
  ".jpeg": "image/jpeg",
  ".webp": "image/webp",
  ".wasm": "application/wasm",
  ".svg": "image/svg+xml",
  ".ttf": "font/ttf",
  ".otf": "font/otf",
  ".woff": "font/woff",
  ".woff2": "font/woff2",
  ".ico": "image/x-icon",
};

const env = {
  ASSETS: {
    fetch: async (request) => {
      const url = new URL(request.url);
      let file = path.join(ROOT, decodeURIComponent(url.pathname));
      if (!file.startsWith(ROOT)) return new Response("no", { status: 403 });
      if (!fs.existsSync(file) || fs.statSync(file).isDirectory()) file = path.join(ROOT, "index.html");
      const body = fs.readFileSync(file);
      return new Response(body, {
        headers: { "content-type": MIME[path.extname(file)] || "application/octet-stream" },
      });
    },
  },
};

http
  .createServer(async (req, res) => {
    try {
      const url = new URL(req.url, `http://localhost:${PORT}`);
      const out = await worker.fetch(new Request(url, { method: req.method, headers: req.headers }), env, {
        waitUntil() {},
      });
      const buf = Buffer.from(await out.arrayBuffer());
      const headers = {};
      out.headers.forEach((v, k) => { headers[k] = v; });
      res.writeHead(out.status, headers);
      res.end(buf);
    } catch (e) {
      res.writeHead(500, { "content-type": "text/plain" });
      res.end(String(e && e.stack ? e.stack : e));
    }
  })
  .listen(PORT, () => console.log(`serving ${ROOT} on http://localhost:${PORT}`));