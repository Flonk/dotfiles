import { createServer } from "node:http";
import { readFile, writeFile, rename, stat, mkdir, readdir, unlink } from "node:fs/promises";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const dir = dirname(fileURLToPath(import.meta.url));
const state = join(dir, "sounds.json");
const defaults = join(dir, "defaults.json");
const exportDir = join(dir, "export");
const port = Number(process.env.PORT || 4730);

const rev = async () => {
  try {
    return String((await stat(state)).mtimeMs);
  } catch {
    return "none";
  }
};

const send = (res, code, type, body, extra = {}) => {
  res.writeHead(code, { "content-type": type, "cache-control": "no-store", ...extra });
  res.end(body);
};

createServer(async (req, res) => {
  try {
    if (req.url === "/" && req.method === "GET") {
      return send(res, 200, "text/html; charset=utf-8", await readFile(join(dir, "public/index.html")));
    }
    if (req.url === "/api/state" && req.method === "GET") {
      const r = await rev();
      try {
        return send(res, 200, "application/json", await readFile(state), { "x-rev": r });
      } catch {
        return send(res, 404, "application/json", "null", { "x-rev": r });
      }
    }
    if (req.url === "/api/state" && req.method === "PUT") {
      if (req.headers["x-rev"] !== (await rev())) return send(res, 409, "text/plain", "stale");
      let body = "";
      for await (const c of req) body += c;
      const d = JSON.parse(body);
      const tmp = state + ".tmp";
      await writeFile(tmp, JSON.stringify(d, null, 1) + "\n");
      await rename(tmp, state);
      return send(res, 204, "text/plain", "", { "x-rev": await rev() });
    }
    if (req.url === "/api/default" && req.method === "GET") {
      try {
        return send(res, 200, "application/json", await readFile(defaults));
      } catch {
        return send(res, 404, "application/json", "null");
      }
    }
    if (req.url === "/api/default" && req.method === "PUT") {
      let body = "";
      for await (const c of req) body += c;
      const d = JSON.parse(body);
      const tmp = defaults + ".tmp";
      await writeFile(tmp, JSON.stringify(d, null, 1) + "\n");
      await rename(tmp, defaults);
      return send(res, 204, "text/plain", "");
    }
    const ex = req.method === "PUT" && req.url.match(/^\/api\/export\/([a-z0-9-]+\.(?:wav|json))$/);
    if (ex) {
      await mkdir(exportDir, { recursive: true });
      const chunks = [];
      for await (const c of req) chunks.push(c);
      const body = Buffer.concat(chunks);
      if (ex[1] === "index.json") {
        const keep = new Set(JSON.parse(body.toString()));
        for (const f of await readdir(exportDir)) if (f.endsWith(".wav") && !keep.has(f)) await unlink(join(exportDir, f));
      }
      const tmp = join(exportDir, "." + ex[1] + ".tmp");
      await writeFile(tmp, body);
      await rename(tmp, join(exportDir, ex[1]));
      return send(res, 204, "text/plain", "");
    }
    send(res, 404, "text/plain", "not found");
  } catch (e) {
    send(res, 400, "text/plain", String(e));
  }
}).listen(port, "127.0.0.1", () => console.log(`t3 sound lab on http://127.0.0.1:${port}`));
