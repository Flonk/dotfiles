import { el, boot, live, showError } from './core.js';
import { REGISTRY } from './components.js';

const BACKDROPS = ['auto', 'page', 'chrome'];
const $ = id => document.getElementById(id);

let current = null;
let args = {};
let backdrop = 'auto';
let zoom = 1;

const defaults = c => Object.fromEntries(Object.entries(c.args).map(([k, a]) => [k, a.default]));

function buildTree() {
  const q = $('search').value.trim().toLowerCase();
  const groups = {};
  for (const c of REGISTRY) {
    if (q && !`${c.group} ${c.name}`.toLowerCase().includes(q)) continue;
    (groups[c.group] ??= []).push(c);
  }
  $('tree').replaceChildren(...Object.entries(groups).map(([g, list]) => el('div', { class: 'navgroup' },
    el('h3', {}, g),
    list.map(c => el('a', { href: '#' + c.id, class: current?.id === c.id ? 'on' : '' }, c.name)))));
}

function stage(component, a, small) {
  const bd = backdrop === 'auto' ? component.backdrop : backdrop;
  const kind = bd === 'ground' ? 'chrome' : bd;
  const content = component.render({ ...a });
  const inner = el('div', { class: 'inner' }, component.height === 'band' ? el('div', { class: 'band' }, content) : content);
  if (!small) inner.style.zoom = zoom;
  return el('div', { class: `stage bg-${kind}${small ? ' small' : ''}` }, el('div', { class: 'bg' }), inner);
}

function control(name, spec) {
  const value = args[name];
  const set = v => { args[name] = v; refreshPlayground(); };
  if (spec.type === 'range') {
    const range = el('input', { type: 'range', min: spec.min, max: spec.max, step: spec.step, value });
    const num = el('input', { type: 'number', min: spec.min, max: spec.max, step: spec.step, value });
    range.oninput = () => { num.value = range.value; set(Number(range.value)); };
    num.onchange = () => { range.value = num.value; set(Number(num.value)); };
    return [range, num];
  }
  if (spec.type === 'bool') return [el('input', { type: 'checkbox', checked: value, onchange: e => set(e.target.checked) })];
  if (spec.type === 'select') return [el('select', { onchange: e => set(e.target.value) }, spec.options.map(o => el('option', { selected: o === value }, o)))];
  return [el('input', { type: 'text', value, oninput: e => set(e.target.value) })];
}

function refreshPlayground() {
  const holder = $('playground');
  if (!holder) return;
  const box = stage(current, args, false);
  holder.replaceChildren(box);
}

function toolbar() {
  const bd = el('select', { onchange: e => { backdrop = e.target.value; show(); } }, BACKDROPS.map(b => el('option', { selected: b === backdrop }, b)));
  const zooms = el('span', { class: 'seg-buttons' }, [1, 2, 3].map(z => el('button', { class: z === zoom ? 'on' : '', onclick: () => { zoom = z; show(); } }, `${z}x`)));
  const reset = el('button', { onclick: () => { args = defaults(current); show(); } }, 'reset args');
  return el('div', { class: 'toolbar' }, el('span', {}, 'backdrop ', bd), el('span', {}, 'zoom ', zooms), reset);
}

function show() {
  const view = $('view');
  if (!current) { view.replaceChildren(); return; }
  const c = current;
  const rows = Object.entries(c.args);
  view.replaceChildren(...[
    el('div', { class: 'crumb' }, c.group),
    el('h1', {}, c.name),
    el('p', { class: 'desc' }, c.description),
    toolbar(),
    el('div', { id: 'playground' }),
    rows.length ? el('h2', { class: 'sub' }, 'Controls') : null,
    rows.length ? el('table', { class: 'controls' },
      el('tr', {}, el('th', {}, 'arg'), el('th', {}, 'value'), el('th', {}, 'default')),
      rows.map(([name, spec]) => el('tr', {}, el('td', {}, name), el('td', {}, control(name, spec)), el('td', { class: 'def' }, String(spec.default))))) : null,
    el('h2', { class: 'sub' }, 'Stories'),
    el('div', { class: 'stories' }, c.stories.map(s => el('div', {
      class: 'story',
      onclick: () => { args = { ...defaults(c), ...(s.args || {}) }; show(); window.scrollTo({ top: 0, behavior: 'smooth' }); },
    }, stage(c, { ...defaults(c), ...(s.args || {}) }, true), el('div', { class: 'name' }, s.name)))),
    el('h2', { class: 'sub' }, 'Tokens'),
    el('div', { class: 'chips' }, c.tokens.map(t => el('span', {}, t))),
  ].filter(Boolean));
  refreshPlayground();
}

function route() {
  const id = location.hash.slice(1);
  const next = REGISTRY.find(c => c.id === id) || REGISTRY[0];
  if (next !== current) { current = next; args = defaults(next); }
  buildTree();
  show();
}

async function init() {
  await boot();
  $('search').oninput = buildTree;
  window.addEventListener('hashchange', route);
  route();
  live({ tokens: show });
}

init().catch(showError);
