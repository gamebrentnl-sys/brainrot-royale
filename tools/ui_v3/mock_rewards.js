// Mockup (1080x1920 per scherm) van dagelijkse beloningen en speeltijd-cadeaus, op het goedgekeurde homescherm v3.
// Draai: node tools/ui_v3/mock_rewards.js <home-mockup.png> <uit.png>
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');
const K = require('./kit.js');

const HOME = process.argv[2];
const OUT = process.argv[3] || 'mockup-beloningen.png';
const R3D = path.join(__dirname, 'render3d', 'out');
const FONT = path.join(__dirname, 'fonts', 'LilitaOne-Regular.ttf');
const b64 = (f) => fs.readFileSync(f).toString('base64');
const icon = (n) => `data:image/png;base64,${b64(path.join(R3D, n + '.png'))}`;
const svgUrl = (s) => `data:image/svg+xml;base64,${Buffer.from(s).toString('base64')}`;
const P = K.PAL, P3 = K.PAL3;

// Tekst in de v3-stijl: Lilita, gebroken wit, dikke inkt-rand (~11%) en harde schaduw recht omlaag (~6%).
function T(x, y, size, txt, o = {}) {
  const ink = o.ink || '#14112e', col = o.color || '#f2ece6';
  const align = o.align ?? 0.5;
  const w = o.w || 1000;
  return `<div style="position:absolute;left:${x - w * align}px;top:${y}px;width:${w}px;text-align:${align === 0.5 ? 'center' : align === 1 ? 'right' : 'left'};
    font-family:L;font-size:${size}px;line-height:1;color:${col};-webkit-text-stroke:${Math.max(3, size * 0.22)}px ${ink};paint-order:stroke fill;
    text-shadow:0 ${Math.max(2, size * 0.07)}px 0 ${ink};white-space:nowrap">${txt}</div>`;
}
const img = (src, x, y, w, h, extra = '') => `<img src="${src}" style="position:absolute;left:${x}px;top:${y}px;width:${w}px;height:${h}px;${extra}">`;
const fitImg = (n, x, y, w, h, extra = '') => `<div style="position:absolute;left:${x}px;top:${y}px;width:${w}px;height:${h}px;display:flex;align-items:center;justify-content:center;${extra}"><img src="${icon(n)}" style="max-width:100%;max-height:100%"></div>`;
const panel = (pal, x, y, w, h, r = 22) => img(svgUrl(K.panel3(w, h, pal, r)), x, y, w, h);

function check(x, y, s) {
  const svg = K.svg(s, s, `<circle cx="${s / 2}" cy="${s / 2 + 3}" r="${s / 2 - 4}" fill="#1c5c1a" stroke="#0b2a0a" stroke-width="4"/>
  <circle cx="${s / 2}" cy="${s / 2}" r="${s / 2 - 4}" fill="#5fd13e" stroke="#0b2a0a" stroke-width="4"/>
  <path d="M${s * 0.28},${s * 0.52} L${s * 0.44},${s * 0.68} L${s * 0.74},${s * 0.34}" fill="none" stroke="#0b2a0a" stroke-width="${s * 0.17}" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M${s * 0.28},${s * 0.52} L${s * 0.44},${s * 0.68} L${s * 0.74},${s * 0.34}" fill="none" stroke="#fff" stroke-width="${s * 0.08}" stroke-linecap="round" stroke-linejoin="round"/>`);
  return img(svgUrl(svg), x, y, s, s);
}
function lock(x, y, s) {
  const svg = K.svg(s, s, `<path d="M${s * 0.3},${s * 0.48} V${s * 0.32} a${s * 0.2},${s * 0.2} 0 0 1 ${s * 0.4},0 V${s * 0.48}" fill="none" stroke="#1a1d3a" stroke-width="${s * 0.16}"/>
  <path d="M${s * 0.3},${s * 0.48} V${s * 0.32} a${s * 0.2},${s * 0.2} 0 0 1 ${s * 0.4},0 V${s * 0.48}" fill="none" stroke="#c9d1ea" stroke-width="${s * 0.07}"/>
  <path d="${K.rr(s * 0.16, s * 0.44, s * 0.68, s * 0.48, 8)}" fill="#ffc93a" stroke="#1a1d3a" stroke-width="5"/>
  <circle cx="${s / 2}" cy="${s * 0.66}" r="${s * 0.07}" fill="#6b3a06"/>`);
  return img(svgUrl(svg), x, y, s, s);
}
function closeBtn(x, y) {
  const s = K.slab(84, 88, 20, P.red, { lip: 7, outline: 5, glossA: 0.2 });
  const svg = K.svg(84, 88, s.body + `<path d="M28,26 L56,54 M56,26 L28,54" stroke="#3a0612" stroke-width="16" stroke-linecap="round"/><path d="M28,26 L56,54 M56,26 L28,54" stroke="#fff" stroke-width="8" stroke-linecap="round"/>`, s.defs);
  return img(svgUrl(svg), x, y, 84, 88);
}
const rays = (cx, cy, s, color = '#fff3a0', a = 0.9) => img(svgUrl(K.rays(256, 256, color)), cx - s / 2, cy - s / 2, s, s, `opacity:${a}`);
const glowSvg = svgUrl(K.svg(128, 128, '<defs><radialGradient id="gl"><stop offset="0" stop-color="#fff" stop-opacity="1"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs><circle cx="64" cy="64" r="64" fill="url(#gl)"/>'));
const pill = (x, y, w, h) => img(svgUrl(K.pill3(w, h)), x, y, w, h);
const ribbon = (pal, x, y, w, h) => img(svgUrl(K.ribbon3(w, h, pal)), x, y, w, h * 1.2);
const bigBtn = (pal, x, y, w, h) => img(svgUrl(K.bigButton3(w, h, pal)), x, y, w, h);
const badge = (x, y, s, t) => img(svgUrl(K.badge(52, 52)), x, y, s, s) + T(x + s / 2, y + s * 0.14, s * 0.62, t);
const INK_GOLD = '#3a1a04', INK_GREEN = '#123d10';

// Ronde zijknop links naast de arena.
function sideButton(y, iconName, label, sub, subGreen, badgeText) {
  let h = panel(P3.slot, 22, y, 150, 150, 30);
  if (subGreen) h += rays(97, y + 70, 230, '#fff3a0', 0.75);
  h += fitImg(iconName, 32, y - 6, 130, 120);
  h += T(97, y + 108, 26, label, { color: '#fff6d8' });
  h += pill(30, y + 146, 134, 46);
  h += T(97, y + 152, 30, sub, subGreen ? { color: '#aaff8c', ink: INK_GREEN } : {});
  if (badgeText) h += badge(140, y - 18, 50, badgeText);
  return h;
}

function screenHome() {
  return img('home.png', 0, 0, 1080, 1920) +
    sideButton(336, 'calendar', 'Dagelijks', 'Pak!', true, '!') +
    sideButton(566, 'gift', 'Cadeau', '12:34', false, '');
}

const DAILY = [
  ['gold_pile', '50'], ['gem_pile', '5'], ['chest_snack', 'Snack Box'], ['gold_pile', '120'],
  ['gem_pile', '10'], ['chest_golden', 'Lunchbox'], ['chest_pizza', 'Magic Box'],
];
function dayTile(i, x, y, w, h, state) {
  const [ic, amount] = DAILY[i];
  const EPIC = { top: '#e3a6ff', mid: '#b05cf5', bot: '#7a2fd0', lip: '#46157e', rim: '#f6dcff' };
  const pal = state === 'today' ? P3.slotGold : state === 'done' ? P3.slotDark : i === 6 ? EPIC : P3.slot;
  let s = '';
  if (state === 'today') s += rays(x + w / 2, y + h / 2, w * 1.9, '#fff3a0', 0.95);
  s += panel(pal, x, y, w, h, 24);
  s += T(x + w / 2, y + 14, 30, `Dag ${i + 1}`, state === 'today' ? { color: '#fff', ink: INK_GOLD } : { color: '#fff6d8' });
  const big = i === 6;
  s += fitImg(ic, x + (big ? w * 0.18 : 16), y + 52, big ? w * 0.64 : w - 32, h - (big ? 150 : 120), state === 'done' ? 'opacity:0.45;filter:saturate(0.4)' : '');
  const isNum = /^\d+$/.test(amount);
  if (big) {
    s += T(x + w / 2, y + h - 92, 32, amount);
    s += T(x + w / 2, y + h - 52, 24, 'Epische kaart gegarandeerd!', { color: '#ffe0ff', ink: '#3f0f80' });
  } else {
    s += T(x + w / 2, y + h - 62, isNum ? 40 : 28, amount, state === 'today' ? { ink: INK_GOLD } : {});
  }
  if (state === 'done') s += check(x + w / 2 - 44, y + h / 2 - 54, 88);
  return s;
}

function screenDaily() {
  let s = img('home.png', 0, 0, 1080, 1920) + sideButton(336, 'calendar', 'Dagelijks', 'Pak!', true, '!') + sideButton(566, 'gift', 'Cadeau', '12:34', false, '');
  s += `<div style="position:absolute;inset:0;background:rgba(6,10,44,0.74)"></div>`;
  const px = 40, py = 300, pw = 1000, ph = 1200;
  s += panel(P3.slot, px, py, pw, ph, 36);
  s += ribbon(P.gold, 150, py - 70, 780, 140);
  s += T(540, py - 46, 62, 'Dagelijkse beloning', { ink: INK_GOLD });
  s += closeBtn(px + pw - 70, py - 40);
  s += T(540, py + 112, 34, 'Kom elke dag terug voor een beloning!', { color: '#fff6d8' });
  // reeks
  s += pill(330, py + 162, 420, 60);
  s += T(540, py + 172, 36, 'Reeks: 3 dagen', { color: '#ffd166' });
  const tw = 214, th = 270, gx = 26;
  const x0 = px + (pw - (4 * tw + 3 * gx)) / 2;
  const states = ['done', 'done', 'today', 'next', 'next', 'next', 'next'];
  for (let i = 0; i < 4; i++) s += dayTile(i, x0 + i * (tw + gx), py + 250, tw, th, states[i]);
  for (let i = 4; i < 6; i++) s += dayTile(i, x0 + (i - 4) * (tw + gx), py + 250 + th + 30, tw, th, states[i]);
  s += `<div style="position:absolute;left:${x0 + 2 * (tw + gx) - 6}px;top:${py + 250 + th + 18}px;width:${2 * tw + gx + 12}px;height:${th + 24}px;border-radius:34px;background:radial-gradient(#d68bff88,#0000 70%)"></div>`;
  s += dayTile(6, x0 + 2 * (tw + gx), py + 250 + th + 30, 2 * tw + gx, th, 'next');
  s += bigBtn(P.green, 300, py + 900, 480, 170);
  s += T(540, py + 940, 76, 'Pak!', { ink: INK_GREEN });
  s += T(540, py + 1100, 28, 'Nieuwe beloning elke dag om 01:00.', { color: '#c9d8ff' });
  s += T(540, py + 1140, 28, 'Dag gemist? Geen zorgen, je gaat verder waar je was.', { color: '#c9d8ff' });
  return s;
}

const GIFTS = [
  ['5 min', 'gold_pile', '20'], ['15 min', 'gem_pile', '2'], ['30 min', 'chest_snack', 'Snack Box'],
  ['1 uur', 'gold_pile', '50'], ['1,5 uur', 'gem_pile', '4'], ['2 uur', 'chest_golden', 'Lunchbox'],
];
function giftTile(i, x, y, w, h, state, timer) {
  const [time, ic, amount] = GIFTS[i];
  const pal = state === 'ready' ? P3.slotGold : state === 'done' ? P3.slotDark : state === 'next' ? P3.slot : P3.slotSteel;
  let s = '';
  if (state === 'ready') s += rays(x + w / 2, y + h / 2, w * 1.9, '#fff3a0', 0.95);
  s += panel(pal, x, y, w, h, 24);
  s += fitImg(ic, x + 22, y + 26, w - 44, h - 120, state === 'done' ? 'opacity:0.45;filter:saturate(0.4)' : state === 'locked' ? 'filter:saturate(0.7) brightness(0.85)' : '');
  const isNum = /^\d+$/.test(amount);
  s += T(x + w / 2, y + h - 96, isNum ? 38 : 28, amount, state === 'ready' ? { ink: INK_GOLD } : {});
  s += pill(x + 24, y + h - 54, w - 48, 46);
  let label = time, opt = {};
  if (state === 'ready') { label = 'Pak!'; opt = { color: '#aaff8c', ink: INK_GREEN }; }
  if (state === 'next') { label = timer; }
  s += T(x + w / 2, y + h - 48, 30, label, opt);
  if (state === 'done') s += check(x + w / 2 - 44, y + 50, 88);
  if (state === 'locked') s += lock(x + w - 64, y + 8, 56);
  return s;
}
function screenGift() {
  let s = img('home.png', 0, 0, 1080, 1920) + sideButton(336, 'calendar', 'Dagelijks', 'Pak!', true, '!') + sideButton(566, 'gift', 'Cadeau', 'Pak!', true, '1');
  s += `<div style="position:absolute;inset:0;background:rgba(6,10,44,0.74)"></div>`;
  const px = 40, py = 300, pw = 1000, ph = 1200;
  s += panel(P3.slot, px, py, pw, ph, 36);
  s += ribbon(P.red, 170, py - 70, 740, 140);
  s += T(540, py - 46, 62, 'Speeltijd-cadeaus');
  s += closeBtn(px + pw - 70, py - 40);
  s += T(540, py + 112, 34, 'Hoe langer je speelt, hoe meer cadeaus!', { color: '#fff6d8' });
  // balk
  s += `<div style="position:absolute;left:120px;top:${py + 172}px;width:840px;height:56px;border-radius:16px;background:#0a0f3a;border:5px solid #060926;box-sizing:border-box"></div>`;
  s += `<div style="position:absolute;left:126px;top:${py + 178}px;width:${828 * 38 / 120}px;height:44px;border-radius:12px;background:linear-gradient(#ffe680,#ffb820 55%,#e08a10);box-shadow:inset 0 -6px 0 #b86a08"></div>`;
  for (const m of [5, 15, 30, 60, 90]) s += `<div style="position:absolute;left:${126 + 828 * m / 120 - 2}px;top:${py + 178}px;width:4px;height:44px;background:#060926;opacity:0.55"></div>`;
  s += T(540, py + 182, 34, 'Vandaag gespeeld: 38 min');
  const tw = 290, th = 300, gx = 30;
  const x0 = px + (pw - (3 * tw + 2 * gx)) / 2;
  const states = ['done', 'done', 'ready', 'next', 'locked', 'locked'];
  for (let i = 0; i < 6; i++) {
    const c = i % 3, r = Math.floor(i / 3);
    s += giftTile(i, x0 + c * (tw + gx), py + 270 + r * (th + 30), tw, th, states[i], '21:45');
  }
  s += bigBtn(P.green, 300, py + 930, 480, 170);
  s += T(540, py + 970, 76, 'Pak!', { ink: INK_GREEN });
  s += T(540, py + 1120, 28, 'Elke dag om 01:00 beginnen de cadeaus opnieuw.', { color: '#c9d8ff' });
  return s;
}

(async () => {
  const font = b64(FONT);
  const screens = [screenHome(), screenDaily(), screenGift()];
  const html = `<html><head><style>@font-face{font-family:L;src:url(data:font/ttf;base64,${font})}body{margin:0;background:#000}
  .s{position:absolute;top:0;width:1080px;height:1920px;overflow:hidden}</style></head><body>
  ${screens.map((c, i) => `<div class="s" style="left:${i * 1120}px">${c}</div>`).join('')}</body></html>`;
  const dir = path.dirname(path.resolve(HOME));
  const tmp = path.join(dir, '_mock.html');
  fs.writeFileSync(tmp, html.replaceAll("src=\"home.png\"", `src="data:image/png;base64,${b64(HOME)}"`));
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 3320, height: 1920 } });
  await page.goto('file://' + tmp);
  await page.waitForTimeout(400);
  await page.screenshot({ path: OUT });
  await browser.close();
  fs.unlinkSync(tmp);
  console.log('ok', OUT);
})();
