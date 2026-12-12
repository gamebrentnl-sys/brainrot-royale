// Bouwt het plaatje voor dagelijkse beloningen en speeltijd-cadeaus (assets/ui/ui_atlas_rewards.png)
// met de maten in src/client/RewardAtlas.luau. Zelfde stijl en tekeningen als mock_rewards.js.
// Draai: node tools/ui_v3/build_atlas_rewards.js   (Node + Playwright met Chromium nodig)
const fs = require('fs');
const path = require('path');
const os = require('os');
const { chromium } = require('playwright');
const K = require('./kit.js');
const N = require('./kit_anime.js'); // anime-thema (zelfde maten als kit.js)
const NA = N.A;

const ROOT = path.resolve(__dirname, '..', '..');
const OUT_PNG = path.join(ROOT, 'assets', 'ui', 'ui_atlas_rewards.png');
const OUT_LUAU = path.join(ROOT, 'src', 'client', 'RewardAtlas.luau');
const SHEET = 1024;
const P = K.PAL;
const R3D = path.join(__dirname, 'render3d', 'out');

function png(name, max) {
  const buf = fs.readFileSync(path.join(R3D, name + '.png'));
  const w0 = buf.readUInt32BE(16), h0 = buf.readUInt32BE(20);
  const k = Math.min(max / w0, max / h0);
  const w = Math.round(w0 * k), h = Math.round(h0 * k);
  return [name, w, h, `<img src="data:image/png;base64,${buf.toString('base64')}" style="width:${w}px;height:${h}px;display:block">`, null];
}
function check(s) {
  return K.svg(s, s, `<circle cx="${s / 2}" cy="${s / 2 + 3}" r="${s / 2 - 4}" fill="#1c5c1a" stroke="#0b2a0a" stroke-width="4"/>
  <circle cx="${s / 2}" cy="${s / 2}" r="${s / 2 - 4}" fill="#5fd13e" stroke="#0b2a0a" stroke-width="4"/>
  <path d="M${s * 0.28},${s * 0.52} L${s * 0.44},${s * 0.68} L${s * 0.74},${s * 0.34}" fill="none" stroke="#0b2a0a" stroke-width="${s * 0.17}" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M${s * 0.28},${s * 0.52} L${s * 0.44},${s * 0.68} L${s * 0.74},${s * 0.34}" fill="none" stroke="#fff" stroke-width="${s * 0.08}" stroke-linecap="round" stroke-linejoin="round"/>`);
}
function lock(s) {
  return K.svg(s, s, `<path d="M${s * 0.3},${s * 0.48} V${s * 0.32} a${s * 0.2},${s * 0.2} 0 0 1 ${s * 0.4},0 V${s * 0.48}" fill="none" stroke="#1a1d3a" stroke-width="${s * 0.16}"/>
  <path d="M${s * 0.3},${s * 0.48} V${s * 0.32} a${s * 0.2},${s * 0.2} 0 0 1 ${s * 0.4},0 V${s * 0.48}" fill="none" stroke="#c9d1ea" stroke-width="${s * 0.07}"/>
  <path d="${K.rr(s * 0.16, s * 0.44, s * 0.68, s * 0.48, 8)}" fill="#ffc93a" stroke="#1a1d3a" stroke-width="5"/>
  <circle cx="${s / 2}" cy="${s * 0.66}" r="${s * 0.07}" fill="#6b3a06"/>`);
}
function closeX() {
  const s = K.slab(84, 88, 20, P.red, { lip: 7, outline: 5, glossA: 0.2 });
  return K.svg(84, 88, s.body + `<path d="M28,26 L56,54 M56,26 L28,54" stroke="#3a0612" stroke-width="16" stroke-linecap="round"/><path d="M28,26 L56,54 M56,26 L28,54" stroke="#fff" stroke-width="8" stroke-linecap="round"/>`, s.defs);
}
const EPIC = { top: '#e3a6ff', mid: '#b05cf5', bot: '#7a2fd0', lip: '#46157e', rim: '#f6dcff' };

const pieces = [
  png('calendar', 200), png('gift', 200), png('gold_pile', 200), png('gem_pile', 200),
  ['check', 96, 96, check(96), null],
  ['lock', 64, 64, lock(64), null],
  ['closeX', 84, 88, closeX(), null],
  ['panelEpic', 96, 96, N.panel(96, 96, EPIC, 22, { fittings: true }), [34, 36, 34, 34]],
  ['ribbonRed', 300, 120, N.ribbon(300, 100, NA.shu), [70, 40, 70, 50]],
  ['buttonBigGreen', 160, 130, K.bigButton3(160, 130, P.green), [46, 54, 46, 50]],
];

function pack(items) {
  const sorted = [...items].sort((a, b) => b.h - a.h);
  let x = 0, y = 0, rowH = 0;
  for (const it of sorted) {
    if (x + it.w > SHEET) { x = 0; y += rowH + 4; rowH = 0; }
    it.x = x; it.y = y; x += it.w + 4; rowH = Math.max(rowH, it.h);
  }
  return y + rowH;
}

(async () => {
  const items = pieces.map(([name, w, h, svg, slice]) => ({ name, w, h, svg, slice }));
  const used = pack(items);
  let html = '';
  for (const it of items) html += `<div style="position:absolute;left:${it.x}px;top:${it.y}px;width:${it.w}px;height:${it.h}px;overflow:hidden">${it.svg}</div>`;
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: SHEET, height: used } });
  const tmp = path.join(os.tmpdir(), 'ui_atlas_rewards_build.html');
  fs.writeFileSync(tmp, `<html><head><style>body{margin:0;background:transparent}</style></head><body>${html}</body></html>`);
  await page.goto('file://' + tmp);
  await page.waitForTimeout(200);
  await page.screenshot({ path: OUT_PNG, omitBackground: true, clip: { x: 0, y: 0, width: SHEET, height: used } });
  await browser.close();
  let lua = `--!strict\n-- GEGENEREERD door tools/ui_v3/build_atlas_rewards.js: niet met de hand aanpassen.\n-- Plek van elk onderdeel in assets/ui/ui_atlas_rewards.png (x, y, breedte, hoogte) en de 9-slice-marges.\n\n`;
  lua += `export type Piece = { Rect: { number }, Slice: { number }? }\n\nlocal RewardAtlas = {}\n\nRewardAtlas.Size = Vector2.new(${SHEET}, ${used})\n\nRewardAtlas.Pieces = {\n`;
  for (const it of items) lua += `\t${it.name} = { Rect = { ${it.x}, ${it.y}, ${it.w}, ${it.h} }${it.slice ? `, Slice = { ${it.slice.join(', ')} }` : ''} },\n`;
  lua += `} :: { [string]: Piece }\n\nreturn RewardAtlas\n`;
  fs.writeFileSync(OUT_LUAU, lua);
  console.log('ok', OUT_PNG, SHEET + 'x' + used, items.length, 'onderdelen');
})();
