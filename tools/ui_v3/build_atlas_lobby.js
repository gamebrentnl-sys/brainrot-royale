// Bouwt het tweede UI-plaatje (assets/ui/ui_atlas4.png) voor het homescherm en het eindscherm,
// met de bijbehorende maten (src/client/LobbyAtlas.luau). Letters komen uit ui_atlas3 (HudAtlas).
// Draai: node tools/ui_v3/build_atlas_lobby.js
// Nodig: Node + Playwright (Chromium).
const fs = require('fs');
const path = require('path');
const os = require('os');
const { chromium } = require('playwright');
const K = require('./kit.js');
const N = require('./kit_anime.js'); // anime-thema (zelfde maten als kit.js)
const NA = N.A;

const ROOT = path.resolve(__dirname, '..', '..');
const OUT_PNG = path.join(ROOT, 'assets', 'ui', 'ui_atlas4.png');
const OUT_LUAU = path.join(ROOT, 'src', 'client', 'LobbyAtlas.luau');
const SHEET = 1024;
const P = K.PAL;

const R3D = path.join(__dirname, 'render3d', 'out');
// 3D-gerenderd icoon (tools/ui_v3/render3d), past binnen max x max met behoud van verhouding.
function png(name, max) {
  const file = path.join(R3D, name + '.png');
  const buf = fs.readFileSync(file);
  const w0 = buf.readUInt32BE(16), h0 = buf.readUInt32BE(20);
  const k = Math.min(max / w0, max / h0);
  const w = Math.round(w0 * k), h = Math.round(h0 * k);
  const data = 'data:image/png;base64,' + buf.toString('base64');
  return [name, w, h, `<img src="${data}" style="width:${w}px;height:${h}px;display:block">`, null];
}

// [naam, breedte, hoogte, svg/html, 9-slice-marges (links, boven, rechts, onder) of null]
const PAL3 = K.PAL3;
const pieces = [
  // 3D-iconen
  ...['chest_golden', 'chest_snack', 'chest_fridge', 'chest_pizza', 'chest_crown', 'chest_free'].map((n) => png(n, 200)),
  png('crownBigOn', 140), png('crownBigOff', 140),
  png('coin', 104), png('gem', 92), png('trophy', 112), png('shieldBig', 120),
  png('nav_cards', 160), png('nav_battle', 170), png('nav_rank', 150),
  ['rays', 256, 256, K.rays(256, 256, '#ffffff'), null],
  ['glow', 128, 128, K.svg(128, 128, '<defs><radialGradient id="gl"><stop offset="0" stop-color="#fff" stop-opacity="1"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs><circle cx="64" cy="64" r="64" fill="url(#gl)"/>'), null],
  ['plus', 56, 58, K.plusButton(56, 58), null],
  ['badge', 52, 52, K.badge(52, 52), null],
  // 9-slices
  ['pill', 96, 64, N.pill(96, 64), [31, 30, 31, 30]],
  ['ribbonRare', 300, 120, N.ribbon(300, 100, NA.shu), [70, 40, 70, 50]],
  ['ribbonGold', 300, 120, N.ribbon(300, 100, NA.gold), [70, 40, 70, 50]],
  ['ribbonGreen', 300, 120, N.ribbon(300, 100, NA.jade), [70, 40, 70, 50]],
  ['buttonBigGold', 160, 130, N.bigButton(160, 130, NA.gold), [46, 54, 46, 50]],
  ['buttonBigBlue', 160, 130, N.bigButton(160, 130, NA.indigo), [46, 54, 46, 50]],
  ['panelBlue', 96, 96, N.panel(96, 96, NA.indigo), [34, 36, 34, 34]],
  ['panelGold', 96, 96, N.panel(96, 96, NA.gold, 22, { fittings: true }), [34, 36, 34, 34]],
  ['panelSteel', 96, 96, N.panel(96, 96, NA.steel), [34, 36, 34, 34]],
  ['panelDark', 96, 96, N.panel(96, 96, NA.night, 30), [40, 40, 40, 40]],
  ['slotEmpty', 96, 96, N.slotEmpty(96, 96), [32, 32, 32, 32]],
  ['navBar', 64, 120, N.navBar(64, 120), [4, 16, 4, 4]],
  ['navActive', 120, 140, N.navActive(120, 140), [36, 32, 36, 30]],
  ['barTrack', 48, 36, K.barTrack2(48, 36, K.INK), [14, 14, 14, 14]],
  ['barGreen', 48, 28, K.barFill2(48, 28, '#a8f07a', '#4fc23a', '#2a7a1f'), [10, 12, 10, 12]],
  ['barGold', 48, 28, K.barFill2(48, 28, '#ffe680', '#ffb820', '#b86a08'), [10, 12, 10, 12]],
];

function pack(items) {
  const sorted = [...items].sort((a, b) => b.h - a.h);
  let x = 0, y = 0, rowH = 0;
  for (const it of sorted) {
    if (x + it.w > SHEET) {
      x = 0;
      y += rowH + 4;
      rowH = 0;
    }
    it.x = x;
    it.y = y;
    x += it.w + 4;
    rowH = Math.max(rowH, it.h);
  }
  if (y + rowH > SHEET) throw new Error('Atlas te vol: ' + (y + rowH));
  return y + rowH;
}

(async () => {
  const items = pieces.map(([name, w, h, svg, slice]) => ({ name, w, h, svg, slice }));
  const used = pack(items);
  let html = '';
  for (const it of items) {
    html += `<div style="position:absolute;left:${it.x}px;top:${it.y}px;width:${it.w}px;height:${it.h}px;overflow:hidden">${it.svg}</div>`;
  }
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: SHEET, height: used } });
  const tmp = path.join(os.tmpdir(), 'ui_atlas4_build.html');
  fs.writeFileSync(tmp, `<html><head><style>body{margin:0;background:transparent}</style></head><body>${html}</body></html>`);
  await page.goto('file://' + tmp);
  await page.waitForTimeout(200);
  await page.screenshot({ path: OUT_PNG, omitBackground: true, clip: { x: 0, y: 0, width: SHEET, height: used } });
  await browser.close();

  let lua = `--!strict\n-- GEGENEREERD door tools/ui_v3/build_atlas_lobby.js: niet met de hand aanpassen.\n-- Plek van elk onderdeel in assets/ui/ui_atlas4.png (x, y, breedte, hoogte) en de 9-slice-marges.\n\n`;
  lua += `export type Piece = { Rect: { number }, Slice: { number }? }\n\nlocal LobbyAtlas = {}\n\n`;
  lua += `LobbyAtlas.Size = Vector2.new(${SHEET}, ${used})\n\nLobbyAtlas.Pieces = {\n`;
  for (const it of items) {
    lua += `\t${it.name} = { Rect = { ${it.x}, ${it.y}, ${it.w}, ${it.h} }${it.slice ? `, Slice = { ${it.slice.join(', ')} }` : ''} },\n`;
  }
  lua += `} :: { [string]: Piece }\n\n`;
  // De 3D-arena (blikvanger op het homescherm) is een eigen plaatje: assets/ui/ui_home_arena.png.
  const arenaSrc = path.join(R3D, 'arena_hero.png');
  const arenaOut = path.join(ROOT, 'assets', 'ui', 'ui_home_arena.png');
  fs.copyFileSync(arenaSrc, arenaOut);
  const ab = fs.readFileSync(arenaOut);
  lua += `-- Maat van assets/ui/ui_home_arena.png (de 3D-arena op het homescherm).\nLobbyAtlas.ArenaSize = Vector2.new(${ab.readUInt32BE(16)}, ${ab.readUInt32BE(20)})\n\nreturn LobbyAtlas\n`;
  fs.writeFileSync(OUT_LUAU, lua);
  console.log('ok', OUT_PNG, SHEET + 'x' + used, items.length, 'onderdelen');
})();
