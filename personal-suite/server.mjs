// One port for every personal app: http://127.0.0.1:8780/
//   /planner/  /resume/  /invoices/  /splitter/   each app's own server code, mounted under its folder name.
// Pages ask for "/api/..." without a prefix; the page they come from (the Referer) says which app answers.
// One origin also means one localStorage and one cookie jar: theme, language and layout are shared by every app.
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
const SHARED = join(dirname(fileURLToPath(import.meta.url)), "..", "..", "..", "..", "shared");

const PORT = Number(process.env.PORT) || 8780;
process.env.SUITE_PORT = String(PORT);           // each app's guard accepts this port

const APPS = [
  { prefix: "planner", file: "../../../../personal/planner/server.mjs" },
  { prefix: "resume", file: "../../../../work/cv/server.mjs" },
  { prefix: "invoices", file: "../../../../work/invoices/server.mjs" },
  { prefix: "splitter", file: "../../../../personal/reiskas/server.mjs" },
];
for (const a of APPS) a.handler = (await import(a.file)).handler;
const byPrefix = new Map(APPS.map((a) => [a.prefix, a]));

// which app a request belongs to: its own path, else the page it came from
function appOf(req, path) {
  const first = path.split("/")[1];
  if (byPrefix.has(first)) return { app: byPrefix.get(first), strip: true };
  try { const ref = new URL(req.headers.referer || ""); const r = ref.pathname.split("/")[1]; if (byPrefix.has(r)) return { app: byPrefix.get(r), strip: false }; } catch { /* no referer */ }
  return null;
}

// the apps send "Referrer-Policy: no-referrer"; on this one origin the page must still name itself to its own /api calls, so same-origin
// (the Referer never leaves 127.0.0.1)
function sameOriginReferrer(res) {
  const set = res.setHeader.bind(res), write = res.writeHead.bind(res);
  const fix = (k, v) => (String(k).toLowerCase() === "referrer-policy" ? "same-origin" : v);
  res.setHeader = (k, v) => set(k, fix(k, v));
  res.writeHead = (code, ...rest) => { const h = rest.find((x) => x && typeof x === "object"); if (h) for (const k of Object.keys(h)) h[k] = fix(k, h[k]); return write(code, ...rest); };
}

createServer(async (req, res) => {
  sameOriginReferrer(res);
  const url = new URL(req.url, `http://127.0.0.1:${PORT}`);
  const path = url.pathname;
  if (path === "/favicon.ico") { res.writeHead(204); return res.end(); }
  if (path === "/" || path === "/index.html") { res.writeHead(302, { Location: "/planner/" }); return res.end(); }
  const hit = appOf(req, path);
  if (hit?.strip) {
    const rest = path.slice(hit.app.prefix.length + 1);
    if (!rest) { res.writeHead(301, { Location: `/${hit.app.prefix}/${url.search}` }); return res.end(); }
    req.url = rest + url.search;
    return hit.app.handler(req, res);
  }
  if (hit && !path.startsWith("/shared/")) return hit.app.handler(req, res);  // /api/... from an app page
  if (path.startsWith("/shared/")) {                                          // the shared design, scripts, app list and icons
    const rel = decodeURIComponent(path.slice("/shared/".length));
    if (!/^(design|js|assets)\/[\w./-]+$/.test(rel) && rel !== "apps.json" || rel.includes("..")) { res.writeHead(403); return res.end(); }
    const type = { css: "text/css", mjs: "text/javascript", js: "text/javascript", json: "application/json", png: "image/png", svg: "image/svg+xml", woff2: "font/woff2", ico: "image/x-icon" }[rel.split(".").pop()] || "application/octet-stream";
    try { const body = await readFile(join(SHARED, rel)); res.writeHead(200, { "Content-Type": type + (/^text|json/.test(type) ? "; charset=utf-8" : ""), "Cache-Control": "no-cache" }); return res.end(body); }
    catch { res.writeHead(404); return res.end(); }
  }
  if (path.startsWith("/api/feed/") || path === "/api/calendar.ics") return byPrefix.get("planner").handler(req, res);   // calendar subscriptions have no page
  res.writeHead(404, { "Content-Type": "text/plain; charset=utf-8" }); res.end("Not found");
}).listen(PORT, "127.0.0.1", () => console.log(`Personal apps: http://127.0.0.1:${PORT}/  (${APPS.map((a) => "/" + a.prefix + "/").join(" ")})`));
