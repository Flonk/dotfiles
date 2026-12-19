import { createServer } from 'node:http';
import { readFile, writeFile, stat } from 'node:fs/promises';
import { watch } from 'node:fs';
import { join, extname, normalize, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const WEB = dirname(fileURLToPath(import.meta.url));
const ROOT = normalize(join(WEB, '..', '..'));
const TOKENS = join(WEB, 'tokens.json');
const PORT = Number(process.argv[2] || 8642);

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.woff2': 'font/woff2',
  '.ttf': 'font/ttf',
};

const clients = new Set();
function emit(type) {
  for (const res of clients) res.write(`data: ${JSON.stringify({ type })}\n\n`);
}

const timers = {};
function debounced(key, fn, ms = 80) {
  clearTimeout(timers[key]);
  timers[key] = setTimeout(fn, ms);
}

watch(WEB, (_, name) => {
  if (!name) return;
  if (name === 'tokens.json') debounced('tokens', () => emit('tokens'));
  else if (/\.(html|js|css)$/.test(name)) debounced('page', () => emit('page'));
});

createServer(async (req, res) => {
  const url = new URL(req.url, 'http://x');
  if (url.pathname === '/events') {
    res.writeHead(200, { 'content-type': 'text/event-stream', 'cache-control': 'no-store', connection: 'keep-alive' });
    res.write(': hi\n\n');
    clients.add(res);
    req.on('close', () => clients.delete(res));
    return;
  }
  if (req.method === 'PUT' && url.pathname === '/dev/web/tokens.json') {
    let body = '';
    for await (const chunk of req) body += chunk;
    try {
      const parsed = JSON.parse(body);
      await writeFile(TOKENS, JSON.stringify(parsed, null, 2) + '\n');
      res.writeHead(204).end();
    } catch (e) {
      res.writeHead(400).end(String(e));
    }
    return;
  }
  if (url.pathname === '/dev/web/ds.html') { res.writeHead(302, { location: '/dev/web/overview.html' + url.search }).end(); return; }
  const path = normalize(join(ROOT, decodeURIComponent(url.pathname)));
  if (!path.startsWith(ROOT)) { res.writeHead(403).end(); return; }
  try {
    const file = (await stat(path)).isDirectory() ? join(path, 'index.html') : path;
    const data = await readFile(file);
    res.writeHead(200, { 'content-type': MIME[extname(file)] || 'application/octet-stream', 'cache-control': 'no-store' });
    res.end(data);
  } catch {
    res.writeHead(404).end('not found');
  }
}).listen(PORT, '127.0.0.1', () => {
  console.log(`http://127.0.0.1:${PORT}/dev/web/`);
});
