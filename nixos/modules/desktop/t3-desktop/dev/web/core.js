export const RANGES = {
  shape: { band: [24, 80, 1], windowBorder: [0, 12, 1], markSize: [12, 80, 1], tabHeight: [14, 40, 1] },
  type: { labelWeight: [100, 900, 100], labelSize: [7, 24, 1], labelTracking: [0, 4, 1], bodySize: [8, 20, 1] },
  sysmon: { caution: [50, 100, 1], error: [50, 100, 1] },
  notify: { size: [8, 16, 1], line: [10, 18, 1] },
};

export const state = { tokens: null };

const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16) / 255);
const dec = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
const enc = v => v <= 0.0031308 ? 12.92 * v : 1.055 * Math.pow(v, 1 / 2.4) - 0.055;

function oklab(h) {
  const [r, g, b] = hex(h).map(dec);
  const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  return [0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s];
}

function rgb([L, A, B]) {
  const l = (L + 0.3963377774 * A + 0.2158037573 * B) ** 3;
  const m = (L - 0.1055613458 * A - 0.0638541728 * B) ** 3;
  const s = (L - 0.0894841775 * A - 1.291485548 * B) ** 3;
  return [4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s, -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s, -0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s];
}

export function atLightnessOf(color, ref) {
  const [L] = oklab(ref), [, A, B] = oklab(color);
  for (let k = 1; k >= 0; k -= 0.01) {
    const c = rgb([L, A * k, B * k]);
    if (c.every(v => v >= 0 && v <= 1)) return '#' + c.map(v => Math.round(enc(v) * 255).toString(16).padStart(2, '0')).join('');
  }
  return ref;
}

export function color(name) {
  const c = state.tokens.color;
  if (name in c) return c[name];
  if (name === 'black' || name === 'ground') return state.tokens.chrome.color;
  if (name === 'dim') return state.tokens.chrome.dim;
  if (name === 'tabBg') return atLightnessOf(state.tokens.color.accent, '#111111');
  return name;
}

export function showError(e) {
  const box = document.getElementById('error');
  if (!box) { if (e) console.error(e); return; }
  box.textContent = e ? String(e.message || e) : '';
  box.style.display = e ? 'block' : 'none';
}

export function applyVars() {
  const { tokens } = state;
  const root = document.documentElement.style;
  for (const [k, v] of Object.entries(tokens.color)) root.setProperty(`--c-${k}`, v);
  root.setProperty('--chrome-color', tokens.chrome.color);
  root.setProperty('--c-ground', tokens.chrome.color);
  root.setProperty('--chrome-dim', tokens.chrome.dim);
  root.setProperty('--chrome-border', tokens.chrome.border);
  root.setProperty('--tab-bg', color('tabBg'));
  const nt = tokens.notify;
  root.setProperty('--n-font', `"${nt.font}", monospace`);
  root.setProperty('--n-size', nt.size + 'px');
  root.setProperty('--n-line', nt.line + 'px');
  for (const [k, v] of Object.entries(tokens.terminal)) root.setProperty(`--term-${k}`, v);
  for (const [k, v] of Object.entries(tokens.shape)) root.setProperty(`--s-${k}`, v + 'px');
  root.setProperty('--t-family', `"${tokens.type.family}", "DejaVuSansM Nerd Font", monospace`);
  root.setProperty('--t-labelWeight', tokens.type.labelWeight);
  root.setProperty('--t-labelSize', tokens.type.labelSize + 'px');
  root.setProperty('--t-labelTracking', tokens.type.labelTracking + 'px');
  root.setProperty('--t-bodySize', tokens.type.bodySize + 'px');
}

let lastSaved = '';

export async function loadTokens() {
  const text = await (await fetch('tokens.json', { cache: 'no-store' })).text();
  if (text === lastSaved) return false;
  state.tokens = JSON.parse(text);
  lastSaved = text;
  return true;
}

export async function saveTokens() {
  const body = JSON.stringify(state.tokens, null, 2) + '\n';
  const r = await fetch('tokens.json', { method: 'PUT', body });
  if (!r.ok) throw new Error(await r.text());
  lastSaved = body;
}

export async function boot(onStatus = () => {}) {
  onStatus('loading tokens…');
  await loadTokens();
  applyVars();
  onStatus('loading fonts…');
  await Promise.all([state.tokens.type.family, state.tokens.notify.font].map(f => document.fonts.load(`11px "${f}"`).catch(() => {})));
  await document.fonts.ready;
}

export function live(handlers) {
  if (new URLSearchParams(location.search).has('static')) return;
  const events = new EventSource('/events');
  events.onmessage = async ({ data }) => {
    const { type } = JSON.parse(data);
    if (type === 'page') location.reload();
    if (type === 'tokens' && await loadTokens()) { applyVars(); handlers.tokens?.(); }
  };
}

export function el(tag, props = {}, ...children) {
  const node = document.createElement(tag);
  for (const [k, v] of Object.entries(props)) {
    if (v == null || v === false) continue;
    if (k === 'style' && typeof v === 'object') for (const [p, x] of Object.entries(v)) p.startsWith('--') ? node.style.setProperty(p, x) : (node.style[p] = x);
    else if (k === 'class') node.className = v;
    else if (k === 'html') node.innerHTML = v;
    else if (k.startsWith('on')) node[k] = v;
    else node.setAttribute(k, v === true ? '' : v);
  }
  for (const c of children.flat()) if (c != null && c !== false) node.append(c instanceof Node ? c : document.createTextNode(c));
  return node;
}
