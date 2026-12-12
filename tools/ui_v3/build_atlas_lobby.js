// Bouwt het tweede UI-plaatje (assets/ui/ui_atlas4.png) voor het homescherm en het eindscherm,
// met de bijbehorende maten (src/client/LobbyAtlas.luau). Letters komen uit ui_atlas3 (HudAtlas).
// Draai: node tools/ui_v3/build_atlas_lobby.js
// Nodig: Node + Playwright (Chromium).
const fs = require('fs');
const path = require('path');
const os = require('os');
const { chromium } = require('playwright');
const K = require('./kit.js');

const ROOT = path.resolve(__dirname, '..', '..');
const OUT_PNG = path.join(ROOT, 'assets', 'ui', 'ui_atlas4.png');
const OUT_LUAU = path.join(ROOT, 'src', 'client', 'LobbyAtlas.luau');
const SHEET = 1024;
const P = K.PAL;

// [naam, breedte, hoogte, svg, 9-slice-marges (links, boven, rechts, onder) of null]
const pieces = [
  // kisten
  ...['snack', 'golden', 'fridge', 'pizza', 'crown', 'free'].map((k) => ['chest_' + k, 180, 160, K.chest(k, 180, 160), null]),
  ['rays', 300, 300, K.rays(300, 300, '#ffffff'), null],
  // iconen
  ['coin', 80, 80, K.coin(80, 80), null],
  ['gem', 76, 84, K.gem(76, 84), null],
  ['trophy', 80, 84, K.trophy(80, 84), null],
  ['plus', 56, 58, K.plusButton(56, 58), null],
  ['badge', 52, 52, K.badge(52, 52), null],
  ['shieldBig', 100, 118, K.shield2(100, 118, P.blue, K.INK_BLUE), null],
  ['crownBigOn', 120, 104, K.crown(120, 104, true), null],
  ['crownBigOff', 120, 104, K.crown(120, 104, false), null],
  ['nav_cards', 150, 150, K.navIcon('cards', 150, 150), null],
  ['nav_battle', 150, 150, K.navIcon('battle', 150, 150), null],
  ['nav_rank', 150, 150, K.navIcon('rank', 150, 150), null],
  // 9-slices
  ['pill', 96, 64, K.pill(96, 64), [31, 30, 31, 30]],
  ['ribbonRare', 300, 106, K.ribbon(300, 100, P.rare), [62, 34, 62, 34]],
  ['ribbonGold', 300, 106, K.ribbon(300, 100, P.gold), [62, 34, 62, 34]],
  ['ribbonGreen', 300, 106, K.ribbon(300, 100, P.green), [62, 34, 62, 34]],
  ['buttonBigGold', 160, 120, K.bigButton(160, 120, P.gold), [44, 40, 44, 44]],
  ['buttonBigBlue', 160, 120, K.bigButton(160, 120, P.blue), [44, 40, 44, 44]],
  ['buttonBigGreen', 160, 120, K.bigButton(160, 120, P.green), [44, 40, 44, 44]],
  ['slot', 96, 96, K.slot(96, 96), [32, 32, 32, 32]],
  ['slotGold', 96, 96, K.slot(96, 96, '#ffd23a'), [32, 32, 32, 32]],
  ['slotOrange', 96, 96, K.slot(96, 96, '#ff8a50'), [32, 32, 32, 32]],
  ['slotBlue', 96, 96, K.slot(96, 96, '#6d9cc8'), [32, 32, 32, 32]],
  ['slotPurple', 96, 96, K.slot(96, 96, '#b064ff'), [32, 32, 32, 32]],
  ['navBar', 64, 120, K.navBar(64, 120), [4, 16, 4, 4]],
  ['navActive', 120, 140, K.navActive(120, 140), [34, 30, 34, 30]],
  ['barTrack', 48, 36, K.barTrack2(48, 36, K.INK), [14, 14, 14, 14]],
  ['barGreen', 48, 28, K.barFill2(48, 28, '#a8f07a', '#4fc23a', '#2a7a1f'), [10, 12, 10, 12]],
  ['barGold', 48, 28, K.barFill2(48, 28, '#ffe680', '#ffb820', '#b86a08'), [10, 12, 10, 12]],
  ['barPink', 48, 28, K.barFill2(48, 28, '#ff9bb0', '#ff4a6e', '#9c1838'), [10, 12, 10, 12]],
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
  lua += `} :: { [string]: Piece }\n\nreturn LobbyAtlas\n`;
  fs.writeFileSync(OUT_LUAU, lua);
  console.log('ok', OUT_PNG, SHEET + 'x' + used, items.length, 'onderdelen');
})();
