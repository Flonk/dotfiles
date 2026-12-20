import { state, RANGES, el, applyVars, saveTokens, boot, live, showError } from './core.js';
import * as C from './components.js';

const DESKTOP = { w: 1440 };
const $ = id => document.getElementById(id);

function setStatus(text, cls = '') {
  $('status').textContent = text;
  $('status').className = cls;
}

function measure() {
  const main = document.querySelector('main');
  const cs = getComputedStyle(main);
  const w = Math.floor(main.clientWidth - parseFloat(cs.paddingLeft) - parseFloat(cs.paddingRight));
  DESKTOP.w = Math.max(640, w);
}

function barWidth() {
  const v = localStorage.getItem('t3.barWidth') || 'fit';
  return v === 'fit' ? Math.floor($('bars').getBoundingClientRect().width) : Number(v);
}

const FLY_SAMPLES = [
  {},
  { level: 'warn', description: 'vpn3it held by hetzner', topic: 'project/3it/vpn', source: 'vpn3it', glyph: 'warning' },
  { level: 'error', description: 't3os rebuild failed in build after 252s.', topic: 'rebuild/failed' },
  { description: 'Screenshot saved.', topic: 'screen/shot', source: 'cli', glyph: 'camera' },
];
let flyIndex = 0;

function flyIn(bar) {
  let anim;
  bar.querySelector('.bus-overlay')?.remove();
  const ov = C.busOverlay({ ...FLY_SAMPLES[flyIndex++ % FLY_SAMPLES.length], onDismiss: slot => {
    anim.cancel();
    slot.firstChild.animate([{ transform: 'translateY(0)' }, { transform: 'translateY(-100%)' }], { duration: 220, easing: 'cubic-bezier(.6, 0, .8, .2)' }).onfinish = () => slot.remove();
  } });
  bar.append(ov);
  anim = ov.firstChild.animate([
    { transform: 'translateY(-100%)', offset: 0, easing: 'cubic-bezier(.2, .8, .2, 1)' },
    { transform: 'translateY(0)', offset: 0.06 },
    { transform: 'translateY(0)', offset: 0.94, easing: 'cubic-bezier(.6, 0, .8, .2)' },
    { transform: 'translateY(-100%)', offset: 1 },
  ], { duration: 3600 });
  anim.onfinish = () => ov.remove();
}

const HELD = { Shift: 'shift', Control: 'ctrl', Alt: 'alt', Meta: 'hyper', Super: 'hyper', Hyper: 'hyper', OS: 'hyper', Enter: 'enter' };
let openCapture = null;

function openCaptureOn(bar, wrap) {
  bar.querySelector('.bus-overlay')?.remove();
  const ov = C.captureOverlay();
  bar.append(ov);
  openCapture = { ov, wrap };
  ov.firstChild.animate([{ transform: 'translateY(-100%)' }, { transform: 'translateY(0)' }], { duration: 220, easing: 'cubic-bezier(.2, .8, .2, 1)' });
}

function closeCapture() {
  if (!openCapture) return;
  const { ov } = openCapture;
  openCapture = null;
  ov.firstChild.animate([{ transform: 'translateY(0)' }, { transform: 'translateY(-100%)' }], { duration: 180, easing: 'cubic-bezier(.6, 0, .8, .2)' }).onfinish = () => ov.remove();
}

document.addEventListener('keydown', e => {
  if (!openCapture) return;
  if (e.key === 'Escape') { closeCapture(); return; }
  if (e.target.tagName === 'INPUT' && e.key !== 'Enter') return;
  const k = HELD[e.key];
  if (k) openCapture.ov.capture.set({ held: k });
});
document.addEventListener('keyup', e => {
  if (openCapture && HELD[e.key]) openCapture.ov.capture.set({ held: '' });
});

let barsWidth = 0;
function buildBars() {
  openCapture = null;
  barsWidth = barWidth();
  $('bars').replaceChildren(...C.BAR_STATES.map(({ name, args }) => {
    const b = C.bar({ width: barsWidth, ...args });
    const idle = !args.bus && !args.capture;
    const cap = el('div', { class: 'cap', style: { marginBottom: '6px', display: 'flex', gap: '10px', alignItems: 'center' } }, name,
      idle && el('button', { class: 'cap', onclick: () => flyIn(b) }, 'play notification'),
      idle && el('span', {}, '· click the camera for capture mode'));
    const wrap = el('div', { style: { display: 'flex', flexDirection: 'column', gap: '16px' } }, cap, b);
    cap.style.marginBottom = '-10px';
    if (idle) b.addEventListener('capture-open', () => openCapture?.wrap === wrap ? closeCapture() : (closeCapture(), openCaptureOn(b, wrap)));
    return wrap;
  }));
}

new ResizeObserver(() => {
  if (!state.tokens || barWidth() === barsWidth) return;
  buildBars();
}).observe(document.getElementById('bars'));

function buildStatic() {
  buildBars();

  $('swatches').replaceChildren(C.swatches());
  $('type').replaceChildren(C.typeScale());

  const half = Math.max(320, Math.floor((DESKTOP.w - 24) / 2));
  $('hy3').replaceChildren(
    C.windowFrame({ focused: true, titles: 'focused · active,inactive,urgent', active: 0, urgent: 2, width: half, height: 140 }),
    C.windowFrame({ focused: false, titles: 'unfocused · active,inactive,inactive', active: 0, width: half, height: 140 }),
  );
}

function field(label, ...controls) {
  return el('div', { class: controls.length > 1 ? 'field' : 'field wide' }, el('label', {}, label), ...controls);
}

function numberField(label, value, [min, max, step], set) {
  const range = el('input', { type: 'range', min, max, step, value });
  const num = el('input', { type: 'number', min, max, step, value });
  const update = v => { const n = Number(v); if (Number.isNaN(n)) return; range.value = num.value = n; set(n); changed(); };
  range.oninput = () => update(range.value);
  num.onchange = () => update(num.value);
  return field(label, range, num);
}

function buildFields() {
  const box = $('fields');
  box.replaceChildren();
  for (const [group, values] of Object.entries(state.tokens)) {
    const g = el('div', { class: 'group' }, el('h2', {}, group));
    for (const [key, value] of Object.entries(values)) {
      if (Array.isArray(value)) {
        value.forEach((v, i) => g.append(numberField(`${key} ${i + 1}`, v, [0, 1, 0.01], n => { values[key][i] = n; })));
      } else if (typeof value === 'string' && /^#[0-9a-f]{6}$/i.test(value)) {
        const picker = el('input', { type: 'color', value });
        const text = el('input', { type: 'text', value });
        picker.oninput = () => { text.value = picker.value; values[key] = picker.value; changed(); };
        text.onchange = () => { if (/^#[0-9a-f]{6}$/i.test(text.value)) { picker.value = text.value; values[key] = text.value; changed(); } };
        g.append(field(key, picker, text));
      } else if (typeof value === 'number') {
        g.append(numberField(key, value, RANGES[group]?.[key] || [0, 100, 1], n => { values[key] = n; }));
      } else {
        g.append(field(key, el('input', { type: 'text', value, onchange: e => { values[key] = e.target.value; changed(); } })));
      }
    }
    box.append(g);
  }
}

let saveTimer = null;
function changed() {
  refreshAll();
  setStatus('unsaved…', 'dirty');
  clearTimeout(saveTimer);
  saveTimer = setTimeout(async () => {
    try {
      await saveTokens();
      setStatus('saved to dev/web/tokens.json');
    } catch (e) {
      setStatus('save failed: ' + e.message, 'error');
    }
  }, 350);
}

function refreshAll() {
  applyVars();
  buildStatic();
}

async function init() {
  const bw = $('bar-width');
  bw.value = localStorage.getItem('t3.barWidth') || 'fit';
  bw.onchange = () => { localStorage.setItem('t3.barWidth', bw.value); buildStatic(); };
  await boot(setStatus);
  setStatus('rendering…');
  measure();
  buildFields();
  refreshAll();
  setStatus('live · edits save to tokens.json');
  live({ tokens: () => { buildFields(); refreshAll(); } });
}

let resizeTimer = null;
window.addEventListener('resize', () => {
  clearTimeout(resizeTimer);
  resizeTimer = setTimeout(() => { if (!state.tokens) return; measure(); buildStatic(); }, 120);
});

init().catch(showError);
