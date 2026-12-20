import { state, el, color } from './core.js';

export const GLYPHS = {
  shot: '\u{f0100}', stop: '\u{f04db}', wifi: '\uf1eb', music: '\uf001', headphones: '\uf025',
  gear: '\uf013', camera: '\uf030', warning: '\uf071',
};
const TONES = ['accent', 'dim', 'error', 'amber', 'green', 'caution', 'cream'];

const label = (text, cls = '') => el('span', { class: `label ${cls}` }, text);
const stack = (lines, cls = '', style) => el('div', { class: `stack label ${cls}`, style }, lines.map(l => el('span', {}, l)));
const icon = (glyph, style) => el('span', { class: 'icon', style }, GLYPHS[glyph] ?? glyph);

export function workspaces({ names = '1,3,4,10', focused = '4' } = {}) {
  const used = new Set(String(names).split(',').map(n => n.trim()));
  const cell = n => {
    const on = n === String(focused);
    return el('span', { class: on ? 'on' : used.has(n) ? 'used' : '' }, on || used.has(n) ? (n === '10' ? '0' : n) : '\u00b7');
  };
  const pad = Array.from({ length: 9 }, (_, i) => cell(String(i + 1)));
  return el('div', { class: 'ws-side label ink' }, el('div', { class: 'ws-grid' }, pad), el('div', { class: 'ws-zero' }, cell('10')));
}

export function netStack({ up = '2.2K', down = '3.7K', ip = '192.168.0.87', gateway = '192.168.0.1', showIp = true } = {}) {
  return el('div', { class: 'seg' },
    icon('wifi', { color: 'var(--c-cream)' }),
    stack([`${up} \u2191`, `${down} \u2193`], 'ink'),
    showIp && stack([ip, gateway], 'ink opt'),
  );
}

const CORE_SAMPLE = [0.31, 0.82, 0.18, 0.55, 0.07, 0.64, 0.36, 0.12, 0.91, 0.44, 0.27, 1, 0.5, 0.22, 0.73, 0.15];

const statInk = () => color('dim');

function sysTint(v, base = color('accent')) {
  const p = Math.round(v * 100);
  const t = state.tokens.sysmon;
  return p >= t.error ? color('error') : p > t.caution ? color('caution') : base;
}

export function memStack({ mem = 47, dsk = 52 } = {}) {
  const text = statInk();
  const tint = v => sysTint(v / 100, text);
  return el('div', { class: 'mem-stack' },
    [['MEM', mem], ['DSK', dsk]].map(([l, v]) => el('span', { class: 'label', style: { whiteSpace: 'pre', color: tint(v) } }, `${l}${String(Math.round(v)).padStart(3)}`)));
}

export function cpuStack({ cpu = 41, cores = 16, barHeight = 22 } = {}) {
  const usages = Array.from({ length: cores }, (_, i) => Math.min(1, Math.max(0.02, CORE_SAMPLE[i % CORE_SAMPLE.length] * cpu / 45)));
  return el('div', { class: 'cpu-stack' },
    el('div', { class: 'cpu-bars', style: { width: Math.max(1, cores) * 3 - 1 + 'px', height: barHeight + 'px' } },
      usages.map((u, i) => el('i', { style: { left: i * 3 + 'px', height: Math.max(1, Math.round(barHeight * u)) + 'px', background: sysTint(u, statInk()) } }))),
    el('span', { class: 'label', style: { whiteSpace: 'pre', color: sysTint(cpu / 100, statInk()) } }, `CPU${String(Math.round(cpu)).padStart(3)}`),
  );
}

export function mediaSegment({ artist = 'Ensemble Pirin', title = 'Я ти постилам шарени черги', grow = true } = {}) {
  return el('div', { class: `seg${grow ? ' grow' : ''}` }, icon('music', { color: 'var(--c-cream)' }), stack([artist, title], 'ink'));
}

export function audioSegment({ device = 'Momentum TW 4', output = 'Logitech BT adapter' } = {}) {
  return el('div', { class: 'seg shrink' }, icon('headphones', { color: 'var(--c-cream)' }), stack([device, output], 'ink opt2'));
}

export function hbar({ label: text = 'VOL', value = 0.5, tone = 'accent', muted = false, critical = false, length = 48 } = {}) {
  const ink = color(critical ? 'error' : tone);
  const level = muted ? 0 : Math.max(0, Math.min(1, value));
  return el('div', { class: 'hbar-row' },
    el('span', { class: 'label', style: { opacity: muted ? '0.4' : '' } }, text),
    el('div', { class: 'hbar', style: { width: length + 'px', background: `color-mix(in srgb, ${ink} 25%, transparent)` } },
      el('div', { style: { width: `${level * 100}%`, background: ink } })),
  );
}

export function statsSegment({ brightness = 0.62, volume = 0.4, battery = 0.9, muted = false, critical = false, length = 48, cpu = 41, cores = 16, mem = 47, dsk = 52 } = {}) {
  return el('div', { class: 'seg stats', style: { color: statInk() } },
    memStack({ mem, dsk }),
    cpuStack({ cpu, cores }),
    el('div', { class: 'hbars' },
    hbar({ label: 'BRT', value: brightness, tone: 'amber', length }),
    hbar({ label: 'VOL', value: volume, tone: 'accent', muted, length }),
    hbar({ label: 'BAT', value: battery, tone: 'green', critical, length }),
    ),
  );
}

export function clock({ date = '12-18', time = '18:55', lang = 'German' } = {}) {
  return el('div', { class: 'seg' }, el('div', { class: 'clock' }, [date, time, lang].map(t => el('span', { class: 'label ink' }, t))));
}

export function toolsSegment({ recording = false } = {}) {
  return el('div', { class: 'seg tools' },
    [recording ? 'stop' : 'shot'].map(g =>
      el('button', { class: 'tool', title: g === 'stop' ? 'stop recording' : 'screenshot', style: { color: g === 'stop' ? color('error') : 'var(--c-cream)' },
        onclick: e => g === 'shot' && e.currentTarget.dispatchEvent(new CustomEvent('capture-open', { bubbles: true })) }, GLYPHS[g])));
}

export function squaresSegment({ squares = 'TWTCH:online,HZNER:thinking,RDP:free,VPN:yours' } = {}) {
  const tone = { online: 'dim', free: 'dim', offline: 'dim', off: 'dim', thinking: 'caution', busy: 'caution', held: 'caution', heavy: 'error', waiting: '#948fe8', yours: 'accent' };
  const list = String(squares).split(',').map(s => s.trim().split(':')).filter(([l]) => l);
  const rows = list.length > 4 ? 3 : 2;
  return el('div', { class: 'seg letters-seg' }, el('div', { class: `letters label rows-${rows}` },
    list.map(([label, st], i) => {
      const ink = color(tone[st] ?? 'dim');
      return el('button', { class: `letter label r${i % rows}${st === 'offline' || st === 'off' ? ' strike' : ''}`, title: `${label} ${st}`, style: { color: ink, '--ink': ink } }, el('span', {}, label.slice(0, 5)));
    })));
}

function snapHeader(hdr, width) {
  const s = state.tokens.shape;
  const markX = Math.round(width / 2 - s.markSize / 2);
  hdr.style.gridTemplateColumns = `${markX - 18}px ${s.markSize}px ${width - markX - s.markSize - 18}px`;
}

export function mark() {
  const s = state.tokens.shape;
  return el('div', { class: 'mark', style: { marginTop: Math.round((s.band - s.markSize) / 2) + 'px' } }, 'T3');
}

export function header(args = {}) {
  return el('div', { class: 'header', style: { position: 'relative' } },
    el('div', { class: 'zone left' }, el('div', { class: 'seg' }, workspaces(args)), netStack(args), mediaSegment(args), toolsSegment(args)),
    mark(),
    el('div', { class: 'zone right' }, squaresSegment(args), audioSegment(args), statsSegment(args), clock(args)),
  );
}

export const TAB_STATES = ['active', 'active_alt_monitor', 'urgent', 'focused', 'locked', 'inactive'];

export function tab({ text = 'flo@chonkler:~', state: s = 'inactive', width } = {}) {
  const cls = { active: 'active', urgent: 'urgent' }[s] ?? '';
  return el('div', { class: `tab label ${cls}`, style: width ? { flex: `0 0 ${width}px` } : {} }, el('span', { class: 't' }, text));
}

export function tabBar({ titles = 'Google Calendar,nvim tokens.json,flo@chonkler:~', active = 1, focused = true, urgent = -1 } = {}) {
  const list = String(titles).split(',');
  return el('div', { class: 'tabs' }, list.map((t, i) => tab({
    text: t.trim(),
    state: i === Number(active) ? (focused ? 'active' : 'focused') : i === Number(urgent) ? 'urgent' : 'inactive',
  })));
}

const TERMINAL = [
  ['p', '\u276f '], ['', 'just web\n'], ['d', 'http://127.0.0.1:8642/dev/web/\n'], ['ok', 'live'], ['', ' tokens.json\n'],
  ['p', '\u276f '], ['', 'git status --short\n'], ['w', ' M'], ['', ' dev/web/tokens.json\n'], ['ok', '??'], ['', ' dev/web/sb.html'],
];

export function windowFrame({ focused = true, tabs = true, titles, active = 0, urgent = -1, width = 520, height = 220, body = 'terminal' } = {}) {
  const content = body === 'terminal'
    ? el('div', { class: 'body' }, TERMINAL.map(([c, t]) => el('span', { class: c }, t)))
    : el('div', { class: 'body' }, el('span', { class: 'd' }, body));
  return el('div', { class: `win${focused ? ' focused' : ''}`, style: { width: width + 'px', height: height + 'px' } },
    tabs && tabBar({ titles: titles ?? 'claude \u2014 t3-desktop,Bitwarden,flo@chonkler:~', active, focused, urgent }),
    el('div', { class: 'frame' }, content));
}

export function swatches() {
  const c = state.tokens.color, ch = state.tokens.chrome;
  const list = [
    ['black', ch.color, 'chrome.color \u00b7 wallpaper, bar, notifications, terminals, inactive tabs, text on tabs'],
    ['border', ch.border, 'chrome.border \u00b7 unfocused window border'],
    ['tabBg', color('tabBg'), 'accent at the lightness of #111 \u00b7 hy3 tab bar behind inactive and urgent tabs'],
    ['dim', ch.dim, 'chrome.dim \u00b7 all grey bar text, idle agents and locks, CPU bars'],
    ['cream', c.cream, 'T3 mark, bar icons'],
    ['accent', c.accent, 'focused workspace, VOL, focused window, hy3 tabs'],
    ['amber', c.amber, 'BRT'],
    ['green', c.green, 'BAT'],
    ['caution', c.caution, 'above sysmon.caution, warn notifications'],
    ['error', c.error, 'from sysmon.error, critical battery, errors, urgent tab'],
  ];
  return el('div', { class: 'swatches' }, list.map(([name, v, note]) => el('div', { class: 'swatch' },
    el('div', { class: 'chip', style: { background: v } }),
    el('div', { class: 'meta' }, el('b', {}, name), el('span', {}, `${v}${note ? ' \u00b7 ' + note : ''}`)))));
}

export function typeScale() {
  const t = state.tokens.type, n = state.tokens.notify;
  const row = (name, spec, sample) => el('div', { class: 'type-row' }, el('div', {}, el('div', {}, name), el('div', { class: 'spec' }, spec)), el('div', {}, sample));
  return el('div', { class: 'type-scale' },
    row('label', `${t.family} ${t.labelSize}px \u00b7 +${t.labelTracking}px \u00b7 upper`, label('Ensemble Pirin \u00b7 MEM 47 \u00b7 R/UNIXPORN', 'cream')),
    row('notification', `${n.font} ${n.size}/${n.line}px`, el('span', { style: { fontFamily: 'var(--n-font)', fontSize: 'var(--n-size)', lineHeight: 'var(--n-line)', color: 'var(--c-cream)' } }, 't3os rebuild failed in build after 252s.')),
    row('terminal', `${t.bodySize}px`, el('span', { style: { fontSize: 'var(--t-bodySize)', color: 'var(--term-text)' } }, 'The quick brown fox jumps over the lazy dog 0123456789')),
    row('icons', 'nerd font glyphs', el('span', { class: 'icon', style: { fontSize: '16px', color: 'var(--c-accent)', letterSpacing: '10px' } }, Object.values(GLYPHS).join(''))),
  );
}

const tone = (def = 'accent') => ({ type: 'select', options: TONES, default: def });
const glyph = def => ({ type: 'select', options: Object.keys(GLYPHS), default: def });
const range = (def, min, max, step = 1) => ({ type: 'range', default: def, min, max, step });
const bool = def => ({ type: 'bool', default: def });
const text = def => ({ type: 'text', default: def });
const select = (def, options) => ({ type: 'select', options, default: def });

export const REGISTRY = [
  {
    id: 'foundations-colour', group: 'Foundations', name: 'Colour', backdrop: 'page',
    description: 'Every colour the bar and hy3 windows use, and where.',
    tokens: ['color.*'], args: {}, stories: [{ name: 'Palette' }],
    render: () => swatches(),
  },
  {
    id: 'foundations-type', group: 'Foundations', name: 'Type', backdrop: 'page',
    description: 'Departure Mono for every label, snapped to whole pixels at 11px on 12px lines. Notification descriptions use the notify font.',
    tokens: ['type.*'], args: {}, stories: [{ name: 'Scale' }],
    render: () => typeScale(),
  },
  {
    id: 'qs-workspaces', group: 'Quickshell', name: 'Workspaces', backdrop: 'chrome',
    description: 'Fixed numpad grid: 1 top-left to 9 bottom-right, workspace 10 (Claude) as 0 in its own column. Occupied show their digit, empty a dot, focused is accent text.',
    tokens: ['chrome.dim', 'color.accent', 'type.labelSize'],
    args: { names: text('1,3,4,10'), focused: text('4') },
    stories: [{ name: 'Default' }, { name: 'Claude focused', args: { focused: '10' } }, { name: 'All ten', args: { names: '1,2,3,4,5,6,7,8,9,10', focused: '2' } }, { name: 'Single', args: { names: '1', focused: '1' } }],
    render: a => el('div', { class: 'seg' }, workspaces(a)),
  },
  {
    id: 'qs-net', group: 'Quickshell', name: 'Network', backdrop: 'chrome',
    description: 'WifiWidget.qml. Throughput and addresses, two lines on chrome.',
    tokens: ['chrome.dim', 'type.labelSize'],
    args: { up: text('2.2K'), down: text('3.7K'), ip: text('192.168.0.87'), gateway: text('192.168.0.1'), showIp: bool(true) },
    stories: [{ name: 'Default' }, { name: 'Compact', args: { showIp: false } }, { name: 'Busy', args: { up: '12.4M', down: '88.1M' } }],
    render: netStack,
  },
  {
    id: 'qs-sysmon', group: 'Quickshell', name: 'Memory and disk', backdrop: 'chrome',
    description: 'Two lines, MEM and DSK, each a fixed 6 characters (MEM 47, DSK100). Text tints caution above sysmon.caution (80) and error from sysmon.error (95). Sits first in the stats section.',
    tokens: ['color.accent', 'color.caution', 'color.error'],
    args: { mem: range(47, 0, 100), dsk: range(52, 0, 100) },
    stories: [{ name: 'Idle' }, { name: 'Loaded', args: { mem: 91, dsk: 78 } }, { name: 'Full', args: { mem: 100, dsk: 100 } }],
    render: a => el('div', { style: { color: statInk() } }, memStack(a)),
  },
  {
    id: 'qs-media', group: 'Quickshell', name: 'Media', backdrop: 'chrome',
    description: 'MediaControlWidget.qml. Artist and title on chrome.',
    tokens: ['chrome.dim', 'type.labelSize'],
    args: { artist: text('Ensemble Pirin'), title: text('Я ти постилам шарени черги') },
    stories: [{ name: 'Playing' }, { name: 'Long', args: { artist: 'Godspeed You! Black Emperor', title: 'Storm: Lift Yr Skinny Fists Like Antennas to Heaven' } }],
    render: a => mediaSegment({ ...a, grow: false }),
  },
  {
    id: 'qs-tools', group: 'Quickshell', name: 'Screenshot', backdrop: 'chrome', height: 'band',
    description: 'The screenshot button, left of the T3 mark. While a screen recording runs it turns into a red stop.',
    tokens: ['color.cream', 'color.error'], args: { recording: bool(false) },
    stories: [{ name: 'Idle' }, { name: 'Recording', args: { recording: true } }],
    render: toolsSegment,
  },
  {
    id: 'qs-letters', group: 'Quickshell', name: 'Agent letters', backdrop: 'chrome', height: 'band',
    description: 'Agents and mutexes as coloured labels right of the T3 mark, filled top to bottom in two lines (three past four entries). Labels are at most 5 characters. Each label is a click target that splits the bar height with its neighbours. Grey when idle (online, free), struck through when gone (offline, off), yellow while working or held by someone else, red for heavy, purple when waiting, blue for a lock you hold.',
    tokens: ['color.accent', 'color.caution', 'color.error', 'chrome.dim'], args: { squares: text('TWTCH:online,HZNER:thinking,RDP:free,VPN:yours') },
    stories: [{ name: 'Four' }, { name: 'Idle', args: { squares: 'TWTCH:online,HZNER:offline,RDP:off,VPN:free' } }, { name: 'Six, three lines', args: { squares: 'TWTCH:online,HZNER:heavy,OPUS:waiting,SONNT:offline,RDP:busy,VPN:held' } }],
    render: squaresSegment,
  },
  {
    id: 'qs-bus', group: 'Quickshell', name: 'Bus overlay', backdrop: 'chrome', height: 'band',
    description: 'Black eclipse over the left half of the bar while a bus message is held, ending 18px before the T3 mark. Topic, time and source in the level colour, then a bookmark in the level colour with the topic icon that hangs below the bar on two tails; clicking it dismisses. Description in the notify font, up to three lines.',
    tokens: ['chrome.color', 'color.cream', 'color.accent', 'color.caution', 'color.error'],
    args: { level: select('info', ['error', 'warn', 'info', 'debug']), description: text('t3os rebuild finished in 18s.'), topic: text('rebuild/done'), source: text('t3os'), time: text('18:55:12'), glyph: glyph('gear'), width: range(1200, 400, 2560) },
    stories: [{ name: 'Info' }, { name: 'Warn', args: { level: 'warn', description: 'vpn3it held by hetzner', topic: 'project/3it/vpn', glyph: 'warning' } }, { name: 'Error', args: { level: 'error', description: 't3os rebuild failed in build after 252s.', topic: 'rebuild/failed' } }],
    render: a => el('div', { style: { position: 'relative', width: a.width + 'px', height: state.tokens.shape.band + 'px' } }, busOverlay(a)),
  },
  {
    id: 'qs-capture', group: 'Quickshell', name: 'Capture mode', backdrop: 'chrome', height: 'band',
    description: 'Opened by the screenshot button. Takes over the left half of the bar like a bus message. A three-line mode switch (screenshot, recorder, twitch), then what that mode needs, then the keys it understands. A held modifier lights its key. Recorder toggles webcam, mic and system audio; off is struck through like an agent that is gone. Twitch takes a title and goes live; the screen itself switches to the stage layout.',
    tokens: ['chrome.color', 'chrome.dim', 'color.cream', 'color.accent', 'color.error'],
    args: { mode: select('shot', ['shot', 'record', 'twitch']), held: select('', ['', 'drag', 'esc', 'shift', 'ctrl', 'ctrl+shift', 'alt', 'enter']), cam: bool(true), mic: bool(true), sys: bool(true), title: text('building t3os, the bar again'), width: range(1400, 900, 2560) },
    stories: [{ name: 'Screenshot' }, { name: 'Shift held', args: { held: 'shift' } }, { name: 'Recorder', args: { mode: 'record', sys: false } }, { name: 'Twitch', args: { mode: 'twitch' } }],
    render: a => bar({ width: a.width, capture: a }),
  },
  {
    id: 'qs-stage', group: 'Quickshell', name: 'Twitch stage', backdrop: 'page',
    description: 'The 406px column on the stream screen: square webcam, chat/term/mixer tabs, the chat slot, the t3.at link, and the stats section with the clock at the bottom. Below the bar while previewing, full height once live.',
    tokens: ['chrome.color', 'chrome.border', 'color.accent', 'shape.band'], args: { live: bool(false), height: range(800, 600, 1440) },
    stories: [{ name: 'Preview' }, { name: 'Live', args: { live: true } }],
    render: a => el('div', { style: { position: 'relative', width: STAGE_WIDTH + 'px', height: a.height + 'px', '--s-band': a.live ? '0px' : state.tokens.shape.band + 'px' } }, stageColumn(a)),
  },
  {
    id: 'qs-audio', group: 'Quickshell', name: 'Audio device', backdrop: 'chrome',
    description: 'AudioSwitcher.qml. Current sink and source on chrome.',
    tokens: ['chrome.dim'], args: { device: text('Momentum TW 4'), output: text('Logitech BT adapter') },
    stories: [{ name: 'Headphones' }, { name: 'Speakers', args: { device: 'Laptop speakers', output: 'Built-in mic' } }],
    render: audioSegment,
  },
  {
    id: 'qs-cpu', group: 'Quickshell', name: 'CPU', backdrop: 'chrome',
    description: 'Three-line CPU stack: 2px per-core bars side by side across the top two lines, CPU percentage on the third. Bars tint accent, caution above sysmon.caution (80), error from sysmon.error (95).',
    tokens: ['color.accent', 'color.caution', 'color.error', 'type.labelSize'],
    args: { cpu: range(99, 0, 100), cores: range(16, 1, 32), barHeight: range(22, 8, 40) },
    stories: [{ name: '16 cores' }, { name: 'Idle', args: { cpu: 3 } }, { name: 'Pegged', args: { cpu: 100 } }, { name: '8 cores', args: { cores: 8 } }],
    render: a => el('div', { style: { color: statInk() } }, cpuStack(a)),
  },
  {
    id: 'qs-hbar', group: 'Quickshell', name: 'Bar meter', backdrop: 'chrome',
    description: 'One line of the stats section: a label and a 4px horizontal bar on a 25% track.',
    tokens: ['type.labelSize', 'color.accent'],
    args: { label: text('VOL'), value: range(0.5, 0, 1, 0.01), tone: tone('accent'), muted: bool(false), critical: bool(false), length: range(48, 16, 120) },
    stories: [
      { name: 'Volume', args: { label: 'VOL', value: 0.4 } }, { name: 'Brightness', args: { label: 'BRT', value: 0.62, tone: 'amber' } },
      { name: 'Battery', args: { label: 'BAT', value: 0.9, tone: 'green' } }, { name: 'Muted', args: { label: 'VOL', value: 0.4, muted: true } },
      { name: 'Critical', args: { label: 'BAT', value: 0.06, tone: 'green', critical: true } },
    ],
    render: hbar,
  },
  {
    id: 'qs-stats', group: 'Quickshell', name: 'Stats', backdrop: 'chrome', height: 'band',
    description: 'MEM/DSK, then CPU (per-core bars over a CPU label), then brightness, volume and battery as three stacked label + horizontal bar lines.',
    tokens: ['color.amber', 'color.accent', 'color.green', 'color.error', 'chrome.color'], args: { brightness: range(0.62, 0, 1, 0.01), volume: range(0.4, 0, 1, 0.01), battery: range(0.9, 0, 1, 0.01), muted: bool(false), critical: bool(false), length: range(48, 16, 120), cpu: range(99, 0, 100), cores: range(16, 1, 32), mem: range(47, 0, 100), dsk: range(52, 0, 100) },
    stories: [{ name: 'Default' }, { name: 'Muted', args: { muted: true } }, { name: 'Low battery', args: { battery: 0.06, critical: true } }],
    render: statsSegment,
  },
  {
    id: 'qs-clock', group: 'Quickshell', name: 'Clock', backdrop: 'chrome',
    description: 'Three label lines like the network stack: date, time, keyboard language. Right aligned in chrome.dim, as narrow as its longest line.',
    tokens: ['type.labelSize', 'type.labelTracking', 'chrome.dim'], args: { date: text('12-18'), time: text('18:55'), lang: text('German') },
    stories: [{ name: 'Default' }, { name: 'English', args: { lang: 'English (US)' } }],
    render: clock,
  },
  {
    id: 'qs-header', group: 'Quickshell', name: 'Bar', backdrop: 'page', height: 'band',
    description: 'Every bar piece composed, with the T3 mark centred.',
    tokens: ['shape.band', 'shape.markSize'], args: { width: range(1600, 900, 2560) },
    stories: [{ name: 'Wide', args: { width: 1900 } }, { name: 'Laptop', args: { width: 1400 } }],
    render: a => bar(a),
  },
  {
    id: 'hy3-tab', group: 'hy3', name: 'Tab', backdrop: 'ground',
    description: 'One hy3 tab, in hy3\'s own states (first match wins). active: the selected tab of the focused group on the focused monitor, accent. urgent: black with red text (hy3 drops it on the selected tab). Everything else (focused, active_alt_monitor, locked, inactive) is black with accent text.',
    tokens: ['shape.tabHeight', 'color.accent', 'color.error'],
    args: { text: text('r/unixporn'), state: select('active', TAB_STATES), width: range(200, 60, 500) },
    stories: TAB_STATES.map(st => ({ name: st, args: { state: st } })),
    render: a => el('div', { class: 'tabs', style: { width: a.width + 'px' } }, tab(a)),
  },
  {
    id: 'hy3-tabbar', group: 'hy3', name: 'Tab bar', backdrop: 'ground',
    description: 'A hy3 tab group header. Titles are comma separated.',
    tokens: ['shape.tabHeight'],
    args: { titles: text('Google Calendar,nvim tokens.json,flo@chonkler:~'), active: range(1, 0, 8), focused: bool(true), urgent: range(-1, -1, 8), width: range(600, 200, 1400) },
    stories: [{ name: 'Focused' }, { name: 'Unfocused', args: { focused: false } }, { name: 'Urgent', args: { urgent: 2 } }],
    render: a => el('div', { style: { width: a.width + 'px' } }, tabBar(a)),
  },
  {
    id: 'hy3-window', group: 'hy3', name: 'Window', backdrop: 'ground',
    description: 'A tiled window: an optional hy3 tab bar sitting above, outside the border, then the bordered foot terminal body.',
    tokens: ['shape.windowBorder', 'color.accent', 'chrome.color'],
    args: { focused: bool(true), tabs: bool(true), active: range(0, 0, 2), urgent: range(-1, -1, 2), width: range(520, 200, 1200), height: range(220, 80, 800) },
    stories: [{ name: 'Focused' }, { name: 'Unfocused', args: { focused: false } }, { name: 'No tabs', args: { tabs: false } }],
    render: windowFrame,
  },
];

function bodyLines(lines) {
  return el('div', { class: 'frame' }, el('div', { class: 'body' }, lines.map(([c, t]) => el('span', { class: c }, t))));
}

const STAGE_WIDTH = 406;

export function stageColumn({ live = false } = {}) {
  return el('div', { class: `stage-col${live ? ' live' : ''}` },
    el('div', { class: 'stage-cam' }, el('span', { class: 'label ink' }, 'Webcam')),
    el('div', { class: 'stage-tabs label' }, ['Chat', 'Term', 'Mixer'].map((t, i) => el('button', { class: i === 0 ? 'on' : '' }, t))),
    el('div', { class: 'stage-slot' }, el('div', { class: 'win' }, bodyLines([
      ['d', '18:54 '], ['p', 'pixelpusher'], ['', '  the bar looks clean\n'],
      ['d', '18:55 '], ['ok', 'nixfan'], ['', '  is that departure mono?\n'],
      ['d', '18:55 '], ['w', 'flonk'], ['', '  yep, 11px on whole pixels\n'],
      ['d', '18:56 '], ['p', 'pixelpusher'], ['', '  dithering when']]))),
    el('div', { class: 'stage-link' }, el('span', { class: 'label link' }, 'http://t3.at')),
    el('div', { class: 'stage-foot' }, statsSegment(), clock()));
}

export function desktop({ width = 1440, height = 900, windows: showWindows = true, stage = null } = {}) {
  const s = state.tokens.shape;
  const hdr = header();
  snapHeader(hdr, width);
  hdr.style.position = 'absolute';
  hdr.style.background = 'var(--chrome-color)';
  const winA = el('div', { class: 'win', style: { gridArea: 'a' } },
    tabBar({ titles: 'Google Calendar working…,nvim tokens.json,flo@chonkler:~', active: 1, focused: false }),
    bodyLines([['p', '\u276f '], ['', 'just web\n'], ['d', 'http://127.0.0.1:8642/dev/web/\n'], ['ok', 'live'], ['', ' tokens.json\n'],
      ['p', '\u276f '], ['', 'git status --short\n'], ['w', ' M'], ['', ' dev/web/tokens.json\n'], ['ok', '??'], ['', ' dev/web/components.js']]));
  const winB = el('div', { class: 'win focused', style: { gridArea: 'b', marginLeft: 'calc(-1 * var(--s-windowBorder))' } },
    tabBar({ titles: 'claude \u2014 t3-desktop,Bitwarden,Build failed', active: 0, focused: true, urgent: 2 }),
    bodyLines([['d', '\u25cf Big dawg, the design system playground is up.\n\n'],
      ['p', '  tokens'], ['', '  color \u00b7 shape \u00b7 type \u00b7 notify\n'],
      ['p', '  server'], ['', '  node, live reload\n'],
      ['err', '  todo'], ['', '    nix source of truth\n\n'], ['p', '\u276f ']]));
  const winC = el('div', { class: 'win', style: { gridArea: 'c', marginTop: 'calc(-1 * var(--s-windowBorder))' } },
    bodyLines([['p', '\u276f '], ['', 't3os bus watch\n'], ['d', '18:55:01'], ['ok', ' info'], ['', '  agent/opus/state idle\n'],
      ['d', '18:55:12'], ['ok', ' info'], ['', '  rebuild finished\n'], ['d', '18:55:40'], ['w', ' warn'], ['', '  vpn3it held by hetzner']]));
  const windows = el('div', { class: 'windows', style: {
    left: stage ? STAGE_WIDTH + 'px' : 0, top: stage === 'live' ? 0 : s.band + 'px', right: 0, bottom: 0,
    gridTemplateAreas: '"a b" "c ."', gridTemplateColumns: '1fr 1.35fr', gridTemplateRows: '1.3fr 1fr', overflow: 'hidden',
  } }, winA, winB, winC);
  const markCx = Math.round(width / 2 - s.markSize / 2) + s.markSize / 2;
  return el('div', { class: 'screen desktop bar-screen', style: { width: width + 'px', height: height + 'px', '--mark-cx': markCx + 'px' } },
    stage !== 'live' && hdr, showWindows && windows, stage && stageColumn({ live: stage === 'live' }));
}

const LEVEL_TONE = { error: 'error', warn: 'caution', info: 'accent' };

export function busOverlay({ level = 'info', topic = 'rebuild/done', source = 't3os', description = 't3os rebuild finished in 18s.', time = '18:55:12', glyph = 'gear', onDismiss } = {}) {
  const ink = LEVEL_TONE[level] ? color(LEVEL_TONE[level]) : statInk();
  const slot = el('div', { class: 'bus-overlay', style: { '--bus-ink': ink } },
    el('div', { class: 'bus-inner' },
      el('div', { class: 'bus-body' },
        el('div', { class: 'bus-meta' }, [topic, time, source].map(t => el('span', { class: 'label' }, t))),
        el('span', { class: 'bus-mark-edge' }, el('button', { class: 'bus-mark', title: 'dismiss', onclick: () => (onDismiss ? onDismiss(slot) : slot.remove()) },
          el('span', { class: 'bus-glyphs' }, el('span', { class: 'icon bus-icon' }, GLYPHS[glyph] ?? glyph), el('span', { class: 'icon bus-close' }, '\u{f0156}')))),
        el('div', { class: 'bus-text' }, el('span', { class: 'bus-desc' }, description)))));
  return slot;
}

export function bar({ width = 1440, bus = null, capture = null, ...args } = {}) {
  const s = state.tokens.shape;
  const hdr = header(args);
  snapHeader(hdr, width);
  hdr.style.position = 'absolute';
  const markCx = Math.round(width / 2 - s.markSize / 2) + s.markSize / 2;
  return el('div', { class: 'screen bar-screen', style: { width: width + 'px', height: s.band + 'px', '--mark-cx': markCx + 'px' } },
    hdr, bus && busOverlay(bus), capture && captureOverlay(capture));
}

export const BAR_STATES = [
  { name: 'Idle', args: {} },
  { name: 'Bus message', args: { bus: {} } },
  { name: 'Screenshot', args: { capture: {} } },
  { name: 'Screenshot, shift held', args: { capture: { held: 'shift' } } },
  { name: 'Recorder', args: { capture: { mode: 'record', sys: false } } },
  { name: 'Twitch', args: { capture: { mode: 'twitch' } } },
  { name: 'Bus error', args: { bus: { level: 'error', topic: 'rebuild/failed', description: 't3os rebuild failed in build after 252s. error: builder for /nix/store/9x1kq-hyprland-0.52.drv failed with exit code 1; last 10 log lines: ld: undefined reference to wlr_scene_node_set_position' } } },
];

const CAPTURE_MODES = [['shot', 'Screenshot'], ['record', 'Recorder'], ['twitch', 'Twitch']];
const CAPTURE_KEYS = {
  shot: [[['drag', 'Region'], ['esc', 'Cancel']], [['shift', 'Window'], ['ctrl', 'Monitor']], [['ctrl+shift', 'OCR'], ['alt', 'Color picker']]],
  record: [[['drag', 'Region'], ['esc', 'Cancel']], [['shift', 'Window'], ['ctrl', 'Monitor']]],
  twitch: [[['enter', 'Go live'], ['esc', 'Cancel']]],
};

function rows(items, cls) {
  return el('div', { class: `cap-rows rows-${items.length} ${cls}` }, items);
}

function captureContent(st, set) {
  const modes = rows(CAPTURE_MODES.map(([id, name]) =>
    el('button', { class: `cap-row label${st.mode === id ? ' on' : ''}`, onclick: () => set({ mode: id }) }, el('span', {}, name))), 'cap-modes');
  const keys = CAPTURE_KEYS[st.mode].map(col => el('div', { class: 'cap-keys label' }, col.map(([k, action]) =>
    el('div', { class: `cap-key${st.held === k ? ' held' : ''}` }, el('span', { class: 'k' }, k), el('span', { class: 'a' }, action)))));
  const out = [modes];
  if (st.mode === 'record') {
    out.push(rows([['cam', 'Webcam'], ['mic', 'Mic'], ['sys', 'System audio']].map(([k, name]) =>
      el('button', { class: `cap-row label toggle${st[k] ? ' on' : ' strike'}`, onclick: () => set({ [k]: !st[k] }) }, el('span', {}, name))), 'cap-toggles'));
  }
  if (st.mode === 'twitch') {
    out.push(el('label', { class: 'cap-title' },
      el('span', { class: 'label ink' }, 'Title'),
      el('input', { class: 'label', value: st.title, spellcheck: 'false', oninput: e => { st.title = e.target.value; } })));
    out.push(el('button', { class: 'cap-live label', onclick: () => set({ live: true }) }, 'Go live'));
  }
  out.push(el('div', { class: 'cap-keyset' }, keys));
  return out;
}

export function captureOverlay(init = {}) {
  const st = { mode: 'shot', held: '', cam: true, mic: true, sys: true, title: 'building t3os, the bar again', ...init };
  const body = el('div', { class: 'cap-body' });
  const slot = el('div', { class: 'bus-overlay cap-overlay' }, el('div', { class: 'bus-inner' }, body));
  const set = patch => {
    Object.assign(st, patch);
    body.replaceChildren(...captureContent(st, set));
    slot.dispatchEvent(new CustomEvent('capture', { bubbles: true, detail: st }));
  };
  slot.capture = { state: st, set };
  body.replaceChildren(...captureContent(st, set));
  return slot;
}

